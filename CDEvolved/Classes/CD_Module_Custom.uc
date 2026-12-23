//=============================================================================
// Labs Custom Labs, ruleset 1 (#74, docs/LABS-RULES.md 8): two or more
// templates at once. Only the pairs approved in CD_Templates.MixPairs are
// accepted, so the parts never change the same thing in two ways; which mixes
// a server offers is the admin's list (CustomMixes, !cdtemplate mix).
//
// This module changes nothing itself. It starts the parts' own modules and
// passes every call on, in the order of CD_Templates.Defs. Never ranked.
//
// Boss stages, the trader time before wave 1 and Training's calls are not
// passed on: no part that uses them can be in a mix.
//=============================================================================
class CD_Module_Custom extends CD_Module;

var array<CD_Module> Parts;

function ModuleStarted()
{
	local CD_Templates.TemplateDef T;
	local array<string> Ids;
	local class<CD_Module> MC;
	local CD_Module M;
	local int i;

	ParseStringIntoArray( Game.MatchMix, Ids, "+", true );
	for ( i = 0; i < Ids.Length; i++ )
	{
		M = None;
		if ( class'CD_Templates'.static.Find( Ids[i], T ) && T.ModuleClass != "" )
		{
			MC = class<CD_Module>( DynamicLoadObject( T.ModuleClass, class'Class' ) );
			if ( MC != None )
			{
				M = Spawn( MC, Game );
			}
		}
		if ( M == None )
		{
			LogInternal( "Custom Labs: the part " $ Ids[i] $ " could not start", 'CD' );
			continue;
		}
		Parts.AddItem( M );
		M.Begin( Game, T.Id, T.Ruleset );
	}
	LogInternal( "Custom Labs: " $ Game.MatchMix $ ", parts " $ Parts.Length $ ", difficulty mode " $ Game.ForcedDifficultyMode, 'CD' );
}

function CD_Module Part( class<CD_Module> C )
{
	local int i;

	for ( i = 0; i < Parts.Length; i++ )
	{
		if ( Parts[i].Part( C ) != None )
		{
			return Parts[i];
		}
	}
	return super.Part( C );
}

/* ---------------------------------------------------------------- events */

function WaveStarted( int Wave )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].WaveStarted( Wave );
}
function WaveEnded( int Wave, bool bCleared )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].WaveEnded( Wave, bCleared );
}
function TraderOpened()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].TraderOpened();
}
function TraderClosed()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].TraderClosed();
}
function MatchEnded( bool bVictory )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].MatchEnded( bVictory );
}
function PlayerJoined( PlayerController PC )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].PlayerJoined( PC );
}
function PlayerLeft( Controller C )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].PlayerLeft( C );
}
function ZedSpawned( KFPawn_Monster P )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].ZedSpawned( P );
}
function ZedKilled( Controller Killer, KFPawn_Monster P )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].ZedKilled( Killer, P );
}
function PlayerDied( Controller C )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].PlayerDied( C );
}
function PlayerSpawned( Controller C )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].PlayerSpawned( C );
}
function PlayerHurt( Pawn P, int Amount )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].PlayerHurt( P, Amount );
}

/* ---------------------------------------------------------------- rules: every part must allow it */

function ModifyDamage( out int Damage, Pawn Injured, Controller InstigatedBy, class<DamageType> DamageType, TraceHitInfo HitInfo )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].ModifyDamage( Damage, Injured, InstigatedBy, DamageType, HitInfo );
}
function int ModifyEarnedDosh( Controller C, int Amount )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Amount = Parts[i].ModifyEarnedDosh( C, Amount );
	return Amount;
}
function bool AllowsRetry()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( !Parts[i].AllowsRetry() ) return false;
	return true;
}
function int RetryLimit()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( Parts[i].RetryLimit() >= 0 ) return Parts[i].RetryLimit();
	return -1;
}
function bool AllowsTraderPause()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( !Parts[i].AllowsTraderPause() ) return false;
	return true;
}
function bool SetsTraderTime()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( Parts[i].SetsTraderTime() ) return true;
	return false;
}
function bool MayRespawn( Controller C )
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( !Parts[i].MayRespawn( C ) ) return false;
	return true;
}
function bool LeavingIsDeath()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) if ( Parts[i].LeavingIsDeath() ) return true;
	return false;
}

/* ---------------------------------------------------------------- restore and status */

function RestoreWave()
{
	local int i;
	for ( i = 0; i < Parts.Length; i++ ) Parts[i].RestoreWave();
}
function RestoreAll()
{
	local int i;

	if ( bRestoredAll )
	{
		return;
	}
	bRestoredAll = true;
	for ( i = 0; i < Parts.Length; i++ )
	{
		if ( Parts[i] != None )
		{
			Parts[i].RestoreAll();
		}
	}
}
function string StatusText()
{
	local int i;
	local string S;

	for ( i = 0; i < Parts.Length; i++ )
	{
		S $= ( i > 0 ? "\n" : "" ) $ Parts[i].TemplateId $ ": " $ Parts[i].StatusText();
	}
	return S;
}
