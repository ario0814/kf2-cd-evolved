//=============================================================================
// The base of a Labs or Training template's code (#61, docs/ARCHITECTURE.md 3.2).
//
// CD_Survival spawns one only when the match's template has a ModuleClass;
// a Classic match has none, and each entry point in CD_Survival is a single
// "if ( ActiveModule != None )". A module puts back every value it changed:
// RestoreWave after each wave (cleared or wiped), RestoreAll at the end of the
// match and when it is destroyed (map change, server quit), whatever happened.
//=============================================================================
class CD_Module extends Info
	DependsOn( CD_Loadout )
	abstract;

var CD_Survival Game;
var string TemplateId;
var int Ruleset;
var bool bRestoredAll;

function Begin( CD_Survival G, string Id, int Rules )
{
	Game = G;
	TemplateId = Id;
	Ruleset = Rules;
	ModuleStarted();
}

/* This module as C, or the part of a Custom Labs mix that is one; None when there is none */
function CD_Module Part( class<CD_Module> C )
{
	return ClassIsChildOf( Class, C ) ? self : None;
}

/* ---------------------------------------------------------------- the entry points (override what is needed) */

function ModuleStarted();
function WaveStarted( int Wave );
function WaveEnded( int Wave, bool bCleared );
function TraderOpened();
function TraderClosed();
function MatchEnded( bool bVictory );
function PlayerJoined( PlayerController PC );
function PlayerLeft( Controller C );
function ZedSpawned( KFPawn_Monster P );                      // its speed and health are set
function ZedKilled( Controller Killer, KFPawn_Monster P );

/* Rules the template changes inside the game (a Classic match has no module, so none of these run) */
function ModifyDamage( out int Damage, Pawn Injured, Controller InstigatedBy, class<DamageType> DamageType, TraceHitInfo HitInfo );
function int ModifyEarnedDosh( Controller C, int Amount )
{
	return Amount;
}
function bool AllowsRetry()
{
	return true;
}
/* Wave retries of the whole match, always by vote whatever RetryMode says; -1: no limit, the server's RetryMode */
function int RetryLimit()
{
	return -1;
}
function bool AllowsTraderPause()
{
	return true;
}
/* The template has its own trader time: the server's TraderTime does not make two runs different */
function bool SetsTraderTime()
{
	return false;
}

/* Deaths and returns: PlayerDied for a human, MayRespawn before each spawn, PlayerSpawned once the pawn is there */
function PlayerDied( Controller C );
function bool MayRespawn( Controller C )
{
	return true;
}
function PlayerSpawned( Controller C );
/* Leaving during a wave counts as a death: CD_RejoinRestore keeps no weapons for the player then */
function bool LeavingIsDeath()
{
	return false;
}

/* The player carries weapons this template lent (Training): nothing may be sold, bought, thrown or picked up */
function bool Borrows( Controller C )
{
	return false;
}
/* What a borrower really owns, for whoever saves it (a player who leaves). false: what they carry is theirs */
function bool OwnLoadout( Controller C, out SavedLoadout L )
{
	return false;
}

/* A player is about to die in trader time; true: the module kept them alive */
function bool SavesPlayer( Pawn P, class<DamageType> DamageType )
{
	return false;
}

/* What a hit will really take from this player: health and armor, after the perk's and the armor's share */
function PlayerHurt( Pawn P, int Amount );

/* The game cancels all damage to players in trader time; true: not now (a Training drill) */
function bool HurtsInTrader()
{
	return false;
}

/* Boss stages (Boss Rush): every wave of the match is a boss wave. 0 stages: the waves are as usual */
function int StageCount()
{
	return 0;
}
function class<KFPawn_Monster> StageBoss( int Wave )
{
	return None;
}
/* Trader time before wave 1, in seconds; 0: none */
function int PrepTraderSeconds()
{
	return 0;
}

/* Puts back what the module changed for one wave */
function RestoreWave();

/* Puts back everything the module changed; runs once */
function RestoreAll()
{
	if ( bRestoredAll )
	{
		return;
	}
	bRestoredAll = true;
	RestoreWave();
}

/* One line for !cdtemplate (the module's state), "" for none */
function string StatusText()
{
	return "";
}

event Destroyed()
{
	RestoreAll();
	super.Destroyed();
}
