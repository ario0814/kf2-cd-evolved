//=============================================================================
// CD_SpawnManager
//
// This is the common parent class for CD's various game-length-specific
// SpawnManager subclasses.  Having one subclass per game-length is a
// convention inherited from the base game.
// This lets us override GetMaxMonsters() once for all of the
// game-length-specific subclasses.
// The longer functions in this file are copied from KFAISpawnManager,
// because those functions do not provide any easy extension points
// short of overridding the whole thing (i.e. no variables to set or
// ancillary functions to override in order to get the desired behavior).
//=============================================================================
class CD_SpawnManager extends KFAISpawnManager
	within CD_Survival;

`include(CD_Log.uci)

var int CohortZedsSpawned;
var int CohortSquadsSpawned;
var int CohortVolumeIndex;

var int SpawnEventsThisWave;

var float FirstSpawnTimestamp;
var float FinalSpawnTimestamp;
var float LatestSpawnTimestamp;

var localized string ZedSpawnedString;
var localized string SingleCohortString;
var localized string SpawnRateString;
var localized string CohortString;
var localized string SquadString;
var localized string ZedString;

/* VolumeWeights (#10): each volume's own desirability, to weigh it again when the setting changes */
struct VolumeDesire
{
	var KFSpawnVolume Vol;
	var float Orig;
};
var array<VolumeDesire> OrigDesire;

/*
 * Crash fix (#24): a client crashes when one of CD's own zed classes (CD_Pawn_Zed*)
 * reaches it on any map after the first one of its game session. Zeds are spawned
 * as the game's own classes instead (VanillaZedClass), keeping what the CD class did.
 * FP rage on spawn is set on each FP's controller as it is possessed: one entry per
 * FP of a squad, taken by ApplyPendingRage (Mode 0 = the game's chance, 1 = always, 2 = never).
 * Cysts are queued the same way: Mode 3 marks the one that stands for CD_Pawn_ZedCystKing
 * (Boss=cyst), which CD_Survival then treats as the boss.
 */
struct PendingRage
{
	var class<KFPawn_Monster> Cls;
	var byte Mode;
	var int Tag;
	var float Time;
};
var array<PendingRage> PendingRages;
var int PendingRageTag;

/** We override this because of TimeUntilNextSpawn.
	The standard implementation assumes that this
	method is invoked on a 1-second timer.	It always
	decrements TimeUntilNextSpawn by 1.  But CD makes
	this timer a user-configurable setting. */
function Update()
{
	local array<class<KFPawn_Monster> > SpawnList;
	local int SpawnSquadResult;
	local bool CohortSaturated;

	if ( IsFinishedSpawning() || !IsWaveActive() )
	{
		return;
	}

	TotalWavesActiveTime += SpawnPollFloat * SpawnPace;
	TimeUntilNextSpawn -= SpawnPollFloat * SpawnPace;

	CohortZedsSpawned = 0;
	CohortSquadsSpawned = 0;
	CohortVolumeIndex = 0;
	CohortSaturated = false;

	// As soon as SpawnSquadResult reaches zero on an attempt, we assume that 
	// the eligible spawners/spawnvolumes are saturated
	while ( ShouldAddAI() )
	{
		SpawnList = GetNextSpawnList();
		SpawnSquadResult = SpawnSquad( SpawnList );
		NumAISpawnsQueued += SpawnSquadResult;
		CohortZedsSpawned += SpawnSquadResult;
		
		UpdateAIRemaining();
		
		if ( 0 == SpawnSquadResult || 0 >= Outer.CohortSizeInt )
		{
			CohortSaturated = true;
			break;
		}
		
		CohortSquadsSpawned += 1;
	}

	// Log cohort composition (if cohorting is enabled)
	if ( 0 < Outer.CohortSizeInt )
	{
		if ( 0 < CohortZedsSpawned )
		{
			`cdlog("Cohort: " $ CohortSquadsSpawned $ " squads | " $ CohortZedsSpawned $ " zeds | saturated=" $ CohortSaturated, bLogControlledDifficulty);
		}
		else
		{
			`cdlog("Cohort empty: could not spawn any squads on this attempt", bLogControlledDifficulty);
		}
	}

	// if we spawned at least one thing, then:
	// 1. invoke CalcNextGroupSpawnTime()
	// 2. update the various bits of state related to spawnrate tracking
	if ( 0 < CohortZedsSpawned )
	{
		TimeUntilNextSpawn = CalcNextGroupSpawnTime() * SpawnPace;

		SpawnEventsThisWave += 1;

		LatestSpawnTimestamp = Outer.Worldinfo.RealTimeSeconds;

		if ( 0 > FirstSpawnTimestamp )
		{
			FirstSpawnTimestamp = LatestSpawnTimestamp;
		}

		if ( NumAISpawnsQueued >= WaveTotalAI && 0 > FinalSpawnTimestamp )
		{
			FinalSpawnTimestamp = LatestSpawnTimestamp;
		}
	}


	// This is redundant but it's cheap and it makes me feel better
	CohortZedsSpawned = 0;
	CohortSquadsSpawned = 0;
	CohortVolumeIndex = 0;
	CohortSaturated = false;
}

// We override this solely to add logging
function bool ShouldAddAI()
{
	local int ain;

	`cdlog("TimeUntilNextSpawn=" $ TimeUntilNextSpawn, bLogControlledDifficulty);

	// If it is time to spawn the next squad, or there are any leftovers from the last batch spawn them
	if( (LeftoverSpawnSquad.Length > 0 || TimeUntilNextSpawn <= 0) && !IsFinishedSpawning() )
	{
		ain = GetNumAINeeded();
		`cdlog("GetNumAINeeded()=" $ ain, bLogControlledDifficulty);
		return ain > 0;
	}

	return false;
}



function string GetWaveAverageSpawnrate()
{
	local string SpawnrateMsg;
	local string ZedCountString, GroupName;

	// There are a bunch of edge cases in here

	// (a) if the team wipes before everything spawns,
	// FinalSpawnTimestamp will be -1

	// (b) if the team somehow wipes before anything spawns,
	// FirstSpawnTimestamp will be -1

	// (c) if the cohort size is gigantic, or the wave size
	// is absurdly tiny, then it is theoretically possible for
	// the whole wave to spawn in a single cohort.	In this
	// case, FinalSpawnTimestamp and FirstSpawnTimestamp both
	// have the same positive value.  Avoid div by zero.

	if ( 0 > FinalSpawnTimestamp )
	{
		`cdlog("Overridding FinalSpawnTimestamp " $ FinalSpawnTimestamp $ " -> " $ LatestSpawnTimestamp, bLogControlledDifficulty);
		FinalSpawnTimestamp = LatestSpawnTimestamp;
	}

	if ( 0 > FirstSpawnTimestamp || 0 > FinalSpawnTimestamp || 0 == SpawnEventsThisWave)
	{
		return "0/" $ WaveTotalAI $ ZedSpawnedString;
	}

	if ( FinalSpawnTimestamp == FirstSpawnTimestamp )
	{
		SpawnrateMsg = "<local>CD_SpawnManager.SingleCohortString</local>";
	}
	else
	{
		SpawnrateMsg = FormatFloatToTwoDecimalPlaces( NumAISpawnsQueued / ( FinalSpawnTimestamp - FirstSpawnTimestamp) ) $ "<local>CD_SpawnManager.SpawnRateString</local>";
	}

	GroupName = 0 < Outer.CohortSizeInt ? "<local>CD_SpawnManager.CohortString</local>" : "<local>CD_SpawnManager.SquadString</local>" ;
	ZedCountString = NumAISpawnsQueued < WaveTotalAI ?
		(NumAISpawnsQueued $"/"$ WaveTotalAI) :
		string(WaveTotalAI);

	return ZedCountString @ "<local>CD_SpawnManager.ZedString</local>" $ ", " $ SpawnEventsThisWave $ " " $ GroupName $ "\n" $ SpawnrateMsg;
}

static function string FormatFloatToOneDecimalPlace( const float f )
{
	local int l;
	local string s;	

	s = string( f );

	l = Len( s );
	if ( 5 <= l )
	{
		s = Left( s, l - 3 );
	}

	return s;
}

static function string FormatFloatToTwoDecimalPlaces( const float f )
{
	local int l;
	local string s;	

	s = string( f );

	l = Len( s );
	if ( 5 <= l )
	{
		s = Left( s, l - 2 );
	}

	return s;
}

function SetupNextWave(byte NextWaveIndex, int TimeToNextWaveBuffer = 0)
{
	super.SetupNextWave(NextWaveIndex, TimeToNextWaveBuffer);
	FirstSpawnTimestamp = -1.f;
	FinalSpawnTimestamp = -1.f;
	LatestSpawnTimestamp = -1.f;
	SpawnEventsThisWave = 0;

	if ( Outer.StageCount() > 0 )
	{
		WaveTotalAI = 1; // Boss Rush (#67): one boss per stage
	}
	else if (MyKFGRI.IsBossWave() && BossEnum == CDBOSS_ALL){
		WaveTotalAI = 5;
	}
	else if ( MyKFGRI.IsBossWave() && BossCountInt > 1 )
	{
		WaveTotalAI = BossCountInt; // BossCount (#9)
	}
}

function ApplyVolumeWeights()
{
	local array<string> Pairs, AB;
	local int i, k;
	local VolumeDesire D;
	local string N;

	for ( i = 0; i < OrigDesire.Length; i++ )
	{
		if ( OrigDesire[i].Vol != None )
		{
			OrigDesire[i].Vol.DesirabilityMod = OrigDesire[i].Orig;
		}
	}
	if ( VolumeWeights == "" || VolumeWeights ~= "none" )
	{
		return;
	}
	ParseStringIntoArray( VolumeWeights, Pairs, ",", true );
	for ( i = 0; i < SpawnVolumes.Length; i++ )
	{
		N = Locs( string(SpawnVolumes[i].Name) );
		for ( k = 0; k < Pairs.Length; k++ )
		{
			ParseStringIntoArray( Pairs[k], AB, ":", true );
			if ( AB.Length != 2 || Locs(AB[0]) != N )
			{
				continue;
			}
			if ( OrigDesire.Find('Vol', SpawnVolumes[i]) == INDEX_NONE )
			{
				D.Vol = SpawnVolumes[i];
				D.Orig = SpawnVolumes[i].DesirabilityMod;
				OrigDesire.AddItem( D );
			}
			SpawnVolumes[i].DesirabilityMod = FClamp( SpawnVolumes[i].DesirabilityMod * float(AB[1]), 0.f, 10.f );
			`log( "VolumeWeights: " $ SpawnVolumes[i].Name $ " desirability " $ SpawnVolumes[i].DesirabilityMod, true, 'CD' );
		}
	}
}

/* ZedReplace and SpecialWave (#9): change the kinds of zed about to spawn (not in boss waves) */
function ApplyZedReplacements( out array< class<KFPawn_Monster> > AIToSpawn )
{
	local int i, Info, k;
	local byte bSpecial;
	local string To, WaveZed;
	local class<KFPawn_Monster> C;

	if ( MyKFGRI == None || MyKFGRI.IsBossWave() )
	{
		return;
	}
	WaveZed = SpecialWaveZed( MyKFGRI.WaveNum );
	if ( WaveZed == "" && ZedRepFrom.Length == 0 )
	{
		return;
	}
	for ( i = 0; i < AIToSpawn.Length; i++ )
	{
		Info = class'CD_ZedNameUtils'.static.FindZedInfo( AIToSpawn[i], bSpecial );
		if ( Info == INDEX_NONE )
		{
			continue;
		}
		To = WaveZed;
		if ( To == "" )
		{
			k = ZedRepFrom.Find( Info );
			if ( k != INDEX_NONE )
			{
				To = ZedRepTo[k];
			}
		}
		if ( To == "" )
		{
			continue;
		}
		C = class<KFPawn_Monster>( class'CD_ZedNameUtils'.static.GetZedClassFromName( To, bSpecial != 0, false ) );
		if ( C == None && bSpecial != 0 )
		{
			C = class<KFPawn_Monster>( class'CD_ZedNameUtils'.static.GetZedClassFromName( To, false, false ) );
		}
		if ( C != None )
		{
			AIToSpawn[i] = C;
		}
	}
}

/*
 * Crash fix (#24): the game's own class to spawn for C, and what has to be done to keep
 * the CD class's behaviour:
 *   _Regular            -> the base class, never rolled into its elite class (RegularDS is set)
 *   _Special            -> the elite class itself
 *   Fleshpound _RS/_NRS -> the base class; RageMode 1 (always) or 2 (never) rages on spawn
 *   CD_Pawn_ZedClot_Alpha(King) -> the game's class; no-glitter rally is set on each client
 *   CD_Pawn_ZedBloatKing -> the game's class; CD_Survival holds its minions back
 *   CD_Pawn_ZedCystKing  -> the game's Cyst (RageMode 3); CD_Survival makes it the boss
 *                           (BossDied when it dies, the boss music)
 */
static function class<KFPawn_Monster> VanillaZedClass( class<KFPawn_Monster> C, out class<KFMonsterDifficultyInfo> RegularDS, out byte RageMode )
{
	RegularDS = None;
	RageMode = 0;

	if ( C == None )
	{
		return C;
	}
	if ( C == class'CD_Pawn_ZedCrawler_Regular' )
	{
		RegularDS = class'CD_DS_Crawler_Regular';
		return class'KFPawn_ZedCrawler';
	}
	if ( C == class'CD_Pawn_ZedCrawler_Special' )
	{
		return EliteZedClass( class'KFPawn_ZedCrawler' );
	}
	if ( C == class'CD_Pawn_ZedGorefast_Regular' )
	{
		RegularDS = class'CD_DS_Gorefast_Regular';
		return class'KFPawn_ZedGorefast';
	}
	if ( C == class'CD_Pawn_ZedGorefast_Special' )
	{
		return EliteZedClass( class'KFPawn_ZedGorefast' );
	}
	if ( C == class'CD_Pawn_ZedStalker_Regular' )
	{
		RegularDS = class'CD_DS_Stalker_Regular';
		return class'KFPawn_ZedStalker';
	}
	if ( C == class'CD_Pawn_ZedStalker_Special' )
	{
		return EliteZedClass( class'KFPawn_ZedStalker' );
	}
	if ( C == class'CD_Pawn_ZedHusk_Regular' )
	{
		RegularDS = class'CD_DS_Husk_Regular';
		return class'KFPawn_ZedHusk';
	}
	if ( C == class'CD_Pawn_ZedHusk_Special' )
	{
		return EliteZedClass( class'KFPawn_ZedHusk' );
	}
	if ( C == class'CD_Pawn_ZedClot_Alpha_Regular' )
	{
		RegularDS = class'CD_DS_ClotAlpha_Regular';
		return class'KFPawn_ZedClot_Alpha';
	}
	if ( C == class'CD_Pawn_ZedClot_Alpha_Special' || C == class'CD_Pawn_ZedClot_AlphaKing' )
	{
		return class'KFPawn_ZedClot_AlphaKing';
	}
	if ( C == class'CD_Pawn_ZedClot_Alpha' )
	{
		return class'KFPawn_ZedClot_Alpha';
	}
	if ( C == class'CD_Pawn_ZedFleshpound_RS' || C == class'CD_Pawn_ZedFleshpound_NRS' )
	{
		RageMode = ( C == class'CD_Pawn_ZedFleshpound_RS' ) ? 1 : 2;
		return class'KFPawn_ZedFleshpound';
	}
	if ( C == class'CD_Pawn_ZedFleshpoundMini_RS' || C == class'CD_Pawn_ZedFleshpoundMini_NRS' )
	{
		RageMode = ( C == class'CD_Pawn_ZedFleshpoundMini_RS' ) ? 1 : 2;
		return class'KFPawn_ZedFleshpoundMini';
	}
	if ( C == class'CD_Pawn_ZedBloatKing' )
	{
		return class'KFPawn_ZedBloatKing';
	}
	if ( C == class'CD_Pawn_ZedCystKing' )
	{
		RageMode = 3;
		return class'KFPawn_ZedClot_Cyst';
	}
	return C;
}

/* one of the elite classes the game would roll for C (the crawler king, the DARs, ...) */
static function class<KFPawn_Monster> EliteZedClass( class<KFPawn_Monster> C )
{
	if ( C.default.ElitePawnClass.Length == 0 )
	{
		return C;
	}
	return C.default.ElitePawnClass[ Rand(C.default.ElitePawnClass.Length) ];
}

/* the CD class a Fleshpound spawn entry stood for (to put a leftover back on the list) */
static function class<KFPawn_Monster> CDFleshpoundClass( class<KFPawn_Monster> C, byte RageMode )
{
	if ( C == class'KFPawn_ZedClot_Cyst' )
	{
		return RageMode == 3 ? class<KFPawn_Monster>(class'CD_Pawn_ZedCystKing') : C;
	}
	if ( C == class'KFPawn_ZedFleshpound' )
	{
		return RageMode == 1 ? class'CD_Pawn_ZedFleshpound_RS' : ( RageMode == 2 ? class<KFPawn_Monster>(class'CD_Pawn_ZedFleshpound_NRS') : C );
	}
	return RageMode == 1 ? class'CD_Pawn_ZedFleshpoundMini_RS' : ( RageMode == 2 ? class<KFPawn_Monster>(class'CD_Pawn_ZedFleshpoundMini_NRS') : C );
}

/* the game's own elite roll (KFPawn_Monster.GetAIPawnClassToSpawn), done here so a _Regular entry can skip it */
static function class<KFPawn_Monster> RollElite( class<KFPawn_Monster> C, KFGameReplicationInfo GRI )
{
	if ( C.default.ElitePawnClass.Length > 0
		&& C.default.DifficultySettings != None
		&& FRand() < C.default.DifficultySettings.static.GetSpecialSpawnChance(GRI) )
	{
		return C.default.ElitePawnClass[ Rand(C.default.ElitePawnClass.Length) ];
	}
	return C;
}

static function bool IsRageQueued( class<KFPawn_Monster> C )
{
	return C == class'KFPawn_ZedFleshpound' || C == class'KFPawn_ZedFleshpoundMini' || C == class'KFPawn_ZedClot_Cyst';
}

/*
 * Spawns List through a spawn volume or a scripted spawner as the game's own classes.
 * What could not spawn is left in List as the classes it came in as, so a later try
 * keeps its meaning (albino or not, rage or not).
 */
function int SpawnAsVanilla( out array< class<KFPawn_Monster> > List, KFSpawnVolume KFSV, KFSpawner Spawner )
{
	local array< class<KFPawn_Monster> > Orig, Van, Back;
	local array<byte> Used;
	local bool bRollHere;
	local class<KFMonsterDifficultyInfo> DS;
	local class<KFPawn_Monster> C;
	local PendingRage R;
	local byte Mode;
	local int i, j, Amount, RTag;

	// entries a scripted spawner never used
	for ( i = PendingRages.Length - 1; i >= 0; i-- )
	{
		if ( WorldInfo.TimeSeconds - PendingRages[i].Time > 60.f )
		{
			PendingRages.Remove( i, 1 );
		}
	}

	/*
	 * The game rolls elites inside SpawnWave, from each class's defaults, which script
	 * cannot change. So the roll is done here for every entry but the _Regular ones,
	 * and the game's own roll is switched off for the call (it skips it in Weekly mode;
	 * nothing else reads that flag while zeds spawn, and it is back before the tick ends).
	 */
	bRollHere = MyKFGRI != None && !MyKFGRI.bIsWeeklyMode;
	RTag = ++PendingRageTag;
	Orig = List;
	for ( i = 0; i < List.Length; i++ )
	{
		C = VanillaZedClass( Orig[i], DS, Mode );
		if ( bRollHere && DS == None && C.GetPackageName() != 'CDEvolved' )
		{
			C = RollElite( C, MyKFGRI );
		}
		List[i] = C;
		if ( IsRageQueued( C ) )
		{
			R.Cls = C;
			R.Mode = Mode;
			R.Tag = RTag;
			R.Time = WorldInfo.TimeSeconds;
			PendingRages.AddItem( R );
		}
	}
	Van = List;

	if ( Spawner != None )
	{
		// a scripted spawner spawns later, outside this call
		Amount = Spawner.SpawnSquad( List );
	}
	else
	{
		if ( bRollHere )
		{
			MyKFGRI.bIsWeeklyMode = true;
		}
		Amount = KFSV.SpawnWave( List, true );
		if ( bRollHere )
		{
			MyKFGRI.bIsWeeklyMode = false;
		}
	}

	Used.Length = Van.Length;
	Back.Length = List.Length;
	for ( i = 0; i < List.Length; i++ )
	{
		Back[i] = List[i];
		if ( IsRageQueued( List[i] ) )
		{
			for ( j = 0; j < PendingRages.Length; j++ )
			{
				if ( PendingRages[j].Tag == RTag && PendingRages[j].Cls == List[i] )
				{
					Back[i] = CDFleshpoundClass( List[i], PendingRages[j].Mode );
					PendingRages.Remove( j, 1 );
					break;
				}
			}
			continue;
		}
		for ( j = Van.Length - 1; j >= 0; j-- )
		{
			if ( Used[j] == 0 && Van[j] == List[i] )
			{
				Used[j] = 1;
				Back[i] = Orig[j];
				break;
			}
		}
	}
	List = Back;
	return Amount;
}

/* Called by CD_Survival.SetMonsterDefaults while an FP is possessed, before its rage-on-spawn roll */
function ApplyPendingRage( KFPawn_Monster P )
{
	local KFAIController_ZedFleshpound C;
	local byte Mode;
	local int i;

	if ( P == None || !IsRageQueued( P.Class ) )
	{
		return;
	}
	if ( P.Class == class'KFPawn_ZedClot_Cyst' )
	{
		for ( i = 0; i < PendingRages.Length; i++ )
		{
			if ( PendingRages[i].Cls == P.Class )
			{
				Mode = PendingRages[i].Mode;
				PendingRages.Remove( i, 1 );
				if ( Mode == 3 )
				{
					Outer.MarkCystBoss( P );
				}
				return;
			}
		}
		return;
	}
	C = KFAIController_ZedFleshpound( P.Controller );
	// None, or a CD controller already chosen for a single spawn (LocatedSpawn)
	if ( C == None || CD_AIController_FP_RS(C) != None || CD_AIController_FP_NRS(C) != None )
	{
		return;
	}
	for ( i = 0; i < PendingRages.Length; i++ )
	{
		if ( PendingRages[i].Cls == P.Class )
		{
			break;
		}
	}
	if ( i == PendingRages.Length )
	{
		return;
	}
	Mode = PendingRages[i].Mode;
	PendingRages.Remove( i, 1 );
	if ( Mode == 0 )
	{
		return;
	}
	for ( i = 0; i < C.SpawnRagedChance.Length; i++ )
	{
		C.SpawnRagedChance[i] = ( Mode == 1 ) ? 1.f : -1.f;
	}
	if ( Mode == 1 )
	{
		// as CD_AIController_FP_RS: without this an FP raged on spawn late in a match calms down at once
		C.LastEnemySightedTime = WorldInfo.TimeSeconds;
	}
}

/* ExcludedVolumes (#10): leave the listed spawn volumes out (spawns and teleports) */
function RegisterSpawnVolumes()
{
	local int i, Removed;
	local array<KFSpawnVolume> All;
	local string List;

	super.RegisterSpawnVolumes();
	ApplyVolumeWeights();
	List = "," $ Locs(ExcludedVolumes) $ ",";
	if ( ExcludedVolumes == "" || List == ",none," )
	{
		return;
	}
	All = SpawnVolumes;
	for ( i = SpawnVolumes.Length - 1; i >= 0; i-- )
	{
		if ( InStr(List, "," $ Locs(string(SpawnVolumes[i].Name)) $ ",") != INDEX_NONE )
		{
			SpawnVolumes.Remove( i, 1 );
			Removed++;
		}
	}
	if ( SpawnVolumes.Length == 0 )
	{
		SpawnVolumes = All;
		Removed = 0;
	}
	`log( "ExcludedVolumes: removed " $ Removed $ " of " $ All.Length $ " spawn volumes", true, 'CD' );
}

// This function is invoked by the spawning system in the base game.
// Its return value is the maximum number of simultaneously live zeds
// allowed on the map at one time.
function int GetMaxMonsters()
{
	local int mm;

	// We must be careful when accessing CD_Survival's MaxMonsters variable,
	// because we inherited a MaxMonsters field from KFAISpawnManager.	We generally
	// want to ignore the KFAISpawnManager variable and consider only Outer.MaxMonsters,
	// which is the user-specified CD_Survival setting.

	mm = Outer.MaxMonstersInt;

	if (0 < mm)
	{
		`cdlog("GetMaxMonsters(): Returning custom value "$mm, bLogControlledDifficulty);
	}
	else
	{
		mm = super.GetMaxMonsters();
		`cdlog("GetMaxMonsters(): Returning default value "$mm, bLogControlledDifficulty);
	}

	return mm;
}

function GetAvailableSquads(byte MyWaveIndex, optional bool bNeedsSpecialSquad=false)
{
	local CD_AIWaveInfo wi;

	if ( Outer.StageCount() > 0 )
	{
		// Boss Rush (#67): the game's boss wave in every stage, never the cycle
		super.GetAvailableSquads(WaveSettings.Waves.Length - 1, bNeedsSpecialSquad);
	}
	else if ( 0 < Outer.SpawnCycleWaveInfos.length && MyWaveIndex < Outer.SpawnCycleWaveInfos.length )
	{
		wi = Outer.SpawnCycleWaveInfos[MyWaveIndex];
		wi.CopySquads( AvailableSquads );
		`cdlog("Copying squads from custom wave info", bLogControlledDifficulty);
	}
	else
	{
		super.GetAvailableSquads(MyWaveIndex, bNeedsSpecialSquad);
		`cdlog("Using unmodded, randomly-selected squads", bLogControlledDifficulty);
	}
}

/*	I overrode this function to ensure that the leftover spawn squad list does
	not get reordered during spawning.	In v<=1048, elements would be taken from
	the head of the LSS for spawning.  If too many elements were taken (limited
	by AINeeded/MaxMonsters), then surplus leftovers would be appended to the
	tail of the LSS.  This is a problem.  Whenever leftovers partially spawned,
	LSS is effectively partially reordered by this process.

	It would be better if surplus leftovers were pushed back onto the head of
	the list, where they were taken from, rather than the tail.
	This can get really noticeable with a CD SpawnCycle, because LSS can get
	into double digit length in normal solo play.

	Despite the fact that this function invokes KFSV.SpawnWave with the
	parameter "bAllOrNothing" set to true, it still sometimes spawns only
	part of the squad, or perhaps spawns the whole squad but then immediately
	destroys some of its constituents, whining into the log thusly:

	[0698.07] ScriptLog: Monster List SpawnSquad Pre Spawning Length = 3
	[0698.07] ScriptLog: MonsterList SpawnSquad Pre Spawning element 0 is KFPawn_ZedClot_Cyst
	[0698.07] ScriptLog: MonsterList SpawnSquad Pre Spawning element 1 is KFPawn_ZedBloat
	[0698.07] ScriptLog: MonsterList SpawnSquad Pre Spawning element 2 is KFPawn_ZedClot_Cyst
	[0698.07] Warning: SpawnActor destroyed [KFPawn_ZedBloat_8] after spawning because it was encroaching on another Actor
	[0698.07] Warning: Warning, Failed to spawn KFPawn_ZedBloat at X=1120.000 Y=800.000 Z=130.000 (Marker Index 1) in volume KFSpawnVolume_8
	[0698.07] Warning: SpawnActor destroyed [KFPawn_ZedClot_Cyst_100] after spawning because it was encroaching on another Actor
	[0698.07] Warning: Warning, Failed to spawn KFPawn_ZedClot_Cyst at X=1120.000 Y=800.000 Z=130.000 (Marker Index 2) in volume KFSpawnVolume_8
	[0698.07] Warning: Warning, Not all AI spawned for volume KFSpawnVolume_8 with 1 markers
	[0698.07] ScriptLog: KFAISpawnManager.SpawnAI() AIs spawned: 1 in Volume: KFSpawnVolume_8
	[0698.07] ScriptLog: Monster List SpawnSquad Post Spawning Length = 2
	[0698.07] ScriptLog: MonsterList SpawnSquad Post Spawning element 0 is KFPawn_ZedClot_Cyst
	[0698.07] ScriptLog: MonsterList SpawnSquad Post Spawning element 1 is KFPawn_ZedBloat

	I don't think I can fix bAllOrNothing=true, because the implementation
	of KFSV.SpawnWave is native.  This wouldn't be a huge problem either
	if KFAISpawnManager would just push the destroyed/encroaching zeds back
	onto the head of the leftovers list.  But it does the opposite.  It
	appends encroachers to the tail of the leftovers list.	The leftovers list
	is processed from its head to its tail, and it can get quite long
	(double digits) during ordinary play, so this can result in severely
	out-of-order spawns.

	It seems possible to avoid copyping most of this method.  I could just
	invoke super.SpawnSquad and do some pre/post checks on LeftoverSpawnSquad's
	size, moving elements from the beginning to the end according to the change
	in size.  That would be way more elegant an involve no copy-pasting, but I
	worried that the underlying assumption -- that all additional elements on the
	end of LSS are failed spawn elements -- could be violated if TWI changes
	SpawnSquad() upstream in a future patch.  For instance, TWI could decide that
	SpawnSquad's LSS append is a good point for additional entropy injection and
	do that by randomly shuffling the list every time elements are added.  That
	would silently break the assumptions necessary for the override strategy, and
	without causing a compiler or runtime error.  The spawnlist would just be
	quietly randomized.  That's pretty much the worst failure mode because it is
	the likeliest to get through testing, so even though
	this is an unlikely scenario, I'm willing to put up with some ugly copy-paste
	to preclude it.
*/
function int SpawnSquad( out array< class<KFPawn_Monster> > AIToSpawn, optional bool bSkipHumanZedSpawning=false )
{
	local KFSpawnVolume KFSV;
	local int SpawnerAmount, VolumeAmount, FinalAmount, i;
	local bool bCanSpawnPlayerBoss;
	local int BestVolumeIndex;

`if(`notdefined(ShippingPC))
	local KFGameReplicationInfo KFGRI;
	local vector VolumeLocation;
`endif

	// Since this is called from multiple locations, early out if we're not in a wave
	if( !IsWaveActive() )
	{
		return 0;
	}

	ApplyZedReplacements( AIToSpawn );

	// first check scripted spawners
	if( ActiveSpawner != None && ActiveSpawner.CanSpawnHere(DesiredSquadType) )
	{
		SpawnerAmount = SpawnAsVanilla( AIToSpawn, None, ActiveSpawner );

		`log("KFAISpawnManager.SpawnAI() Using Spawner AIs spawned:" @ SpawnerAmount @ "in Spawner:" @ ActiveSpawner, bLogAISpawning);
	}
	// otherwise use default spawn volume selection
	if( AIToSpawn.Length > 0 )
	{
		BestVolumeIndex = GetBestSpawnVolumeIndex(AIToSpawn);

		if ( BestVolumeIndex != SpawnVolumes.Length ) // if == length, there were no usable volumes left
		{
			KFSV = SpawnVolumes[BestVolumeIndex];

`if(`notdefined(ShippingPC))
			VolumeLocation=KFSV.Location;
`endif

			KFSV.VolumeChosenCount++;

			if( bLogAISpawning )
			{
				LogMonsterList(AIToSpawn, "SpawnSquad Pre Spawning");
			}

			bCanSpawnPlayerBoss = (bIsVersusGame && MyKFGRI.WaveNum == MyKFGRI.WaveMax) ? CanSpawnPlayerBoss() : false;

			if( !bIsVersusGame || MyKFGRI.WaveNum < MyKFGRI.WaveMax || !bCanSpawnPlayerBoss )
			{
				VolumeAmount = SpawnAsVanilla( AIToSpawn, KFSV, None );
				LastAISpawnVolume = KFSV;
			}

			if( bIsVersusGame && !bSkipHumanZedSpawning && MyKFGRI.WaveNum == MyKFGRI.WaveMax )
			{
				AIToSpawn.Length = 0;
			}

			`log("KFAISpawnManager.SpawnAI() AIs spawned:" @ VolumeAmount @ "in Volume:" @ KFSV, bLogAISpawning);

			if( bLogAISpawning )
			{
				LogMonsterList(AIToSpawn, "SpawnSquad Post Spawning");
			}

`if(`notdefined(ShippingPC))
			// Let the GRI know that a spawn volume was just used
			KFGRI = KFGameReplicationInfo(WorldInfo.GRI);
			if( KFGRI != none && KFGRI.bTrackingMapEnabled )
			{
				KFGRI.AddRecentSpawnVolume(KFSV.Location);
			}
`endif
		}

		if( VolumeAmount == 0 )
		{
		  // `warn(self@GetFuncName()$" No spawn volume with a positive rating, no AI will spawn!!!");
		}
	}

	FinalAmount = VolumeAmount + SpawnerAmount;

	RefreshMonsterAliveCount();

	if( AIToSpawn.Length > 0 )
	{
		//`warn(self@GetFuncName()$" Didn't spawn the whole list of AI!!!");
		`log("Partial squad spawn: unable to spawn " $ string(AIToSpawn.Length) $ "/" $ string(FinalAmount), bLogControlledDifficulty);

`if(`notdefined(ShippingPC))
		// Let the GRI know that a spawn volume failed to spawn some AI
		if( !IsZero(VolumeLocation) )
		{
			KFGRI = KFGameReplicationInfo(WorldInfo.GRI);
			if( KFGRI != none && KFGRI.bTrackingMapEnabled )
			{
				KFGRI.AddFailedSpawn(VolumeLocation);
			}
		}
`endif

		if( bLogAISpawning )
		{
			LogMonsterList(AIToSpawn, "SpawnSquad Incomplete Spawn Remaining");
			LogMonsterList(LeftoverSpawnSquad, "Failed Spawn Before Adding To Leftovers");
		}

		//////////////////////////////
		// Start of CD customization
		//////////////////////////////
		// Prepend AIToSpawn onto beginning of LSS.  In the standard game, leftovers
		// go at the end, not the beginning.  This affects the game both with a
		// SpawnCycle and without, but when a SpawnCycle is not in use, the spawn
		// list is generally random anyway.
		for ( i = AIToSpawn.Length - 1 ; 0 <= i ; i-- )
		{
			LeftoverSpawnSquad.Insert(0, 1);
			LeftoverSpawnSquad[0] = AIToSpawn[i];
		}
		//////////////////////////////
		// End of CD customization
		//////////////////////////////

		if( bLogAISpawning )
		{
		   LogMonsterList(LeftoverSpawnSquad, "Failed Spawn After Adding To Leftovers");
		}
	}

	/* __TW_ANALYTICS_ */
	if( bEnableGameAnalytics )
		RecordSpawnInformation( KFSV, FinalAmount );

	return FinalAmount;
}

function int GetBestSpawnVolumeIndex( optional array< class<KFPawn_Monster> > AIToSpawn, optional Controller OverrideController, optional Controller OtherController, optional bool bTeleporting, optional float MinDistSquared )
{
	local int ControllerIndex;
	local Controller RateController;

	if( OverrideController != none )
	{
		RateController = OverrideController;
	}
	else
	{
		// Get the Controller list ready for spawn selection
		InitControllerList();

		if( RecentSpawnSelectedHumanControllerList.Length > 0 )
		{
			// Randomly grab a Human PRI from the list to use for rating zed spawning
			ControllerIndex = Rand(RecentSpawnSelectedHumanControllerList.Length);
			RateController = RecentSpawnSelectedHumanControllerList[ControllerIndex];
			RecentSpawnSelectedHumanControllerList.Remove( ControllerIndex, 1 );
			`Log( GetFuncName()$" Rating with Controller "$RateController.PlayerReplicationInfo.PlayerName$" From RecentSpawnSelectedHumanControllerList", bLogAISpawning );
		}
	}

	// If there were no controllers to rate against, return none
	if( RateController == none )
	{
		`warn( GetFuncName()$" no controllers to rate spawning with!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!", bLogAISpawning);
		return SpawnVolumes.Length;
	}

	if( (OtherController == none || !OtherController.bIsPlayer) && NeedPlayerSpawnVolume() )
	{
		// Grab the first player controller
		foreach WorldInfo.AllControllers( class'Controller', OtherController )
		{
			if( OtherController.bIsPlayer )
			{
				break;
			}
		}
	}

	// pre-sort the list to reduce the number of line checks performed by IsValidForSpawn
	SortSpawnVolumes(RateController, bTeleporting, MinDistSquared);

	while ( CohortVolumeIndex < SpawnVolumes.Length )
	{
		if ( SpawnVolumes[CohortVolumeIndex].IsValidForSpawn(DesiredSquadType, OtherController) 
			&& SpawnVolumes[CohortVolumeIndex].CurrentRating > 0 )
		{
			`log(GetFuncName()@"returning chosen spawn volume"@SpawnVolumes[CohortVolumeIndex]@"with a rating of"@SpawnVolumes[CohortVolumeIndex].CurrentRating, bLogAISpawning);
			break;
		}
		CohortVolumeIndex++;
	}

	return CohortVolumeIndex;
}


/* The sole reason for overriding this function is to suppress
   the Rand()-based spawnlist shuffling when using a CD SpawnCycle.
   The if statement in question is marked with banner-style comments.
*/
function array< class<KFPawn_Monster> > GetNextSpawnList()
{
	local array< class<KFPawn_Monster> >  NewSquad, RequiredSquad;
	local int RandNum, AINeeded;

	if( DesiredSquadType == EST_Boss && LeftoverSpawnSquad.Length > 0 )
	{
		LeftoverSpawnSquad.Length = 0;
	}
	
	if( LeftoverSpawnSquad.Length > 0 )
	{
		if( bLogAISpawning )
		{
			LogMonsterList(LeftoverSpawnSquad, "Leftover LeftoverSpawnSquad");
		}
		NewSquad = LeftoverSpawnSquad;

		// Make sure we properly initialize the DesiredSquadType for the leftover squads, otherwise they will just use whatever size data was left in the system
		SetDesiredSquadTypeForZedList( NewSquad );
	}
	else
	{
		// Get a new monster list
		if( !IsAISquadAvailable() )
		{
			if( !bSummoningBossMinions )
			{
				// WaveNum Displays 1 - Length, Squads are ordered 0 - (Length - 1)
				if( bRecycleSpecialSquad && NumSpawnListCycles % 2 == 1 && (MaxSpecialSquadRecycles == -1 || NumSpecialSquadRecycles < MaxSpecialSquadRecycles) )
				{
					//`log("Recycling special squad!!! NumSpawnListCycles: "$NumSpawnListCycles);
					GetAvailableSquads(MyKFGRI.WaveNum - 1, true);
					++NumSpecialSquadRecycles;
				}
				else
				{
					//`log("Not recycling special squad!!! NumSpawnListCycles: "$NumSpawnListCycles);
					GetAvailableSquads(MyKFGRI.WaveNum - 1);
				}
			}
			else
			{
				// Replace the regular squads with boss minions
				AvailableSquads = BossMinionsSpawnSquads;
			}
		}

		//////////////////////////////
		// Start of CD customization
		//////////////////////////////
		if (0 < Outer.SpawnCycleWaveInfos.length && MyKFGRI.WaveNum - 1 < Outer.SpawnCycleWaveInfos.length )
		{
			// CD behavior: use available squads in first-to-last order
			RandNum = 0;
		}
		else
		{
			// STANDARD game behavior: select a random squad from the list
			RandNum = Rand(AvailableSquads.Length);
		}
		//////////////////////////////
		// End of CD customization
		//////////////////////////////

		// If we're forcing the required squad, and it already got picked, clear the flag
		if( bForceRequiredSquad && RandNum == (AvailableSquads.Length - 1) )
		{
		   //`log("We spawned the required squad!");
		   bForceRequiredSquad=false;
		}

		if( bLogAISpawning )
		{
			LogAvailableSquads();
		}

		`log("KFAISpawnManager.GetNextAIGroup() Wave:"@MyKFGRI.WaveNum@"Squad:"@AvailableSquads[RandNum]@"Index:"@RandNum, bLogAISpawning);

		// generate list of classes to spawn
		GetSpawnListFromSquad(RandNum, AvailableSquads, NewSquad);

		// Grab the required squad (special squad) which will be the last squad in the array,
		// if we're about to run out of zeds we can spawn, and the special squad hasn't spawned yet
		if( bForceRequiredSquad )
		{
			// generate list of classes to spawn
			GetSpawnListFromSquad((AvailableSquads.Length - 1), AvailableSquads, RequiredSquad);

			if( (NumAISpawnsQueued + NewSquad.Length + RequiredSquad.Length) > WaveTotalAI )
			{
				NewSquad = RequiredSquad;
				RandNum = (AvailableSquads.Length - 1);
				//LogMonsterList(NewSquad, "RequiredSquad");
				//`log("Spawning required squad NumAISpawnsQueued: "$NumAISpawnsQueued$" NewSquad.Length: "$NewSquad.Length$" RequiredSquad.Length: "$RequiredSquad.Length$" WaveTotalAI: "$WaveTotalAI);
				bForceRequiredSquad=false;
			}
		}

		// remove selected squad from the list of available squads
		AvailableSquads.Remove(RandNum, 1);

		if( bLogAISpawning )
		{
			LogAvailableSquads();
		}
	}

	// Clamp list by NumAINeeded()
	AINeeded = GetNumAINeeded();
	if( AINeeded < NewSquad.Length )
	{
		LeftoverSpawnSquad = NewSquad;
		// Clear out the monsters we're about to spawn from the leftover list
		LeftoverSpawnSquad.Remove( 0, AINeeded );

		// Cut off the leftovers from the new monster list
		NewSquad.Length = AINeeded;
	}
	else
	{
		// If we're spawning all the monsters in the list, there are no leftovers
		LeftoverSpawnSquad.Length = 0;
	}

	if( bLogAISpawning )
	{
		LogMonsterList( NewSquad, "NewSquad" );
		LogMonsterList( LeftoverSpawnSquad, "LeftoverSpawnSquad" );
	}

	return NewSquad;
}

function int GetNumAINeeded()
{
	local int n;

	n = super.GetNumAINeeded();

	if ( 0 < Outer.CohortSizeInt )
	{
		n = Min( n, Outer.CohortSizeInt - CohortZedsSpawned );
	}

	return n;
}

/* This function is overridden for a couple reasons:

   - if a boss preference is set and we're spawning a boss,
	 then bypass random boss selection and apply the preference

   - if AlbinoAlphas=false/AlbinoCrawlers=false/AlbinoGorefasts=false,
	 then we replace all of the standard alpha/crawler/gorefast classes
	 with subclasses that forcibly disable special behavior and appearance
*/
function GetSpawnListFromSquad(byte SquadIdx, out array< KFAISpawnSquad > SquadsList, out array< class<KFPawn_Monster> >  AISpawnList)
{
	local KFAISpawnSquad Squad;
	local EAIType AIType;
	local int i, j, RandNum, waveIndex;
	local ESquadType LargestMonsterSquadType;
	local array<class<KFPawn_Monster> > TempSpawnList;
	local array<AISquadElement> SquadElements;
	local CD_AISpawnSquad CustomSquad;
	local bool UsingCustomSquads;
	local array< class< KFPawn_Monster > > MatchClasses;

	Squad = SquadsList[SquadIdx];

	// Start with the smallest size, and the crank it up if the squad is larger
	LargestMonsterSquadType = EST_Crawler;

	waveIndex = MyKFGRI.WaveNum - 1;
	UsingCustomSquads = Outer.StageCount() == 0 && 0 < Outer.SpawnCycleWaveInfos.length && waveIndex < Outer.SpawnCycleWaveInfos.length;

	if ( UsingCustomSquads )
	{
		CustomSquad = CD_AISpawnSquad( Squad );
		CustomSquad.CopyAISquadElements( SquadElements );
	}
	else
	{
		SquadElements = Squad.MonsterList;
	}

	for ( i = 0; i < SquadElements.Length; i++ )
	{
		for ( j = 0; j < SquadElements[i].Num; j++ )
		{
			if( SquadElements[i].CustomClass != None )
			{
				TempSpawnList.AddItem(SquadElements[i].CustomClass);
			}
			else
			{
				AIType = SquadElements[i].Type;
				if( AIType == AT_BossRandom )
				{
					if ( Outer.StageCount() > 0 )
					{
						TempSpawnList.AddItem(Outer.ActiveModule.StageBoss(MyKFGRI.WaveNum));
					}
					else if ( BossEnum == CDBOSS_VOLTER )
					{
						`cdlog("Spawning Hans Volter (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_Hans]);
					}
					else if ( BossEnum == CDBOSS_PATRIARCH  )
					{
						`cdlog("Spawning Patriarch (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_Patriarch]);
					}
					else if ( BossEnum == CDBOSS_KINGFLESHPOUND  )
					{
						`cdlog("Spawning King Fleshpound (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_KingFleshpound]);
					}
					else if ( BossEnum == CDBOSS_KINGBLOAT  )
					{
						`cdlog("Spawning King Bloat (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_KingBloat]);
					}
					else if ( BossEnum == CDBOSS_MATRIARCH  )
					{
						`cdlog("Spawning Matriarch (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_Matriarch]);
					}
					else if ( BossEnum == CDBOSS_ALL )
					{
						`cdlog("Spawning All (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[BAT_Hans]);
						TempSpawnList.AddItem(AIBossClassList[BAT_Patriarch]);
						TempSpawnList.AddItem(AIBossClassList[BAT_KingFleshpound]);
						TempSpawnList.AddItem(AIBossClassList[BAT_KingBloat]);
						TempSpawnList.AddItem(AIBossClassList[BAT_Matriarch]);
					}
					else if ( BossEnum == CDBOSS_CYST )
					{
						`cdlog("Spawning Cyst (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(class'CD_Pawn_ZedCystKing');
					}
					else
					{
						`cdlog("Spawning a random boss (config: Boss="$Outer.BossEnum$")", bLogControlledDifficulty);
						TempSpawnList.AddItem(AIBossClassList[Rand(AIBossClassList.Length)]);
					}
				}
				else if( bLargeLess && IsLarge(AIType) )
				{
					`cdlog("Skip a large zed.", bLogControlledDifficulty);
				}
				else
				{
					TempSpawnList.AddItem(AIClassList[AIType]);
				}
			}

			if( TempSpawnList[TempSpawnList.Length - 1].default.MinSpawnSquadSizeType < LargestMonsterSquadType )
			{
				LargestMonsterSquadType = TempSpawnList[TempSpawnList.Length - 1].default.MinSpawnSquadSizeType;
			}
		}
	}

	if( TempSpawnList.Length > 0 )
	{
		// Copy temp spawn list to AISpawnList, one element at a time
		while( TempSpawnList.Length > 0 )
		{
			if ( UsingCustomSquads )
			{
				RandNum = 0;
				`cdlog("Prevented spawnlist shuffling", bLogControlledDifficulty);
			}
			else
			{
				RandNum = Rand( TempSpawnList.Length );
				`cdlog("Permitted spawnlist shuffling", bLogControlledDifficulty);
			}

			AISpawnList.AddItem( TempSpawnList[RandNum] );
			TempSpawnList.Remove( RandNum, 1 );
		}

		DesiredSquadType = Squad.MinVolumeType;

		if( LargestMonsterSquadType < DesiredSquadType )
		{
			DesiredSquadType = LargestMonsterSquadType;
		}
	}

	if ( !AlbinoCrawlersBool )
	{
		`cdlog("AlbinoCrawlers="$AlbinoCrawlersBool$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard crawler classes with forced-regular crawers
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_Crawler];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedCrawler_Special';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedCrawler_Regular',
		                 AISpawnList );
	}

	if ( !AlbinoAlphasBool )
	{
		`cdlog("AlbinoAlphas="$AlbinoAlphasBool$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);
		// Replace all standard alpha classes with forced-regular alphas
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_AlphaClot];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedClot_Alpha_Special';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedClot_Alpha_Regular',
		                 AISpawnList );
	}
	else
	{
		`cdlog("AlbinoAlphas="$AlbinoAlphasBool$": convertingy any KFPawn_ZedClot_Alpha instances to "$
		       "CD_Pawn_ZedClot_Alpha instances (for AlphaGlitter awareness) at squadidx "$SquadIdx, bLogControlledDifficulty);
		// Replace KFPawn_ZedClot_Alpha with CD_Pawn_ZedClot_Alpha
		// Those classes behave identically (including randomly deciding whether to spawn albino or not),
		// except that the latter respects a client's glitter preference and the former does not
		MatchClasses.Length = 1;
		MatchClasses[0] = AIClassList[AT_AlphaClot];
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedClot_Alpha',
		                 AISpawnList );
	}

	if ( !AlbinoGorefastsBool )
	{
		`cdlog("AlbinoGorefasts="$AlbinoGorefastsBool$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard gorefast classes with forced-regular gorefasts
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_GoreFast];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedGorefast_Special';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedGorefast_Regular',
		                 AISpawnList );
	}

	if ( bDisableRobots )
	{
		`cdlog("DisableRobots="$bDisableRobots$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard stalker classes with forced-regular stalkers
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_Stalker];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedStalker_Special';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedStalker_Regular',
		                 AISpawnList );
	}
	
	if ( bDisableRobots )
	{
		`cdlog("DisableRobots="$bDisableRobots$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard husk classes with forced-regular husks
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_Husk];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedHusk_Special';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedHusk_Regular',
		                 AISpawnList );
	}

	if ( bDisableRobots )
	{
		`cdlog("DisableRobots="$bDisableRobots$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard husk classes with forced-regular husks
		MatchClasses.Length = 3;
		MatchClasses[0] = AIClassList[AT_EDAR_EMP];
		MatchClasses[1] = AIClassList[AT_EDAR_Laser];
		MatchClasses[2] = AIClassList[AT_EDAR_Rocket];
		ReplaceZedClass( MatchClasses,
		                 (FRand() < 0.5f) ? class'CDEvolved.CD_Pawn_ZedHusk_Regular' : class'CDEvolved.CD_Pawn_ZedStalker_Regular',
		                 AISpawnList );
	}

	if ( bLargeLess )
	{
		MatchClasses.Length = 3;
		MatchClasses[0] = AIClassList[AT_FleshPound];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedFleshpound_RS';
		MatchClasses[2] = class'CDEvolved.CD_Pawn_ZedFleshpound_NRS';
		MatchClasses[3] = class'KFGameContent.KFPawn_ZedFleshpoundMini';
		MatchClasses[4] = class'CD_Pawn_ZedFleshpoundMini_RS';
		MatchClasses[5] = class'CD_Pawn_ZedFleshpoundMini_NRS';
		MatchClasses[6] = class'KFGameContent.KFPawn_ZedScrake';
		ReplaceZedClass( MatchClasses,
		                 (FRand() < 0.5f) ? class'KFGameContent.KFPawn_ZedBloat' : class'KFGameContent.KFPawn_ZedSiren',
		                 AISpawnList );
	}
	
	if ( !FleshpoundRageSpawnsBool )
	{
		`cdlog("FleshpoundRageSpawns="$FleshpoundRageSpawnsBool$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		// Replace all standard fleshpound classes with forced-lazy fleshpounds
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_FleshPound];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedFleshpound_RS';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedFleshpound_NRS',
		                 AISpawnList );

		// Same, but for minis
		MatchClasses.Length = 2;
		MatchClasses[0] = AIClassList[AT_FleshpoundMini];
		MatchClasses[1] = class'CDEvolved.CD_Pawn_ZedFleshpoundMini_RS';
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedFleshpoundMini_NRS',
		                 AISpawnList );
	}

	if ( bDisableBossMinions )
	{
		`cdlog("DisableBossMinions="$bDisableBossMinions$": scanning AISpawnList of length "$AISpawnList.Length$" at squadidx "$SquadIdx, bLogControlledDifficulty);

		MatchClasses.Length = 1;
		MatchClasses[0] = AIBossClassList[BAT_KingBloat];
		ReplaceZedClass( MatchClasses,
		                 class'CDEvolved.CD_Pawn_ZedBloatKing',
		                 AISpawnList );
	}
}

function ReplaceZedClass( const array< class< KFPawn_Monster > > MatchClasses,
						  const class< KFPawn_Monster > ReplacementClass,
						  out array< class<KFPawn_Monster> >  AISpawnList )
{
	local int conversions;
	local int i;
	local int j;

	conversions = 0;

	// Replace all standard alpha classes with forced-regular crawers
	for ( i = 0; i < AISpawnList.Length; i++ )
	{
		for ( j = 0; j < MatchClasses.Length; j++ )
		{
			if ( AISpawnList[i] == MatchClasses[j] )
			{
				AISpawnList[i] = ReplacementClass;
				`cdlog("Converting "$ string(MatchClasses[j]) $" at AISpawnList["$i$"] to "$ string(ReplacementClass), bLogControlledDifficulty);
				conversions += 1;
			}
		}
	}

	`cdlog("Total zeds in this spawnlist converted to "$ string(ReplacementClass) $": "$ conversions, bLogControlledDifficulty);
}

// ================================================
//  Additional Features

function SummonBossMinions( array<KFAISpawnSquad> NewMinionSquad, int NewMaxBossMinions, optional bool bUseLivingPlayerScale = true ){
	if(bDisableBossMinions) return;
	super.SummonBossMinions(NewMinionSquad, NewMaxBossMinions, bUseLivingPlayerScale);
}

/*
 * Practice HUD (ROADMAP #2): the next Count squads of the current wave as cycle
 * text ("2SC_1FP*, 4CY"), and how many zeds are left over from a squad that did
 * not fit under MaxMonsters / the cohort size. "?" when the wave uses the
 * game's own random squads.
 */
function string GetUpcomingSquadsText(int Count, out int LeftoverCount)
{
	local array<string> Squads;
	local CD_AIWaveInfo WaveInfo;
	local int WaveIdx, i, n;
	local string s;

	LeftoverCount = LeftoverSpawnSquad.Length;
	WaveIdx = MyKFGRI.WaveNum - 1;
	if ( WaveIdx < 0 || Outer.SpawnCycleWaveInfos.length <= WaveIdx )
	{
		return "?";
	}

	// Squads not used yet in this pass, in order
	for ( i = 0; i < AvailableSquads.Length && Squads.Length < Count; i++ )
	{
		Squads.AddItem( SquadText( CD_AISpawnSquad(AvailableSquads[i]) ) );
	}

	// Then the wave starts over from its first squad
	WaveInfo = Outer.SpawnCycleWaveInfos[WaveIdx];
	n = WaveInfo.CustomSquads.Length;
	for ( i = 0; 0 < n && Squads.Length < Count && i < Count; i++ )
	{
		Squads.AddItem( SquadText( WaveInfo.CustomSquads[i % n] ) );
	}

	JoinArray( Squads, s, ", " );
	return s;
}

function string SquadText(CD_AISpawnSquad Squad)
{
	local array<string> Elems;
	local string ZedName, s;
	local int i;

	if ( Squad == None )
	{
		return "?";
	}
	for ( i = 0; i < Squad.CustomMonsterList.Length; i++ )
	{
		class'CD_ZedNameUtils'.static.GetZedName( "short", Squad.CustomMonsterList[i], ZedName );
		if ( ZedName == "" )
		{
			ZedName = string( Squad.CustomMonsterList[i].Type );
		}
		ZedName = ReplacedZedText( Squad.CustomMonsterList[i].Type, ZedName );
		Elems.AddItem( Squad.CustomMonsterList[i].Num $ ZedName );
	}
	JoinArray( Elems, s, "_" );
	return s;
}

/* The short name a squad element really spawns as, after SpecialWave and ZedReplace (#9) */
function string ReplacedZedText( EAIType AIType, string ZedName )
{
	local string To, Star;
	local int k;

	if ( MyKFGRI == None || MyKFGRI.IsBossWave() )
	{
		return ZedName;
	}
	To = SpecialWaveZed( MyKFGRI.WaveNum );
	if ( To == "" )
	{
		k = ZedRepFrom.Find( class'CD_ZedNameUtils'.default.ZedInfoArray.Find('ZedType', AIType) );
		if ( k != INDEX_NONE )
		{
			To = ZedRepTo[k];
		}
	}
	if ( To == "" )
	{
		return ZedName;
	}
	Star = ( Right(ZedName, 1) == "*" ) ? "*" : "";
	return Caps(To) $ Star;
}

function bool IsLarge(EAIType AIType)
{
	switch(AIType)
	{
		case AT_FleshPound:
		case AT_FleshpoundMini:
		case AT_Scrake:
			return true;
	}
	return false;
}