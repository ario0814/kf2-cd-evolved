//=============================================================================
// Training: Free Practice (#68, docs/ARCHITECTURE.md 9), on the ordinary maps.
//
// The match opens in trader time and stays there (the countdown is paused), so
// players buy what they want to practice with. From the window (!cdtrain) or
// the chat they call zeds: which ones, how many and how far away. A drill is
// timed from the spawn to the last kill; everyone sees their own damage taken,
// accuracy and headshots, and a score against their own earlier runs of the same
// drill (CD_TrainRecord). CD_TrainLoop repeats drills and gives the score; the
// trials (CD_Module_Cert) extend this class and have no loop. A player who would die is healed instead and the drill ends.
// A wave of the cycle can be practiced from here too (the practice mode, #29),
// and the moment before a team wipe (#70, CD_WipeScene): the zeds stand where
// they stood, and the players get the places, health and weapons of that moment
// and their own weapons back afterwards. On another map only the directions and
// distances are kept.
//
// Never ranked: the family is Training, and the match is marked as practice.
//=============================================================================
class CD_Module_Training extends CD_Module
	DependsOn( CD_Loadout, CD_GameReplicationInfo );

const MAX_ZEDS = 12;
const MAX_KINDS = 4;
const START_DELAY = 2.0;

struct DrillBest
{
	var string Key;
	var float Secs;
};
struct DrillPlayer
{
	var CD_PlayerController PC;
	var int Fired, Hit, Head;  // the counters when the zeds came
	var int Hurt;              // health and armor lost since
};
/* Someone who carries lent weapons (a scene, a trial, a course) and what they own. Kept until it is back in
   their hands: a player without a living pawn gets it with the next one (PlayerSpawned) */
struct Borrower
{
	var CD_PlayerController PC;
	var SavedLoadout Own;
	var bool bCourse;          // for the whole course, not for one drill; the Dosh comes back too
};

var array<DrillBest> Bests; // of the wipes; the drills' are in CD_TrainRecord
var array<DrillPlayer> Team;
var array<Borrower> Lent;
var array<KFPawn_Monster> Targets;
var array<CD_PlayerController> AmmoUsers;

var array<string> Kinds;   // the drill, also after it ended (again)
var int Count, Meters;
var CD_WipeScene Scene;    // the drill is this wipe instead of Kinds
var CD_PlayerController Caller;
var CD_TrainLoop Loop;     // None in a trial
var bool bRunning;         // zeds are out
var bool bHeld;            // the countdown of this trader time was paused once
var float StartedAt;
var int Drills, Clears;

// a trial (CD_Module_Cert) puts its zeds around one place, at the full distance or not at all
var bool bFixedEye;
var vector FixedEye;
var int FixedYaw;

var CD_TrainArea Areas;    // the practice map's; None on other maps
var bool bShownOnce;

function ModuleStarted()
{
	Game.bUsedPractice = true;
	if ( Class == class'CD_Module_Training' )
	{
		Loop = Spawn( class'CD_TrainLoop' );
		Loop.Module = self;
		Areas = Spawn( class'CD_TrainArea' );
		if ( !Areas.ReadMap() )
		{
			Areas.Destroy();
			Areas = None;
		}
		else
		{
			LogInternal( "Training: areas " $ Areas.ListText(), 'CD' );
		}
	}
	SetTimer( 1.0, true, 'Tick1' );
	LogInternal( "Training: free practice started", 'CD' );
	Publish();
}

function int PrepTraderSeconds()
{
	return 60;
}

function bool InTrader()
{
	return Game.GetStateName() == 'TraderOpen' && !Game.MyKFGRI.bMatchIsOver;
}

function TraderOpened()
{
	bHeld = false;
	Publish();
}

function TraderClosed()
{
	StopLoop();
	EndDrill();
}

function PlayerJoined( PlayerController PC )
{
	if ( CD_PlayerController(PC) != None )
	{
		CD_PlayerController(PC).LocalizedClientMessage( "<local>CD_Module_Training.WelcomeMsg</local>" );
	}
}

function PlayerLeft( Controller C )
{
	local int i;

	if ( Loop != None )
	{
		Loop.PlayerGone( C );
	}
	AmmoUsers.RemoveItem( CD_PlayerController(C) );
	i = Team.Find( 'PC', CD_PlayerController(C) );
	if ( i != INDEX_NONE )
	{
		Team.Remove( i, 1 );
	}
	// gone for good here: CD_RejoinRestore has saved what they own (OwnLoadout)
	i = Lent.Find( 'PC', CD_PlayerController(C) );
	if ( i != INDEX_NONE )
	{
		Lent.Remove( i, 1 );
	}
	if ( Caller == C )
	{
		Caller = None;
	}
}

/* Nobody dies here, but if a borrower came to a new pawn some other way, their own things are waiting */
function PlayerSpawned( Controller C )
{
	local int i;

	i = Lent.Find( 'PC', CD_PlayerController(C) );
	if ( i != INDEX_NONE )
	{
		if ( Lent[i].bCourse )
		{
			StopLoop();
		}
		GiveBack( CD_PlayerController(C) );
	}
}

function Tick1()
{
	local CD_PlayerController PC;
	local int i;

	// once per trader time: !cdupt or everyone being ready still starts the next wave
	if ( !bHeld && InTrader() )
	{
		bHeld = true;
		if ( !Game.MyKFGRI.bStopCountDown )
		{
			Game.PauseTraderTime();
		}
	}
	// alone: the window opens by itself, once a match, so there is no command or key to know
	if ( !bShownOnce && Loop != None && WorldInfo.NetMode == NM_Standalone && InTrader() )
	{
		foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
		{
			if ( KFPawn_Human( PC.Pawn ) != None && PC.Pawn.IsAliveAndWell() )
			{
				bShownOnce = true;
				PC.OpenTrainingWhenFree();
			}
		}
	}
	for ( i = 0; i < AmmoUsers.Length; i++ )
	{
		Refill( AmmoUsers[i] );
	}
	Publish();
}

/* ---------------------------------------------------------------- the commands (chat !cdtrain and the window) */

/* A loop from the window (CD_TrainLoop.StartText); none in a trial */
function string StartLoop( CD_PlayerController PC, string Setup )
{
	if ( PC == None || PC.PlayerReplicationInfo == None || PC.PlayerReplicationInfo.bOnlySpectator )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	if ( Loop == None )
	{
		return "";
	}
	Scene = None;
	return Loop.StartText( PC, Setup );
}

/* Returns the reply for this player */
function string Command( CD_PlayerController PC, string Line )
{
	local array<string> P;
	local int i;

	if ( PC == None || PC.PlayerReplicationInfo == None || PC.PlayerReplicationInfo.bOnlySpectator )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	ParseStringIntoArray( Line, P, " ", true );
	if ( P.Length == 0 )
	{
		// the window holds the loop until it closes
		if ( Loop != None )
		{
			// opened during a loop, it shows the drill being played, until another one is picked
			PC.bTrainChosen = PC.bTrainChosen && !Loop.IsOn();
			Loop.Hold( PC );
		}
		SendState( PC, true );
		return "";
	}
	switch ( Locs( P[0] ) )
	{
		case "stop":
			if ( Loop.IsOn() )
			{
				Loop.EndLoop( true );
			}
			EndDrill();
			SendState( PC );
			return "<local>CD_Module_Training.StoppedMsg</local>";
		case "again":
			return Scene != None ? Prepare( PC ) : Loop.Again( PC );
		case "loop":
			Scene = None;
			return Loop.LoopLast( PC );
		case "pause":
			return Loop.TogglePause();
		// the window's own words
		case "resume":
			Loop.Resume();
			return "";
		case "next":
			return Loop.Skip();
		case "closed":
			Loop.Release( PC );
			return "";
		case "god":
			PC.bGodMode = !PC.bGodMode;
			SendState( PC );
			return PC.bGodMode ? "<local>CD_Module_Training.GodOnMsg</local>" : "<local>CD_Module_Training.GodOffMsg</local>";
		case "ammo":
			i = AmmoUsers.Find( PC );
			if ( i == INDEX_NONE )
			{
				AmmoUsers.AddItem( PC );
				Refill( PC );
			}
			else
			{
				AmmoUsers.Remove( i, 1 );
			}
			SendState( PC );
			return i == INDEX_NONE ? "<local>CD_Module_Training.AmmoOnMsg</local>" : "<local>CD_Module_Training.AmmoOffMsg</local>";
		case "heal":
			Heal( PC );
			Refill( PC );
			Loop.NoteAssist( PC );
			return "<local>CD_Module_Training.HealedMsg</local>";
		case "dosh":
			if ( PC.PlayerReplicationInfo.Score < 10000 )
			{
				PC.PlayerReplicationInfo.Score = 10000;
				PC.PlayerReplicationInfo.bForceNetUpdate = true;
			}
			i = Lent.Find( 'PC', PC );
			if ( i != INDEX_NONE )
			{
				Lent[i].Own.Dosh = FMax( Lent[i].Own.Dosh, 10000 );
			}
			return "<local>CD_Module_Training.DoshMsg</local>";
		case "scene":
		case "scenes":
			return P.Length > 1 ? PracticeScene( PC, P[1] ) : SceneList();
		case "wave":
			return PracticeWave( P.Length > 1 ? int( P[1] ) : 0 );
	}
	return NewDrill( PC, P );
}

/* !cdtrain wave N: the practice mode of #29, started at once */
function string PracticeWave( int Wave )
{
	local string S;

	if ( !InTrader() )
	{
		return "<local>CD_Module_Training.TraderOnlyMsg</local>";
	}
	S = Game.SetPracticeWave( Wave );
	if ( Wave > 0 && Game.PracticeWave == Wave )
	{
		StopLoop();
		EndDrill();
		Game.SkipTrader( 1 );
	}
	return S;
}

/* !cdtrain <zeds> [count] [meters], e.g. sc+fp 4 15 */
function string NewDrill( CD_PlayerController PC, array<string> P )
{
	local array<string> K;

	ParseStringIntoArray( Caps( P[0] ), K, "+", true );
	if ( !GoodKinds( K ) )
	{
		return "<local>CD_Module_Training.UsageMsg</local>";
	}
	Scene = None;
	return Loop.StartOne( PC, K, Clamp( P.Length > 1 ? int( P[1] ) : K.Length, 1, MAX_ZEDS ), Clamp( P.Length > 2 ? int( P[2] ) : 10, 3, 40 ) );
}

/* 1 to MAX_KINDS zeds that can be called */
static function bool GoodKinds( array<string> K )
{
	local class<KFPawn_Monster> C;
	local int i;

	for ( i = 0; i < K.Length; i++ )
	{
		C = ZedClass( K[i] );
		// a boss ends the match when it dies: Boss Rush has them
		if ( C == None || class<KFPawn_MonsterBoss>(C) != None )
		{
			return false;
		}
	}
	return K.Length > 0 && K.Length <= MAX_KINDS;
}

static function class<KFPawn_Monster> ZedClass( string Code )
{
	return class<KFPawn_Monster>( class'CD_ZedNameUtils'.static.GetZedClassFromName( Code, false, false ) );
}

/* "SC+FP x4, 15m" */
function string DrillName()
{
	return Scene != None ? Scene.Id : NameDrill( Kinds, Count, Meters );
}

static function string NameDrill( array<string> K, int N, int M )
{
	local string S;

	JoinArray( K, S, "+" );
	return S $ " x" $ N $ ( M > 0 ? ", " $ M $ "m" : "" ); // 0: an area with one distance
}

/* ---------------------------------------------------------------- wipes to practice again (#70) */

/* !cdtrain scene */
function string SceneList()
{
	local array<CD_WipeScene> L;
	local string S;
	local int i;

	class'CD_WipeScene'.static.Load( L );
	if ( L.Length == 0 )
	{
		return "<local>CD_Module_Training.NoScenesMsg</local>";
	}
	S = "<local>CD_Module_Training.SceneListMsg</local>";
	for ( i = 0; i < L.Length; i++ )
	{
		S $= "\n" $ ( i + 1 ) $ ". " $ SceneLabel( L[i] );
	}
	return S;
}

/* "1223-1746-w3 BIOTICSLAB: SC 2 / FP 1" */
static function string SceneLabel( CD_WipeScene S )
{
	return S.Id $ " " $ Repl( Caps( S.Map ), "KF-", "" ) $ ": " $ S.ZedText();
}

/* !cdtrain scene 1 (the newest), or its Id */
function string PracticeScene( CD_PlayerController PC, string What )
{
	local CD_WipeScene S;

	S = class'CD_WipeScene'.static.Find( What );
	if ( S == None )
	{
		return "<local>CD_Module_Training.NoScenesMsg</local>";
	}
	StopLoop();
	EndDrill();
	Scene = S;
	return Prepare( PC );
}

function bool SameMap()
{
	return Scene.Map ~= WorldInfo.GetMapName( true );
}

/* The living players get a recorded place each: their own perk's first, then the ones left over */
function PlaceTeam()
{
	local array<CD_PlayerController> Left;
	local array<int> Free;
	local CD_PlayerController PC;
	local SavedLoadout L;
	local vector Loc;
	local string Perk;
	local int i, k, Health, Yaw, Pass;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( KFPawn_Human( PC.Pawn ) != None && PC.Pawn.IsAliveAndWell() )
		{
			Left.AddItem( PC );
		}
	}
	for ( i = 0; i < Scene.Team.Length; i++ )
	{
		Free.AddItem( i );
	}
	for ( Pass = 0; Pass < 2; Pass++ )
	{
		for ( k = 0; k < Left.Length; k++ )
		{
			for ( i = 0; i < Free.Length; i++ )
			{
				if ( Scene.ReadPlayer( Free[i], Perk, Health, Loc, Yaw, L )
					&& ( Pass == 1 || ( Left[k].GetPerk() != None && Perk ~= string( Left[k].GetPerk().Class.Name ) ) ) )
				{
					Lend( Left[k], Health, Loc, Yaw, L );
					Free.Remove( i, 1 );
					Left.Remove( k, 1 );
					k--;
					break;
				}
			}
		}
	}
}

function Lend( CD_PlayerController PC, int Health, vector Loc, int Yaw, SavedLoadout L )
{
	local KFPawn_Human P;
	local rotator R;
	local int i;

	P = KFPawn_Human( PC.Pawn );
	i = Team.Length;
	Team.Add( 1 );
	Team[i].PC = PC;
	LendLoadout( PC, L );
	P.Health = Clamp( Health, 1, P.HealthMax );
	if ( SameMap() && MoveNear( P, Loc ) )
	{
		R.Yaw = Yaw;
		P.Velocity = vect(0,0,0);
		P.SetRotation( R );
		PC.SetRotation( R );
		PC.ClientSetRotation( R );
	}
}

/* Someone stood there, so it is inside the map; a little aside when it is taken */
function bool MoveNear( Pawn P, vector Loc )
{
	local rotator R;
	local int i;

	Loc.Z += 5.0;
	if ( P.SetLocation( Loc ) )
	{
		return true;
	}
	for ( i = 0; i < 8; i++ )
	{
		R.Yaw = i * 8192;
		if ( FastTrace( Loc + vector( R ) * 100.0, Loc ) && P.SetLocation( Loc + vector( R ) * 100.0 ) )
		{
			return true;
		}
	}
	return false;
}

/* ---------------------------------------------------------------- lent weapons */

/* PC carries L until GiveBack. What they own is kept once: lending again never keeps lent weapons as their own */
function LendLoadout( CD_PlayerController PC, SavedLoadout L, optional bool bCourse )
{
	local KFPawn_Human P;
	local SavedLoadout Own;
	local KFWeapon W;
	local int i;

	P = KFPawn_Human( PC.Pawn );
	i = Lent.Find( 'PC', PC );
	if ( i == INDEX_NONE )
	{
		// what was bought with the trader still open is handed over when it closes: before it is kept
		if ( KFInventoryManager( P.InvManager ) != None && KFInventoryManager( P.InvManager ).bServerTraderMenuOpen )
		{
			PC.ClientCloseTrader();
			KFInventoryManager( P.InvManager ).ServerCloseTraderMenu();
		}
		class'CD_Loadout'.static.CaptureLoadout( P, PC.PlayerReplicationInfo, Own );
		i = Lent.Length;
		Lent.Add( 1 );
		Lent[i].PC = PC;
		Lent[i].Own = Own;
		LogInternal( "Training: lends weapons, own " $ class'CD_Loadout'.static.Describe( Own ), 'CD' );
	}
	Lent[i].bCourse = bCourse;
	L.Dosh = PC.PlayerReplicationInfo.Score;
	class'CD_Loadout'.static.ApplyLoadout( P, PC.PlayerReplicationInfo, L );
	if ( P.InvManager != None )
	{
		foreach P.InvManager.InventoryActors( class'KFWeapon', W )
		{
			W.bDropOnDeath = false;
		}
	}
}

/* The tools stay, the rest is Weapons, full */
function LendWeapons( CD_PlayerController PC, array< class<KFWeapon> > Weapons, optional bool bCourse )
{
	local SavedLoadout Own;

	if ( !OwnLoadout( PC, Own ) )
	{
		class'CD_Loadout'.static.CaptureLoadout( KFPawn_Human( PC.Pawn ), PC.PlayerReplicationInfo, Own );
	}
	LendLoadout( PC, class'CD_Loadout'.static.LentSet( Own, Weapons ), bCourse );
}

/* The lent weapons go, the player's own return. After a course the Dosh does too, else it stays as it is */
function GiveBack( CD_PlayerController PC )
{
	local KFPawn_Human P;
	local SavedLoadout Own;

	P = PC != None ? KFPawn_Human( PC.Pawn ) : None;
	if ( P == None || !P.IsAliveAndWell() || !OwnLoadout( PC, Own ) )
	{
		return;
	}
	Lent.Remove( Lent.Find( 'PC', PC ), 1 );
	class'CD_Loadout'.static.ApplyLoadout( P, PC.PlayerReplicationInfo, Own );
	class'CD_Loadout'.static.CaptureLoadout( P, PC.PlayerReplicationInfo, Own );
	LogInternal( "Training: gave back, now " $ class'CD_Loadout'.static.Describe( Own ), 'CD' );
}

/* After a drill, or after the course too */
function GiveBackAll( bool bCourses )
{
	local int i;

	for ( i = Lent.Length - 1; i >= 0; i-- )
	{
		if ( Lent[i].PC == None )
		{
			Lent.Remove( i, 1 );
		}
		else if ( bCourses || !Lent[i].bCourse )
		{
			GiveBack( Lent[i].PC );
		}
	}
}

function bool Borrows( Controller C )
{
	return C != None && Lent.Find( 'PC', CD_PlayerController(C) ) != INDEX_NONE;
}

function bool InCourse( Controller C )
{
	local int i;

	i = Lent.Find( 'PC', CD_PlayerController(C) );
	return C != None && i != INDEX_NONE && Lent[i].bCourse;
}

function bool OwnLoadout( Controller C, out SavedLoadout L )
{
	local int i;

	if ( !Borrows( C ) )
	{
		return false;
	}
	i = Lent.Find( 'PC', CD_PlayerController(C) );
	L = Lent[i].Own;
	if ( !Lent[i].bCourse && C.PlayerReplicationInfo != None )
	{
		L.Dosh = C.PlayerReplicationInfo.Score;
	}
	return true;
}

function SpawnSceneZeds()
{
	local KFPawn_Monster Z;
	local vector Loc, Mid, D;
	local string Code;
	local float Health;
	local int i;
	local bool bSame;

	bSame = SameMap();
	Mid.X = Scene.CX;
	Mid.Y = Scene.CY;
	Mid.Z = Scene.CZ;
	for ( i = 0; i < Scene.Zeds.Length; i++ )
	{
		if ( !Scene.ReadZed( i, Code, Loc, Health ) )
		{
			continue;
		}
		Z = None;
		if ( bSame )
		{
			Z = PlaceNear( Code, Loc );
		}
		if ( Z == None )
		{
			D = Loc - Mid;
			D.Z = 0;
			Z = PlaceZed( Code, 0, Caller.Rotation.Yaw + rotator( D ).Yaw - ( bSame ? Caller.Rotation.Yaw : Scene.Face ), FClamp( VSize( D ), 300.0, 4000.0 ) );
		}
		if ( Z != None )
		{
			Z.Health = Max( 1, int( Z.HealthMax * Health ) );
			Targets.AddItem( Z );
		}
	}
}

/* A zed where one stood; a little aside when something is in the way */
function KFPawn_Monster PlaceNear( string Code, vector Loc )
{
	local KFPawn_Monster Z;
	local rotator R, Turn;
	local int i;

	R.Yaw = rotator( Caller.Pawn.Location - Loc ).Yaw;
	Z = SpawnAt( Code, Loc, R );
	for ( i = 0; i < 8 && Z == None; i++ )
	{
		Turn.Yaw = i * 8192;
		if ( FastTrace( Loc + vector( Turn ) * 120.0, Loc ) )
		{
			Z = SpawnAt( Code, Loc + vector( Turn ) * 120.0, R );
		}
	}
	return Z;
}

/* ---------------------------------------------------------------- the drill */

function StopLoop()
{
	if ( Loop != None )
	{
		Loop.EndLoop( false );
	}
}

/* One run for the loop, now. false: no room, or the player is gone */
function bool RunDrill( CD_PlayerController PC, array<string> K, int N, int M )
{
	EndDrill();
	Scene = None;
	Kinds = K;
	Count = N;
	Meters = M;
	Caller = PC;
	SpawnDrill();
	return bRunning;
}

/* What changes the zeds besides the drill: runs with other values are never compared */
function string Conditions()
{
	return "d" $ int( Game.GameDifficulty ) $ " t" $ Game.TrashHPFakesInt $ " s" $ Game.ScrakeHPFakesInt $ " f" $ Game.FleshpoundHPFakesInt
		$ " q" $ Game.QuarterPoundHPFakesInt $ " z" $ Repl( Game.ZedSpeed, "|", "" );
}

function bool Cheated( CD_PlayerController PC )
{
	return PC == None || PC.bGodMode || Game.bUsedEnableCheats || Game.bUsedEndCurrentWave || Game.bUsedSetWave || Game.bUsedWinMatch;
}

function string Prepare( CD_PlayerController PC )
{
	if ( !InTrader() )
	{
		return "<local>CD_Module_Training.TraderOnlyMsg</local>";
	}
	if ( PC.Pawn == None || !PC.Pawn.IsAliveAndWell() )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	EndDrill();
	Caller = PC;
	SetTimer( START_DELAY, false, 'SpawnDrill' );
	return "<local>CD_Module_Training.ReadyMsg|" $ DrillName() $ "</local>";
}

function SpawnDrill()
{
	local CD_PlayerController PC;
	local KFPawn_Monster Z;
	local int i;

	if ( !InTrader() || Caller == None || Caller.Pawn == None || !Caller.Pawn.IsAliveAndWell() )
	{
		return;
	}
	Team.Length = 0;
	if ( Scene != None )
	{
		PlaceTeam();
		SpawnSceneZeds();
	}
	else
	{
		for ( i = 0; i < Count; i++ )
		{
			Z = None;
			if ( Loop != None && Loop.Area != "" )
			{
				Z = PlaceInArea( Kinds[i % Kinds.Length], i );
			}
			if ( Z == None )
			{
				Z = PlaceZed( Kinds[i % Kinds.Length], i, Caller.Rotation.Yaw, ( Meters > 0 ? Meters : 10 ) * 100.0 );
			}
			if ( Z != None && Loop != None && class'CD_TrainArea'.static.Base( Loop.Area ) == "RANGE" )
			{
				Areas.Hold( Z, class'CD_TrainArea'.static.Moves( Loop.Area ) );
			}
			if ( Z != None )
			{
				Targets.AddItem( Z );
			}
		}
	}
	if ( Targets.Length == 0 )
	{
		EndDrill();
		Caller.LocalizedClientMessage( "<local>CD_Module_Training.NoRoomMsg</local>" );
		return;
	}
	if ( Scene == None && Targets.Length < Count && ( Loop == None || Loop.Rep <= Loop.Drills.Length ) ) // not again for every run
	{
		Caller.LocalizedClientMessage( "<local>CD_Module_Training.LessRoomMsg|" $ Targets.Length $ "|" $ Count $ "</local>" );
	}
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC.Pawn != None && PC.Pawn.IsAliveAndWell() && KFPawn_Human( PC.Pawn ) != None )
		{
			i = Team.Find( 'PC', PC );
			if ( i == INDEX_NONE )
			{
				i = Team.Length;
				Team.Add( 1 );
				Team[i].PC = PC;
			}
			if ( Scene != None )
			{
				PC.LocalizedClientMessage( "<local>CD_Module_Training.SceneMadeMsg|" $ Targets.Length $ "|" $ ( Scene.Zeds.Length + Scene.More ) $ "|" $ Scene.Later
					$ "</local>" $ ( SameMap() ? "" : "\n<local>CD_Module_Training.SceneMapMsg|" $ Scene.Map $ "</local>" ) );
			}
			Team[i].Fired = PC.ShotsFired;
			Team[i].Hit = PC.ShotsHit;
			Team[i].Head = PC.ShotsHitHeadshot;
		}
	}
	bRunning = true;
	Drills++;
	StartedAt = WorldInfo.TimeSeconds;
	SetTimer( 0.1, true, 'Watch' );
	LogInternal( "Training: drill " $ DrillName() $ ", spawned " $ Targets.Length, 'CD' );
	Publish();
}

/* One zed Far units from the caller, towards Yaw: the middle first, then left and right in turn; nearer when a wall is in the way */
function KFPawn_Monster PlaceZed( string Code, int Index, int Yaw, float Far )
{
	local class<KFPawn_Monster> C;
	local KFPawn_Monster Z;
	local vector Eye, Dir, Goal, HitL, HitN, Extent;
	local rotator R;
	local float Dist;
	local int Try, Slot;

	C = ZedClass( Code );
	if ( C == None )
	{
		return None;
	}
	Extent.X = C.default.CylinderComponent.CollisionRadius;
	Extent.Y = Extent.X;
	Extent.Z = 10;
	Eye = bFixedEye ? FixedEye : Caller.Pawn.Location;
	for ( Try = 0; Try < 24; Try++ )
	{
		Slot = Index + Try;
		R.Yaw = Yaw + ( ( Slot + 1 ) / 2 ) * ( Slot % 2 == 0 ? 2000 : -2000 );
		Dir = vector( R );
		Goal = Eye + Dir * Far;
		if ( Trace( HitL, HitN, Goal, Eye, false, Extent ) != None )
		{
			Goal = HitL - Dir * 20.0;
		}
		Dist = VSize2D( Goal - Eye );
		if ( Dist < ( bFixedEye ? Far * 0.8 : 250.0 ) )
		{
			continue;
		}
		R.Yaw += 32768;
		Z = SpawnAt( Code, Goal, R );
		if ( Z != None )
		{
			return Z;
		}
	}
	return None;
}

/* On the map's own place for it, None when that is missing or taken */
function KFPawn_Monster PlaceInArea( string Code, int Index )
{
	local Actor Spot;

	Spot = Areas.ZedSpot( class'CD_TrainArea'.static.Base( Loop.Area ), Meters, Index );
	return Spot != None ? SpawnAt( Code, Spot.Location, Spot.Rotation ) : None;
}

/* On the floor under Goal: not in a hole, not on a ledge far below */
function KFPawn_Monster SpawnAt( string Code, vector Goal, rotator R )
{
	local class<KFPawn_Monster> C;
	local vector Floor, HitN;
	local KFPawn P;
	local KFAIController AI;

	C = ZedClass( Code );
	if ( C == None || Trace( Floor, HitN, Goal - vect(0,0,500), Goal, false ) == None )
	{
		return None;
	}
	Goal.Z = Floor.Z + C.default.CylinderComponent.CollisionHeight + 5.0;
	P = Game.LocatedSpawn( Code, C, Goal, R, Caller );
	if ( P == None )
	{
		return None;
	}
	if ( P.Controller == None )
	{
		P.SpawnDefaultController();
	}
	AI = KFAIController( P.Controller );
	if ( AI != None )
	{
		AI.SetTeam( 1 );
	}
	return KFPawn_Monster( P );
}

function int AliveCount()
{
	local int i, N;

	for ( i = 0; i < Targets.Length; i++ )
	{
		if ( Targets[i] != None && !Targets[i].bDeleteMe && Targets[i].IsAliveAndWell() )
		{
			N++;
		}
	}
	return N;
}

function Watch()
{
	if ( bRunning && AliveCount() == 0 )
	{
		Cleared();
	}
}

function Cleared()
{
	local float Secs;
	local int i;
	local string Key, S, Head;

	Secs = WorldInfo.TimeSeconds - StartedAt;
	Head = "<local>CD_Module_Training.FirstClearMsg|" $ DrillName() $ "|" $ Num( Secs ) $ "</local>";
	if ( Scene != None )
	{
		Head = "<local>CD_Module_Training.SceneClearMsg|" $ DrillName() $ "|" $ Num( Secs ) $ "|" $ Scene.Before $ "</local>";
		Key = DrillName() $ "/" $ Targets.Length $ "/" $ Team.Length;  // the same zeds and team size
		i = Bests.Find( 'Key', Key );
		if ( i == INDEX_NONE )
		{
			i = Bests.Length;
			Bests.Add( 1 );
			Bests[i].Key = Key;
			Bests[i].Secs = Secs;
		}
		else if ( Secs < Bests[i].Secs )
		{
			S = " <local>CD_Module_Training.NewBestMsg</local>";
			Bests[i].Secs = Secs;
		}
	}
	Clears++;
	bRunning = false;
	Score( "pass" );
	for ( i = 0; i < Team.Length; i++ )
	{
		if ( Team[i].PC != None )
		{
			Report( i, Head $ S );
		}
	}
	LogInternal( "Training: drill " $ DrillName() $ " cleared in " $ Num( Secs ) $ " s", 'CD' );
	EndDrill();
}

/* A player would have died: everyone is healed and the drill is over */
function Failed()
{
	local string S;
	local int i;

	S = "<local>CD_Module_Training.DownMsg|" $ DrillName() $ "|" $ Num( WorldInfo.TimeSeconds - StartedAt ) $ "|" $ AliveCount() $ "</local>";
	if ( Scene != None )
	{
		S = "<local>CD_Module_Training.SceneDownMsg|" $ DrillName() $ "|" $ Num( WorldInfo.TimeSeconds - StartedAt ) $ "|" $ AliveCount() $ "|" $ Scene.Before $ "</local>";
	}
	bRunning = false;
	Score( "down" );
	for ( i = 0; i < Team.Length; i++ )
	{
		if ( Team[i].PC != None )
		{
			Report( i, S );
			Heal( Team[i].PC );
		}
	}
	LogInternal( "Training: drill " $ DrillName() $ " failed, " $ AliveCount() $ " left", 'CD' );
	// not inside the damage call that is still running
	SetTimer( 0.05, false, 'EndDrill' );
}

/* The loop's time limit: the zeds go, and the run counts as not passed */
function RanOut()
{
	local int i;

	bRunning = false;
	Score( "time" );
	for ( i = 0; i < Team.Length; i++ )
	{
		if ( Team[i].PC != None )
		{
			Report( i, "<local>CD_TrainLoop.TimeMsg|" $ DrillName() $ "|" $ Num( WorldInfo.TimeSeconds - StartedAt ) $ "|" $ AliveCount() $ "</local>" );
		}
	}
	LogInternal( "Training: drill " $ DrillName() $ " out of time, " $ AliveCount() $ " left", 'CD' );
	EndDrill();
}

/* Before the report: the loop's scores are in it */
function Score( string Result )
{
	if ( Loop != None && Scene == None )
	{
		Loop.RepEnded( Result );
	}
}

/* The result and this player's own numbers, in the chat and in the window */
function Report( int i, string Head )
{
	local int Fired, Hit, HeadHits;
	local string S;

	Fired = Team[i].PC.ShotsFired - Team[i].Fired;
	Hit = Team[i].PC.ShotsHit - Team[i].Hit;
	HeadHits = Team[i].PC.ShotsHitHeadshot - Team[i].Head;
	S = Head;
	if ( Loop != None && Scene == None && Loop.TextFor( Team[i].PC ) != "" )
	{
		S $= "\n" $ Loop.TextFor( Team[i].PC );
	}
	S $= "\n<local>CD_Module_Training.OwnMsg|" $ Team[i].Hurt $ "|" $ Pct( Hit, Fired ) $ "|" $ Pct( HeadHits, Hit ) $ "</local>";
	Team[i].PC.LocalizedClientMessage( S );
	Team[i].PC.TrainLast = S;
	SendState( Team[i].PC );
}

/* Ends the drill, if any, and removes its zeds without a kill */
function EndDrill()
{
	local int i;

	ClearTimer( 'SpawnDrill' );
	ClearTimer( 'Watch' );
	ClearTimer( 'EndDrill' );
	bRunning = false;
	for ( i = 0; i < Targets.Length; i++ )
	{
		if ( Targets[i] != None && !Targets[i].bDeleteMe && Targets[i].IsAliveAndWell() )
		{
			Targets[i].Died( None, None, Targets[i].Location );
		}
	}
	Targets.Length = 0;
	if ( Areas != None )
	{
		Areas.Release();
	}
	GiveBackAll( false );
	Team.Length = 0;
	Publish();
}

/* ---------------------------------------------------------------- rules */

function PlayerHurt( Pawn P, int Amount )
{
	local int i;

	if ( !bRunning )
	{
		return;
	}
	i = Team.Find( 'PC', CD_PlayerController( P.Controller ) );
	if ( i != INDEX_NONE )
	{
		Team[i].Hurt += Amount;
	}
}

function bool HurtsInTrader()
{
	return bRunning;
}

/* No one dies in the practice trader time: the match would be over */
function bool SavesPlayer( Pawn P, class<DamageType> DamageType )
{
	local NavigationPoint Start;

	if ( bRestoredAll || KFPawn_Human( P ) == None )
	{
		return false;
	}
	P.Health = P.HealthMax;
	// fell out of the map: back to a start point, or it would fall on
	if ( DamageType == WorldInfo.KillZDamageType || P.Location.Z < WorldInfo.KillZ )
	{
		Start = P.Controller != None ? Game.FindPlayerStart( P.Controller ) : None;
		if ( Start == None || !P.SetLocation( Start.Location ) )
		{
			return false;
		}
		P.Velocity = vect(0,0,0);
	}
	if ( bRunning )
	{
		Failed();
	}
	return true;
}

/* ---------------------------------------------------------------- aids */

function Heal( CD_PlayerController PC )
{
	if ( PC.Pawn != None && PC.Pawn.IsAliveAndWell() )
	{
		PC.Pawn.Health = PC.Pawn.HealthMax;
		if ( KFPawn_Human( PC.Pawn ) != None )
		{
			KFPawn_Human( PC.Pawn ).GiveMaxArmor();
		}
	}
}

/* Spare ammo and grenades; magazines are left alone, so reloads stay part of the practice */
function Refill( CD_PlayerController PC )
{
	local KFWeapon W;

	if ( PC == None || PC.Pawn == None || PC.Pawn.InvManager == None )
	{
		return;
	}
	foreach PC.Pawn.InvManager.InventoryActors( class'KFWeapon', W )
	{
		W.AddAmmo( W.GetMaxAmmoAmount( 0 ) );
		W.AddSecondaryAmmo( W.GetMaxAmmoAmount( 1 ) );
	}
	// a course lends no grenades
	if ( KFInventoryManager( PC.Pawn.InvManager ) != None && !InCourse( PC ) )
	{
		KFInventoryManager( PC.Pawn.InvManager ).AddGrenades( 100 );
	}
}

function SendState( CD_PlayerController PC, optional bool bOpen )
{
	local array<CD_WipeScene> L;
	local string S;
	local int i;

	if ( bOpen )
	{
		class'CD_WipeScene'.static.Load( L );
		for ( i = 0; i < L.Length; i++ )
		{
			S $= ( i > 0 ? "|" : "" ) $ Left( SceneLabel( L[i] ), 60 );
		}
		PC.ClientTrainScenes( S );
		PC.ClientTrainAreas( Areas != None ? Areas.ListText() : "" );
	}
	if ( Loop != None )
	{
		if ( bOpen )
		{
			Loop.SendCourses( PC );
		}
		PC.ClientTrainProgress( Loop.ProgressOf( PC ) );
	}
	PC.ClientTrainState( bOpen, PC.bGodMode, AmmoUsers.Find( PC ) != INDEX_NONE, Game.WaveMax - 1, PC.TrainLast );
}

static function string Num( float F )
{
	return class'CD_DifficultyController'.static.Fmt( F, 1 );
}

/* "45%", "-" when there was nothing to count (melee, no shot) */
static function string Pct( int Part, int Whole )
{
	return Whole <= 0 ? "-" : Min( 100, Round( 100.0 * Part / Whole ) ) $ "%";
}

/* What the loop adds to the HUD; a trial adds its own (CD_Module_Cert) */
function AddHUDInfo( out TrainHUDInfo Info )
{
	if ( Loop != None )
	{
		Loop.AddHUDInfo( Info );
	}
}

/* What the HUD shows (CD_GFxHudWrapper.DrawTraining) */
function Publish()
{
	local CD_GameReplicationInfo CDGRI;
	local CD_GameReplicationInfo.TrainHUDInfo Info;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI == None )
	{
		return;
	}
	Info.bOn = !bRestoredAll;
	if ( bRunning )
	{
		Info.Total = byte( Targets.Length );
		Info.Alive = byte( AliveCount() );
		Info.Secs = int( WorldInfo.TimeSeconds - StartedAt );
		Info.What = DrillName();
	}
	AddHUDInfo( Info );
	if ( Info != CDGRI.TrainInfo )
	{
		CDGRI.TrainInfo = Info;
	}
}

function RestoreAll()
{
	local CD_PlayerController PC;

	if ( bRestoredAll )
	{
		return;
	}
	StopLoop();
	if ( Loop != None )
	{
		Loop.Destroy();
		Loop = None;
	}
	EndDrill();
	GiveBackAll( true );
	ClearTimer( 'Tick1' );
	AmmoUsers.Length = 0;
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		PC.bGodMode = false;
	}
	super.RestoreAll();
	Publish();
}

function string StatusText()
{
	return "drills " $ Drills $ ", cleared " $ Clears;
}
