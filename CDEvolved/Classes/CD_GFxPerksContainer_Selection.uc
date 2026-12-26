class CD_GFxPerksContainer_Selection extends KFGFxPerksContainer_Selection;

// The perk screen's list: only the perks this match offers. The screen counts its own rows, PerkList
// always has all ten: Rows holds the perk's number for each row.
var array<byte> Rows;

function UpdatePerkSelection(byte SelectedPerkIndex)
{
	local int i;
	local GFxObject DataProvider, TempObj;
	local CD_PlayerController CDPC;
	local class<KFPerk> PerkClass;
	local byte bTierUnlocked;
	local int UnlockedPerkLevel;

	CDPC = CD_PlayerController(GetPC());
	if(CDPC == none)
	{
		return;
	}

	Rows.Length = 0;
	DataProvider = CreateArray();
	for(i=0; i<CDPC.PerkList.Length; i++)
	{
		PerkClass = CDPC.PerkList[i].PerkClass;
		if(!CDPC.IsPerkOffered(PerkClass))
		{
			continue;
		}
		class'KFPerk'.static.LoadTierUnlockFromConfig(PerkClass, bTierUnlocked, UnlockedPerkLevel);
		TempObj = CreateObject("Object");
		TempObj.SetInt("PerkLevel", CDPC.PerkList[i].PerkLevel);
		TempObj.SetString("Title", PerkClass.default.PerkName);
		TempObj.SetString("iconSource", "img://"$PerkClass.static.GetPerkIconPath());
		TempObj.SetBool("bTierUnlocked", bool(bTierUnlocked) && CDPC.PerkList[i].PerkLevel >= UnlockedPerkLevel);
		TempObj.SetBool("bPerkAllowed", true);
		DataProvider.SetElementObject(Rows.Length, TempObj);
		Rows.AddItem(byte(i));
	}
	SetObject("perkData", DataProvider);
	i = Max(0, Rows.Find(SelectedPerkIndex));
	SetInt("SelectedIndex", i);
	SetInt("ActiveIndex", i);

	UpdatePendingPerkInfo(SelectedPerkIndex);
}

/* The perk's number for a row of the screen */
function byte PerkOfRow(byte Row)
{
	return (Row < Rows.Length) ? Rows[Row] : Row;
}
