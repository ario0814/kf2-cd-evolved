class CD_Pawn_Human extends KFPawn_Human
	DependsOn(CD_DeathRecap);

var array< class<Inventory> > StartingItems;

// Death recap (ROADMAP #3): recent hits, server only
var array<RecapHit> RecapHits;

/* ==============================================================================================================================
 *  Overridden
 * ============================================================================================================================== */

simulated event PostBeginPlay()
{
    super(KFPawn).PostBeginPlay();
    SetTimer(1.0, true, 'UpdateBatteryDrainRate');
}

//	Infinite Flashlight
simulated function UpdateBatteryDrainRate(){ BatteryDrainRate = 0.f; }

// Weapons lent for a practice, and the Dosh meanwhile, cannot be thrown to anyone
function TossInventory(Inventory Inv, optional vector ForceVelocity)
{
	local CD_Survival CD;

	CD = CD_Survival(WorldInfo.Game);
	if ( CD != None && CD.IsBorrowing(Controller) )
	{
		if ( CD_PlayerController(Controller) != None )
		{
			CD_PlayerController(Controller).LocalizedClientMessage("<local>CD_TrainCourse.LentMsg</local>");
		}
		return;
	}
	super.TossInventory(Inv, ForceVelocity);
}

// Perk detail (#37): heals from teammates, with how much they gave back (0 when already full)
event bool HealDamage(int Amount, Controller Healer, class<DamageType> DamageType, optional bool bCanRepairArmor=true, optional bool bMessageHealer=true)
{
	local int Before;
	local bool bResult;
	local CD_Survival CD;

	Before = Health + HealthToRegen;
	bResult = super.HealDamage(Amount, Healer, DamageType, bCanRepairArmor, bMessageHealer);
	if ( Role == ROLE_Authority && Healer != None && Controller != None && Healer != Controller )
	{
		CD = CD_Survival(WorldInfo.Game);
		if ( CD != None && CD.DetailStats != None )
		{
			CD.DetailStats.RecordHeal( Healer, Controller, Max(Health + HealthToRegen - Before, 0) );
		}
	}
	return bResult;
}

// Death recap (ROADMAP #3): remember what each hit took (after armor and perk
// reductions), and send the recap to the player when a hit kills them.
event TakeDamage(int Damage, Controller InstigatedBy, vector HitLocation, vector Momentum, class<DamageType> DamageType, optional TraceHitInfo HitInfo, optional Actor DamageCauser)
{
	local int OldHealth, OldArmor;
	local CD_PlayerController CDPC;
	local RecapHit Hit;
	local string Body, ChatLine;
	local CD_Survival CD;

	OldHealth = Health;
	OldArmor = Armor;
	CDPC = CD_PlayerController(Controller);

	super.TakeDamage(Damage, InstigatedBy, HitLocation, Momentum, DamageType, HitInfo, DamageCauser);

	if ( Role < ROLE_Authority || CDPC == None || ( OldHealth <= Health && OldArmor <= Armor ) )
	{
		return;
	}

	Hit.Time = WorldInfo.TimeSeconds;
	Hit.HealthLost = OldHealth - Max(Health, 0);
	Hit.ArmorLost = Max(OldArmor - Armor, 0);
	Hit.Source = class'CD_DeathRecap'.static.SourceOf( InstigatedBy, CDPC, DamageCauser );
	Hit.Kind = class'CD_DeathRecap'.static.KindOf( DamageType );
	RecapHits.AddItem(Hit);
	CD = CD_Survival(WorldInfo.Game);
	if ( CD != None && CD.DetailStats != None )
	{
		CD.DetailStats.RecordHit( CDPC, Hit );
	}
	class'CD_DeathRecap'.static.Prune( RecapHits, WorldInfo.TimeSeconds );

	if ( Health <= 0 )
	{
		Body = class'CD_DeathRecap'.static.Build( RecapHits, WorldInfo.TimeSeconds, ChatLine );
		if ( CD == None || CD.FeatureOn("deathrecap") )
		{
			CDPC.ClientShowDeathRecap( Body, ChatLine );
		}
		if ( CD != None && CD.DetailStats != None )
		{
			CD.DetailStats.RecordDeath( CDPC, class'CD_DeathRecap'.static.Label( Hit.Source, Hit.Kind ) );
		}
		RecapHits.Length = 0;
	}
}

/* Contribution (#23): count each time a zed grabs this player */
simulated event DoSpecialMove(ESpecialMove NewMove, optional bool bForceMove, optional Pawn InInteractionPawn, optional INT InSpecialMoveFlags, optional bool bSkipReplication)
{
	local CD_Survival CD;

	if ( Role == ROLE_Authority && ( NewMove == SM_GrappleVictim || NewMove == SM_HansGrappleVictim || NewMove == SM_DisabledGrappleVictim )
		&& SpecialMove != NewMove )
	{
		CD = CD_Survival(WorldInfo.Game);
		if ( CD != None && CD.DetailStats != None )
		{
			CD.DetailStats.RecordGrab( Controller );
		}
	}
	super.DoSpecialMove(NewMove, bForceMove, InInteractionPawn, InSpecialMoveFlags, bSkipReplication);
}

/* ==============================================================================================================================
 *  Others
 * ============================================================================================================================== */

function CD_PlayerController GetCDPC()
{
    return CD_PlayerController(Controller);
}

/* Training (#68): KFPawn_Human cancels all damage while the trader is open; a drill needs it.
   The flag is back before anything is replicated. */
function AdjustDamage(out int InDamage, out vector Momentum, Controller InstigatedBy, vector HitLocation, class<DamageType> DamageType, TraceHitInfo HitInfo, Actor DamageCauser)
{
	local CD_Survival CD;
	local bool bLift;
	local int OldArmor;

	CD = CD_Survival(WorldInfo.Game);
	bLift = CD != None && CD.ActiveModule != None && CD.MyKFGRI.bTraderIsOpen && CD.ActiveModule.HurtsInTrader();
	if(bLift)
	{
		CD.MyKFGRI.bTraderIsOpen = false;
	}
	OldArmor = Armor;
	super.AdjustDamage(InDamage, Momentum, InstigatedBy, HitLocation, DamageType, HitInfo, DamageCauser);
	if(bLift)
	{
		CD.MyKFGRI.bTraderIsOpen = true;
	}
	if(CD != None && CD.ActiveModule != None && (InDamage > 0 || Armor < OldArmor))
	{
		CD.ActiveModule.PlayerHurt(self, Min(Max(InDamage, 0), Health) + Max(OldArmor - Armor, 0));
	}
}

function ModifyInventory(bool bAmmo, bool bNade, bool bArmor, int WeapTier)
{
    local KFWeapon KFW;
    local Inventory Inv;
    local int i;

    if(bAmmo)
    {
        foreach InvManager.InventoryActors(class'KFWeapon', KFW)
        {
            KFW.AmmoCount[0] = KFW.MagazineCapacity[0];
            KFW.AddAmmo(KFW.GetMaxAmmoAmount(0));
            KFW.AddSecondaryAmmo(KFW.MagazineCapacity[1]);
        }
    }

    if(bNade)
    {
        KFInventoryManager(InvManager).AddGrenades(100);
    }

    if(bArmor)
    {
        GiveMaxArmor();
    }

    if(1 < WeapTier && WeapTier <= 4)
    {
        for(Inv=InvManager.InventoryChain; Inv!=None; Inv=Inv.Inventory)
        {
            i = default.StartingItems.Find(Inv.Class);

            if(i != INDEX_NONE)
            {
                InvManager.RemoveFromInventory(Inv);
                CreateInventory(default.StartingItems[i + WeapTier-1]);
                return;
            }
        }
    }
}

function bool IsGonnaBeDual(KFWeapon Weap)
{
    local KFWeapon KFW;

    if(KFWeap_PistolBase(Weap)!=none)
    {
        foreach InvManager.InventoryActors(class'KFWeapon', KFW)
        {
            if(KFW.Class == Weap.Class || KFW.DualClass == Weap.Class)
                return true;
        }
    }

    return false;
}

unreliable client simulated function SwitchMaterialGlow(bool PickupQuery, CD_DroppedPickup CDDP)
{
    CDDP.SwitchMaterialGlow(PickupQuery);
}

defaultproperties
{
    //  Berserker
    StartingItems(0)=class'KFGameContent.KFWeap_Blunt_Crovel'
    StartingItems(1)=class'KFGameContent.KFWeap_Edged_Katana'
    StartingItems(2)=class'KFGameContent.KFWeap_Blunt_Pulverizer'
    StartingItems(3)=class'KFGameContent.KFWeap_Eviscerator'
    //  Commando
    StartingItems(4)=class'KFGameContent.KFWeap_AssaultRifle_AR15'
    StartingItems(5)=class'KFGameContent.KFWeap_AssaultRifle_Bullpup'
    StartingItems(6)=class'KFGameContent.KFWeap_AssaultRifle_AK12'
    StartingItems(7)=class'KFGameContent.KFWeap_AssaultRifle_Medic'
    //  Support
    StartingItems(8)=class'KFGameContent.KFWeap_Shotgun_MB500'
    StartingItems(9)=class'KFGameContent.KFWeap_Shotgun_HZ12'
    StartingItems(10)=class'KFGameContent.KFWeap_Shotgun_M4'
    StartingItems(11)=class'KFGameContent.KFWeap_Shotgun_AA12'
    //  Medic
    StartingItems(12)=class'KFGameContent.KFWeap_Pistol_Medic'
    StartingItems(13)=class'KFGameContent.KFWeap_SMG_Medic'
    StartingItems(14)=class'KFGameContent.KFWeap_Shotgun_Medic'
    StartingItems(15)=class'KFGameContent.KFWeap_AssaultRifle_Medic'
    //  Demo
    StartingItems(16)=class'KFGameContent.KFWeap_GrenadeLauncher_HX25'
    StartingItems(17)=class'KFGameContent.KFWeap_GrenadeLauncher_M79'
    StartingItems(18)=class'KFGameContent.KFWeap_RocketLauncher_SealSqueal'
    StartingItems(19)=class'KFGameContent.KFWeap_RocketLauncher_RPG7'
    //  Firebug
    StartingItems(20)=class'KFGameContent.KFWeap_Flame_CaulkBurn'
    StartingItems(21)=class'KFGameContent.KFWeap_Shotgun_DragonsBreath'
    StartingItems(22)=class'KFGameContent.KFWeap_Flame_Flamethrower'
    StartingItems(23)=class'KFGameContent.KFWeap_AssaultRifle_Microwave'
    //  Gunslinger
    StartingItems(24)=class'KFGameContent.KFWeap_Revolver_DualRem1858'
    StartingItems(25)=class'KFGameContent.KFWeap_Pistol_DualColt1911'
    StartingItems(26)=class'KFGameContent.KFWeap_Pistol_DualDeagle'
    StartingItems(27)=class'KFGameContent.KFWeap_Pistol_DualAF2011'
    //  Sharpshooter
    StartingItems(28)=class'KFGameContent.KFWeap_Rifle_Winchester1894'
    StartingItems(29)=class'KFGameContent.KFWeap_Rifle_CenterfireMB464'
    StartingItems(30)=class'KFGameContent.KFWeap_Rifle_M14EBR'
    StartingItems(31)=class'KFGameContent.KFWeap_AssaultRifle_FNFal'
    //  Swat
    StartingItems(32)=class'KFGameContent.KFWeap_SMG_MP7'
    StartingItems(33)=class'KFGameContent.KFWeap_SMG_MP5RAS'
    StartingItems(34)=class'KFGameContent.KFWeap_SMG_P90'
    StartingItems(35)=class'KFGameContent.KFWeap_SMG_Kriss'    
}
