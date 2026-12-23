//=============================================================================
// Labs Boss Rush, ruleset 1 (#67, docs/LABS-RULES.md 3). The MVP:
// - Every wave is a stage with one boss, in a fixed order; the match has as
//   many waves as stages. The bosses are the game's own, unchanged.
// - The match opens with trader time, so the starting Dosh can be spent.
// - Killing the boss clears the stage: the zeds left with it die too, every
//   player gets the stage reward once and the trader opens.
// - A wipe ends the match (no wave retry). Difficulty mode: Standard.
// The spawn cycle is not used. CD_Survival and CD_SpawnManager ask StageCount
// and StageBoss; CD_GameReplicationInfo.IsBossWave is true in every stage.
//=============================================================================
class CD_Module_BossRush extends CD_Module;

const STAGES = 5;

var int StartDosh, StageDosh;
var int PrepSeconds, TraderSeconds;
var int NoBossLimit;             // seconds without a living boss before it is spawned again

var array<string> Funded;        // Steam IDs that had the starting Dosh
var int LastPaid;                // the last stage whose reward was paid
var int Cleared;
var int FightSecs;               // wave time of all stages, without the traders
var int NoBossSecs;

function ModuleStarted()
{
	Game.ForcedDifficultyMode = "classic";
	SetTimer( 1.0, true, nameof(Tick1) );
}

/* The fixed order (stage 1 to STAGES); also used by the HUD */
static function class<KFPawn_Monster> BossOf( int Stage )
{
	switch ( Stage )
	{
		case 1: return class'KFGameContent.KFPawn_ZedBloatKing';
		case 2: return class'KFGameContent.KFPawn_ZedPatriarch';
		case 3: return class'KFGameContent.KFPawn_ZedHans';
		case 4: return class'KFGameContent.KFPawn_ZedFleshpoundKing';
		case 5: return class'KFGameContent.KFPawn_ZedMatriarch';
	}
	return None;
}

function int StageCount()
{
	return STAGES;
}

function class<KFPawn_Monster> StageBoss( int Wave )
{
	return BossOf( Wave );
}

function int PrepTraderSeconds()
{
	return PrepSeconds;
}

function bool AllowsRetry()
{
	return false;
}

/* ---------------------------------------------------------------- the stages */

function WaveStarted( int Wave )
{
	NoBossSecs = 0;
	Game.TimeBetweenWaves = TraderSeconds;
	LogInternal( "Boss Rush: stage " $ Wave $ " " $ BossOf( Wave ) $ " fight time " $ FightSecs, 'CD' );
	Publish();
}

function WaveEnded( int Wave, bool bCleared )
{
	local CD_PlayerController PC;

	if ( !bCleared )
	{
		return;
	}
	if ( Wave <= LastPaid )
	{
		LogInternal( "Boss Rush: stage " $ Wave $ " ended again", 'CD' ); // should not happen; never paid twice
		return;
	}
	LastPaid = Wave;
	Cleared++;
	LogInternal( "Boss Rush: stage " $ Wave $ " cleared, fight time " $ FightSecs, 'CD' );
	if ( Wave >= STAGES )
	{
		return;   // the match is won: nothing left to buy
	}
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC.PlayerReplicationInfo != None && !PC.PlayerReplicationInfo.bOnlySpectator && KFPlayerReplicationInfo( PC.PlayerReplicationInfo ) != None )
		{
			KFPlayerReplicationInfo( PC.PlayerReplicationInfo ).AddDosh( StageDosh, true );
		}
	}
	Game.BroadcastLocalizedEcho( "<local>CD_Module_BossRush.StageMsg|" $ Wave $ "|" $ STAGES $ "|" $ StageDosh $ "</local>" );
}

function TraderOpened()
{
	PreloadBoss( Game.WaveNum + 1 );
	Publish();
}

/* The clients load the next boss while the trader is open */
function PreloadBoss( int Stage )
{
	local class<KFPawn_Monster> C, L;
	local int i;

	C = BossOf( Stage );
	for ( i = 0; C != None && i < 16; i++ )
	{
		L = Game.static.GetSpecificBossClass( i );
		if ( L == None )
		{
			return;
		}
		if ( L == C )
		{
			Game.MyKFGRI.CacheSelectedBoss( i );
			return;
		}
	}
}

function Tick1()
{
	if ( Game.WaveNum == 0 && Game.MyKFGRI.bTraderIsOpen )
	{
		GiveStartDosh();
	}
	if ( Game.MyKFGRI.bWaveIsActive && !Game.MyKFGRI.bMatchIsOver && Game.WaveNum > 0 )
	{
		FightSecs++;
		CheckBoss();
	}
	Publish();
}

/* Raises everyone to StartDosh in the opening trader time, once per Steam ID (a rejoin gets nothing) */
function GiveStartDosh()
{
	local CD_PlayerController PC;
	local KFPlayerReplicationInfo PRI;
	local string K;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		PRI = KFPlayerReplicationInfo( PC.PlayerReplicationInfo );
		if ( PRI == None || PRI.bOnlySpectator || PC.Pawn == None || !PC.Pawn.IsAliveAndWell() )
		{
			continue;
		}
		K = class'OnlineSubsystem'.static.UniqueNetIdToString( PRI.UniqueId );
		if ( Funded.Find( K ) != INDEX_NONE )
		{
			continue;
		}
		Funded.AddItem( K );
		if ( PRI.Score < StartDosh )
		{
			PRI.AddDosh( StartDosh - int( PRI.Score ) );
		}
	}
}

/* A boss that never came or left the world without dying would stop the match: spawn it again */
function CheckBoss()
{
	local KFPawn_Monster P;

	foreach WorldInfo.AllPawns( class'KFPawn_Monster', P )
	{
		if ( P.IsABoss() && P.IsAliveAndWell() )
		{
			NoBossSecs = 0;
			return;
		}
	}
	NoBossSecs++;
	if ( NoBossSecs >= NoBossLimit )
	{
		NoBossSecs = 0;
		LogInternal( "Boss Rush: no boss for " $ NoBossLimit $ " s in stage " $ Game.WaveNum $ ", spawning it again", 'CD' );
		if ( Game.SpawnManager != None && Game.NumAISpawnsQueued >= Game.SpawnManager.WaveTotalAI )
		{
			Game.NumAISpawnsQueued = 0;
		}
	}
}

/* What the HUD shows (CD_GFxHudWrapper.DrawBossRush) */
function Publish()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI == None )
	{
		return;
	}
	CDGRI.RushInfo.Stages = byte( bRestoredAll ? 0 : STAGES );
	CDGRI.RushInfo.Stage = byte( Clamp( Game.MyKFGRI.bTraderIsOpen ? Game.WaveNum + 1 : Game.WaveNum, 0, STAGES ) );
	CDGRI.RushInfo.Secs = FightSecs;
}

function MatchEnded( bool bVictory )
{
	Game.BroadcastLocalizedEcho( "<local>CD_Module_BossRush.ResultMsg|" $ Cleared $ "|" $ STAGES $ "|" $ TimeText( FightSecs ) $ "</local>" );
	LogInternal( "Boss Rush: over, stages " $ Cleared $ "/" $ STAGES $ ", fight time " $ FightSecs, 'CD' );
}

static function string TimeText( int Secs )
{
	return ( Secs / 60 ) $ ":" $ ( Secs % 60 < 10 ? "0" : "" ) $ ( Secs % 60 );
}

function RestoreAll()
{
	if ( !bRestoredAll )
	{
		ClearTimer( nameof(Tick1) );
		super.RestoreAll();
		Publish();
	}
}

function string StatusText()
{
	return "stages " $ Cleared $ "/" $ STAGES $ ", " $ TimeText( FightSecs );
}

defaultproperties
{
	StartDosh=2500
	StageDosh=1000
	PrepSeconds=60
	TraderSeconds=45
	NoBossLimit=30
}
