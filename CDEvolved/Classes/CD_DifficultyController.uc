//=============================================================================
// CD_DifficultyController (ROADMAP #39, dynamic difficulty)
//=============================================================================
// docs/DYNAMIC-DIFFICULTY.md explains the design.  In short:
//
// - Every wave end (any mode) the team is given a margin score 0-100 from
//   six axes: zed processing, survival, large zeds, spawn load, ammo and
//   dosh, support.  An axis that cannot be measured (no large zed killed)
//   is left out and its weight goes to the others.  The scores are kept in
//   the match JSON, to tune the numbers from real matches.
// - DifficultyMode=adaptive: the next wave's load goes up or down from the
//   margin (moving average of two waves, a hold band, a cap per wave and
//   overall).  progressive: the load rises after every cleared wave.
// - The load becomes MaxMonsters, WaveSizeFakes, CohortSize and SpawnPoll
//   through a conversion with its own curve for each (not one factor for
//   all), rounded and clamped.  It is set in StartWave, before the spawn
//   manager sets up the wave, and goes back to the settings' values when the
//   wave ends: a wave never changes while it runs, and a change is applied
//   once.
// - CycleSource=generated: each wave's squads come from CD_CycleGenerator,
//   aimed at a wave score that follows StartDifficulty and the load.
// - The mode, source, preset and seed in effect are fixed at the first wave;
//   changing them mid-match takes effect next match.
// - Dynamic matches are kept out of the normal leaderboard; progressive
//   matches have their own records (reached waves and peak load).
//=============================================================================

class CD_DifficultyController extends Object
	within CD_Survival
	config( CDEvolved )
	DependsOn( CD_DetailStats );

`include(CD_Log.uci)

enum EDiffMode
{
	DM_Classic,
	DM_Adaptive,
	DM_Progressive
};

enum EReason
{
	RS_Start,
	RS_Up,
	RS_Down,
	RS_Hold,        // inside the hold band
	RS_HoldConf,    // players joined or left, or the wave was too short
	RS_HoldBoss,
	RS_Progressive,
	RS_AtLimit,
	RS_Practice,
	RS_HoldWipe,    // progressive: a wiped wave is retried at the same load
	RS_Classic
};

const AXES = 6;

struct WaveEval
{
	var int Wave, Loop, Attempt;
	var string Result;
	var float Score;          // team margin 0-100
	var float Smoothed;
	var float Confidence;     // 0-1
	var float Axis[AXES];     // -1 when it could not be measured
	var float LoadBefore, LoadAfter;
	var int StepPct;
	var EReason Reason;
	var int MM, CS, WSF;
	var float SP;
	var string Squads;        // the generated wave, empty for existing cycles
	var float SquadScore;
};

// Progressive records: "when|map|cycle|start|players|endless|cleared|peak|team", now in CD_RecordStore
// (this is the list of the older versions, which it takes over once)
var config array<string> ProgressiveRecords;

var EDiffMode Mode;
var bool bGenerated, bEndless, bLatched, bSettingsChanged;
var string Preset;
var int Seed;
var float Load;           // of the next (or current) wave
var float PeakLoad;
var int Cleared;          // cleared waves in this match, across loops
var EReason LastReason;
var int LastStepPct;
var float LastScore;
var array<WaveEval> Evals;
var int SeenTeamWaves;

// the wave being played
var bool bAdjusted;
var int OrigMM, OrigCS, OrigWSF;
var float OrigSP;
var int CurMM, CurCS, CurWSF;
var float CurSP;
var string CurSquads;
var float CurSquadScore;

var CD_CycleGenerator Generator;
var array<string> GenDefs;
var array<float> GenScores;
var array<CD_AIWaveInfo> GenInfos;

var const float AxisWeight[AXES];
var const string AxisId[AXES];
var const string ReasonId[11];
var const float ProgLoad[10];

/* ----------------------------------------------------------------- limits */

function float MinLoad()  { return DifficultyMinLoad > 0.f ? DifficultyMinLoad : 0.8f; }
function float MaxLoad()  { return DifficultyMaxLoad > 0.f ? FMax( DifficultyMaxLoad, MinLoad() ) : 3.0f; }
function float StepUp()   { return DifficultyMaxStepUp > 0.f ? DifficultyMaxStepUp : 0.15f; }
function float StepDown() { return DifficultyMaxStepDown > 0.f ? DifficultyMaxStepDown : 0.15f; }

function bool Adjusts( string Knob )
{
	local string L;

	L = DifficultyAdjust == "" ? "MM,CS,SP,WSF" : DifficultyAdjust;
	return InStr( "," $ Caps( Repl( L, " ", "" ) ) $ ",", "," $ Knob $ "," ) != INDEX_NONE;
}

static function EDiffMode ModeOf( string S )
{
	if ( S == "adaptive" )    return DM_Adaptive;
	if ( S == "progressive" ) return DM_Progressive;
	return DM_Classic;
}

static function string ModeName( EDiffMode M )
{
	switch ( M )
	{
		case DM_Adaptive:    return "adaptive";
		case DM_Progressive: return "progressive";
		default:             return "classic";
	}
}

function bool IsDynamic()
{
	return bLatched ? ( Mode != DM_Classic || bGenerated ) : ( ModeOf( EffectiveDifficultyMode() ) != DM_Classic || CycleSource == "generated" );
}

/* An endless progressive match: the last wave goes back to wave 1 */
function bool IsEndless()
{
	return bLatched && Mode == DM_Progressive && bEndless;
}

function SettingsChangedMidMatch()
{
	if ( bLatched )
	{
		bSettingsChanged = true;
	}
}

/* ------------------------------------------------------------- wave start */

/* CD_Survival.StartWave, after the dynamic settings were regulated for the wave */
function BeforeWaveStart()
{
	local int Idx;
	local bool bBoss;

	if ( !bLatched )
	{
		Latch();
	}

	Idx = WaveNum;                    // the wave about to start, from 0
	bBoss = ( WaveNum + 1 >= WaveMax ); // the boss wave
	SaveBase();
	CurSquads = "";
	CurSquadScore = 0.f;

	if ( bGenerated && !bBoss && PracticeWave == 0 )
	{
		InstallGenerated( Idx );
	}
	else if ( bGenerated && !bBoss && Idx < GenDefs.Length )
	{
		CurSquads = GenDefs[Idx];
		CurSquadScore = GenScores[Idx];
	}
	if ( bGenerated )
	{
		SpawnCycleWaveInfos = GenInfos;
	}

	if ( Mode != DM_Classic && !bBoss )
	{
		ApplyLoad();
	}
	CaptureCurrent();
	PublishHUD();

	if ( HealthLog != None && IsDynamic() )
	{
		HealthLog.Note( "Dynamic difficulty: " $ ModeName( Mode ) $ ( bGenerated ? " generated" : "" ) $ " load "
			$ Fmt( Load, 2 ) $ " MM " $ CurMM $ " CS " $ CurCS $ " SP " $ Fmt( CurSP, 2 ) $ " WSF " $ CurWSF
			$ ( CurSquads != "" ? " squads " $ CurSquads : "" ) );
	}
}

/* The first wave: fix the mode, source, start and seed for the whole match */
function Latch()
{
	local int i, WaveCount;

	bLatched = true;
	Mode = ModeOf( EffectiveDifficultyMode() );
	bGenerated = ( CycleSource == "generated" );
	bEndless = bool( ProgressiveEndless ) && Mode == DM_Progressive;
	Preset = StartDifficulty == "" ? "custom" : StartDifficulty;
	Seed = int( DifficultySeed );
	if ( Seed <= 0 )
	{
		Seed = 1 + Rand( 999999 ) + ( int( WorldInfo.RealTimeSeconds * 1000.f ) % 1000 ) * 1000000;
	}
	Load = ( Mode == DM_Progressive ) ? ProgLoad[0] : 1.f;
	PeakLoad = Load;
	LastReason = RS_Start;

	if ( bGenerated )
	{
		Generator = new class'CD_CycleGenerator';
		WaveCount = WaveMax - 1;
		GenDefs.Length = WaveCount;
		GenScores.Length = WaveCount;
		GenInfos.Length = WaveCount;
		for ( i = 0; i < WaveCount; i++ )
		{
			GenerateInto( i, 1.f );
		}
	}
	if ( IsDynamic() )
	{
		BroadcastLocalizedEcho( "<local>CD_DifficultyController.StartMsg</local>" $ ModeName( Mode )
			$ ( bGenerated ? ", <local>CD_DifficultyController.GeneratedText</local> (seed " $ Seed $ ")" : "" )
			$ ( Preset != "custom" ? ", " $ Preset : "" ) );
	}
}

/* The target of a generated wave: the preset's ramp, raised by the load (half of it) and by loops */
function float GenTarget( int Idx, float WaveLoad )
{
	local float T;

	T = class'CD_CycleGenerator'.static.BaseTarget( Preset, Idx, WaveMax - 1 );
	T *= 1.f + 0.5f * ( WaveLoad - 1.f );
	T += 6.f * LoopCount;
	return FClamp( T, 0.f, 100.f );
}

function GenerateInto( int Idx, float WaveLoad )
{
	local float S;
	local string Def;
	local CD_AIWaveInfo Info;

	Def = Generator.GenerateWave( Seed, Idx, WaveMax - 1, GameLength, GenTarget( Idx, WaveLoad ), S );
	Info = ParseWaveDef( Def );
	if ( Info == None )
	{
		Def = class'CD_CycleGenerator'.const.FALLBACK;
		Info = ParseWaveDef( Def );
	}
	GenDefs[Idx] = Def;
	GenScores[Idx] = S;
	GenInfos[Idx] = Info;
}

function CD_AIWaveInfo ParseWaveDef( string Def )
{
	local CD_SpawnCycleParser P;
	local array<string> Defs;
	local array<CD_AIWaveInfo> Infos;
	local array< class<KFPawn_Monster> > Cls;

	if ( SpawnCycleCatalog == None )
	{
		return None;
	}
	Cls = SpawnCycleCatalog.GetAIClassList();
	P = new class'CD_SpawnCycleParser';
	P.SetConsolePrinter( GameInfo_CDCP );
	P.SetLogging( bLogControlledDifficulty );
	Defs.AddItem( Def );
	if ( !P.ParseFullSpawnCycle( Defs, Cls, Infos ) || Infos.Length != 1 )
	{
		return None;
	}
	return Infos[0];
}

/* Generated cycle: the next wave follows the load in adaptive and progressive matches */
function InstallGenerated( int Idx )
{
	if ( Idx < 0 || Idx >= GenDefs.Length )
	{
		return;
	}
	if ( Mode != DM_Classic )
	{
		GenerateInto( Idx, Load );
	}
	CurSquads = GenDefs[Idx];
	CurSquadScore = GenScores[Idx];
}

function SaveBase()
{
	OrigMM = MaxMonstersInt;
	OrigCS = CohortSizeInt;
	OrigWSF = WaveSizeFakesInt;
	OrigSP = SpawnPollFloat;
	bAdjusted = false;
}

/* CD_Survival.WaveEnded: back to the settings' values */
function RestoreBase()
{
	if ( !bAdjusted )
	{
		return;
	}
	MaxMonstersInt = OrigMM;
	CohortSizeInt = OrigCS;
	WaveSizeFakesInt = OrigWSF;
	SpawnPollFloat = OrigSP;
	bAdjusted = false;
}

/* The load (and the start preset) as MaxMonsters, CohortSize, SpawnPoll and WaveSizeFakes */
function ApplyLoad()
{
	local int BaseMM, BaseCS, BaseWSF;
	local float BaseSP, K;

	BaseMM = OrigMM;
	if ( BaseMM <= 0 && CD_SpawnManager( SpawnManager ) != None )
	{
		BaseMM = CD_SpawnManager( SpawnManager ).GetMaxMonsters();   // 0: KF2's own value
	}
	BaseCS = OrigCS;
	BaseWSF = OrigWSF;
	BaseSP = OrigSP;
	switch ( Preset )
	{
		case "easy":    BaseMM = 16; BaseWSF = 6;  BaseCS = 3; break;
		case "normal":  BaseMM = 24; BaseWSF = 8;  BaseCS = 4; break;
		case "hard":    BaseMM = 32; BaseWSF = 12; BaseCS = 6; break;
		case "extreme": BaseMM = 48; BaseWSF = 18; BaseCS = 8; break;
	}
	// a generated cycle already takes half of the load in its squads
	K = bGenerated ? 1.f + 0.5f * ( Load - 1.f ) : Load;

	if ( BaseMM > 0 && ( Adjusts( "MM" ) || Preset != "custom" ) )
	{
		MaxMonstersInt = Clamp( Round( BaseMM * ( Adjusts( "MM" ) ? K ** 0.7f : 1.f ) ), 1, 128 );
	}
	if ( BaseWSF > 0 && ( Adjusts( "WSF" ) || Preset != "custom" ) )
	{
		WaveSizeFakesInt = Clamp( Round( BaseWSF * ( Adjusts( "WSF" ) ? K ** 1.1f : 1.f ) ), 1, 128 );
	}
	if ( BaseCS > 0 && ( Adjusts( "CS" ) || Preset != "custom" ) )
	{
		CohortSizeInt = Clamp( Round( BaseCS * ( Adjusts( "CS" ) ? K ** 0.5f : 1.f ) ), 1, Max( 1, Min( 32, MaxMonstersInt > 0 ? MaxMonstersInt : 32 ) ) );
	}
	if ( BaseSP > 0.f && Adjusts( "SP" ) )
	{
		SpawnPollFloat = FClamp( Round( BaseSP / ( K ** 0.3f ) * 100.f ) / 100.f, 0.25f, 10.f );
	}
	bAdjusted = true;
}

function CaptureCurrent()
{
	CurMM = MaxMonstersInt;
	if ( CurMM <= 0 && CD_SpawnManager( SpawnManager ) != None )
	{
		CurMM = CD_SpawnManager( SpawnManager ).GetMaxMonsters();
	}
	CurCS = CohortSizeInt;
	CurWSF = WaveSizeFakesInt;
	CurSP = SpawnPollFloat;
}

/* --------------------------------------------------------------- wave end */

/* CD_Survival.WaveEnded, right after the team record of the wave was made */
function WaveEnded( EWaveEndCondition WinCondition )
{
	local CD_DetailStats.TeamWaveRec R;
	local WaveEval E;
	local int i;
	local float Step, Prev, NewLoad;

	if ( DetailStats == None || DetailStats.TeamWaves.Length <= SeenTeamWaves )
	{
		return;   // nothing new (the game calls WaveEnded again while a retry vote is open)
	}
	SeenTeamWaves = DetailStats.TeamWaves.Length;
	R = DetailStats.TeamWaves[SeenTeamWaves - 1];
	if ( !bLatched )
	{
		return;
	}

	E.Wave = R.Wave;
	E.Loop = R.Loop;
	E.Attempt = R.Attempt;
	E.Result = R.Result;
	E.LoadBefore = Load;
	E.MM = CurMM;
	E.CS = CurCS;
	E.WSF = CurWSF;
	E.SP = CurSP;
	E.Squads = CurSquads;
	E.SquadScore = CurSquadScore;
	E.Score = Evaluate( R, E );
	E.Smoothed = E.Score;
	for ( i = Evals.Length - 1; i >= 0; i-- )
	{
		if ( Evals[i].Score >= 0.f && Evals[i].Reason != RS_HoldBoss )
		{
			Prev = Evals[i].Score;
			E.Smoothed = 0.6f * E.Score + 0.4f * Prev;
			break;
		}
	}

	NewLoad = Load;
	if ( R.bBoss )
	{
		E.Reason = RS_HoldBoss;
	}
	else if ( PracticeWave > 0 )
	{
		E.Reason = RS_Practice;
	}
	else if ( Mode == DM_Classic )
	{
		E.Reason = RS_Classic;
	}
	else if ( Mode == DM_Progressive )
	{
		if ( R.Result == "wiped" )
		{
			E.Reason = RS_HoldWipe;
		}
		else
		{
			Cleared++;
			NewLoad = ProgressiveLoad( Cleared );
			E.Reason = ( NewLoad >= MaxLoad() && Load >= MaxLoad() ) ? RS_AtLimit : RS_Progressive;
		}
	}
	else   // adaptive
	{
		if ( R.Result != "wiped" )
		{
			Cleared++;
		}
		if ( E.Confidence < 0.75f )
		{
			E.Reason = RS_HoldConf;
		}
		else
		{
			Step = StepFor( E.Smoothed );
			if ( R.Result == "wiped" )
			{
				Step = FMin( Step, 0.f );   // a wiped wave never raises the load
			}
			Step = FClamp( Step, -StepDown(), StepUp() );
			NewLoad = FClamp( Load * ( 1.f + Step ), MinLoad(), MaxLoad() );
			if ( Step == 0.f )
			{
				E.Reason = RS_Hold;
			}
			else if ( Abs( NewLoad - Load ) < 0.001f )
			{
				E.Reason = RS_AtLimit;
			}
			else
			{
				E.Reason = Step > 0.f ? RS_Up : RS_Down;
			}
		}
	}

	E.LoadAfter = NewLoad;
	E.StepPct = Load > 0.f ? Round( 100.f * ( NewLoad / Load - 1.f ) ) : 0;
	Evals.AddItem( E );
	Load = NewLoad;
	PeakLoad = FMax( PeakLoad, Load );
	LastReason = E.Reason;
	LastStepPct = E.StepPct;
	LastScore = E.Score;
	PublishHUD();

	if ( Mode != DM_Classic && !R.bBoss )
	{
		BroadcastLocalizedEcho( "<local>CD_DifficultyController.MarginMsg</local>" $ Round( E.Score )
			$ ( E.Smoothed != E.Score ? " (<local>CD_DifficultyController.AverageText</local> " $ Round( E.Smoothed ) $ ")" : "" )
			$ "<local>CD_DifficultyController.NextLoadMsg</local>" $ Fmt( Load, 2 )
			$ ( E.StepPct != 0 ? " (" $ ( E.StepPct > 0 ? "+" : "" ) $ E.StepPct $ "%)" : "" )
			$ " <local>CD_DifficultyController.Reason" $ ReasonId[E.Reason] $ "</local>" );
	}
}

/* Load of a progressive match after N cleared waves */
function float ProgressiveLoad( int N )
{
	local float L;

	if ( N < 10 )
	{
		L = ProgLoad[N];
	}
	else
	{
		L = ProgLoad[9] + 0.3f * ( N - 9 );
	}
	return FMin( L, MaxLoad() );
}

/* Change of the load for a margin score (the table in the design document) */
static function float StepFor( float S )
{
	if ( S >= 90.f ) return 0.15f;
	if ( S >= 75.f ) return 0.10f;
	if ( S >= 60.f ) return 0.05f;
	if ( S >= 45.f ) return 0.f;
	if ( S >= 30.f ) return -0.05f;
	if ( S >= 15.f ) return -0.10f;
	return -0.15f;
}

/* Team margin 0-100 of a wave, with its axes and confidence in E */
/* Ammo left in the player's weapons, 0 to 1 (the mean of the weapons that use spare ammo) */
static function float AmmoShare( KFPawn_Human P )
{
	local KFWeapon KFW;
	local float Sum;
	local int Weapons;

	foreach P.InvManager.InventoryActors( class'KFWeapon', KFW )
	{
		if ( KFW.SpareAmmoCapacity[0] > 0 && KFW.GetMaxAmmoAmount( 0 ) > 0 )
		{
			Sum += FClamp( float( KFW.AmmoCount[0] + KFW.SpareAmmoCount[0] ) / KFW.GetMaxAmmoAmount( 0 ), 0.f, 1.f );
			Weapons++;
		}
	}
	return Weapons > 0 ? Sum / Weapons : 1.f;
}

function float Evaluate( const out CD_DetailStats.TeamWaveRec R, out WaveEval E )
{
	local float P, Dur, AvgAlive, AtMM, Reach, Wait, Ammo, Dosh, Sum, W;
	local int i, Humans, Living;
	local float AmmoSum, DoshSum;
	local KFPlayerController KFPC;
	local KFPawn_Human KFPH;

	for ( i = 0; i < AXES; i++ )
	{
		E.Axis[i] = -1.f;
	}
	P = float( Max( 1, R.Players ) );
	Dur = FMax( 1.f, R.Duration );

	// 0 zed processing: little time at MaxMonsters and few zeds alive on average
	if ( R.MaxMonsters > 0 && R.Samples > 0 )
	{
		AvgAlive = R.AliveSum / R.Samples;
		AtMM = R.TimeAtMM / Dur;
		E.Axis[0] = 100.f * ( 0.5f * ( 1.f - FClamp( AtMM / 0.5f, 0.f, 1.f ) )
			+ 0.5f * ( 1.f - FClamp( ( AvgAlive / R.MaxMonsters - 0.25f ) / 0.6f, 0.f, 1.f ) ) );
	}
	// 1 survival: deaths per player and damage taken per player and minute
	E.Axis[1] = R.Result == "wiped" ? 0.f : 100.f * ( 0.6f * ( 1.f - FClamp( R.Deaths / P, 0.f, 1.f ) )
		+ 0.4f * ( 1.f - FClamp( R.DamageTaken / P / ( Dur / 60.f ) / 120.f, 0.f, 1.f ) ) );
	// 2 large zeds: killed before they raged, and how fast
	if ( R.LargeKills > 0 )
	{
		E.Axis[2] = 100.f * ( 0.6f * FClamp( float( R.LargeUnraged ) / R.LargeKills, 0.f, 1.f )
			+ 0.4f * ( 1.f - FClamp( ( R.LargeTTKSum / R.LargeKills - 5.f ) / 25.f, 0.f, 1.f ) ) );
	}
	// 3 spawn load: MaxMonsters reached late (or never) and few zeds left waiting
	if ( R.MaxMonsters > 0 )
	{
		Reach = R.MMReachedAt < 0.f ? 1.f : FClamp( R.MMReachedAt / ( Dur * 0.5f ), 0.f, 1.f );
		Wait = 1.f - FClamp( float( R.PeakWaiting ) / R.MaxMonsters, 0.f, 1.f );
		E.Axis[3] = 100.f * ( 0.5f * Reach + 0.5f * Wait );
	}
	// 4 ammo and dosh of the living players
	foreach WorldInfo.AllControllers( class'KFPlayerController', KFPC )
	{
		if ( KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			continue;
		}
		Humans++;
		KFPH = KFPawn_Human( KFPC.Pawn );
		if ( KFPH == None || !KFPH.IsAliveAndWell() || KFPH.InvManager == None )
		{
			continue;
		}
		Living++;
		DoshSum += KFPC.PlayerReplicationInfo.Score;
		AmmoSum += AmmoShare( KFPH );
	}
	if ( Living > 0 )
	{
		Ammo = AmmoSum / Living;
		Dosh = DoshSum / Living;
		E.Axis[4] = 100.f * ( 0.7f * Ammo + 0.3f * FClamp( Dosh / 1500.f, 0.f, 1.f ) );
	}
	// 5 support: healing against the damage taken
	if ( R.DamageTaken >= 100 )
	{
		E.Axis[5] = 100.f * FClamp( float( R.HealsGiven ) / ( 0.5f * R.DamageTaken ), 0.f, 1.f );
	}

	// confidence: players joined or left during the wave, or a very short wave
	E.Confidence = 1.f;
	if ( Humans != R.Players && R.Result != "wiped" )
	{
		E.Confidence = 0.5f;
	}
	if ( R.Duration < 20.f )
	{
		E.Confidence = FMin( E.Confidence, 0.3f );
	}

	for ( i = 0; i < AXES; i++ )
	{
		if ( E.Axis[i] >= 0.f )
		{
			Sum += AxisWeight[i] * E.Axis[i];
			W += AxisWeight[i];
		}
	}
	return W > 0.f ? Round( Sum / W * 10.f ) / 10.f : 50.f;
}

/* --------------------------------------------------------------- match end */

/* CD_Survival.WaveEnded: the match was won or the team wiped out */
function MatchEnded( bool bVictory )
{
	local string Key, Rec, S, From;
	local int i, Rank, Count, BestCleared;
	local float BestPeak;
	local array<string> F;

	if ( !bLatched || Mode != DM_Progressive || Cleared <= 0 )
	{
		return;
	}
	S = "<local>CD_DifficultyController.ReachedMsg</local>" $ Cleared $ "<local>CD_DifficultyController.PeakMsg</local>" $ Fmt( PeakLoad, 2 );
	if ( bSettingsChanged || bUsedWaveRetry || PracticeWave > 0 )
	{
		BroadcastLocalizedEcho( S $ " <local>CD_DifficultyController.NotRecordedText</local>" );
		return;
	}
	Key = RecordKey();
	Rec = TimeStamp() $ "|" $ Key $ "|" $ Cleared $ "|" $ Fmt( PeakLoad, 2 ) $ "|" $ TeamText();
	RecordStore.Progressive.AddItem( class'CD_RecordStore'.static.Enc( Rec ) );
	RecordStore.Save();
	From = RecordStore.CountsFrom( "ranking" );

	Rank = 1;
	for ( i = 0; i < RecordStore.Progressive.Length; i++ )
	{
		ParseStringIntoArray( RecordStore.Progressive[i], F, "|", false );
		if ( F.Length < 8 || F[0] < From || ( F[1] $ "|" $ F[2] $ "|" $ F[3] $ "|" $ F[4] $ "|" $ F[5] ) != Key )
		{
			continue;
		}
		Count++;
		if ( int( F[6] ) > BestCleared || ( int( F[6] ) == BestCleared && float( F[7] ) > BestPeak ) )
		{
			BestCleared = int( F[6] );
			BestPeak = float( F[7] );
		}
		if ( int( F[6] ) > Cleared || ( int( F[6] ) == Cleared && float( F[7] ) > PeakLoad ) )
		{
			Rank++;
		}
	}
	BroadcastLocalizedEcho( S $ "\n<local>CD_DifficultyController.RankMsg</local>" $ Rank $ " / " $ Count
		$ " (<local>CD_DifficultyController.BestText</local> " $ BestCleared $ ", x" $ Fmt( BestPeak, 2 ) $ ")" );
}

/* What progressive records are compared on: map, cycle, start, players, endless */
function string RecordKey()
{
	return WorldInfo.GetMapName( true ) $ "|" $ ( bGenerated ? "generated" : SpawnCycle ) $ "|" $ Preset $ "|"
		$ PlayerCountToRec $ "|" $ ( bEndless ? "endless" : "normal" );
}

function string TeamText()
{
	local KFPlayerController KFPC;
	local array<string> Names;
	local string S;

	foreach WorldInfo.AllControllers( class'KFPlayerController', KFPC )
	{
		if ( KFPC.PlayerReplicationInfo != None && !KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			Names.AddItem( Repl( KFPC.PlayerReplicationInfo.PlayerName, "|", "/" ) );
		}
	}
	JoinArray( Names, S, ", " );
	return S;
}

/* !cdlb: the best progressive runs with the current settings */
function string ProgressiveBoardText()
{
	local array<string> F, Lines;
	local string Key, S;
	local int i, k, n;
	local bool bPlaced;

	if ( ModeOf( EffectiveDifficultyMode() ) != DM_Progressive )
	{
		return "";
	}
	Key = WorldInfo.GetMapName( true ) $ "|" $ ( CycleSource == "generated" ? "generated" : SpawnCycle ) $ "|"
		$ ( StartDifficulty == "" ? "custom" : StartDifficulty ) $ "|" $ Max( 1, PlayerCountToRec ) $ "|"
		$ ( bool( ProgressiveEndless ) ? "endless" : "normal" );
	for ( i = 0; i < RecordStore.Progressive.Length; i++ )
	{
		ParseStringIntoArray( RecordStore.Progressive[i], F, "|", false );
		if ( F.Length < 9 || F[0] < RecordStore.CountsFrom( "ranking" ) || ( F[1] $ "|" $ F[2] $ "|" $ F[3] $ "|" $ F[4] $ "|" $ F[5] ) != Key )
		{
			continue;
		}
		S = F[6] $ "|" $ F[7] $ "|" $ F[8];
		// keep Lines sorted by cleared waves, then peak load
		bPlaced = false;
		for ( k = 0; k < Lines.Length; k++ )
		{
			ParseStringIntoArray( Lines[k], F, "|", false );
			if ( int( Split3( S, 0 ) ) > int( F[0] ) || ( int( Split3( S, 0 ) ) == int( F[0] ) && float( Split3( S, 1 ) ) > float( F[1] ) ) )
			{
				Lines.InsertItem( k, S );
				bPlaced = true;
				break;
			}
		}
		if ( !bPlaced )
		{
			Lines.AddItem( S );
		}
	}
	S = "<local>CD_DifficultyController.BoardTitle</local>";
	if ( Lines.Length == 0 )
	{
		return S $ "\n<local>CD_DifficultyController.BoardEmpty</local>";
	}
	for ( n = 0; n < Min( 5, Lines.Length ); n++ )
	{
		S $= "\n" $ ( n + 1 ) $ ". <local>CD_DifficultyController.WaveText</local> " $ Split3( Lines[n], 0 ) $ ", x" $ Split3( Lines[n], 1 ) $ "  " $ class'CD_RecordStore'.static.Dec( Split3( Lines[n], 2 ) );
	}
	return S;
}

static function string Split3( string S, int Part )
{
	local array<string> F;

	ParseStringIntoArray( S, F, "|", false );
	return Part < F.Length ? F[Part] : "";
}

/* --------------------------------------------------------- shown and kept */

/* The leaderboard (#13): dynamic matches are kept out of the normal rankings */
function string MetaTag()
{
	if ( !IsDynamic() )
	{
		return "";
	}
	return " m=" $ ModeName( Mode ) $ ( bGenerated ? " g=" $ Seed : "" );
}

function PublishHUD()
{
	if ( CDGRI == None )
	{
		return;
	}
	CDGRI.DiffInfo.Mode = bLatched ? Mode : ModeOf( EffectiveDifficultyMode() );
	CDGRI.DiffInfo.bGenerated = bLatched ? bGenerated : ( CycleSource == "generated" );
	CDGRI.DiffInfo.bHide = bHideDifficultyHUD;
	CDGRI.DiffInfo.bLatched = bLatched;
	CDGRI.DiffInfo.Preset = bLatched ? Preset : ( StartDifficulty == "" ? "custom" : StartDifficulty );
	CDGRI.DiffInfo.Load = bLatched ? Load : 1.f;
	CDGRI.DiffInfo.Score = Evals.Length > 0 ? Round( LastScore ) : -1;
	CDGRI.DiffInfo.StepPct = LastStepPct;
	CDGRI.DiffInfo.Reason = LastReason;
	CDGRI.DiffInfo.MM = CurMM;
	CDGRI.DiffInfo.CS = CurCS;
	CDGRI.DiffInfo.WSF = CurWSF;
	CDGRI.DiffInfo.SP = CurSP;
	CDGRI.DiffInfo.Cleared = Cleared;
	// a generated cycle has no Tier of its own
	if ( CDGRI.DiffInfo.bGenerated )
	{
		CDGRI.CycleTier = "";
	}
}

/* !cddiff */
function string StatusText()
{
	local string S;

	S = "<local>CD_DifficultyController.StatusModeText</local>" $ ModeName( bLatched ? Mode : ModeOf( EffectiveDifficultyMode() ) );
	if ( bLatched ? bGenerated : CycleSource == "generated" )
	{
		S $= ", <local>CD_DifficultyController.GeneratedText</local>" $ ( bLatched ? " (seed " $ Seed $ ")" : "" );
	}
	S $= ", <local>CD_DifficultyController.StartText</local> " $ ( bLatched ? Preset : ( StartDifficulty == "" ? "custom" : StartDifficulty ) );
	if ( bLatched && ModeName( Mode ) != EffectiveDifficultyMode() )
	{
		S $= "\n<local>CD_DifficultyController.NextMatchText</local>" $ EffectiveDifficultyMode();
	}
	if ( bLatched && Mode != DM_Classic )
	{
		S $= "\n<local>CD_DifficultyController.LoadText</local> x" $ Fmt( Load, 2 ) $ " (<local>CD_DifficultyController.PeakText</local> x" $ Fmt( PeakLoad, 2 ) $ ")"
			$ ", MM " $ CurMM $ ", CS " $ CurCS $ ", SP " $ Fmt( CurSP, 2 ) $ ", WSF " $ CurWSF;
	}
	if ( Evals.Length > 0 )
	{
		S $= "\n<local>CD_DifficultyController.LastWaveText</local> " $ Round( Evals[Evals.Length - 1].Score ) $ " (" $ AxesText( Evals[Evals.Length - 1] ) $ ")";
	}
	else
	{
		S $= "\n<local>CD_DifficultyController.NoEvalText</local>";
	}
	return S;
}

function string AxesText( WaveEval E )
{
	local int i;
	local array<string> Parts;
	local string S;

	for ( i = 0; i < AXES; i++ )
	{
		Parts.AddItem( "<local>CD_DifficultyController.Axis" $ AxisId[i] $ "</local> " $ ( E.Axis[i] < 0.f ? "-" : string( Round( E.Axis[i] ) ) ) );
	}
	JoinArray( Parts, S, ", " );
	return S;
}

/* The "dynamicDifficulty" object of the match JSON (CD_DetailStats) */
function string JSON()
{
	local string S, A;
	local int i, k;

	S = "{\"mode\": \"" $ ModeName( bLatched ? Mode : ModeOf( EffectiveDifficultyMode() ) ) $ "\", \"source\": \"" $ ( bGenerated ? "generated" : "existing" ) $ "\""
		$ ", \"start\": \"" $ ( bLatched ? Preset : StartDifficulty ) $ "\", \"seed\": " $ ( bGenerated ? string( Seed ) : "null" )
		$ ", \"generator\": " $ class'CD_CycleGenerator'.const.VERSION $ ", \"endless\": " $ ( bEndless ? "true" : "false" )
		$ ", \"settingsChanged\": " $ ( bSettingsChanged ? "true" : "false" )
		$ ", \"cleared\": " $ Cleared $ ", \"peakLoad\": " $ Fmt( PeakLoad, 2 ) $ ", \"waves\": [";
	for ( i = 0; i < Evals.Length; i++ )
	{
		A = "";
		for ( k = 0; k < AXES; k++ )
		{
			A $= ( k > 0 ? ", " : "" ) $ "\"" $ AxisId[k] $ "\": " $ ( Evals[i].Axis[k] < 0.f ? "null" : Fmt( Evals[i].Axis[k], 1 ) );
		}
		S $= ( i > 0 ? ", " : "" ) $ "{\"wave\": " $ Evals[i].Wave $ ", \"loop\": " $ Evals[i].Loop $ ", \"attempt\": " $ Evals[i].Attempt
			$ ", \"result\": \"" $ Evals[i].Result $ "\", \"score\": " $ Fmt( Evals[i].Score, 1 ) $ ", \"smoothed\": " $ Fmt( Evals[i].Smoothed, 1 )
			$ ", \"confidence\": " $ Fmt( Evals[i].Confidence, 2 ) $ ", \"axes\": {" $ A $ "}"
			$ ", \"loadBefore\": " $ Fmt( Evals[i].LoadBefore, 2 ) $ ", \"loadAfter\": " $ Fmt( Evals[i].LoadAfter, 2 )
			$ ", \"step\": " $ Evals[i].StepPct $ ", \"reason\": \"" $ ReasonId[Evals[i].Reason] $ "\""
			$ ", \"mm\": " $ Evals[i].MM $ ", \"cs\": " $ Evals[i].CS $ ", \"wsf\": " $ Evals[i].WSF $ ", \"sp\": " $ Fmt( Evals[i].SP, 2 )
			$ ( Evals[i].Squads != "" ? ", \"squads\": \"" $ Evals[i].Squads $ "\", \"squadScore\": " $ Fmt( Evals[i].SquadScore, 1 ) : "" ) $ "}";
	}
	return S $ "]}";
}

/* A float with N decimals, with a dot whatever the game language */
static function string Fmt( float F, int N )
{
	local int Scale, V;
	local string S, Frac;

	Scale = ( N <= 0 ) ? 1 : ( N == 1 ? 10 : 100 );
	V = Round( Abs( F ) * Scale );
	S = string( V / Scale );
	if ( N > 0 )
	{
		Frac = string( V % Scale );
		while ( Len( Frac ) < N )
		{
			Frac = "0" $ Frac;
		}
		S $= "." $ Frac;
	}
	return ( ( F < 0.f && V > 0 ) ? "-" : "" ) $ S;
}

defaultproperties
{
	AxisId(0)="zeds"
	AxisId(1)="survival"
	AxisId(2)="large"
	AxisId(3)="spawn"
	AxisId(4)="supply"
	AxisId(5)="support"
	AxisWeight(0)=25
	AxisWeight(1)=25
	AxisWeight(2)=20
	AxisWeight(3)=15
	AxisWeight(4)=10
	AxisWeight(5)=5

	ReasonId(0)="start"
	ReasonId(1)="up"
	ReasonId(2)="down"
	ReasonId(3)="hold"
	ReasonId(4)="hold_conf"
	ReasonId(5)="hold_boss"
	ReasonId(6)="progressive"
	ReasonId(7)="limit"
	ReasonId(8)="practice"
	ReasonId(9)="hold_wipe"
	ReasonId(10)="classic"

	ProgLoad(0)=1.0
	ProgLoad(1)=1.1
	ProgLoad(2)=1.2
	ProgLoad(3)=1.3
	ProgLoad(4)=1.5
	ProgLoad(5)=1.7
	ProgLoad(6)=2.0
	ProgLoad(7)=2.3
	ProgLoad(8)=2.6
	ProgLoad(9)=3.0
}
