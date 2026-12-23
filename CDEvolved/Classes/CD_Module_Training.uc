//=============================================================================
// Training: Free Practice (#68, docs/ARCHITECTURE.md 9), on the ordinary maps.
//
// The match opens in trader time and stays there (the countdown is paused), so
// players buy what they want to practice with. From the window (!cdtrain) or
// the chat they call zeds: which ones, how many and how far away. A drill is
// timed from the spawn to the last kill; everyone sees their own damage taken,
// accuracy and headshots, and the time against the best of the same drill in
// this match. A player who would die is healed instead and the drill ends.
// A wave of the cycle can be practiced from here too (the practice mode, #29).
//
// Never ranked: the family is Training, and the match is marked as practice.
//=============================================================================
class CD_Module_Training extends CD_Module;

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
	var int Hurt;              // damage taken since
};

var array<DrillBest> Bests;
var array<DrillPlayer> Team;
var array<KFPawn_Monster> Targets;
var array<CD_PlayerController> AmmoUsers;

var array<string> Kinds;   // the drill, also after it ended (again)
var int Count, Meters;
var CD_PlayerController Caller;
var bool bRunning;         // zeds are out
var bool bHeld;            // the countdown of this trader time was paused once
var float StartedAt;
var int Drills, Clears;

function ModuleStarted()
{
	Game.bUsedPractice = true;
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

	AmmoUsers.RemoveItem( CD_PlayerController(C) );
	i = Team.Find( 'PC', CD_PlayerController(C) );
	if ( i != INDEX_NONE )
	{
		Team.Remove( i, 1 );
	}
	if ( Caller == C )
	{
		Caller = None;
	}
}

function Tick1()
{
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
	for ( i = 0; i < AmmoUsers.Length; i++ )
	{
		Refill( AmmoUsers[i] );
	}
	Publish();
}

/* ---------------------------------------------------------------- the commands (chat !cdtrain and the window) */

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
		SendState( PC, true );
		return "";
	}
	switch ( Locs( P[0] ) )
	{
		case "stop":
			EndDrill();
			return "<local>CD_Module_Training.StoppedMsg</local>";
		case "again":
			if ( Kinds.Length == 0 )
			{
				return "<local>CD_Module_Training.UsageMsg</local>";
			}
			return Prepare( PC );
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
			return "<local>CD_Module_Training.HealedMsg</local>";
		case "dosh":
			if ( PC.PlayerReplicationInfo.Score < 10000 )
			{
				PC.PlayerReplicationInfo.Score = 10000;
				PC.PlayerReplicationInfo.bForceNetUpdate = true;
			}
			return "<local>CD_Module_Training.DoshMsg</local>";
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
		EndDrill();
		Game.SkipTrader( 1 );
	}
	return S;
}

/* !cdtrain <zeds> [count] [meters], e.g. sc+fp 4 15 */
function string NewDrill( CD_PlayerController PC, array<string> P )
{
	local array<string> K;
	local class<KFPawn_Monster> C;
	local int i;

	ParseStringIntoArray( Caps( P[0] ), K, "+", true );
	if ( K.Length == 0 || K.Length > MAX_KINDS )
	{
		return "<local>CD_Module_Training.UsageMsg</local>";
	}
	for ( i = 0; i < K.Length; i++ )
	{
		C = ZedClass( K[i] );
		// a boss ends the match when it dies: Boss Rush has them
		if ( C == None || class<KFPawn_MonsterBoss>(C) != None )
		{
			return "<local>CD_Module_Training.UsageMsg</local>";
		}
	}
	Kinds = K;
	Count = Clamp( P.Length > 1 ? int( P[1] ) : K.Length, 1, MAX_ZEDS );
	Meters = Clamp( P.Length > 2 ? int( P[2] ) : 10, 3, 40 );
	return Prepare( PC );
}

static function class<KFPawn_Monster> ZedClass( string Code )
{
	return class<KFPawn_Monster>( class'CD_ZedNameUtils'.static.GetZedClassFromName( Code, false, false ) );
}

/* "SC+FP x4, 15m" */
function string DrillName()
{
	local string S;

	JoinArray( Kinds, S, "+" );
	return S $ " x" $ Count $ ", " $ Meters $ "m";
}

/* ---------------------------------------------------------------- the drill */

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
	for ( i = 0; i < Count; i++ )
	{
		Z = PlaceZed( Kinds[i % Kinds.Length], i );
		if ( Z != None )
		{
			Targets.AddItem( Z );
		}
	}
	if ( Targets.Length == 0 )
	{
		Caller.LocalizedClientMessage( "<local>CD_Module_Training.NoRoomMsg</local>" );
		return;
	}
	if ( Targets.Length < Count )
	{
		Caller.LocalizedClientMessage( "<local>CD_Module_Training.LessRoomMsg|" $ Targets.Length $ "|" $ Count $ "</local>" );
	}
	Team.Length = 0;
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC.Pawn != None && PC.Pawn.IsAliveAndWell() && KFPawn_Human( PC.Pawn ) != None )
		{
			i = Team.Length;
			Team.Add( 1 );
			Team[i].PC = PC;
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

/* One zed in front of the caller: the middle first, then left and right in turn; nearer when a wall is in the way */
function KFPawn_Monster PlaceZed( string Code, int Index )
{
	local class<KFPawn_Monster> C;
	local vector Eye, Dir, Goal, HitL, HitN, Floor, Extent;
	local rotator R;
	local float H, Dist;
	local KFPawn P;
	local KFAIController AI;
	local int Try, Slot;

	C = ZedClass( Code );
	if ( C == None )
	{
		return None;
	}
	H = C.default.CylinderComponent.CollisionHeight;
	Extent.X = C.default.CylinderComponent.CollisionRadius;
	Extent.Y = Extent.X;
	Extent.Z = 10;
	Eye = Caller.Pawn.Location;
	for ( Try = 0; Try < 24; Try++ )
	{
		Slot = Index + Try;
		R.Yaw = Caller.Rotation.Yaw + ( ( Slot + 1 ) / 2 ) * ( Slot % 2 == 0 ? 2000 : -2000 );
		Dir = vector( R );
		Goal = Eye + Dir * ( Meters * 100.0 );
		if ( Trace( HitL, HitN, Goal, Eye, false, Extent ) != None )
		{
			Goal = HitL - Dir * 20.0;
		}
		Dist = VSize2D( Goal - Eye );
		if ( Dist < 250.0 )
		{
			continue;
		}
		// the floor under it: not a hole, not a ledge far below
		if ( Trace( Floor, HitN, Goal - vect(0,0,500), Goal, false ) == None )
		{
			continue;
		}
		Goal.Z = Floor.Z + H + 5.0;
		R.Yaw += 32768;
		P = Game.LocatedSpawn( Code, C, Goal, R, Caller );
		if ( P == None )
		{
			continue;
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
	return None;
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
	local float Secs, Best;
	local bool bNew;
	local int i;
	local string Key, S, Head;

	Secs = WorldInfo.TimeSeconds - StartedAt;
	Key = DrillName() $ "/" $ Targets.Length $ "/" $ Team.Length;  // the same zeds and team size
	i = Bests.Find( 'Key', Key );
	bNew = i == INDEX_NONE || Secs < Bests[i].Secs;
	Best = i == INDEX_NONE ? Secs : Bests[i].Secs;
	Head = "<local>CD_Module_Training.ClearMsg|" $ DrillName() $ "|" $ Num( Secs ) $ "|" $ Num( Best ) $ "</local>";
	if ( i == INDEX_NONE )
	{
		Head = "<local>CD_Module_Training.FirstClearMsg|" $ DrillName() $ "|" $ Num( Secs ) $ "</local>";
		i = Bests.Length;
		Bests.Add( 1 );
		Bests[i].Key = Key;
	}
	else if ( bNew )
	{
		S = " <local>CD_Module_Training.NewBestMsg</local>";
	}
	if ( bNew )
	{
		Bests[i].Secs = Secs;
	}
	Clears++;
	bRunning = false;
	for ( i = 0; i < Team.Length; i++ )
	{
		if ( Team[i].PC != None )
		{
			Report( i, Head $ S );
		}
	}
	LogInternal( "Training: drill " $ DrillName() $ " cleared in " $ Num( Secs ) $ " s, best before " $ Num( Best ), 'CD' );
	EndDrill();
}

/* A player would have died: everyone is healed and the drill is over */
function Failed()
{
	local string S;
	local int i;

	S = "<local>CD_Module_Training.DownMsg|" $ DrillName() $ "|" $ Num( WorldInfo.TimeSeconds - StartedAt ) $ "|" $ AliveCount() $ "</local>";
	bRunning = false;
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

/* The result and this player's own numbers, in the chat and in the window */
function Report( int i, string Head )
{
	local int Fired, Hit, HeadHits;
	local string S;

	Fired = Team[i].PC.ShotsFired - Team[i].Fired;
	Hit = Team[i].PC.ShotsHit - Team[i].Hit;
	HeadHits = Team[i].PC.ShotsHitHeadshot - Team[i].Head;
	S = Head $ "\n<local>CD_Module_Training.OwnMsg|" $ Team[i].Hurt $ "|" $ Pct( Hit, Fired ) $ "|" $ Pct( HeadHits, Hit ) $ "</local>";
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
	Team.Length = 0;
	Publish();
}

/* ---------------------------------------------------------------- rules */

function ModifyDamage( out int Damage, Pawn Injured, Controller InstigatedBy, class<DamageType> DamageType, TraceHitInfo HitInfo )
{
	local int i;

	if ( !bRunning || Injured == None || Damage <= 0 || KFPawn_Human( Injured ) == None )
	{
		return;
	}
	i = Team.Find( 'PC', CD_PlayerController( Injured.Controller ) );
	if ( i != INDEX_NONE )
	{
		Team[i].Hurt += Damage;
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
	if ( KFInventoryManager( PC.Pawn.InvManager ) != None )
	{
		KFInventoryManager( PC.Pawn.InvManager ).AddGrenades( 100 );
	}
}

function SendState( CD_PlayerController PC, optional bool bOpen )
{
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
	EndDrill();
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
