class xUI_CycleMenu_Preset extends KFGUI_MultiComponent
	within xUI_CycleMenu
	DependsOn(CD_CycleScorer);
	
`include(CD_UTF16LE.uci)

var KFGUI_CheckBox FavoriteFilter;
var KFGUI_ComboBox TierFilter;       // All / S / A / B / C / D (#25)
var bool bListDirty;                 // rebuild the list on the next draw
var bool bAllScored;                 // until then a few cycles are scored per frame (on a server the client has no scores yet)
var KFGUI_ColumnList CycleList;
var KFGUI_RightClickMenu CycleRClicker;
var editinline export KFGUI_RightClickMenu CycleRightClick;

var int SelectedCycleIndex;

function InitMenu()
{
	local int i;

	super.InitMenu();

	CycleList = KFGUI_ColumnList(FindComponentID('Cycle'));
	CycleList.Columns.AddItem(newFColumnItem("", 0.025f));
	CycleList.Columns.AddItem(newFColumnItem(class'xUI_AdminMenu'.default.NameHeader, 0.29f));
	CycleList.Columns.AddItem(newFColumnItem(TierHeader, 0.06f));
	CycleList.Columns.AddItem(newFColumnItem(ScoreHeader, 0.08f));
	CycleList.Columns.AddItem(newFColumnItem(VsHoEHeader, 0.08f));   // times KF2's Hell on Earth
	CycleList.Columns.AddItem(newFColumnItem(AuthorHeader, 0.30f));
	CycleList.Columns.AddItem(newFColumnItem(DateHeader, 0.165f));
	CycleRClicker = KFGUI_RightClickMenu(FindComponentID('CycleRClicker'));

	TierFilter = KFGUI_ComboBox(FindComponentID('TierFilter'));
	TierFilter.Values.AddItem(AllTiersString);
	TierFilter.Values.AddItem("S");
	TierFilter.Values.AddItem("A");
	TierFilter.Values.AddItem("B");
	TierFilter.Values.AddItem("C");
	TierFilter.Values.AddItem("D");
	TierFilter.SelectedIndex = 0;
	TierFilter.ToolTip = TierFilterToolTip;
	bListDirty = true;

	CycleRightClick.ItemRows.Add(13);
	CycleRightClick.ItemRows[0].Text = AddToFavorites;
	for(i=1; i<11; i++)
	{
		CycleRightClick.ItemRows[i].Text = Repl(AnalyzeWaveString, "%s", string(i));
	}
	CycleRightClick.ItemRows[11].Text = AnalyzeMatchString;
	CycleRightClick.ItemRows[12].Text = ScoreDetailsString;
}

function DrawMenu()
{
	local int i, skipped;
	local string S, SortS, TierS, ScoreS, HoES;
	local bool bFavorite;
	local CD_SpawnCycle_Preset SpawnCyclePreset;
	local CD_SpawnCycleCatalog Catalog;
	local CD_CycleScorer.CycleScore Score, NoScore;

	Super.DrawMenu();
	
	FavoriteFilter = KFGUI_CheckBox(FindComponentID('FavoriteFilter'));
	FavoriteFilter.ToolTip=FavoriteFilterToolTip;
	FavoriteFilter.bChecked = bFiltered;
	DrawBoxDescription(FavoriteFilterString, FavoriteFilter, 0.4);

	if (!bAllScored && GetCDPC().SpawnCycleCatalog != None)
	{
		bAllScored = GetCDPC().SpawnCycleCatalog.ScoreMore(2);
		bListDirty = bListDirty || bAllScored;
	}

	if(bListDirty || (CycleList.ListCount == 0 && !FavoriteFilter.bChecked && TierFilter.SelectedIndex == 0))
	{
		CycleList.EmptyList();
		Catalog = GetCDPC().SpawnCycleCatalog;
		bListDirty = (Catalog == none || Catalog.SpawnCyclePresetList.length == 0);
		for(i=0; i<Catalog.SpawnCyclePresetList.length; i++)
		{
			SpawnCyclePreset = Catalog.SpawnCyclePresetList[i];
			S = SpawnCyclePreset.GetName();
			bFavorite = (FavoriteCycles.Find(S) != INDEX_NONE);
			if(FavoriteFilter.bChecked && !bFavorite)
			{
				++skipped;
				continue;
			}
			// Difficulty score at the baseline (#25), computed once per cycle
			Score = NoScore;
			if (Catalog.IsPresetScored(i) && Catalog.GetPresetScore(i, Score))
			{
				if (TierFilter.SelectedIndex > 0 && Score.Tier != TierFilter.GetCurrent())
				{
					++skipped;
					continue;
				}
				TierS = Score.Tier;
				ScoreS = class'CD_CycleScorer'.static.FormatScore(Score.Score);
				HoES = "x" $ Catalog.GetScorer().VsHoE(Score.Score);
			}
			else
			{
				if (TierFilter.SelectedIndex > 0)
				{
					++skipped;
					continue;
				}
				TierS = Catalog.IsPresetScored(i) ? "-" : "...";
				ScoreS = TierS;
				HoES = TierS;
			}
			// Sort keys: hardest Tier first, scores as numbers
			SortS = (bFavorite ? "0" : "1") $ "\n" $ S
				$ "\n" $ (Score.bValid ? string(Catalog.GetScorer().TierIndex(Score.Tier)) : "9")
				$ "\n" $ (Score.bValid ? class'CD_CycleScorer'.static.ScoreSortKey(Score.Score) : "00000")
				$ "\n" $ (Score.bValid ? class'CD_CycleScorer'.static.ScoreSortKey(Score.Score) : "00000")
				$ "\n" $ SpawnCyclePreset.GetAuthor()
				$ "\n" $ SpawnCyclePreset.GetDate();
			S = (bFavorite ? `HEART_EMOJI : "") $ "\n" $ S;
			S $= "\n" $ TierS $ "\n" $ ScoreS $ "\n" $ HoES;
			S $= "\n" $ SpawnCyclePreset.GetAuthor();
			S $= "\n" $ SpawnCyclePreset.GetDate();
			CycleList.AddLine(S, 0, SortS);
		}
	}
}

function SelectedCycleRow(KFGUI_ListItem Item, int Row, bool bRight, bool bDblClick)
{
	local string CycleName;

	if(Row < 0) return;

	SelectedCycleIndex = Row;
	CycleName = CycleList.GetFromIndex(Row).GetDisplayStr(1);

	if(bDblClick)
	{
		GetCDPC().SetSpawnCycle(CycleName);
	}
	else if(bRight)
	{
		CycleRightClick.ItemRows[0].Text = (FavoriteCycles.Find(CycleName) == INDEX_NONE) ? AddToFavorites : RemoveFromFavorites;
		CycleRightClick.OpenMenu(Self);
	}
}

function ClickedRow(int Row)
{
	local string CycleName;
	CycleName = CycleList.GetFromIndex(SelectedCycleIndex).GetDisplayStr(1);

	if(Row == 0)
	{
		ToggleFavorite(CycleName);
	}
	else if(Row < 11)
	{
		SetAnalyzeOptions(CycleName, Row, 12);
		RunAnalyze();
	}
	else if(Row == 11)
	{
		SetAnalyzeOptions(CycleName, 0, 12);
		RunAnalyze();
	}
	else if(Row == 12)
	{
		ShowScoreDetails(CycleName);
	}
}

/* Score, Tier, tags and the metrics that add the most, in the chat (this player only). */
function ShowScoreDetails(string CycleName)
{
	local CD_SpawnCycleCatalog Catalog;
	local CD_CycleScorer.CycleScore Score;
	local int Index;

	Catalog = GetCDPC().SpawnCycleCatalog;
	Index = Catalog.FindPresetIndex(CycleName);
	if (Index == INDEX_NONE)
	{
		return;
	}
	Catalog.GetPresetScore(Index, Score);
	GetCDPC().ClientMessage(GetCDPC().LocalizeSentence(Catalog.GetScorer().Describe(CycleName, Score, true)), 'CDEcho');
}

function ToggleFavorite(string CycleName)
{
	if(FavoriteCycles.Find(CycleName) != INDEX_NONE)
	{
		FavoriteCycles.RemoveItem(CycleName);
	}
	else if(CycleName != "")
	{
		FavoriteCycles.AddItem(CycleName);
	}
	Outer.SaveConfig();
	CycleList.EmptyList();
	bListDirty = true;
}

function TierFilterChanged(KFGUI_ComboBox Sender)
{
	bListDirty = true;
}

function ToggleCheckBox(KFGUI_CheckBox Sender)
{
	switch (Sender.ID)
	{
		case 'FavoriteFilter':
			CycleList.EmptyList();
			bListDirty = true;
			bFiltered = Sender.bChecked;
			Outer.SaveConfig();
			break;
	}
}

defaultproperties
{
	ID="CycleMenu_Preset"

	Begin Object Class=KFGUI_CheckBox Name=FavoriteFilter
		XPosition=0.05
		YPosition=0.05
		ID="FavoriteFilter"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(FavoriteFilter)

	Begin Object Class=KFGUI_ComboBox Name=TierFilterBox
		ID="TierFilter"
		XPosition=0.75
		YPosition=0.045
		XSize=0.20
		YSize=0.045
		OnComboChanged=TierFilterChanged
	End Object
	Components.Add(TierFilterBox)

	Begin Object Class=KFGUI_ColumnList Name=Cycle
		XPosition=0.05
		YPosition=0.10
		XSize=0.90
		YSize=0.80
		ID="Cycle"
		OnSelectedRow=SelectedCycleRow
		bCanSortColumn=true
		bOpaque=true
	End Object
	Components.Add(Cycle)

	Begin Object Class=KFGUI_RightClickMenu Name=CycleRClicker
		ID="RClick"
		OnSelectedItem=ClickedRow
	End Object
	CycleRightClick=CycleRClicker
}
