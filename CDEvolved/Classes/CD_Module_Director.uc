//=============================================================================
// Labs Director, ruleset 1 (#73, docs/LABS-RULES.md 4): the pace inside a
// wave. Only the spawn interval changes (CD_Survival.SpawnPace, 0.8 to 1.3
// times the server's); the wave's zeds, their order, MaxMonsters and their
// health and damage stay as they are.
//
//   Prepare 20-30 s x1.2 > Build-up 30-60 s x1.0 > Peak 20-40 s x0.8
//   > Recovery 15-30 s x1.3 > Build-up ...
//
// Every 5 seconds the team's room (0-100, high: they cope easily) is measured
// and smoothed. Between a state's shortest and longest time it decides when
// the next state comes: from 70 the harder one comes early, under 40 the rest
// comes early, and a team under 40 at the end of Build-up rests instead of
// going into the Peak. Difficulty mode: Standard, never with Adaptive or
// Progressive. No Director in the boss wave.
//=============================================================================
class CD_Module_Director extends CD_Module;

const ST_NONE = 0;
const ST_PREPARE = 1;
const ST_BUILD = 2;
const ST_PEAK = 3;
const ST_REST = 4;

const AXES = 6;
const STEP = 5;           // seconds between two decisions

var float Pace[5];
var int MinSecs[5], MaxSecs[5];
var float Weight[6];      // health, ammo, players alive, zeds alive, large zeds, damage taken
var float HighRoom, LowRoom, Smooth;

var int Phase, Secs;
var float Room;           // smoothed, -1: not measured yet in this wave
var int Hurt;             // health and armor the team lost since the last decision
var int StateSecs[5], Changes, PlayersAtStart;

function ModuleStarted()
{
	Game.ForcedDifficultyMode = "classic";
	SetTimer( 1.0, true, nameof(Tick1) );
}

function WaveStarted( int Wave )
{
	local int i;

	if ( Wave == 1 )
	{
		Game.BroadcastLocalizedEcho( "<local>CD_Module_Director.RulesMsg</local>" );
	}
	for ( i = 0; i < 5; i++ )
	{
		StateSecs[i] = 0;
	}
	Changes = 0;
	Hurt = 0;
	Room = -1.f;
	PlayersAtStart = Game.GetLivingPlayerCount();
	if ( Game.MyKFGRI.IsBossWave() )
	{
		EndPacing();
		return;
	}
	Enter( ST_PREPARE, "wave start" );
}

/* The wave is over, however it ended (also while a retry vote is open) */
function EndPacing()
{
	if ( Phase != ST_NONE )
	{
		LogInternal( "Director: wave " $ Game.WaveNum $ " over, seconds prepare " $ StateSecs[ST_PREPARE] $ " build-up " $ StateSecs[ST_BUILD]
			$ " peak " $ StateSecs[ST_PEAK] $ " recovery " $ StateSecs[ST_REST] $ ", changes " $ Changes, 'CD' );
	}
	Phase = ST_NONE;
	Game.SetSpawnPace( 1.f );
	Publish();
}

function RestoreWave()
{
	EndPacing();
}

function Enter( int NewPhase, string Why )
{
	if ( Phase != ST_NONE )
	{
		Changes++;
	}
	Phase = NewPhase;
	Secs = 0;
	Game.SetSpawnPace( Pace[Phase] );
	LogInternal( "Director: wave " $ Game.WaveNum $ " state " $ Phase $ " x" $ Pace[Phase] $ " (" $ Why $ "), room " $ Round( Room )
		$ ", zeds spawned " $ Game.NumAISpawnsQueued $ "/" $ Game.SpawnManager.WaveTotalAI, 'CD' );
	Publish();
}

function Tick1()
{
	if ( Phase == ST_NONE )
	{
		return;
	}
	if ( !Game.MyKFGRI.bWaveIsActive || Game.MyKFGRI.bMatchIsOver )
	{
		EndPacing();
		return;
	}
	Secs++;
	StateSecs[Phase]++;
	if ( Secs % STEP == 0 )
	{
		Measure();
		Decide();
		Publish();
	}
}

function Decide()
{
	local bool bLast;

	if ( Secs < MinSecs[Phase] )
	{
		return;
	}
	bLast = Secs >= MaxSecs[Phase];
	if ( Room < 0.f && !bLast )
	{
		return;   // nothing measured: the longest time decides
	}
	switch ( Phase )
	{
		case ST_PREPARE:
			if ( bLast || Room >= HighRoom )
			{
				Enter( ST_BUILD, bLast ? "time" : "room" );
			}
			break;
		case ST_BUILD:
			if ( Room >= HighRoom )
			{
				Enter( ST_PEAK, "room" );
			}
			else if ( bLast )
			{
				if ( Room >= 0.f && Room < LowRoom )
				{
					Enter( ST_REST, "weak" );
				}
				else
				{
					Enter( ST_PEAK, "time" );
				}
			}
			break;
		case ST_PEAK:
			if ( bLast || Room < LowRoom )
			{
				Enter( ST_REST, bLast ? "time" : "weak" );
			}
			break;
		case ST_REST:
			if ( bLast || Room >= HighRoom )
			{
				Enter( ST_BUILD, bLast ? "time" : "room" );
			}
			break;
	}
}

/* The team's room now, smoothed into Room. A measure that is not known is left out, never counted as 0 */
function Measure()
{
	local float Axis[6];
	local float HP, Ammo, Sum, W;
	local int i, Living, Alive, Large, MM;
	local KFPlayerController KFPC;
	local KFPawn_Human KFPH;
	local KFPawn_Monster M;

	for ( i = 0; i < AXES; i++ )
	{
		Axis[i] = -1.f;
	}
	foreach WorldInfo.AllControllers( class'KFPlayerController', KFPC )
	{
		KFPH = KFPawn_Human( KFPC.Pawn );
		if ( KFPH == None || !KFPH.IsAliveAndWell() || KFPH.InvManager == None )
		{
			continue;
		}
		Living++;
		HP += FClamp( float( KFPH.Health ) / Max( 1, KFPH.HealthMax ), 0.f, 1.f );
		Ammo += class'CD_DifficultyController'.static.AmmoShare( KFPH );
	}
	if ( Living == 0 )
	{
		return;
	}
	foreach WorldInfo.AllPawns( class'KFPawn_Monster', M )
	{
		if ( M.IsAliveAndWell() )
		{
			Alive++;
			if ( M.bLargeZed )
			{
				Large++;
			}
		}
	}
	MM = CD_SpawnManager( Game.SpawnManager ).GetMaxMonsters();

	Axis[0] = 100.f * HP / Living;
	Axis[1] = 100.f * Ammo / Living;
	if ( PlayersAtStart > 1 )
	{
		Axis[2] = 100.f * FClamp( float( Living ) / PlayersAtStart, 0.f, 1.f );
	}
	if ( MM > 0 )
	{
		// as the zed processing axis of CD_DifficultyController
		Axis[3] = 100.f * ( 1.f - FClamp( ( float( Alive ) / MM - 0.25f ) / 0.6f, 0.f, 1.f ) );
	}
	Axis[4] = 100.f * ( 1.f - FClamp( float( Large ) / ( 1.5f * Living ), 0.f, 1.f ) );
	Axis[5] = 100.f * ( 1.f - FClamp( float( Hurt ) / ( 30.f * Living ), 0.f, 1.f ) );
	Hurt = 0;

	for ( i = 0; i < AXES; i++ )
	{
		if ( Axis[i] >= 0.f )
		{
			Sum += Weight[i] * Axis[i];
			W += Weight[i];
		}
	}
	Room = Room < 0.f ? Sum / W : Lerp( Room, Sum / W, Smooth );
}

function PlayerHurt( Pawn P, int Amount )
{
	Hurt += Amount;
}

function Publish()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI != None )
	{
		CDGRI.ModeInfo.Kind = byte( Phase == ST_NONE ? 0 : 4 );
		CDGRI.ModeInfo.Left = byte( Phase );
		CDGRI.ModeInfo.Max = byte( Round( Pace[Phase] * 100.f ) );
		CDGRI.ModeInfo.Room = byte( Room < 0.f ? 255 : Clamp( Round( Room ), 0, 100 ) );
	}
}

function RestoreAll()
{
	if ( !bRestoredAll )
	{
		ClearTimer( nameof(Tick1) );
		EndPacing();
		super.RestoreAll();
	}
}

function string StatusText()
{
	return Phase == ST_NONE ? "idle" : "state " $ Phase $ ", interval x" $ Pace[Phase] $ ", room " $ Round( Room );
}

defaultproperties
{
	Pace(0)=1.0
	Pace(1)=1.2
	Pace(2)=1.0
	Pace(3)=0.8
	Pace(4)=1.3
	MinSecs(1)=20
	MinSecs(2)=30
	MinSecs(3)=20
	MinSecs(4)=15
	MaxSecs(1)=30
	MaxSecs(2)=60
	MaxSecs(3)=40
	MaxSecs(4)=30
	Weight(0)=25.0
	Weight(1)=20.0
	Weight(2)=20.0
	Weight(3)=15.0
	Weight(4)=15.0
	Weight(5)=5.0
	HighRoom=70.0
	LowRoom=40.0
	Smooth=0.4
	Room=-1.0
}
