class CD_GFxMenu_Trader extends KFGFxMenu_Trader;

//	Restrict Perk
function Callback_PerkChanged(int PerkIndex)
{
	local class<KFPerk> Perk;
	local CD_GameReplicationInfo CDGRI;
	local CD_PlayerController CDPC;
	local int Kept;

	if(MyKFPC != none)
	{
		CDGRI = CD_GameReplicationInfo(MyKFPC.WorldInfo.GRI);
		CDPC = CD_PlayerController(MyKFPC);

		if(MyKFPRI != none && CDGRI != none)
		{
			Perk = MyKFPC.PerkList[PerkIndex].PerkClass;

			if( CDPC.IsRestrictedLevel(MyKFPC.PerkList[PerkIndex].PerkLevel, Perk) )
				MyKFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.LevelRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.LevelRequirementMsg);

			else if( CDPC.IsRestrictedPerk(Perk) )
				MyKFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.PerkRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.AuthorityErrorMsg $ Mid(string(Perk), 7));

			else if(CDGRI.bMatchHasBegun && CDGRI.bEnableSolePerksSystem && !CDGRI.ControlSolePerks(MyKFPC, Perk))
				MyKFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.PerkRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.SecondString @ Mid(string(Perk), 7) @ class'CDEvolved.CD_PlayerController'.default.NotAllowedString);

			else
			{
				Kept = CDPC.GetProfilePerk();
				super.Callback_PerkChanged(PerkIndex);
				CDPC.NotePerkChoice(PerkIndex, Kept);
			}
		}
	}
}

/* The perk tabs are counted by the screen: from the tab to the perk's number, and back */
function Callback_FilterChanged(int FilterIndex)
{
	if(CurrentTab == TI_Perks)
		FilterIndex = CD_GFxTraderContainer_Filter(FilterContainer).PerkOfRow(FilterIndex);

	super.Callback_FilterChanged(FilterIndex);
}

function RefreshShopItemList( TabIndices TabIndex, byte FilterIndex )
{
	super.RefreshShopItemList(TabIndex, FilterIndex);

	if(TabIndex == TI_Perks && ShopContainer != none && FilterContainer != none)
		FilterContainer.SetInt("selectedFilter", CD_GFxTraderContainer_Filter(FilterContainer).RowOfPerk(FilterIndex));
}

defaultproperties
{
	SubWidgetBindings(1)=(WidgetName="filterContainer",WidgetClass=class'CDEvolved.CD_GFxTraderContainer_Filter')
	SubWidgetBindings(2)=(WidgetName="ShopContainer",WidgetClass=Class'CDEvolved.CD_GFxTraderContainer_Store')
	SubWidgetBindings(5)=(WidgetName="itemDetailsContainer",WidgetClass=class'CDEvolved.CD_GFxTraderContainer_ItemDetails')
}