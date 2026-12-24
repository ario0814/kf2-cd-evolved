class CD_AutoPurchaseHelper extends KFAutoPurchaseHelper
	within CD_PlayerController;

`include(CD_Log.uci)

var array<LoadoutInfo> LoadoutList;

// what a client may store here: more than the perks and the trader's weapons of the game
const MAX_LOADOUT_PERKS = 20;
const MAX_LOADOUT_WEAPONS = 100;

function bool CanUpgrade(STraderItem SelectedItem, out int CanCarryIndex, out int bCanAffordIndex, optional bool bPlayDialog)
{
	local bool b1, b2;
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo(Outer.WorldInfo.GRI);	
	b1 = super.CanUpgrade(SelectedItem, CanCarryIndex, bCanAffordIndex, bPlayDialog);
	b2 = CDGRI.MaxUpgrade > Outer.GetPurchaseHelper().GetItemUpgradeLevelByClassName(SelectedItem.ClassName);

	return (b1 && b2);
}

function DoAutoPurchase()
{
	local int LoadoutIndex, ItemIndex;
	local int i, j, k;
	local int PotentialDosh, PotentialBlocks;
	local int Purchased, Failed;
	local STraderItem TempTraderItem;
	local array<int> IndexList;
	local Array <STraderItem> LoadoutWeapons;
	local bool bSuccess;
	local string ClientMessage;

	GetTraderItems();
	LoadoutIndex = LoadoutList.Find('Perk', CurrentPerk.GetPerkClass());

	if(LoadoutIndex == INDEX_NONE)
	{
		`cdlog("!!!Autobuy load out path not set!!!");
		return;
	}

	for(i=0; i<LoadoutList[LoadoutIndex].WeapDef.length; i++)
	{
		if(!Outer.IsAllowedWeapon(LoadoutList[LoadoutIndex].WeapDef[i], false, false))
		{
			continue;
		}

		ItemIndex = TraderItems.SaleItems.Find('WeaponDef', LoadoutList[LoadoutIndex].WeapDef[i]);
		if(ItemIndex == INDEX_NONE)
		{
			`cdlog("ERROR: Failed to register LoadoutWeapon: " $ string(LoadoutList[LoadoutIndex].WeapDef[i]));
			continue;
		}

		LoadoutWeapons.AddItem(TraderItems.SaleItems[ItemIndex]);
	}

	for(i=0; i<LoadoutWeapons.length; ++i)
	{
		if(DoIOwnThisWeapon(LoadoutWeapons[i]))
		{
			continue;
		}

		if(IsInOwnedItemList(LoadoutWeapons[i].DualClassName) || IsInOwnedItemList(LoadoutWeapons[i].SingleClassName))
		{
			`cdlog(string(i) $ ": Access Denied to purchase both Dual and Single pistols");
			continue;
		}

		if(GetCanAfford( GetAdjustedBuyPriceFor(LoadoutWeapons[i]) + DoshBuffer ) && CanCarry( LoadoutWeapons[i] ))
		{
			PurchaseWeapon(LoadoutWeapons[i]);
			Purchased += 1;
			continue;
		}

		PotentialDosh = TotalDosh;
		PotentialBlocks = TotalBlocks;
		IndexList.Remove(0, IndexList.length);

		for(j=0; j<OwnedItemList.length; ++j)
		{
			if (LoadoutWeapons.Find('WeaponDef', OwnedItemList[j].DefaultItem.WeaponDef) != INDEX_NONE ||
				OwnedItemList[j].DefaultItem.WeaponDef == class'KFWeapDef_9mm' ||
				OwnedItemList[j].DefaultItem.WeaponDef == class'KFWeapDef_HRG_93R')
			{
				continue;
			}

			TempTraderItem = OwnedItemList[j].DefaultItem;
			PotentialDosh += OwnedItemList[j].SellPrice;
			PotentialBlocks -= MyKFIM.GetDisplayedBlocksRequiredFor(TempTraderItem);
			TempTraderItem = LoadoutWeapons[i];
			IndexList.AddItem(j);

			if(TempTraderItem.WeaponDef.default.BuyPrice <= PotentialDosh && PotentialBlocks + MyKFIM.GetDisplayedBlocksRequiredFor(TempTraderItem) <= MaxBlocks)
			{
				for(k=0; k<IndexList.length; k++)
				{
					SellWeapon(OwnedItemList[IndexList[k]], IndexList[k]);
				}
				bSuccess = true;
				break;
			}
		}

		if(!bSuccess)
		{
			`cdlog(string(i) $ ": No potential...");
			Failed += 1;
			continue;
		}

		PurchaseWeapon(LoadoutWeapons[i]);
		Purchased += 1;
	}

	if(Failed > 0)
	{
		if(Purchased > 0)
			ClientMessage = "<local>CD_AutoPurchaseHelper.AutoTraderPartialSuccessMsg</local>";
		else
			ClientMessage = "<local>CD_AutoPurchaseHelper.AutoTraderFailMsg</local>";
	}
	else
	{
		if(!StartAutoFill())
			ClientMessage = "<local>CD_AutoPurchaseHelper.AutoFillFailMsg</local>";

		else if(Purchased > 0)
			ClientMessage = "<local>CD_AutoPurchaseHelper.AutoTraderCompleteSuccessMsg</local>";
		else
			ClientMessage = "<local>CD_AutoPurchaseHelper.AutoTraderNullMsg</local>";
	}

	MyKFIM.ServerCloseTraderMenu();	
	Outer.ShowMessageBar('Game', ClientMessage, , true);
}

/* #62: what the perk's auto-trader list still costs, without buying anything. Weapons already owned (or the
   other half of a single/dual pair) are skipped, like DoAutoPurchase does. FillCost is ammo, armor and grenades
   for what is owned now. bHeavy: the missing weapons do not fit without selling. false: no list for this perk. */
function bool EstimatePlan(out int WeaponCost, out int Missing, out int FillCost, out int bHeavy)
{
	local int LoadoutIndex, ItemIndex, i, Blocks;
	local STraderItem Item;

	WeaponCost = 0;
	Missing = 0;
	FillCost = 0;
	bHeavy = 0;
	if ( CurrentPerk == None || MyKFIM == None )
	{
		return false;
	}
	LoadoutIndex = LoadoutList.Find('Perk', CurrentPerk.GetPerkClass());
	if ( LoadoutIndex == INDEX_NONE || LoadoutList[LoadoutIndex].WeapDef.Length == 0 )
	{
		return false;
	}
	GetTraderItems();
	Blocks = TotalBlocks;
	for ( i = 0; i < LoadoutList[LoadoutIndex].WeapDef.Length; i++ )
	{
		if ( LoadoutList[LoadoutIndex].WeapDef[i] == None || !Outer.IsAllowedWeapon(LoadoutList[LoadoutIndex].WeapDef[i], false, false) )
		{
			continue;
		}
		ItemIndex = TraderItems.SaleItems.Find('WeaponDef', LoadoutList[LoadoutIndex].WeapDef[i]);
		if ( ItemIndex == INDEX_NONE )
		{
			continue;
		}
		Item = TraderItems.SaleItems[ItemIndex];
		if ( DoIOwnThisWeapon(Item) || IsInOwnedItemList(Item.DualClassName) || IsInOwnedItemList(Item.SingleClassName) )
		{
			continue;
		}
		WeaponCost += GetAdjustedBuyPriceFor(Item);
		Blocks += MyKFIM.GetDisplayedBlocksRequiredFor(Item);
		Missing++;
	}
	FillCost = GetAutoFillCost();
	bHeavy = ( Blocks > MaxBlocks ) ? 1 : 0;
	return true;
}

/* Loadout Registoration */
function ServerReceiveLoadoutList(class<KFPerk> Perk, class<KFWeaponDefinition> WeapDef, bool bInit, int Priority, int DefLen)
{
	local int i;
	
	if(bInit)
	{
		LoadoutList.Remove(0, LoadoutList.length);
	}

	// from the client: the numbers decide the size of the list
	DefLen = Min(DefLen, MAX_LOADOUT_WEAPONS);
	if(Perk == None || Priority < 0 || Priority >= DefLen)
	{
		return;
	}

	i = LoadoutList.Find('Perk', Perk);
	if(i == INDEX_NONE)
	{
		if(LoadoutList.length >= MAX_LOADOUT_PERKS)
		{
			return;
		}
		LoadoutList.Add(1);
		i = LoadoutList.length-1;
		LoadoutList[i].Perk = Perk;
	}

	if(Priority == 0)
	{
		LoadoutList[i].WeapDef.Remove(0, LoadoutList[i].WeapDef.length);
		LoadoutList[i].WeapDef.Add(DefLen);
	}

	LoadoutList[i].WeapDef[Priority] = WeapDef;
}

function RemoveLoadoutList(int idx, class<KFPerk> Perk)
{
	local int i;

	i = LoadoutList.Find('Perk', Perk);
	if(i == INDEX_NONE)
	{
		`cdlog("Remove nothing! error");
	}
	else if(idx >= 0 && idx < LoadoutList[i].WeapDef.length)
	{
		LoadoutList[i].WeapDef.Remove(idx, 1);
	}
}

function SwitchLoadoutList(int i, int j, class<KFPerk> Perk)
{
	local int idx;
	local class<KFWeaponDefinition> TempWeapDef;

	idx = LoadoutList.Find('Perk', Perk);
	if(idx == INDEX_NONE || Min(i, j) < 0 || LoadoutList[idx].WeapDef.length <= Max(i, j))
	{
		`cdlog("Failed to switch loadout order");
		return;
	}

	TempWeapDef = LoadoutList[idx].WeapDef[i];
	LoadoutList[idx].WeapDef[i] = LoadoutList[idx].WeapDef[j];
	LoadoutList[idx].WeapDef[j] = TempWeapDef;
}

