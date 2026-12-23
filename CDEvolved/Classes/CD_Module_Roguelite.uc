//=============================================================================
// Labs Roguelite, ruleset 1 (#65, docs/LABS-RULES.md 2). The MVP:
// - Progressive difficulty, fixed for the match; Wave Retry is off.
// - Each trader time, every player is offered 3 of the cards that still have
//   room under their cap and picks one (CD_PlayerController.ServerRogueChoose,
//   xUI_RogueliteMenu or !cdcard 1-3) within PickSeconds; no pick, no card.
// - A card's effect lasts until the end of the run; the same card adds up to
//   its cap, never multiplies.
// - The 4 cards: headshot damage, damage taken, max health, Dosh earned.
// A player is known by their Steam ID, so leaving and coming back neither
// loses nor duplicates cards, and an offer is answered once.
//=============================================================================
class CD_Module_Roguelite extends CD_Module;

const CARD_COUNT = 4;
const CARD_HEADSHOT = 0;
const CARD_ARMOR = 1;
const CARD_HEALTH = 2;
const CARD_DOSH = 3;

var int CardStep[CARD_COUNT];   // percent one card adds
var int CardCap[CARD_COUNT];    // percent all the cards of a kind add at most
var int PickSeconds;

struct RogueRun
{
	var string Key;              // Steam ID
	var int Stack[CARD_COUNT];   // cards taken of each kind
	var int OfferWave;           // the trader time of the last offer (the wave just cleared)
	var int Offer[3];
	var int OfferCount;
	var bool bAnswered;          // picked, or the time ran out
};
var array<RogueRun> Runs;

struct HealthMod
{
	var KFPawn_Human P;
	var int Base;                // HealthMax without the cards
	var int Applied;             // HealthMax with them
};
var array<HealthMod> Healths;

var int OfferWave;
var float OfferEnds;

function ModuleStarted()
{
	Game.ForcedDifficultyMode = "progressive";
	SetTimer( 1.0, true, nameof(Tick1) );
}

function bool AllowsRetry()
{
	return false;
}

/* ---------------------------------------------------------------- runs */

function string KeyOf( Controller C )
{
	if ( C == None || C.PlayerReplicationInfo == None )
	{
		return "";
	}
	return class'OnlineSubsystem'.static.UniqueNetIdToString( C.PlayerReplicationInfo.UniqueId );
}

function int RunIndex( Controller C, optional bool bCreate )
{
	local string K;
	local int i;

	K = KeyOf( C );
	if ( K == "" )
	{
		return INDEX_NONE;
	}
	i = Runs.Find( 'Key', K );
	if ( i == INDEX_NONE && bCreate )
	{
		Runs.Add( 1 );
		i = Runs.Length - 1;
		Runs[i].Key = K;
	}
	return i;
}

/* The bonus of one kind for a player, in percent */
function int Bonus( Controller C, int Kind )
{
	local int i;

	i = RunIndex( C );
	return i == INDEX_NONE ? 0 : Min( Runs[i].Stack[Kind] * CardStep[Kind], CardCap[Kind] );
}

function string StacksText( int i )
{
	local int k;
	local string S;

	for ( k = 0; k < CARD_COUNT; k++ )
	{
		S $= ( k > 0 ? "," : "" ) $ Min( Runs[i].Stack[k] * CardStep[k], CardCap[k] );
	}
	return S;
}

/* ---------------------------------------------------------------- offers */

function TraderOpened()
{
	local CD_PlayerController PC;

	OfferWave = Game.WaveNum;
	OfferEnds = WorldInfo.TimeSeconds + PickSeconds;
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		Offer( PC );
	}
}

function TraderClosed()
{
	CloseOffers();
}

function PlayerJoined( PlayerController PC )
{
	ApplyHealth();
	if ( OfferWave > 0 && WorldInfo.TimeSeconds < OfferEnds && CD_PlayerController(PC) != None )
	{
		Offer( CD_PlayerController(PC) );
	}
}

/* Draws this player's 3 cards for this trader time (once), or sends the drawn ones again */
function Offer( CD_PlayerController PC )
{
	local int i, k, n, Pick;
	local array<int> Pool;
	local string Ids;

	if ( PC.PlayerReplicationInfo == None || PC.PlayerReplicationInfo.bOnlySpectator )
	{
		return;
	}
	i = RunIndex( PC, true );
	if ( i == INDEX_NONE )
	{
		return;
	}
	if ( Runs[i].OfferWave != OfferWave )
	{
		Runs[i].OfferWave = OfferWave;
		Runs[i].bAnswered = false;
		Runs[i].OfferCount = 0;
		for ( k = 0; k < CARD_COUNT; k++ )
		{
			if ( Runs[i].Stack[k] * CardStep[k] < CardCap[k] )
			{
				Pool.AddItem( k );
			}
		}
		for ( n = 0; n < 3 && Pool.Length > 0; n++ )
		{
			Pick = Rand( Pool.Length );
			Runs[i].Offer[n] = Pool[Pick];
			Pool.Remove( Pick, 1 );
			Runs[i].OfferCount++;
		}
		if ( Runs[i].OfferCount == 0 )
		{
			Runs[i].bAnswered = true;   // every card is at its cap
		}
	}
	if ( Runs[i].bAnswered )
	{
		return;
	}
	for ( n = 0; n < Runs[i].OfferCount; n++ )
	{
		Ids $= ( n > 0 ? "," : "" ) $ Runs[i].Offer[n];
	}
	PC.ClientRogueOffer( OfferWave, Ids, StacksText( i ), Max( 1, int( OfferEnds - WorldInfo.TimeSeconds ) ) );
}

/* A pick from the window or !cdcard: the offer of this trader time, once, in time */
function string Choose( CD_PlayerController PC, int Wave, int Idx )
{
	local int i, Kind;

	i = RunIndex( PC );
	if ( i == INDEX_NONE || Runs[i].OfferWave != OfferWave || OfferWave == 0 || WorldInfo.TimeSeconds >= OfferEnds )
	{
		return "<local>CD_Module_Roguelite.NoOfferMsg</local>";
	}
	if ( Runs[i].bAnswered )
	{
		return "<local>CD_Module_Roguelite.AlreadyMsg</local>";
	}
	if ( ( Wave != 0 && Wave != OfferWave ) || Idx < 0 || Idx >= Runs[i].OfferCount )
	{
		return "<local>CD_Module_Roguelite.Usage</local>";
	}
	Kind = Runs[i].Offer[Idx];
	Runs[i].bAnswered = true;
	Runs[i].Stack[Kind]++;
	PC.ClientRogueClose();
	ApplyHealth();
	LogInternal( "Roguelite: " $ PC.PlayerReplicationInfo.PlayerName $ " took card " $ Kind $ " (" $ StacksText( i ) $ ")", 'CD' );
	return "<local>CD_Module_Roguelite.PickedMsg|@Card_" $ Kind $ "</local>";
}

function CloseOffers()
{
	local CD_PlayerController PC;
	local int i;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		i = RunIndex( PC );
		if ( i != INDEX_NONE && Runs[i].OfferWave == OfferWave && !Runs[i].bAnswered )
		{
			Runs[i].bAnswered = true;
			PC.ClientRogueClose();
			PC.LocalizedClientMessage( "<local>CD_Module_Roguelite.TimeoutMsg</local>" );
		}
	}
	OfferEnds = 0;
}

function Tick1()
{
	if ( OfferEnds > 0 && WorldInfo.TimeSeconds >= OfferEnds )
	{
		CloseOffers();
	}
	ApplyHealth();
}

/* ---------------------------------------------------------------- effects */

/* Max health: the cards on top of what the perk set (seen again when the perk or the pawn changes) */
function ApplyHealth()
{
	local KFPawn_Human P;
	local int i, Want, Pct;

	for ( i = Healths.Length - 1; i >= 0; i-- )
	{
		if ( Healths[i].P == None || Healths[i].P.bDeleteMe || !Healths[i].P.IsAliveAndWell() )
		{
			Healths.Remove( i, 1 );
		}
	}
	foreach WorldInfo.AllPawns( class'KFPawn_Human', P )
	{
		if ( !P.IsAliveAndWell() || P.Controller == None || !P.Controller.bIsPlayer )
		{
			continue;
		}
		i = Healths.Find( 'P', P );
		if ( i == INDEX_NONE )
		{
			Healths.Add( 1 );
			i = Healths.Length - 1;
			Healths[i].P = P;
			Healths[i].Base = P.HealthMax;
			Healths[i].Applied = P.HealthMax;
		}
		else if ( P.HealthMax != Healths[i].Applied )
		{
			Healths[i].Base = P.HealthMax;   // the perk set it again
			Healths[i].Applied = P.HealthMax;
		}
		Pct = Bonus( P.Controller, CARD_HEALTH );
		Want = Healths[i].Base + ( Healths[i].Base * Pct ) / 100;
		if ( Want != Healths[i].Applied )
		{
			if ( Want > Healths[i].Applied )
			{
				P.Health += Want - Healths[i].Applied;   // the new card's health comes filled
			}
			P.HealthMax = Want;
			P.Health = Min( P.Health, Want );
			Healths[i].Applied = Want;
		}
	}
}

function ModifyDamage( out int Damage, Pawn Injured, Controller InstigatedBy, class<DamageType> DamageType, TraceHitInfo HitInfo )
{
	local KFPawn_Monster Zed;
	local int Pct;

	if ( Damage <= 0 )
	{
		return;
	}
	Zed = KFPawn_Monster( Injured );
	if ( Zed != None && InstigatedBy != None && InstigatedBy.bIsPlayer && HitInfo.BoneName != ''
		&& Zed.GetHitZoneIndex( HitInfo.BoneName ) == HZI_HEAD )
	{
		Pct = Bonus( InstigatedBy, CARD_HEADSHOT );
		if ( Pct > 0 )
		{
			Damage += ( Damage * Pct ) / 100;
		}
	}
	else if ( KFPawn_Human( Injured ) != None && Injured.Controller != None && Injured.Controller.bIsPlayer )
	{
		Pct = Bonus( Injured.Controller, CARD_ARMOR );
		if ( Pct > 0 )
		{
			Damage = Max( 1, Damage - ( Damage * Pct ) / 100 );
		}
	}
}

function int ModifyEarnedDosh( Controller C, int Amount )
{
	local int Pct;

	Pct = Bonus( C, CARD_DOSH );
	return Pct > 0 ? Amount + ( Amount * Pct ) / 100 : Amount;
}

/* ---------------------------------------------------------------- restore and status */

function RestoreAll()
{
	local int i;

	if ( bRestoredAll )
	{
		return;
	}
	ClearTimer( nameof(Tick1) );
	for ( i = 0; i < Healths.Length; i++ )
	{
		if ( Healths[i].P != None && !Healths[i].P.bDeleteMe )
		{
			Healths[i].P.HealthMax = Healths[i].Base;
			Healths[i].P.Health = Min( Healths[i].P.Health, Healths[i].Base );
		}
	}
	Healths.Length = 0;
	super.RestoreAll();
}

/* The cards of one player, for !cdcard: "Card_0 +20%, Card_2 +10%" as <local> keys */
function string CardsText( Controller C )
{
	local int i, k, n;
	local string S;

	i = RunIndex( C );
	if ( i != INDEX_NONE )
	{
		for ( k = 0; k < CARD_COUNT; k++ )
		{
			if ( Runs[i].Stack[k] > 0 )
			{
				S $= ( n++ > 0 ? ",  " : "" ) $ "<local>CD_Module_Roguelite.Card_" $ k $ "</local> +" $ Min( Runs[i].Stack[k] * CardStep[k], CardCap[k] ) $ "%";
			}
		}
	}
	return S == "" ? "<local>CD_Module_Roguelite.NoCardsMsg</local>" : S;
}

/* !cdcard: no number shows my cards and opens the window again; 1-3 picks */
function string CardCommand( CD_PlayerController PC, string Arg )
{
	if ( Arg != "" )
	{
		return Choose( PC, 0, int( Arg ) - 1 );
	}
	Offer( PC );
	return "<local>CD_Module_Roguelite.MyCardsMsg</local>" $ CardsText( PC );
}

function string StatusText()
{
	local CD_PlayerController PC;
	local string S;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( RunIndex( PC ) != INDEX_NONE )
		{
			S $= ( S != "" ? "\n" : "" ) $ PC.PlayerReplicationInfo.PlayerName $ ": " $ CardsText( PC );
		}
	}
	return S;
}

defaultproperties
{
	CardStep(0)=10
	CardStep(1)=10
	CardStep(2)=10
	CardStep(3)=10
	CardCap(0)=60
	CardCap(1)=30
	CardCap(2)=50
	CardCap(3)=30
	PickSeconds=20
}
