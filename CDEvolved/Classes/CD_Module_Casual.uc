//=============================================================================
// Labs Casual, ruleset 1 (#72, docs/LABS-RULES.md 7): beginners and veterans
// together, and a wipe is not the end. Team Rescue is the name of its helps:
// - Wave retries: 2 for the whole team in a match, always by vote
//   (CD_WaveRetry; the count is its RetryCount, which a retry does not undo).
// - A player who died in a wave the team cleared comes back with at least
//   SupportDosh, once per wave.
// - Difficulty mode: Adaptive.
// Trader time can be paused with !cdpt as in any match, so there is no
// extension of its own. Never ranked.
//=============================================================================
class CD_Module_Casual extends CD_Module;

const RETRIES = 2;

var int SupportDosh;
var array<string> Fallen;     // Steam IDs that died in the running or the last cleared wave and were not helped yet
var int Helped;

function ModuleStarted()
{
	Game.ForcedDifficultyMode = "adaptive";
	SetTimer( 1.0, true, nameof(Publish) );
}

function int RetryLimit()
{
	return RETRIES;
}

function int RetriesLeft()
{
	return Max( 0, RETRIES - ( Game.WaveRetry != None ? Game.WaveRetry.RetryCount : 0 ) );
}

function Publish()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI != None )
	{
		CDGRI.ModeInfo.Kind = byte( bRestoredAll ? 0 : 3 );
		CDGRI.ModeInfo.Max = byte( RETRIES );
		CDGRI.ModeInfo.Left = byte( RetriesLeft() );
	}
}

function WaveStarted( int Wave )
{
	Fallen.Length = 0;
	if ( Wave == 1 && RetriesLeft() == RETRIES )
	{
		Game.BroadcastLocalizedEcho( "<local>CD_Module_Casual.RulesMsg|" $ RETRIES $ "|" $ SupportDosh $ "</local>" );
	}
}

/* A wipe: a retry gives everyone back what they had at the start of the wave, so nobody is helped on top */
function WaveEnded( int Wave, bool bCleared )
{
	if ( !bCleared )
	{
		Fallen.Length = 0;
	}
}

function PlayerDied( Controller C )
{
	local string Id;

	Id = class'CD_Module_Hardcore'.static.IdOf( C );
	if ( Id != "" && Game.MyKFGRI.bWaveIsActive && Fallen.Find( Id ) == INDEX_NONE )
	{
		Fallen.AddItem( Id );
	}
}

function PlayerSpawned( Controller C )
{
	local KFPlayerReplicationInfo PRI;
	local string Id;
	local int i;

	PRI = KFPlayerReplicationInfo( C.PlayerReplicationInfo );
	Id = class'CD_Module_Hardcore'.static.IdOf( C );
	i = Fallen.Find( Id );
	if ( Id == "" || PRI == None || i == INDEX_NONE )
	{
		return;
	}
	Fallen.Remove( i, 1 );
	if ( PRI.Score < SupportDosh )
	{
		LogInternal( "Casual: support Dosh " $ ( SupportDosh - int( PRI.Score ) ), 'CD' );
		PRI.AddDosh( SupportDosh - int( PRI.Score ) );
		Helped++;
		if ( CD_PlayerController( C ) != None )
		{
			CD_PlayerController( C ).LocalizedClientMessage( "<local>CD_Module_Casual.SupportMsg|" $ SupportDosh $ "</local>" );
		}
	}
}

function MatchEnded( bool bVictory )
{
	LogInternal( "Casual: over, retries used " $ ( RETRIES - RetriesLeft() ) $ "/" $ RETRIES $ ", players helped " $ Helped, 'CD' );
}

function RestoreAll()
{
	if ( !bRestoredAll )
	{
		ClearTimer( nameof(Publish) );
		super.RestoreAll();
		Publish();
	}
}

function string StatusText()
{
	return "retries left " $ RetriesLeft() $ "/" $ RETRIES $ ", players helped " $ Helped;
}

defaultproperties
{
	SupportDosh=1000
}
