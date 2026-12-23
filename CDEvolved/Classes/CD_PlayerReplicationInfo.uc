class CD_PlayerReplicationInfo extends KFPlayerReplicationInfo;

var int DmgD;
var int AuthorityLevel;
var bool bIsReadyForNextWave;
var bool bAFK;          // !cdafk: away, does not hold up the ready check
var bool bAFKMoved;     // moved to the spectators because of bAFK (server only)
var float PlayTimeSeconds;
// #62/#63: the auto-trader plan during trader time (CD_PlayerController.UpdatePlanEstimate)
var int PlanNeed;       // Dosh for the missing weapons of the perk's list plus ammo, armor and grenades; -1: no list or not known
var byte PlanMissing;   // weapons of the list not owned yet
var bool bPlanHeavy;    // they do not fit without selling something
var byte ReturnsLeft;   // #71: respawns this player still has in a Hardcore match

/*
 * Dosh economy (#51): every change of this player's Dosh on the server, sorted for
 * CD_DetailStats.NoteDosh: earned (kills, wave reward), spent at the trader, tossed,
 * picked up, sold, lost on death.
 */
function AddDosh( int DoshAmount, optional bool bEarned )
{
	local int Before;
	local byte Kind;
	local Controller C;
	local KFDroppedPickup_Cash Cash;
	local KFInventoryManager KFIM;
	local CD_Survival CD;

	Before = Score;
	CD = CD_Survival(WorldInfo.Game);
	// a template's Dosh rule (Roguelite's Dosh card) on what this player earns
	if ( bEarned && DoshAmount > 0 && CD != None && CD.ActiveModule != None )
	{
		DoshAmount = CD.ActiveModule.ModifyEarnedDosh( Controller(Owner), DoshAmount );
	}
	super.AddDosh(DoshAmount, bEarned);
	C = Controller(Owner);
	if ( Role < ROLE_Authority || CD == None || CD.DetailStats == None || C == None || int(Score) == Before )
	{
		return;
	}
	DoshAmount = int(Score) - Before;   // what really changed (never under zero, earning may be off)
	if ( bEarned )
	{
		Kind = 0;
	}
	else if ( DoshAmount < 0 )
	{
		Kind = 1;
		if ( C.Pawn == None || C.Pawn.Health <= 0 )
		{
			Kind = 5;
		}
		else
		{
			// KFInventory_Money.DropFrom made the cash just before taking the Dosh
			foreach DynamicActors(class'KFDroppedPickup_Cash', Cash)
			{
				if ( Cash.TosserPRI == self && Cash.CashAmount == -DoshAmount && Cash.CreationTime == WorldInfo.TimeSeconds )
				{
					Kind = 2;
					break;
				}
			}
		}
	}
	else
	{
		KFIM = (C.Pawn != None) ? KFInventoryManager(C.Pawn.InvManager) : None;
		if ( KFIM != None && KFIM.bServerTraderMenuOpen )
		{
			Kind = 4;
		}
		else
		{
			// picked up: the cash being touched still exists (KFDroppedPickup_Cash.GiveTo);
			// anything else (the starting Dosh, an admin's gift) is not part of the economy
			Kind = 255;
			foreach DynamicActors(class'KFDroppedPickup_Cash', Cash)
			{
				if ( Cash.CashAmount == DoshAmount && C.Pawn != None && VSize(Cash.Location - C.Pawn.Location) < 400.f )
				{
					Kind = 3;
					break;
				}
			}
			if ( Kind == 255 )
			{
				return;
			}
		}
	}
	CD.DetailStats.NoteDosh(C, Kind, DoshAmount);
}

replication
{
	if(bNetDirty)
		DmgD, AuthorityLevel, bIsReadyForNextWave, bAFK, PlanNeed, PlanMissing, bPlanHeavy, ReturnsLeft;
}

defaultproperties
{	
	bIsReadyForNextWave=false
	AuthorityLevel=0
	PlanNeed=-1
}
