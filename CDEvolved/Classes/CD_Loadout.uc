//=============================================================================
// CD_Loadout
//
// What a player carries, saved and given back: Dosh, armor, grenades and every
// weapon with its upgrade and ammo.  Used by the wave retry (#1, CD_WaveRetry)
// and the rejoin restore (#40, CD_RejoinRestore).
//=============================================================================
class CD_Loadout extends Object;

struct SavedWeapon
{
	var class<KFWeapon> WeaponClass;
	var int UpgradeIndex;
	var int Ammo[2];
	var int SpareAmmo[2];
};

struct SavedLoadout
{
	var float Dosh;
	var byte Grenades;
	var byte Armor;
	var array<SavedWeapon> Weapons;
};

/* What a living player has. */
static function CaptureLoadout(KFPawn_Human KFP, PlayerReplicationInfo PRI, out SavedLoadout CP)
{
	local KFInventoryManager KFIM;
	local KFWeapon KFW;
	local SavedWeapon SW;

	KFIM = KFInventoryManager(KFP.InvManager);
	CP.Dosh = PRI.Score;
	CP.Armor = KFP.Armor;
	CP.Grenades = (KFIM != None) ? KFIM.GrenadeCount : 0;
	CP.Weapons.Length = 0;

	if (KFIM != None)
	{
		foreach KFIM.InventoryActors(class'KFWeapon', KFW)
		{
			SW.WeaponClass = KFW.Class;
			SW.UpgradeIndex = KFW.CurrentWeaponUpgradeIndex;
			SW.Ammo[0] = KFW.AmmoCount[0];
			SW.Ammo[1] = KFW.AmmoCount[1];
			SW.SpareAmmo[0] = KFW.SpareAmmoCount[0];
			SW.SpareAmmo[1] = KFW.SpareAmmoCount[1];
			CP.Weapons.AddItem(SW);
		}
	}
}

/* Gives a freshly spawned pawn a saved loadout, replacing its respawn weapons. */
static function ApplyLoadout(KFPawn_Human KFP, PlayerReplicationInfo PRI, SavedLoadout CP)
{
	local KFInventoryManager KFIM;
	local KFWeapon KFW;
	local Inventory Inv, NextInv;
	local int w;
	local bool bWasInfinite;

	KFIM = KFInventoryManager(KFP.InvManager);

	PRI.Score = CP.Dosh;
	PRI.bForceNetUpdate = true;
	KFP.Armor = Min(CP.Armor, KFP.MaxArmor);

	if (KFIM == None || CP.Weapons.Length == 0)
	{
		return;
	}

	// Replace the respawn loadout with the saved weapons.  (DiscardInventory
	// would drop the respawn weapons on the floor.)
	for (Inv = KFIM.InventoryChain; Inv != None; Inv = NextInv)
	{
		NextInv = Inv.Inventory;
		KFIM.RemoveFromInventory(Inv);
		Inv.Destroy();
	}
	// Every one of them, even if the perk of now carries less than the one of then: a weapon that does not
	// fit would be gone. KF2 drops what is too much the next time it looks (KFPerk.CheckForOverWeight).
	bWasInfinite = KFIM.bInfiniteWeight;
	KFIM.bInfiniteWeight = true;
	for (w = 0; w < CP.Weapons.Length; w++)
	{
		KFW = KFWeapon(KFIM.CreateInventory(CP.Weapons[w].WeaponClass, true));
		if (KFW == None)
		{
			continue;
		}
		if (CP.Weapons[w].UpgradeIndex > 0)
		{
			KFW.SetWeaponUpgradeLevel(CP.Weapons[w].UpgradeIndex);
			// The upgrade's own weight is not counted by itself, but it is taken off when the weapon goes.
			// Without this the count (a byte) falls below 0, to 255: nothing could be carried any more.
			KFIM.AddCurrentCarryBlocks(KFW.static.GetUpgradeWeight(CP.Weapons[w].UpgradeIndex));
		}
		KFW.AmmoCount[0] = CP.Weapons[w].Ammo[0];
		KFW.AmmoCount[1] = CP.Weapons[w].Ammo[1];
		KFW.SpareAmmoCount[0] = CP.Weapons[w].SpareAmmo[0];
		KFW.SpareAmmoCount[1] = CP.Weapons[w].SpareAmmo[1];
		KFW.ClientForceAmmoUpdate(KFW.AmmoCount[0], KFW.SpareAmmoCount[0]);
		KFW.ClientForceSecondaryAmmoUpdate(KFW.AmmoCount[1]);
		KFW.bNetDirty = true;
	}
	KFIM.bInfiniteWeight = bWasInfinite;
	KFIM.GrenadeCount = CP.Grenades;
	KFIM.bNetDirty = true;
	KFIM.SwitchToBestWeapon(true);

	// the syringe that showed "heal yourself" is gone, so nothing would hide it; the new one shows it again when needed
	if (PlayerController(KFP.Controller) != None)
	{
		PlayerController(KFP.Controller).ReceiveLocalizedMessage(class'KFLocalMessage_Interaction', IMT_None);
	}
}

/* Weapons to lend for a while: the syringe, the welder and the knife stay, everything else is Weapons,
   full and without upgrades. No grenades; full armor; the Dosh is the caller's to set. */
static function SavedLoadout LentSet(const out SavedLoadout Own, array< class<KFWeapon> > Weapons)
{
	local SavedLoadout L;
	local SavedWeapon W;
	local string N;
	local int i, k;

	for (i = 0; i < Own.Weapons.Length; i++)
	{
		N = Caps(string(Own.Weapons[i].WeaponClass.Name));
		if (InStr(N, "SYRINGE") != INDEX_NONE || InStr(N, "WELDER") != INDEX_NONE || InStr(N, "KNIFE") != INDEX_NONE)
		{
			W = Own.Weapons[i];
			L.Weapons.AddItem(W);
		}
	}
	for (i = 0; i < Weapons.Length; i++)
	{
		W.WeaponClass = Weapons[i];
		W.UpgradeIndex = 0;
		for (k = 0; k < 2; k++)
		{
			W.Ammo[k] = Weapons[i].default.MagazineCapacity[k];
			W.SpareAmmo[k] = Weapons[i].default.SpareAmmoCapacity[k];
		}
		L.Weapons.AddItem(W);
	}
	L.Dosh = Own.Dosh;
	L.Armor = 255;
	L.Grenades = 0;
	return L;
}

/* For the log: "dosh 250, armor 0, grenades 2, KFWeap_X u0 30/270 0/0, ..." */
static function string Describe(const out SavedLoadout CP)
{
	local string S;
	local int i;

	S = "dosh " $ int(CP.Dosh) $ ", armor " $ CP.Armor $ ", grenades " $ CP.Grenades;
	for (i = 0; i < CP.Weapons.Length; i++)
	{
		S $= ", " $ CP.Weapons[i].WeaponClass.Name $ " u" $ CP.Weapons[i].UpgradeIndex $ " " $ CP.Weapons[i].Ammo[0] $ "/" $ CP.Weapons[i].SpareAmmo[0]
			$ " " $ CP.Weapons[i].Ammo[1] $ "/" $ CP.Weapons[i].SpareAmmo[1];
	}
	return S;
}

defaultproperties
{
}
