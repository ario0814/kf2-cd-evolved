//=============================================================================
// Training: Perk Certification, trial version 1 (#75, docs/ARCHITECTURE.md 9).
//
// A trial is always the same: the perk, one lent weapon with its own ammo, full
// health and armor, the zeds of each stage and their distance, the time limit.
// The place is the same too on one map: the first player start with room in
// front. One player alone, no aids, no cheats; else the run is void.
// The clock runs only while zeds are out. Every run is kept (CD_CertRecord),
// failed ones as well, and a run is shown against the player's own best with
// the same conditions (the ghost: the difference at the end of each stage).
//
// The grades are provisional: the limits below are guesses until real runs are
// measured, so they are called a reference and never a certification.
//=============================================================================
class CD_Module_Cert extends CD_Module_Training
	DependsOn( CD_CertRecord );

const VERSION = 1;
const LEAD = 3.0;          // seconds before a stage

struct Trial
{
	var string Id;             // the word of !cdtrain, and the perk's official name in lower case
	var string PerkName;
	var class<KFPerk> Perk;
	var class<KFWeapon> Weapon;
	var array<string> Stages;  // zeds:count:meters
	var int Limit;             // seconds for all the stages
	var int Secs[4];           // Silver, Gold, Platinum, Master: at most this
	var int Head[4];           // and at least this share of headshots
};
var array<Trial> Trials;

var int Cur;                   // the trial being taken, -1 none
var int Stage;                 // 1 to Stages.Length
var float Done;                // the clock of the stages behind
var string Splits;
var array<string> GhostSplits; // the best run's, empty when there is none
var CertRun Run, Ghost;
var bool bGhost;
var int LastDiff;              // tenths of a second against the ghost at the last stage's end
var bool bDiff;
var string LastTrial;

function ModuleStarted()
{
	super.ModuleStarted();
	LogInternal( "Certification: trial version " $ VERSION, 'CD' );
}

function PlayerJoined( PlayerController PC )
{
	if ( CD_PlayerController(PC) != None )
	{
		CD_PlayerController(PC).LocalizedClientMessage( "<local>CD_Module_Cert.WelcomeMsg</local>" );
	}
}

/* !cdtrain in this template: the trials, again, stop, results. None of Free Practice's aids */
function string Command( CD_PlayerController PC, string Line )
{
	local int i;

	if ( PC == None || PC.PlayerReplicationInfo == None || PC.PlayerReplicationInfo.bOnlySpectator )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	Line = Locs( Line );
	if ( Line == "" )
	{
		SendState( PC, true );
		return "";
	}
	if ( Line == "stop" )
	{
		if ( Cur >= 0 )
		{
			Finish( "void", "<local>CD_Module_Cert.StoppedMsg</local>" );
		}
		return "";
	}
	if ( Line == "results" )
	{
		return Results( PC );
	}
	if ( Line == "again" )
	{
		Line = LastTrial;
	}
	for ( i = 0; i < Trials.Length; i++ )
	{
		if ( Trials[i].Id == Line )
		{
			return StartTrial( PC, i );
		}
	}
	return "<local>CD_Module_Cert.UsageMsg</local>";
}

function int PlayersIn()
{
	local CD_PlayerController PC;
	local int N;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC.PlayerReplicationInfo != None && !PC.PlayerReplicationInfo.bOnlySpectator )
		{
			N++;
		}
	}
	return N;
}

/* What changes the zeds besides the trial: runs with other values are never compared */
function string Conditions()
{
	return "d" $ int( Game.GameDifficulty ) $ " t" $ Game.TrashHPFakesInt $ " s" $ Game.ScrakeHPFakesInt $ " f" $ Game.FleshpoundHPFakesInt
		$ " q" $ Game.QuarterPoundHPFakesInt $ " z" $ Repl( Game.ZedSpeed, "|", "" );
}

function FillRun( CD_PlayerController PC, int i, out CertRun R )
{
	R.Stamp = "";
	R.Player = class'OnlineSubsystem'.static.UniqueNetIdToString( PC.PlayerReplicationInfo.UniqueId );
	R.Trial = Trials[i].Id;
	R.Version = VERSION;
	R.Map = WorldInfo.GetMapName( true );
	R.Cond = Conditions();
	R.Level = PC.GetPerk() != None ? int( PC.GetPerk().GetLevel() ) : 0;
}

function bool Cheated( CD_PlayerController PC )
{
	return PC == None || PC.bGodMode || Game.bUsedEnableCheats || Game.bUsedEndCurrentWave || Game.bUsedSetWave || Game.bUsedWinMatch;
}

/* ---------------------------------------------------------------- the trial */

function string StartTrial( CD_PlayerController PC, int i )
{
	local vector Loc;
	local int Yaw, Tries;

	if ( !InTrader() )
	{
		return "<local>CD_Module_Training.TraderOnlyMsg</local>";
	}
	if ( PC.Pawn == None || !PC.Pawn.IsAliveAndWell() )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	if ( PlayersIn() != 1 )
	{
		return "<local>CD_Module_Cert.SoloMsg</local>";
	}
	if ( Cheated( PC ) )
	{
		return "<local>CD_Module_Cert.CheatMsg</local>";
	}
	if ( PC.GetPerk() == None || PC.GetPerk().Class != Trials[i].Perk )
	{
		return "<local>CD_Module_Cert.PerkMsg|" $ Trials[i].PerkName $ "</local>";
	}
	if ( Cur >= 0 )
	{
		Finish( "void", "<local>CD_Module_Cert.StoppedMsg</local>" );
	}
	EndDrill();
	if ( !FindArena( Farthest( i ), Loc, Yaw ) )
	{
		return "<local>CD_Module_Cert.NoArenaMsg</local>";
	}

	Caller = PC;
	Cur = i;
	LastTrial = Trials[i].Id;
	FillRun( PC, i, Run );
	Run.Splits = "";
	bGhost = class'CD_CertRecord'.static.Best( Run, Ghost, Tries );
	GhostSplits.Length = 0;
	if ( bGhost )
	{
		ParseStringIntoArray( Ghost.Splits, GhostSplits, ",", true );
	}
	bDiff = false;
	Stage = 0;
	Done = 0;
	Splits = "";
	bFixedEye = true;
	FixedYaw = Yaw;
	LendTrial( PC, i, Loc, Yaw );
	FixedEye = PC.Pawn.Location;
	Team[0].Fired = PC.ShotsFired;
	Team[0].Hit = PC.ShotsHit;
	Team[0].Head = PC.ShotsHitHeadshot;
	SetTimer( LEAD, false, 'NextStage' );
	LogInternal( "Certification: " $ Run.Trial $ " v" $ VERSION $ ", " $ Run.Cond $ ", level " $ Run.Level $ ", try " $ ( Tries + 1 )
		$ ", start " $ FixedEye $ " yaw " $ Yaw $ ", best " $ ( bGhost ? Num( Ghost.Secs ) : "-" ), 'CD' );
	Publish();
	return "<local>CD_Module_Cert.StartMsg|" $ Trials[i].PerkName $ "|" $ VERSION $ "|" $ Trials[i].Stages.Length $ "|" $ Trials[i].Limit $ "</local>"
		$ ( bGhost ? "\n<local>CD_Module_Cert.BestMsg|" $ Num( Ghost.Secs ) $ "</local>" : "" );
}

function ReadStage( int i, int No, out array<string> K, out int N, out int M )
{
	local array<string> F;

	ParseStringIntoArray( Trials[i].Stages[No], F, ":", false );
	K.Length = 0;
	ParseStringIntoArray( F[0], K, "+", true );
	N = int( F[1] );
	M = int( F[2] );
}

function int Farthest( int i )
{
	local array<string> K;
	local int No, N, M, Far;

	for ( No = 0; No < Trials[i].Stages.Length; No++ )
	{
		ReadStage( i, No, K, N, M );
		Far = Max( Far, M );
	}
	return Far;
}

/* The first player start, and the first of 8 ways to face, with Room meters of level, open floor in front */
function bool FindArena( int Room, out vector Loc, out int Yaw )
{
	local PlayerStart S;
	local int i;

	foreach WorldInfo.AllNavigationPoints( class'PlayerStart', S )
	{
		for ( i = 0; i < 8; i++ )
		{
			if ( IsOpen( S.Location, S.Rotation.Yaw + i * 8192, Room * 100.0 ) && IsOpen( S.Location, S.Rotation.Yaw + i * 8192 + 2000, Room * 100.0 )
				&& IsOpen( S.Location, S.Rotation.Yaw + i * 8192 - 2000, Room * 100.0 ) )
			{
				Loc = S.Location;
				Yaw = ( S.Rotation.Yaw + i * 8192 ) & 65535;
				return true;
			}
		}
	}
	return false;
}

function bool IsOpen( vector Eye, int Yaw, float Far )
{
	local vector Goal, HitL, HitN, Floor, Under, Extent;
	local rotator R;

	Extent.X = 50;
	Extent.Y = 50;
	Extent.Z = 10;
	R.Yaw = Yaw;
	Goal = Eye + vector( R ) * ( Far + 60.0 );
	if ( Trace( HitL, HitN, Goal, Eye, false, Extent ) != None )
	{
		return false;
	}
	return Trace( Under, HitN, Eye - vect(0,0,400), Eye, false ) != None && Trace( Floor, HitN, Goal - vect(0,0,400), Goal, false ) != None
		&& Abs( Floor.Z - Under.Z ) < 120.0;
}

/* The trial's weapon with its own ammo; the knife, syringe and welder stay. The player's own weapons come back in EndDrill */
function LendTrial( CD_PlayerController PC, int i, vector Loc, int Yaw )
{
	local KFPawn_Human P;
	local SavedLoadout Own, L;
	local SavedWeapon W;
	local rotator R;
	local string N;
	local int k;

	P = KFPawn_Human( PC.Pawn );
	class'CD_Loadout'.static.CaptureLoadout( P, PC.PlayerReplicationInfo, Own );
	Team.Length = 0;
	Team.Add( 1 );
	Team[0].PC = PC;
	Team[0].Own = Own;
	Team[0].bOwn = true;

	for ( k = 0; k < Own.Weapons.Length; k++ )
	{
		N = Caps( string( Own.Weapons[k].WeaponClass.Name ) );
		if ( InStr( N, "SYRINGE" ) != INDEX_NONE || InStr( N, "WELDER" ) != INDEX_NONE || InStr( N, "KNIFE" ) != INDEX_NONE )
		{
			W = Own.Weapons[k];
			L.Weapons.AddItem( W );
		}
	}
	W.WeaponClass = Trials[i].Weapon;
	W.UpgradeIndex = 0;
	W.Ammo[0] = Trials[i].Weapon.default.MagazineCapacity[0];
	W.Ammo[1] = 0;
	W.SpareAmmo[0] = Trials[i].Weapon.default.SpareAmmoCapacity[0];
	W.SpareAmmo[1] = 0;
	L.Weapons.AddItem( W );
	L.Dosh = PC.PlayerReplicationInfo.Score;
	L.Armor = P.MaxArmor;
	L.Grenades = 0;
	class'CD_Loadout'.static.ApplyLoadout( P, PC.PlayerReplicationInfo, L );
	P.Health = P.HealthMax;
	MoveNear( P, Loc );
	R.Yaw = Yaw;
	P.Velocity = vect(0,0,0);
	P.SetRotation( R );
	PC.SetRotation( R );
	PC.ClientSetRotation( R );
}

function NextStage()
{
	local array<string> K;
	local KFPawn_Monster Z;
	local int i, N, M;

	if ( Cur < 0 || Caller == None || Caller.Pawn == None || !Caller.Pawn.IsAliveAndWell() || !InTrader() )
	{
		EndDrill();
		return;
	}
	ReadStage( Cur, Stage, K, N, M );
	Stage++;
	Targets.Length = 0;
	for ( i = 0; i < N; i++ )
	{
		Z = PlaceZed( K[i % K.Length], i, FixedYaw, M * 100.0 );
		if ( Z != None )
		{
			Targets.AddItem( Z );
		}
	}
	if ( Targets.Length < N )
	{
		Finish( "void", "<local>CD_Module_Cert.NoArenaMsg</local>" );
		return;
	}
	bRunning = true;
	StartedAt = WorldInfo.TimeSeconds;
	SetTimer( 0.1, true, 'Watch' );
	Publish();
}

function float TrialClock()
{
	return Done + ( bRunning ? WorldInfo.TimeSeconds - StartedAt : 0.0 );
}

function Watch()
{
	if ( !bRunning || Cur < 0 )
	{
		return;
	}
	if ( AliveCount() == 0 )
	{
		StageCleared();
	}
	else if ( TrialClock() >= Trials[Cur].Limit )
	{
		Finish( "time", "<local>CD_Module_Cert.TimeMsg|" $ Trials[Cur].PerkName $ "|" $ Trials[Cur].Limit $ "|" $ Stage $ "|" $ Trials[Cur].Stages.Length $ "</local>" );
	}
}

function StageCleared()
{
	local string S;
	local float Took;

	Took = WorldInfo.TimeSeconds - StartedAt;
	Done += Took;
	bRunning = false;
	ClearTimer( 'Watch' );
	Targets.Length = 0;
	Splits $= ( Splits != "" ? "," : "" ) $ Num( Done );
	S = "<local>CD_Module_Cert.StageMsg|" $ Stage $ "|" $ Trials[Cur].Stages.Length $ "|" $ Num( Took ) $ "|" $ Num( Done ) $ "</local>";
	bDiff = Stage <= GhostSplits.Length;
	if ( bDiff )
	{
		LastDiff = Round( ( Done - float( GhostSplits[Stage - 1] ) ) * 10.0 );
		S $= "  <local>CD_Module_Cert.GhostMsg|" $ DiffText( LastDiff ) $ "</local>";
	}
	if ( Stage < Trials[Cur].Stages.Length )
	{
		Caller.LocalizedClientMessage( S );
		SetTimer( LEAD, false, 'NextStage' );
		Publish();
		return;
	}
	Finish( "pass", "<local>CD_Module_Cert.PassMsg|" $ Trials[Cur].PerkName $ "|" $ Num( Done ) $ "</local>"
		$ ( bDiff ? "  <local>CD_Module_Cert.GhostMsg|" $ DiffText( LastDiff ) $ "</local>" : "" ) );
}

/* "+1.4", "-0.3" */
static function string DiffText( int Tenths )
{
	return ( Tenths < 0 ? "-" : "+" ) $ Num( Abs( Tenths ) / 10.0 );
}

/* The player would have died */
function Failed()
{
	Finish( "down", "<local>CD_Module_Cert.DownMsg|" $ Trials[Cur].PerkName $ "|" $ Num( TrialClock() ) $ "|" $ Stage $ "|" $ Trials[Cur].Stages.Length $ "</local>" );
}

/* Keeps the run, tells the result and gives the own weapons back a moment later (not inside a damage call) */
function Finish( string Result, string Head )
{
	local int Fired, Hit, HeadHits, G;
	local CD_PlayerController PC;
	local string S;

	PC = Caller;
	Done = TrialClock();
	bRunning = false;
	ClearTimer( 'Watch' );
	ClearTimer( 'NextStage' );
	if ( PC != None && Team.Length > 0 && Cur >= 0 )
	{
		if ( Result != "void" && ( Cheated( PC ) || PlayersIn() != 1 || PC.GetPerk() == None || PC.GetPerk().Class != Trials[Cur].Perk ) )
		{
			Result = "void";
			Head $= "\n<local>CD_Module_Cert.VoidMsg</local>";
		}
		Fired = PC.ShotsFired - Team[0].Fired;
		Hit = PC.ShotsHit - Team[0].Hit;
		HeadHits = PC.ShotsHitHeadshot - Team[0].Head;
		Run.Stamp = TimeStamp();
		Run.Result = Result;
		Run.Secs = Done;
		Run.Splits = Splits;
		Run.Head = Hit > 0 ? Min( 100, Round( 100.0 * HeadHits / Hit ) ) : -1;
		Run.Acc = Fired > 0 ? Min( 100, Round( 100.0 * Hit / Fired ) ) : -1;
		Run.Hurt = Team[0].Hurt;
		S = Head;
		if ( Result == "pass" )
		{
			if ( !bGhost || Done < Ghost.Secs )
			{
				S $= "  <local>CD_Module_Training.NewBestMsg</local>";
			}
			G = GradeOf( Run );
			S $= G >= 0 ? "\n<local>CD_Module_Cert.GradeMsg|" $ GradeName( G ) $ "</local>" : "\n<local>CD_Module_Cert.NoGradeMsg</local>";
		}
		if ( Stage > 0 )
		{
			class'CD_CertRecord'.static.Add( Run );
			S $= "\n<local>CD_Module_Training.OwnMsg|" $ Run.Hurt $ "|" $ Pct( Hit, Fired ) $ "|" $ Pct( HeadHits, Hit ) $ "</local>";
			PC.TrainLast = S;
		}
		PC.LocalizedClientMessage( S );
		LogInternal( "Certification: " $ Run.Trial $ " " $ Result $ " " $ Num( Done ) $ " s, stage " $ Stage $ ", splits " $ Splits
			$ ", head " $ Run.Head $ ", acc " $ Run.Acc $ ", hurt " $ Run.Hurt, 'CD' );
		Heal( PC );
	}
	Cur = -1;
	SendState( PC );
	SetTimer( 0.05, false, 'EndDrill' );
}

function EndDrill()
{
	ClearTimer( 'NextStage' );
	Cur = -1;
	Stage = 0;
	Done = 0;
	bFixedEye = false;
	super.EndDrill();
}

/* ---------------------------------------------------------------- grades and results */

/* 0 Bronze (passed) to 4 Master; -1: only Hell on Earth has limits */
function int GradeOf( const out CertRun R )
{
	local int i, k, G;

	if ( R.Result != "pass" || Left( R.Cond, 3 ) != "d3 " )
	{
		return -1;
	}
	i = Trials.Find( 'Id', R.Trial );
	if ( i == INDEX_NONE )
	{
		return -1;
	}
	for ( k = 0; k < 4; k++ )
	{
		if ( R.Secs <= Trials[i].Secs[k] && R.Head >= Trials[i].Head[k] )
		{
			G = k + 1;
		}
	}
	return G;
}

static function string GradeName( int G )
{
	switch ( G )
	{
		case 0: return "Bronze";
		case 1: return "Silver";
		case 2: return "Gold";
		case 3: return "Platinum";
		case 4: return "Master";
	}
	return "-";
}

/* !cdtrain results: this player's bests with the conditions of now */
function string Results( CD_PlayerController PC )
{
	local CertRun Want, B;
	local string S;
	local int i, Tries;
	local bool bAny;

	S = "<local>CD_Module_Cert.ResultsMsg|" $ WorldInfo.GetMapName( true ) $ "</local>";
	for ( i = 0; i < Trials.Length; i++ )
	{
		FillRun( PC, i, Want );
		bAny = class'CD_CertRecord'.static.Best( Want, B, Tries );
		S $= "\n" $ Trials[i].PerkName $ ": " $ ( bAny ? "<local>CD_Module_Cert.ResultMsg|" $ Num( B.Secs ) $ "|" $ GradeName( GradeOf( B ) ) $ "|" $ ( B.Head < 0 ? "-" : B.Head $ "%" ) $ "|" $ Tries $ "</local>"
			: "<local>CD_Module_Cert.NoResultMsg|" $ Tries $ "</local>" );
	}
	return S;
}

/* For xUI_CertMenu: "best time;grade;tries" per trial, in the order of Trials */
function SendState( CD_PlayerController PC, optional bool bOpen )
{
	local CertRun Want, B;
	local string S;
	local int i, Tries;
	local bool bAny;

	if ( PC == None || PC.PlayerReplicationInfo == None )
	{
		return;
	}
	for ( i = 0; i < Trials.Length; i++ )
	{
		FillRun( PC, i, Want );
		bAny = class'CD_CertRecord'.static.Best( Want, B, Tries );
		S $= ( i > 0 ? "|" : "" ) $ ( bAny ? Num( B.Secs ) : "-" ) $ ";" $ ( bAny ? GradeName( GradeOf( B ) ) : "-" ) $ ";" $ Tries;
	}
	PC.ClientCertState( bOpen, S, PC.TrainLast );
}

function AddHUDInfo( out TrainHUDInfo Info )
{
	Info.bCert = true;
	if ( Cur < 0 )
	{
		return;
	}
	Info.Stage = byte( Max( 1, Stage ) );
	Info.Stages = byte( Trials[Cur].Stages.Length );
	Info.What = Trials[Cur].PerkName;
	Info.Secs = int( TrialClock() );
	Info.bDiff = bDiff;
	Info.Diff = bDiff ? LastDiff : 0;
}

function string StatusText()
{
	return "trial version " $ VERSION $ ", runs kept " $ class'CD_CertRecord'.default.Runs.Length;
}

defaultproperties
{
	Cur=-1
	// large zeds, one by one and then together
	Trials.Add((Id="gunslinger",PerkName="Gunslinger",Perk=class'KFPerk_Gunslinger',Weapon=class'KFWeap_Revolver_DualSW500',Stages=("SC:1:12","FP:1:12","SC+FP:2:12"),Limit=120,Secs[0]=75,Secs[1]=50,Secs[2]=35,Secs[3]=25,Head[0]=0,Head[1]=40,Head[2]=55,Head[3]=70))
	Trials.Add((Id="sharpshooter",PerkName="Sharpshooter",Perk=class'KFPerk_Sharpshooter',Weapon=class'KFWeap_Rifle_M14EBR',Stages=("SC:1:12","FP:1:12","SC+FP:2:12"),Limit=120,Secs[0]=75,Secs[1]=50,Secs[2]=35,Secs[3]=25,Head[0]=0,Head[1]=40,Head[2]=55,Head[3]=70))
	// many small ones
	Trials.Add((Id="swat",PerkName="SWAT",Perk=class'KFPerk_SWAT',Weapon=class'KFWeap_SMG_Kriss',Stages=("CY+AL:8:12","GF+CR:8:12","CY+GF+ST+CR:12:12"),Limit=120,Secs[0]=75,Secs[1]=50,Secs[2]=35,Secs[3]=25,Head[0]=0,Head[1]=30,Head[2]=45,Head[3]=60))
}
