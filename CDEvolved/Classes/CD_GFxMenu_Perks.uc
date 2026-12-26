class CD_GFxMenu_Perks extends KFGFxMenu_Perks;

//	for Perk Restriction
function PerkChanged( byte NewPerkIndex, bool bClickedIndex)
{
	local class<KFPerk> Perk;
	local CD_GameReplicationInfo CDGRI;
	local CD_PlayerController CDPC;
	local int Kept;

	if(KFPC != none)
	{
		CDGRI = CD_GameReplicationInfo(KFPC.WorldInfo.GRI);
		CDPC = CD_PlayerController(KFPC);

		if(MyKFPRI != none && CDGRI != none)
		{
			Perk = KFPC.PerkList[NewPerkIndex].PerkClass;

			//	Level filter
			if(CDPC.IsRestrictedLevel(KFPC.PerkList[NewPerkIndex].PerkLevel, Perk))
				KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.LevelRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.LevelRequirementMsg);

			//	Authorized Perk filter
			else if( CDPC.IsRestrictedPerk(Perk) )
				KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.PerkRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.AuthorityErrorMsg $ Mid(string(Perk), 7));

			//	Sole Perks System
			else if( CDGRI.bMatchHasBegun && CDGRI.bEnableSolePerksSystem && !CDGRI.ControlSolePerks(KFPC, Perk) )
				KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.PerkRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.SecondString @ Mid(string(Perk), 7) @ class'CDEvolved.CD_PlayerController'.default.NotAllowedString);

			else
			{
				Kept = CDPC.GetProfilePerk();
				super.PerkChanged(NewPerkIndex, bClickedIndex);
				if(bClickedIndex && LastPerkIndex == NewPerkIndex)
					CDPC.NotePerkChoice(NewPerkIndex, Kept);
			}
		}
	}
}

/* The screen gives the row of its list */
function Callback_PerkSelected(byte NewPerkIndex, bool bClickedIndex)
{
	super.Callback_PerkSelected(CD_GFxPerksContainer_Selection(SelectionContainer).PerkOfRow(NewPerkIndex), bClickedIndex);
}

/* KF2 replaces a perk that is not offered by its own order of perks; the first one offered is taken here */
function OnOpen()
{
	KFPC = KFPlayerController(GetPC());
	if(CD_PlayerController(KFPC) != none && !CD_PlayerController(KFPC).IsPerkOffered(KFPC.PerkList[KFPC.SavedPerkIndex].PerkClass))
		KFPC.CheckCurrentPerkAllowed();

	super.OnOpen();
}

/* "New skills" only for the perks on the list: the message of a perk that cannot be opened would come back every time */
function CheckTiersForPopup()
{
	local byte bTierUnlocked;
	local int i, UnlockedPerkLevel;

	for(i=0; i<KFPC.PerkList.Length; i++)
	{
		class'KFPerk'.static.LoadTierUnlockFromConfig(KFPC.PerkList[i].PerkClass, bTierUnlocked, UnlockedPerkLevel);
		if(bool(bTierUnlocked) && KFPC.PerkList[i].PerkLevel >= UnlockedPerkLevel && !CD_PlayerController(KFPC).IsPerkOffered(KFPC.PerkList[i].PerkClass))
			return;
	}
	super.CheckTiersForPopup();
}

/* KF2 writes the perk to the profile and saves it here. One of the four extra perks is chosen first,
   as KF2 does it but without the profile, so nothing is left to write. */
event OnClose()
{
	if(CD_PlayerController(KFPC) != none && bModifiedPerk && LastPerkIndex != KFPC.SavedPerkIndex &&
		CD_PlayerController(KFPC).IsExtraPerk(KFPC.PerkList[LastPerkIndex].PerkClass))
	{
		SavePerkData();
		if(!bChangesMadeDuringLobby && KFPC.CanUpdatePerkInfo())
			KFPC.NotifyPerkUpdated();

		SelectionContainer.SavePerk(LastPerkIndex);
		bModifiedPerk = false;
		bModifiedSkills = false;
	}
	super.OnClose();
}

//	for skill restrict

function Callback_SkillSelected( byte TierIndex, byte SkillIndex )
{
	local int index;
	local class<KFPerk> Perk;

	if ( KFPC != none )
  	{
  		
		index = TierIndex*2 + SkillIndex - 1;
		Perk = KFPC.CurrentPerk.GetPerkClass();

		if( CD_PlayerController(KFPC).IsRestrictedSkill(Perk, index) )
		{
			KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.SkillRestrictionMsg, class'CD_PlayerController'.static.SkillBanMessage(Perk, index) @ class'CDEvolved.CD_PlayerController'.default.BannedString);
			DetailsContainer.UpdateDetails( KFPC.CurrentPerk.Class, SelectedSkillsHolder, false, false, true );
			return;
		}
	  	
		super.Callback_SkillSelected(TierIndex, SkillIndex);
  	}
}

function Callback_ReadyClicked( bool bReady )
{
	local CD_PlayerController CDPC;

	CDPC = CD_PlayerController(GetPC());
	CD_GFxManager(CDPC.MyGFxManager).ReadyFilter(CDPC, bReady);
}

function OnPrevSecondaryWeaponPressed()
{
	local CD_PlayerController CDPC;
	local CD_GameReplicationInfo CDGRI;

	CDPC = CD_PlayerController(GetPC());
	CDGRI = CD_GameReplicationInfo(CDPC.WorldInfo.GRI);

	if(CDPC.IsAllowedWeapon(class'KFGame.KFWeapDef_HRG_93R', CDGRI.BossWaveComes(), false))
	{
		super.OnPrevSecondaryWeaponPressed();
	}
	else
	{
		KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.WeaponRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.AuthorityErrorMsg $ class'KFGameContent.KFWeap_HRG_93R'.default.ItemName);
	}
}

function OnNextSecondaryWeaponPressed()
{
	local CD_PlayerController CDPC;
	local CD_GameReplicationInfo CDGRI;

	CDPC = CD_PlayerController(GetPC());
	CDGRI = CD_GameReplicationInfo(CDPC.WorldInfo.GRI);

	if(CDPC.IsAllowedWeapon(class'KFGame.KFWeapDef_HRG_93R', CDGRI.BossWaveComes(), false))
	{
		super.OnNextSecondaryWeaponPressed();
	}
	else
	{
		KFPC.ShowConnectionProgressPopup(PMT_AdminMessage, class'CDEvolved.CD_PlayerController'.default.WeaponRestrictionMsg, class'CDEvolved.CD_PlayerController'.default.AuthorityErrorMsg $ class'KFGameContent.KFWeap_HRG_93R'.default.ItemName);
	}
}

defaultproperties
{
	SubWidgetBindings(1)=(WidgetName="SelectionContainer",WidgetClass=class'CDEvolved.CD_GFxPerksContainer_Selection')
}
