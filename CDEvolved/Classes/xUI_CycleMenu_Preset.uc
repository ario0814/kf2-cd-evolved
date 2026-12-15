class xUI_CycleMenu_Preset extends KFGUI_MultiComponent
	within xUI_CycleMenu
	DependsOn(CD_CycleScorer);
	
`include(CD_UTF16LE.uci)

var KFGUI_CheckBox FavoriteFilter;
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
	CycleList.Columns.AddItem(newFColumnItem(class'xUI_AdminMenu'.default.NameHeader, 0.355f));
	CycleList.Columns.AddItem(newFColumnItem(TierHeader, 0.07f));
	CycleList.Columns.AddItem(newFColumnItem(ScoreHeader, 0.09f));
	CycleList.Columns.AddItem(newFColumnItem(AuthorHeader, 0.27f));
	CycleList.Columns.AddItem(newFColumnItem(DateHeader, 0.19f));
	CycleRClicker = KFGUI_RightClickMenu(FindComponentID('CycleRClicker'));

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
	local string S, SortS, TierS, ScoreS;
	local bool bFavorite;
	local CD_SpawnCycle_Preset SpawnCyclePreset;
	local CD_SpawnCycleCatalog Catalog;
	local CD_CycleScorer.CycleScore Score;

	Super.DrawMenu();
	
	FavoriteFilter = KFGUI_CheckBox(FindComponentID('FavoriteFilter'));
	FavoriteFilter.ToolTip=FavoriteFilterToolTip;
	FavoriteFilter.bChecked = bFiltered;
	DrawBoxDescription(FavoriteFilterString, FavoriteFilter, 0.4);

	if(CycleList.ListCount != GetCDPC().SpawnCycleCatalog.SpawnCyclePresetList.length)
	{
		CycleList.EmptyList();
		Catalog = GetCDPC().SpawnCycleCatalog;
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
			if (Catalog.GetPresetScore(i, Score))
			{
				TierS = Score.Tier;
				ScoreS = class'CD_CycleScorer'.static.FormatScore(Score.Score);
			}
			else
			{
				TierS = "-";
				ScoreS = "-";
			}
			// Sort keys: hardest Tier first, scores as numbers
			SortS = (bFavorite ? "0" : "1") $ "\n" $ S
				$ "\n" $ (Score.bValid ? string(Catalog.GetScorer().TierIndex(Score.Tier)) : "9")
				$ "\n" $ (Score.bValid ? class'CD_CycleScorer'.static.ScoreSortKey(Score.Score) : "00000")
				$ "\n" $ SpawnCyclePreset.GetAuthor()
				$ "\n" $ SpawnCyclePreset.GetDate();
			S = (bFavorite ? `HEART_EMOJI : "") $ "\n" $ S;
			S $= "\n" $ TierS $ "\n" $ ScoreS;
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
}

function ToggleCheckBox(KFGUI_CheckBox Sender)
{
	switch (Sender.ID)
	{
		case 'FavoriteFilter':
			CycleList.EmptyList();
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
