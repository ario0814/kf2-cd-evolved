//=============================================================================
// Labs Chaos, ruleset 1 (#66, docs/LABS-RULES.md 5). The MVP:
// - No event in wave 1 or the boss wave; at most one event in any other wave.
// - An event is announced WarnSeconds before it starts, then runs for its own
//   time. Only one runs at a time.
// - The 3 events are drawn from a shuffled bag, so each comes once before any
//   comes again; one that cannot run now waits in the bag.
//   invasion: large zeds go to the front of the spawn queue. They take the
//             place of the wave's last zeds; the wave's total does not change.
//   speed:    every zed, also those that spawn meanwhile, moves 20% faster.
//   bounty:   one living zed is marked; killing it in time pays every living
//             player once.
// - The draws come from the match's own seed (written to the log).
// Whatever ends the wave ends the event and puts the zeds' speed back.
//=============================================================================
class CD_Module_Chaos extends CD_Module;

const EV_NONE = 0;
const EV_INVASION = 1;
const EV_SPEED = 2;
const EV_BOUNTY = 3;

const ST_IDLE = 0;
const ST_WAIT = 1;     // this wave's event is still to come
const ST_WARN = 2;
const ST_ACTIVE = 3;

var int WarnSeconds, FirstDelayMin, FirstDelayRange, MinZedsLeft;
var int EventSeconds[4];
var float SpeedMult;
var int BountyDosh;

var int Seed, Rng;
var array<int> Bag;
var int Phase, Kind, Secs;

var array<KFPawn_Monster> Fast;    // zeds with the speed event's modifier
var KFPawn_Monster Target;         // the bounty
var int EventsRun;

function ModuleStarted()
{
	Seed = 1 + Rand( 999999 );
	Rng = Seed;
	LogInternal( "Chaos: seed " $ Seed, 'CD' );
	SetTimer( 1.0, true, nameof(Tick1) );
}

/* 0 to N-1 from the match's seed */
function int Roll( int N )
{
	Rng = ( Rng * 1103 + 12345 ) % 1000003;
	if ( Rng < 0 )
	{
		Rng += 1000003;
	}
	return N > 0 ? Rng % N : 0;
}

/* ---------------------------------------------------------------- the wave's event */

function WaveStarted( int Wave )
{
	EndEvent( "" );
	if ( Wave >= 2 && !Game.MyKFGRI.IsBossWave() )
	{
		Phase = ST_WAIT;
		Secs = FirstDelayMin + Roll( FirstDelayRange + 1 );
	}
}

function RestoreWave()
{
	EndEvent( "" );
}

function Tick1()
{
	if ( Phase == ST_IDLE )
	{
		return;
	}
	if ( !Game.MyKFGRI.bWaveIsActive )
	{
		EndEvent( "" );   // the wave is over (also while a retry vote is open)
		return;
	}
	Secs--;
	switch ( Phase )
	{
		case ST_WAIT:
			if ( Secs <= 0 )
			{
				Kind = Draw();
				if ( Kind == EV_NONE )
				{
					EndEvent( "" );   // nothing fits any more: no event this wave
					return;
				}
				Phase = ST_WARN;
				Secs = WarnSeconds;
				Game.BroadcastLocalizedEcho( "<local>CD_Module_Chaos.WarnMsg|@Name_" $ Kind $ "|" $ WarnSeconds $ "</local>" );
			}
			break;
		case ST_WARN:
			if ( Secs <= 0 )
			{
				StartEvent();
			}
			break;
		case ST_ACTIVE:
			if ( Kind == EV_BOUNTY && ( Target == None || Target.bDeleteMe || !Target.IsAliveAndWell() ) )
			{
				EndEvent( "BountyLostMsg" );   // gone without a player's kill
				return;
			}
			if ( Secs <= 0 )
			{
				EndEvent( Kind == EV_BOUNTY ? "BountyLostMsg" : "EndMsg" );
				return;
			}
			break;
	}
	Publish();
}

/* The next event of the bag that can run now (EV_NONE: none) */
function int Draw()
{
	local int i, k, E;

	if ( Bag.Length == 0 )
	{
		Bag.AddItem( EV_INVASION );
		Bag.AddItem( EV_SPEED );
		Bag.AddItem( EV_BOUNTY );
		for ( i = Bag.Length - 1; i > 0; i-- )
		{
			k = Roll( i + 1 );
			E = Bag[i];
			Bag[i] = Bag[k];
			Bag[k] = E;
		}
	}
	for ( i = 0; i < Bag.Length; i++ )
	{
		E = Bag[i];
		if ( CanRun( E ) )
		{
			Bag.Remove( i, 1 );
			return E;
		}
	}
	return EV_NONE;
}

function int LeftToSpawn()
{
	return Game.SpawnManager == None ? 0 : Max( 0, Game.SpawnManager.WaveTotalAI - Game.NumAISpawnsQueued );
}

function bool CanRun( int E )
{
	if ( Game.MyKFGRI.AIRemaining < MinZedsLeft )
	{
		return false;
	}
	return E != EV_INVASION || LeftToSpawn() >= LargeCount();
}

function StartEvent()
{
	local bool bOK;

	Phase = ST_ACTIVE;
	Secs = EventSeconds[Kind];
	switch ( Kind )
	{
		case EV_INVASION: bOK = StartInvasion(); break;
		case EV_SPEED:    bOK = StartSpeed(); break;
		case EV_BOUNTY:   bOK = StartBounty(); break;
	}
	if ( !bOK )
	{
		LogInternal( "Chaos: wave " $ Game.WaveNum $ " event " $ Kind $ " could not start", 'CD' );
		EndEvent( "" );
		return;
	}
	EventsRun++;
	LogInternal( "Chaos: wave " $ Game.WaveNum $ " event " $ Kind $ " started, " $ Secs $ " s", 'CD' );
	Game.BroadcastLocalizedEcho( "<local>CD_Module_Chaos.StartMsg|@Name_" $ Kind $ "|@Effect_" $ Kind $ "</local>" );
}

/* Ends what runs, puts everything back; MsgKey: a [CD_Module_Chaos] line for the chat, "" for none */
function EndEvent( string MsgKey )
{
	local int i;

	for ( i = 0; i < Fast.Length; i++ )
	{
		if ( Fast[i] != None && !Fast[i].bDeleteMe && Fast[i].Health > 0 )
		{
			SetSpeed( Fast[i], 1.f / SpeedMult );
		}
	}
	Fast.Length = 0;
	Target = None;
	if ( Phase == ST_ACTIVE )
	{
		LogInternal( "Chaos: event " $ Kind $ " ended " $ MsgKey, 'CD' );
	}
	if ( MsgKey != "" )
	{
		Game.BroadcastLocalizedEcho( "<local>CD_Module_Chaos." $ MsgKey $ "|@Name_" $ Kind $ "</local>" );
	}
	Phase = ST_IDLE;
	Kind = EV_NONE;
	Secs = 0;
	Publish();
}

/* What the HUD shows (CD_GFxHudWrapper.DrawChaos) */
function Publish()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI == None )
	{
		return;
	}
	CDGRI.ChaosInfo.Phase = byte( Phase < ST_WARN ? 0 : Phase - 1 );
	CDGRI.ChaosInfo.Kind = byte( Phase < ST_WARN ? 0 : Kind );
	CDGRI.ChaosInfo.Secs = byte( Phase < ST_WARN ? 0 : Clamp( Secs, 0, 255 ) );
	CDGRI.ChaosInfo.Target = Target;
}

/* ---------------------------------------------------------------- invasion */

/* 2 large zeds alone, 1 more for every 2 players, at most 5 */
function int LargeCount()
{
	return Clamp( 2 + Game.GetLivingPlayerCount() / 2, 2, 5 );
}

/* Scrakes and mini fleshpounds; fleshpounds join in the second half of the match */
function bool StartInvasion()
{
	local int i, n;
	local class<KFPawn_Monster> C;

	n = Min( LargeCount(), LeftToSpawn() );
	for ( i = 0; i < n; i++ )
	{
		if ( i % 2 == 0 )
		{
			C = class'KFGameContent.KFPawn_ZedScrake';
		}
		else if ( Game.WaveNum * 2 > Game.WaveMax )
		{
			C = class'KFGameContent.KFPawn_ZedFleshpound';
		}
		else
		{
			C = class'KFGameContent.KFPawn_ZedFleshpoundMini';
		}
		Game.SpawnManager.LeftoverSpawnSquad.InsertItem( 0, C );
	}
	return n > 0;
}

/* ---------------------------------------------------------------- speed */

/* Through the modifier the game computes the speed from, so its own changes keep working */
function SetSpeed( KFPawn_Monster P, float Mult )
{
	P.InitialGroundSpeedModifier *= Mult;
	P.AdjustMovementSpeed( Game.GameConductor != None ? Game.GameConductor.CurrentAIMovementSpeedMod : 1.f );
}

function bool StartSpeed()
{
	local KFPawn_Monster P;

	foreach WorldInfo.AllPawns( class'KFPawn_Monster', P )
	{
		if ( P.IsAliveAndWell() )
		{
			SetSpeed( P, SpeedMult );
			Fast.AddItem( P );
		}
	}
	return true;
}

function ZedSpawned( KFPawn_Monster P )
{
	if ( Phase == ST_ACTIVE && Kind == EV_SPEED && Fast.Find( P ) == INDEX_NONE )
	{
		P.GroundSpeed *= SpeedMult;
		P.SprintSpeed *= SpeedMult;
		SetSpeed( P, SpeedMult );
		Fast.AddItem( P );
	}
}

/* ---------------------------------------------------------------- bounty */

/* The toughest living zed; the seed decides between equals */
function bool StartBounty()
{
	local KFPawn_Monster P;
	local int Best, Same;

	Target = None;
	foreach WorldInfo.AllPawns( class'KFPawn_Monster', P )
	{
		if ( !P.IsAliveAndWell() || P.IsABoss() )
		{
			continue;
		}
		if ( P.HealthMax > Best )
		{
			Best = P.HealthMax;
			Same = 1;
			Target = P;
		}
		else if ( P.HealthMax == Best )
		{
			Same++;
			if ( Roll( Same ) == 0 )
			{
				Target = P;
			}
		}
	}
	return Target != None;
}

function ZedKilled( Controller Killer, KFPawn_Monster P )
{
	local CD_PlayerController PC;

	if ( Phase != ST_ACTIVE || Kind != EV_BOUNTY || P != Target || PlayerController(Killer) == None )
	{
		return;
	}
	Target = None;
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC.Pawn != None && PC.Pawn.IsAliveAndWell() && KFPlayerReplicationInfo( PC.PlayerReplicationInfo ) != None )
		{
			KFPlayerReplicationInfo( PC.PlayerReplicationInfo ).AddDosh( BountyDosh, true );
		}
	}
	Game.BroadcastLocalizedEcho( "<local>CD_Module_Chaos.BountyPaidMsg|" $ Repl( Killer.PlayerReplicationInfo.PlayerName, "|", "" ) $ "|" $ BountyDosh $ "</local>" );
	EndEvent( "" );
}

function RestoreAll()
{
	if ( !bRestoredAll )
	{
		ClearTimer( nameof(Tick1) );
	}
	super.RestoreAll();
}

function string StatusText()
{
	return "seed " $ Seed $ ", events " $ EventsRun;
}

defaultproperties
{
	WarnSeconds=8
	FirstDelayMin=15
	FirstDelayRange=15
	MinZedsLeft=8
	EventSeconds(1)=25
	EventSeconds(2)=25
	EventSeconds(3)=30
	SpeedMult=1.2
	BountyDosh=150
}
