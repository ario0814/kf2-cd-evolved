class CD_GFxTraderContainer_Filter extends KFGFxTraderContainer_Filter;

// The trader's perk tabs: only the perks this match offers, then the off-perk tab. The screen counts its
// own tabs, PerkList always has all ten: Rows holds the perk's number for each tab.
var array<byte> Rows;

function SetPerkFilterData(byte FilterIndex)
{
	local int i;
	local GFxObject DataProvider, FilterObject;
	local CD_PlayerController CDPC;

	SetBool("filterVisibliity", true);

	CDPC = CD_PlayerController(GetPC());
	if(CDPC == none || KFPlayerReplicationInfo(CDPC.PlayerReplicationInfo) == none)
	{
		return;
	}

	Rows.Length = 0;
	DataProvider = CreateArray();
	for(i=0; i<CDPC.PerkList.Length; i++)
	{
		if(!CDPC.IsPerkOffered(CDPC.PerkList[i].PerkClass))
		{
			continue;
		}
		FilterObject = CreateObject("Object");
		FilterObject.SetString("source", "img://"$CDPC.PerkList[i].PerkClass.static.GetPerkIconPath());
		FilterObject.SetBool("isMyPerk", CDPC.PerkList[i].PerkClass == CDPC.CurrentPerk.class);
		DataProvider.SetElementObject(Rows.Length, FilterObject);
		Rows.AddItem(byte(i));
	}
	FilterObject = CreateObject("Object");
	FilterObject.SetString("source", "img://"$class'KFGFxObject_TraderItems'.default.OffPerkIconPath);
	DataProvider.SetElementObject(Rows.Length, FilterObject);
	Rows.AddItem(byte(CDPC.PerkList.Length));

	SetInt("selectedIndex", RowOfPerk(KFPlayerReplicationInfo(CDPC.PlayerReplicationInfo).NetPerkIndex));
	SetString("filterText", (FilterIndex < CDPC.PerkList.Length) ? CDPC.PerkList[FilterIndex].PerkClass.default.PerkName : OffPerkString);
	SetObject("filterSource", DataProvider);
}

function int RowOfPerk(int PerkIndex)
{
	return Max(0, Rows.Find(byte(PerkIndex)));
}

/* The perk's number for a tab; PerkList.Length for the off-perk tab */
function int PerkOfRow(int Row)
{
	return (Row >= 0 && Row < Rows.Length) ? int(Rows[Row]) : Row;
}
