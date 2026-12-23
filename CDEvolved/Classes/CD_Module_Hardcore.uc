//=============================================================================
// Labs Hardcore and Extreme Hardcore, ruleset 1 (#71, docs/LABS-RULES.md 6).
// The zeds are the game's own; what is scarce is the player's side:
//                      Hardcore          Extreme Hardcore
//   returns            2 per player      none (a death is for the whole match)
//   Dosh earned        90 %              75 %, and earning stops at 5,000 in hand
//   ammo price         110 %             125 %
//   weapon upgrades    as the server     none
//   trader time        45 s              30 s, it cannot be paused
// No wave retry. Difficulty mode: Standard.
//
// Deaths are kept by Steam ID, and leaving during a wave counts as a death:
// reconnecting neither saves a life nor gives one back.
// The ammo price is the game's own GameAmmoCostScale, which the trader menu,
// the auto-trader and the server's purchase check all use.
//=============================================================================
class CD_Module_Hardcore extends CD_Module;

struct LifeRec
{
	var string Id;
	var int Used;       // returns used
	var bool bDead;     // died (or left during a wave) and has not returned
	var bool bAlive;    // has a pawn
};
var array<LifeRec> Lives;

var bool bExtreme;
var int MaxReturns;
var float DoshPct, AmmoPct;
var int DoshCap;        // 0: none
var int TraderSeconds;
var int Deaths, Returns;

function ModuleStarted()
{
	bExtreme = TemplateId ~= "hardcore_x";
	if ( bExtreme )
	{
		MaxReturns = 0;
		DoshPct = 0.75;
		AmmoPct = 1.25;
		DoshCap = 5000;
		TraderSeconds = 30;
	}
	Game.ForcedDifficultyMode = "classic";
	Apply();
	SetTimer( 1.0, true, nameof(Apply) );
}

/* The game sets some of these up after the module starts, and an admin can change the upgrade limit: keep them */
function Apply()
{
	local CD_GameReplicationInfo CDGRI;
	local CD_PlayerController PC;

	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI == None )
	{
		return;
	}
	CDGRI.GameAmmoCostScale = AmmoPct;
	if ( bExtreme && CDGRI.MaxUpgrade != 0 )
	{
		CDGRI.MaxUpgrade = 0;
	}
	CDGRI.ModeInfo.Kind = byte( bExtreme ? 2 : 1 );
	CDGRI.ModeInfo.Max = byte( MaxReturns );
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( CD_PlayerReplicationInfo( PC.PlayerReplicationInfo ) != None )
		{
			CD_PlayerReplicationInfo( PC.PlayerReplicationInfo ).ReturnsLeft = byte( ReturnsLeft( PC ) );
		}
	}
}

function bool AllowsRetry()
{
	return false;
}

function bool AllowsTraderPause()
{
	return false;
}

function bool SetsTraderTime()
{
	return true;
}

function WaveStarted( int Wave )
{
	Game.TimeBetweenWaves = TraderSeconds;
	if ( Wave == 1 )
	{
		Game.BroadcastLocalizedEcho( bExtreme ? "<local>CD_Module_Hardcore.RulesXMsg</local>" : "<local>CD_Module_Hardcore.RulesMsg</local>" );
	}
}

/* What this player earns; buying, selling and picking up are untouched */
function int ModifyEarnedDosh( Controller C, int Amount )
{
	Amount = Max( 1, Round( Amount * DoshPct ) );
	if ( DoshCap > 0 && C != None && C.PlayerReplicationInfo != None )
	{
		Amount = Clamp( DoshCap - int( C.PlayerReplicationInfo.Score ), 0, Amount );
	}
	return Amount;
}

/* ---------------------------------------------------------------- the returns */

static function string IdOf( Controller C )
{
	return ( C != None && C.PlayerReplicationInfo != None ) ? class'OnlineSubsystem'.static.UniqueNetIdToString( C.PlayerReplicationInfo.UniqueId ) : "";
}

function int LifeOf( Controller C, bool bCreate )
{
	local string Id;
	local int i;

	Id = IdOf( C );
	if ( Id == "" )
	{
		return INDEX_NONE;
	}
	i = Lives.Find( 'Id', Id );
	if ( i == INDEX_NONE && bCreate )
	{
		i = Lives.Length;
		Lives.Add( 1 );
		Lives[i].Id = Id;
	}
	return i;
}

function int ReturnsLeft( Controller C )
{
	local int i;

	i = LifeOf( C, false );
	return i == INDEX_NONE ? MaxReturns : Max( 0, MaxReturns - Lives[i].Used );
}

function PlayerDied( Controller C )
{
	local int i;

	// quitting kills the pawn too: in trader time that costs nothing
	if ( !Game.MyKFGRI.bWaveIsActive || Game.MyKFGRI.bMatchIsOver )
	{
		return;
	}
	i = LifeOf( C, true );
	if ( i == INDEX_NONE || Lives[i].bDead )
	{
		return;
	}
	Lives[i].bDead = true;
	Lives[i].bAlive = false;
	Deaths++;
	if ( Game.GetLivingPlayerCount() > 0 )
	{
		Game.BroadcastLocalizedEcho( ReturnsLeft( C ) > 0
			? "<local>CD_Module_Hardcore.DownMsg|" $ C.PlayerReplicationInfo.PlayerName $ "|" $ ReturnsLeft( C ) $ "</local>"
			: "<local>CD_Module_Hardcore.OutMsg|" $ C.PlayerReplicationInfo.PlayerName $ "</local>" );
	}
	LogInternal( "Hardcore: a player died in wave " $ Game.WaveNum $ ", returns left " $ ReturnsLeft( C ), 'CD' );
}

/* Away during a wave: a death, unless they were dead or only watching */
function PlayerLeft( Controller C )
{
	local int i;

	i = LifeOf( C, false );
	if ( i == INDEX_NONE || !Lives[i].bAlive )
	{
		return;
	}
	Lives[i].bAlive = false;
	if ( Game.MyKFGRI.bWaveIsActive && !Game.MyKFGRI.bMatchIsOver )
	{
		Lives[i].bDead = true;
		Deaths++;
		LogInternal( "Hardcore: a player left during wave " $ Game.WaveNum $ ", counted as a death", 'CD' );
	}
}

function bool LeavingIsDeath()
{
	return true;
}

function bool MayRespawn( Controller C )
{
	local int i;

	i = LifeOf( C, false );
	return i == INDEX_NONE || !Lives[i].bDead || Lives[i].Used < MaxReturns;
}

function PlayerSpawned( Controller C )
{
	local int i;

	i = LifeOf( C, true );
	if ( i == INDEX_NONE )
	{
		return;
	}
	Lives[i].bAlive = true;
	if ( !Lives[i].bDead )
	{
		return;
	}
	Lives[i].bDead = false;
	Lives[i].Used++;
	Returns++;
	if ( CD_PlayerController( C ) != None )
	{
		CD_PlayerController( C ).LocalizedClientMessage( "<local>CD_Module_Hardcore.BackMsg|" $ ReturnsLeft( C ) $ "</local>" );
	}
	LogInternal( "Hardcore: a player returned, returns left " $ ReturnsLeft( C ), 'CD' );
}

/* ---------------------------------------------------------------- the end */

function MatchEnded( bool bVictory )
{
	LogInternal( "Hardcore: over, deaths " $ Deaths $ ", returns " $ Returns, 'CD' );
}

function RestoreAll()
{
	local CD_GameReplicationInfo CDGRI;

	if ( bRestoredAll )
	{
		return;
	}
	ClearTimer( nameof(Apply) );
	super.RestoreAll();
	CDGRI = CD_GameReplicationInfo( Game.GameReplicationInfo );
	if ( CDGRI != None )
	{
		CDGRI.GameAmmoCostScale = 1.0;
		CDGRI.MaxUpgrade = Game.MaxUpgrade;
		CDGRI.ModeInfo.Kind = 0;
	}
}

function string StatusText()
{
	return "returns " $ MaxReturns $ ", Dosh " $ Round( DoshPct * 100 ) $ "%, ammo " $ Round( AmmoPct * 100 ) $ "%, trader " $ TraderSeconds $ " s, deaths " $ Deaths;
}

defaultproperties
{
	MaxReturns=2
	DoshPct=0.9
	AmmoPct=1.1
	TraderSeconds=45
}
