Class xUI_MapVote extends xUI_MenuBase;

var xVotingReplication RepInfo;

var KFGUI_ColumnList CurrentVotes, MapList, GameModeList;
var KFGUI_ColumnList StatsList, CategoryKillList, WeapDmgList, ZedKillList;
var KFGUI_ColumnList TakenList, LargeList, WaveList, DeathList; // Details (ROADMAP #23)
var KFGUI_Button Details;
var KFGUI_ColumnList ContribList, ContribItemList; // Contribution (ROADMAP #23)
var KFGUI_ColumnList PerkList;                      // Perk detail (ROADMAP #37)
var KFGUI_TextField ContribNote;
var KFGUI_Button Contrib;
var KFGUI_Button Trends;   // damage and health over each wave (#28)
var KFGUI_ComboBox PlayerChoice;                 // whose numbers the stats tabs show (ShareStats)
var array<PlayerReplicationInfo> ChoicePRIs;
var PlayerReplicationInfo ViewPRI;
var KFGUI_RightClickMenu MapRClicker;
var editinline export KFGUI_RightClickMenu MapRightClick;
var KFGUI_Button TeamAward, PlayerStats, MapVote, RecordsButton, CloseButton;
var KFGUI_ComboBox GameModeCombo;

var int SelectedMapIndex, SelectedModeIndex;
var bool bListUpdate;
var bool bComparePast;   // FillPlayerStatsLists is showing the player's own numbers
var bool bFirstTime;
var name CurState;

/*** Localization ***/
//	MapVote
var localized string WeeklyRecommendString; // the Weekly CD cycle (#12, #25)
var localized string RecommendedCyclesString; // measured or similar cycles (#25)
var localized string CloseButtonToolTip;
var localized string ColumnMapName;
// the map vote's map info (#43)
var localized string ColumnPlays, MapInfoTitle, MapInfoNone, MapInfoMatches, MapInfoWaves, MapInfoWavesNoWipe, MapInfoPlays, MapInfoLast;
var localized string MapLevelFew, MapLevelEasy, MapLevelNormal, MapLevelHard;
var localized string ColumnGame;
var localized string ColumnNumVotes;
var localized string ColumnGameMode;
var localized string MatchResultButtonText;
var localized string ResultButtonToolTip;
var localized string VoteMapString;
var localized string AdminForceString;
var localized string GameModeLabelString;
var localized string GameModeToolTip;

//	Result
var localized string TeamAwardButtonText;
var localized string PlayerStatsButtonText;
var localized string MapVoteButtonText;
var localized string DamageDealtString;
var localized string HitAccuracyString;
var localized string KillsString;
var localized string HuskKillsString;
var localized string HealthString;
var localized string HSAccuracyString;
var localized string LargeKillsString;
var localized string DamageTakenString;
var localized string DamageDealerString;
var localized string PrecisionString;
var localized string ZedSlayerString;
var localized string HuskSlayerString;
var localized string MedicineMasterString;
var localized string HeadPopperString;
var localized string GiantSlayerString;
var localized string GuardianString;
var localized string HealsGivenString;
var localized string HealsReceivedString;
var localized string RobotKillsString;
var localized string BossKillsString;
var localized string TotalKillsString;
var localized string MediumKillsString;
var localized string TrashKillsString;

//	PlayerStats
var localized string StatsString;
var localized string CategoryString;
var localized string DeathsString;
var localized string RagedString, PastAvgString;
var localized string DetailsButtonText, TakenSourceString, HitsString, ArmorString, UnragedString, AvgTTKString, WaveColumnString, DeathCauseString, DetailWaitingString;
var localized string PlayerChoiceToolTip;
var localized string TrendsButtonText, TrendsDamageString, TrendsHealthString, TrendsMaxString, TrendsBossString, TrendsLoopString, TrendsAttemptString, TrendsRunningString, TrendsNoneString, TrendsScoreString;
var localized string WeapDPSString, WeapPerAmmoString, WeapLargeTimeString;
var localized string DoshSpentString, DoshTossedString, DoshPickedString, DoshCarriedString;
var localized string ContribButtonText, ContribPlayerString, ContribPerkString, ContribItemString, ContribValueString, ContribShareString, ContribNoteString, ContribSoloNoteString;
var localized string PerkItemString, PerkNowString, PerkPastString;
var transient string MapDisplayName, LargeKillsLabel;
// wipe analysis (#36) under the trend charts, parsed when the rows change
var transient string WipeRowsSeen;
// the map info lines (#43), made again when the map or the server's reply changes
var transient int MapInfoFor;
var transient string MapInfoSeen;
var transient array<string> MapInfoLines;
var transient array<string> WipeKinds, WipeTimes, WipeTexts;

function InitMenu()
{
	GameModeCombo = KFGUI_ComboBox(FindComponentID('Filter'));
	GameModeCombo.LabelString = GameModeLabelString;
	GameModeCombo.ToolTip = GameModeToolTip;

	PlayerChoice = KFGUI_ComboBox(FindComponentID('PlayerChoice'));
	PlayerChoice.LabelString = ContribPlayerString;
	PlayerChoice.ToolTip = PlayerChoiceToolTip;

	Super.InitMenu();

	//	Player Stats
	StatsList        = KFGUI_ColumnList(FindComponentID('Stats'));
	CategoryKillList = KFGUI_ColumnList(FindComponentID('CategoryKill'));
	WeapDmgList 	 = KFGUI_ColumnList(FindComponentID('WeapDmg'));
	ZedKillList      = KFGUI_ColumnList(FindComponentID('ZedKill'));

	StatsList.Columns.AddItem(newFColumnItem(StatsString, 0.44));
	StatsList.Columns.AddItem(newFColumnItem("", 0.22));
	StatsList.Columns.AddItem(newFColumnItem(PastAvgString, 0.34));
	CategoryKillList.Columns.AddItem(newFColumnItem(CategoryString, 0.4));
	CategoryKillList.Columns.AddItem(newFColumnItem(KillsString, 0.25));
	CategoryKillList.Columns.AddItem(newFColumnItem("%", 0.25));
	WeapDmgList.Columns.AddItem(newFColumnItem(class'xUI_AdminMenu'.default.WeaponHeader, 0.28));
	WeapDmgList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_StatsSystem.DamageString"), 0.12));
	WeapDmgList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("KFGame.EphemeralMatchStats.EPB_HeadShotsValue"), 0.09));
	WeapDmgList.Columns.AddItem(newFColumnItem(LargeKillsString, 0.09));
	WeapDmgList.Columns.AddItem(newFColumnItem(KillsString, 0.09));
	// #46: damage per second in hand, damage per round, seconds from a large zed's first hit to the kill
	WeapDmgList.Columns.AddItem(newFColumnItem(WeapDPSString, 0.1));
	WeapDmgList.Columns.AddItem(newFColumnItem(WeapPerAmmoString, 0.12));
	WeapDmgList.Columns.AddItem(newFColumnItem(WeapLargeTimeString, 0.11));
	ZedKillList.Columns.AddItem(newFColumnItem("ZED", 0.5));
	ZedKillList.Columns.AddItem(newFColumnItem(KillsString, 0.25));
	ZedKillList.Columns.AddItem(newFColumnItem("%", 0.25));

	//	Details (ROADMAP #23)
	TakenList = KFGUI_ColumnList(FindComponentID('Taken'));
	LargeList = KFGUI_ColumnList(FindComponentID('Large'));
	WaveList  = KFGUI_ColumnList(FindComponentID('Wave'));
	DeathList = KFGUI_ColumnList(FindComponentID('Death'));
	TakenList.Columns.AddItem(newFColumnItem(TakenSourceString, 0.40));
	TakenList.Columns.AddItem(newFColumnItem(HitsString, 0.12));
	TakenList.Columns.AddItem(newFColumnItem("HP", 0.16));
	TakenList.Columns.AddItem(newFColumnItem(ArmorString, 0.16));
	TakenList.Columns.AddItem(newFColumnItem("%", 0.16));
	LargeList.Columns.AddItem(newFColumnItem("ZED", 0.26));
	LargeList.Columns.AddItem(newFColumnItem(KillsString, 0.16));
	LargeList.Columns.AddItem(newFColumnItem(UnragedString, 0.22));
	LargeList.Columns.AddItem(newFColumnItem(AvgTTKString, 0.20));
	LargeList.Columns.AddItem(newFColumnItem(RagedString, 0.16));
	WaveList.Columns.AddItem(newFColumnItem(WaveColumnString, 0.10));
	WaveList.Columns.AddItem(newFColumnItem(class'KFScoreBoard'.default.DamageDealt, 0.17));
	WaveList.Columns.AddItem(newFColumnItem(DamageTakenString, 0.22));
	WaveList.Columns.AddItem(newFColumnItem(KillsString, 0.12));
	WaveList.Columns.AddItem(newFColumnItem(LargeKillsString, 0.12));
	WaveList.Columns.AddItem(newFColumnItem(HealsGivenString, 0.15));
	WaveList.Columns.AddItem(newFColumnItem(DeathsString, 0.12));
	DeathList.Columns.AddItem(newFColumnItem(DeathCauseString, 1.0));

	//	Contribution (ROADMAP #23)
	ContribList     = KFGUI_ColumnList(FindComponentID('ContribTeam'));
	ContribItemList = KFGUI_ColumnList(FindComponentID('ContribItems'));
	ContribNote     = KFGUI_TextField(FindComponentID('ContribNote'));
	ContribList.Columns.AddItem(newFColumnItem(ContribPlayerString, 0.27));
	ContribList.Columns.AddItem(newFColumnItem(ContribPerkString, 0.18));
	ContribList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_DetailStats.AxisClear"), 0.11));
	ContribList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_DetailStats.AxisLarge"), 0.11));
	ContribList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_DetailStats.AxisSupport"), 0.11));
	ContribList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_DetailStats.AxisSurvival"), 0.11));
	ContribList.Columns.AddItem(newFColumnItem(ParseLocalizedPropertyPath("CDEvolved.CD_DetailStats.AxisTotal"), 0.11));
	ContribItemList.Columns.AddItem(newFColumnItem(ContribItemString, 0.52));
	ContribItemList.Columns.AddItem(newFColumnItem(ContribValueString, 0.26));
	ContribItemList.Columns.AddItem(newFColumnItem(ContribShareString, 0.22));
	PerkList = KFGUI_ColumnList(FindComponentID('ContribPerk'));
	PerkList.Columns.AddItem(newFColumnItem(PerkItemString, 0.56));
	PerkList.Columns.AddItem(newFColumnItem(PerkNowString, 0.18));
	PerkList.Columns.AddItem(newFColumnItem(PerkPastString, 0.26));

	//	MapVote
	CurrentVotes = KFGUI_ColumnList(FindComponentID('Votes'));
	MapList      = KFGUI_ColumnList(FindComponentID('Maps'));
	//GameModeList = KFGUI_ColumnList(FindComponentID('Modes'));
	
	MapRClicker = KFGUI_RightClickMenu(FindComponentID('RClick'));
	
	MapList.Columns.AddItem(newFColumnItem(ColumnMapName,0.74));
	MapList.Columns.AddItem(newFColumnItem(ColumnPlays,0.26));
	// the game mode list is not created (see the commented-out FindComponentID above)
	if(GameModeList != None)
		GameModeList.Columns.AddItem(newFColumnItem(ColumnGameMode,1.f));
	CurrentVotes.Columns.AddItem(newFColumnItem(ColumnGame,0.3));
	CurrentVotes.Columns.AddItem(newFColumnItem(ColumnMapName,0.47));
	CurrentVotes.Columns.AddItem(newFColumnItem(ColumnNumVotes,0.23));

	MapRightClick.ItemRows.Add(2);
	MapRightClick.ItemRows[0].Text=VoteMapString;
	MapRightClick.ItemRows[1].Text=AdminForceString;
	MapRightClick.ItemRows[1].bDisabled = true;

	// Button
	TeamAward = KFGUI_Button(FindComponentID('TeamAward'));
	TeamAward.ButtonText = TeamAwardButtonText;

	PlayerStats = KFGUI_Button(FindComponentID('PlayerStats'));
	PlayerStats.ButtonText = PlayerStatsButtonText;

	Details = KFGUI_Button(FindComponentID('Details'));
	Details.ButtonText = DetailsButtonText;

	Contrib = KFGUI_Button(FindComponentID('Contrib'));
	Contrib.ButtonText = ContribButtonText;

	Trends = KFGUI_Button(FindComponentID('Trends'));
	Trends.ButtonText = TrendsButtonText;

	MapVote = KFGUI_Button(FindComponentID('MapVote'));
	MapVote.ButtonText = MapVoteButtonText;

	RecordsButton = KFGUI_Button(FindComponentID('Records'));
	RecordsButton.ButtonText = GetCDPC().default.RecordsMenuClass.default.Title;

	CloseButton = KFGUI_Button(FindComponentID('Close'));
	CloseButton.ButtonText=CloseButtonText;
	CloseButton.ToolTip=CloseButtonToolTip;
}

function CloseMenu()
{
	Super.CloseMenu();
	RepInfo = None;
}

function InitMapvote(xVotingReplication R)
{
	RepInfo = R;
}

function DrawMenu()
{
	local float X, Y, W, H, XL, YL, FontScalar, BorderSize, gap, sc;
	local KFGUI_ListItem PreviewItem;
	local string S;
	local CDInfoForFrontend CDI;

	//	BackGround
	Owner.CurrentStyle.FillBox(0, 0, Canvas.ClipX, Canvas.ClipY, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Sunken, 140));

	Super.DrawMenu();

	//	Setup
	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
	BorderSize = Owner.HUDOwner.ScaledBorderSize;
	ToggleComponents();

	//	Header General Info
	X = 0.332 * Canvas.ClipX;
	Y = 0.059 * Canvas.ClipY;
	W = 0.352 * Canvas.ClipX;
	H = 0.097 * Canvas.ClipY;
	FontScalar = (H / (4.5*YL))*FontScalar;
	Owner.CurrentStyle.DrawHeaderBar(X, Y, W, H+BorderSize);
	if(MapDisplayName == "")
	{
		// neither changes while this menu lives: looked up once, not per frame
		MapDisplayName = class'CD_Object'.static.GetCustomMapName(class'KFCommon_LocalizedStrings'.static.GetFriendlyMapName(GetCDPC().WorldInfo.GetMapName(true)));
		LargeKillsLabel = ParseLocalizedPropertyPath("CDEvolved.CD_StatsSystem.LargeKillsString");
	}
	S = MapDisplayName;
	Canvas.SetDrawColor(250, 250, 250, 255);
	DrawTextShadowHLeftVCenter(S, X+YL, Y+(BorderSize/2), FontScalar);
	// ended by WinMatch, the final values are not filled in
	CDI = (GetCDGRI().bMatchIsOver && GetCDGRI().CDFinalParams.SC != "") ? GetCDGRI().CDFinalParams : GetCDGRI().CDInfoParams;
	// the ended match goes into the history whichever tab is open
	if(GetCDGRI().bMatchIsOver && !GetCDPC().bMatchHistorySaved)
		SaveOwnMatchHistory(CDI.CHSPP);
	S = CDI.SC;
	if (GetCDGRI().CycleTier != "")
		S $= "  (Tier " $ GetCDGRI().CycleTier $ " " $ GetCDGRI().CycleScore $ ")";
	if (GetCDGRI().WeeklyInfo != "")
		S $= "    " $ WeeklyRecommendString $ GetCDGRI().WeeklyInfo;
	DrawTextShadowHLeftVCenter(S, X+YL, Y+(BorderSize/2)+(H*0.25), FitFont(S, W-YL*2, FontScalar));
	S = "MaxMonsters -" @ CDI.MM;
	if (GetCDPC().RecommendedCycles != "")
		S $= "    " $ RecommendedCyclesString $ GetCDPC().RecommendedCycles;
	DrawTextShadowHLeftVCenter( S, X+YL, Y+(BorderSize/2)+(H*0.5), FitFont(S, W-YL*2, FontScalar) );
	DrawTextShadowHLeftVCenter( "CohortSize -"    @ CDI.CS @ "|" @
								"SpawnPoll -"     @ CDI.SP @ "|" @
								"WaveSizeFakes -" @ CDI.WSF, X+YL, Y+(BorderSize/2)+(H*0.75), FontScalar);
	X += W;
	W = 0.224 * Canvas.ClipX;
	Owner.CurrentStyle.DrawPanel(X, Y, W, H+BorderSize, class'CDTheme'.default.Backdrop);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	if(GetCDGRI().bMatchIsOver)
	{
		if(GetCDGRI().bMatchVictory)
		{
			S = class'KFGame.KFGFxMenu_PostGameReport'.default.VictoryString;
			DrawTextShadowBoxCenter(S, X+BorderSize, Y+(BorderSize/2), W, H, FontScalar*1.5);
		}
		else
		{
			S = class'KFGame.KFGFxMenu_PostGameReport'.default.DefeatString;
			if(GetCDGRI().IsBossWave())
			{
				DrawTextShadowBoxCenter(S, X+BorderSize, Y+(BorderSize/2), W, H, FontScalar*1.5);
			}
			else
			{
				DrawTextShadowBoxCenter(S, X+BorderSize, Y-YL/2, W, H, FontScalar*1.5);
				S = class'KFGame.KFGFxMenu_PostGameReport'.default.WaveString @ GetCDGRI().WaveNum $ ": " $
					class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(100*(1.f - ( float(GetCDGRI().AIRemaining)/float(GetCDGRI().WaveTotalAICount ) )) ) $ "%";
				DrawTextShadowBoxCenter(S, X+BorderSize, Y+YL, W, H, FontScalar);
			}
		}
	}
	else if(!GetCDGRI().bMatchHasBegun)
	{
		S = class'KFGFxMenu_ServerBrowser'.default.InLobbyString;
		DrawTextShadowBoxCenter(S, X+BorderSize, Y+(BorderSize/2), W, H, FontScalar*1.5);
	}
	else
	{
		S = class'KFGame.KFGFxMenu_PostGameReport'.default.WaveString @ GetCDGRI().WaveNum;
		DrawTextShadowBoxCenter(S, X+BorderSize, Y+(BorderSize/2), W, H, FontScalar*1.5);
	}

	//	Main Frame
	X = 0.332 * Canvas.ClipX;
	Y = 0.175 * Canvas.ClipY; //+= H + YL;
	W = 0.576 * Canvas.ClipX;
	H = YL * 0.5;
	Owner.CurrentStyle.DrawHeaderBar(X, Y, W, H);
	Y += H;
	H = 0.896 * Canvas.ClipY - YL - Y;
	Owner.CurrentStyle.DrawPanel(X, Y, W, H+BorderSize, class'CDTheme'.default.Backdrop);

	X += YL;
	Y += YL;
	if(CurState == 'TeamAward')        S = TeamAwardButtonText;
	else if(CurState == 'PlayerStats') S = PlayerStatsButtonText;
	else if(CurState == 'Details')     S = DetailsButtonText;
	else if(CurState == 'Contrib')     S = ContribButtonText;
	else if(CurState == 'Trends')      S = TrendsButtonText;
	else if(CurState == 'MapVote')     S = MapVoteButtonText;
	else CurState = 'MapVote';
	Canvas.SetDrawColor(250, 250, 250, 255);
	DrawTextShadowHLeftVCenter(S, X, Y, FontScalar*1.5);

	bListUpdate = bListUpdate && CurState=='PlayerStats';

	//	Team Award
	if(CurState == 'TeamAward')
	{
		X += YL;
		Y += 3 * YL;
		gap = (H+BorderSize)/4 - YL;
		sc = gap/6;

		DrawAwardFrame(X, Y, sc);
		DrawAwardFrame(X, Y+gap, sc);
		DrawAwardFrame(X, Y+2*gap, sc);
		DrawAwardFrame(X, Y+3*gap, sc);
		Canvas.SetDrawColor(250, 250, 250, 255);
		DrawTeamAwardIcon("UI_Award_Team.UI_Award_Team-Damage", X, Y, sc);
		DrawTeamAwardIcon("UI_Award_Team.UI_Award_Team-Headshots", X, Y+gap, sc);
		DrawTeamAwardIcon("UI_Award_Team.UI_Award_Team-Kills", X, Y+2*gap, sc);
		DrawTeamAwardIcon("UI_Endless_TEX.ZEDs.UI_ZED_Endless_Husk", X, Y+3*gap, sc);
		
		X += sc*5;
		DrawTextShadowHLeftVCenter(GetCDGRI().DamageDealer.PlayerName, X, Y+sc*2, FontScalar);
		DrawTextShadowHLeftVCenter(string(GetCDGRI().DamageDealer.Value)@DamageDealtString, X, Y+sc*3, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().Precision.PlayerName, X, Y+sc*2+gap, FontScalar);
		DrawTextShadowHLeftVCenter(HitAccuracyString$":"@string(GetCDGRI().Precision.Value)$"%", X, Y+sc*3+gap, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().ZedSlayer.PlayerName, X, Y+sc*2+2*gap, FontScalar);
		DrawTextShadowHLeftVCenter(string(GetCDGRI().ZedSlayer.Value)@KillsString, X, Y+sc*3+2*gap, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().HuskKiller.PlayerName, X, Y+sc*2+3*gap, FontScalar);
		DrawTextShadowHLeftVCenter(string(GetCDGRI().HuskKiller.Value)@HuskKillsString, X, Y+sc*3+3*gap, FontScalar);
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		DrawTextShadowBoxLeft(DamageDealerString, X, Y, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(PrecisionString, X, Y+gap, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(ZedSlayerString, X, Y+2*gap, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(HuskSlayerString, X, Y+3*gap, sc*2, FontScalar*1.5);

		X = 0.62 * Canvas.ClipX + YL;
		DrawAwardFrame(X, Y, sc);
		DrawAwardFrame(X, Y+gap, sc);
		DrawAwardFrame(X, Y+2*gap, sc);
		DrawAwardFrame(X, Y+3*gap, sc);
		Canvas.SetDrawColor(250, 250, 250, 255);
		DrawTeamAwardIcon("UI_Award_Team.UI_Award_Team-Healing", X, Y, sc);
		DrawTeamAwardIcon("WeeklyObjective_UI.UI_Weeklies_Zombies", X, Y+gap, sc);
		DrawTeamAwardIcon("UI_Award_Team.UI_Award_Team-Giants", X, Y+2*gap, sc);
		DrawTeamAwardIcon("UI_Award_ZEDs.UI_Award_ZED_RawDmg", X, Y+3*gap, sc);
		
		X += sc*5;
		DrawTextShadowHLeftVCenter(GetCDGRI().Healer.PlayerName, X, Y+sc*2, FontScalar);
		DrawTextShadowHLeftVCenter(string(GetCDGRI().Healer.Value)@HealthString, X, Y+sc*3, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().HeadPopper.PlayerName, X, Y+sc*8, FontScalar);
		DrawTextShadowHLeftVCenter(HSAccuracyString$":"@string(GetCDGRI().HeadPopper.Value)$"%", X, Y+sc*9, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().LargeKiller.PlayerName, X, Y+sc*14, FontScalar);
		DrawTextShadowHLeftVCenter(LargeKillsLabel $ string(GetCDGRI().LargeKiller.Value), X, Y+sc*15, FontScalar);
		DrawTextShadowHLeftVCenter(GetCDGRI().Guardian.PlayerName, X, Y+sc*20, FontScalar);
		DrawTextShadowHLeftVCenter(string(GetCDGRI().Guardian.Value)@DamageTakenString, X, Y+sc*21, FontScalar);
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		DrawTextShadowBoxLeft(MedicineMasterString, X, Y, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(HeadPopperString, X, Y+gap, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(GiantSlayerString, X, Y+2*gap, sc*2, FontScalar*1.5);
		DrawTextShadowBoxLeft(GuardianString, X, Y+3*gap, sc*2, FontScalar*1.5);
	}

	//	Player Stats
	else if(CurState == 'PlayerStats')
	{
		if(ViewingOther())
		{
			if(GetCDPC().bDetailDirty)
			{
				GetCDPC().bDetailDirty = false;
				FillOtherPlayerStats();
			}
			else if(GetCDPC().DetailRows.Length == 0)
			{
				Canvas.DrawColor = class'CDTheme'.default.TextMuted;
				DrawTextShadowHLeftVCenter(DetailWaitingString, X, Y + 2*YL, FontScalar);
			}
		}
		// refilled when the server's weapon numbers (#46) arrive
		else if(!bListUpdate || GetCDPC().bDetailDirty)
		{
			bListUpdate = true;
			GetCDPC().bDetailDirty = false;
			FillOwnPlayerStats(CDI.CHSPP);
		}
	}

	//	Details (ROADMAP #23)
	else if(CurState == 'Details')
	{
		if(GetCDPC().bDetailDirty)
		{
			GetCDPC().bDetailDirty = false;
			FillDetailList(TakenList, 0);
			FillDetailList(LargeList, 1);
			FillDetailList(WaveList, 2);
			FillDetailList(DeathList, 3);
		}
		else if(GetCDPC().DetailRows.Length == 0)
		{
			Canvas.DrawColor = class'CDTheme'.default.TextMuted;
			DrawTextShadowHLeftVCenter(DetailWaitingString, X, Y + 2*YL, FontScalar);
		}
	}

	//	Contribution (ROADMAP #23)
	else if(CurState == 'Contrib')
	{
		if(GetCDPC().bDetailDirty)
		{
			GetCDPC().bDetailDirty = false;
			FillContribList();
			FillDetailList(ContribItemList, 5);
			FillPerkList();
		}
		else if(GetCDPC().DetailRows.Length < 6)
		{
			Canvas.DrawColor = class'CDTheme'.default.TextMuted;
			DrawTextShadowHLeftVCenter(DetailWaitingString, X, Y + 2*YL, FontScalar);
		}
	}

	//	Trends (#28)
	else if(CurState == 'Trends')
	{
		DrawTrends(FontScalar, YL);
	}

	//	Map Vote
	else if(CurState == 'MapVote')
	{
		// Lists
		if (RepInfo!=None && RepInfo.bListDirty)
		{
			RepInfo.bListDirty = false;
			UpdateList();
		}

		// Map Preview
		Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
		Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
		X = 0.37 * Canvas.ClipX;
		Y += YL*2;

		Canvas.DrawColor = class'CDTheme'.default.Raised;
		Owner.CurrentStyle.DrawRectBox(X-XL/3,  Y,      XL/3, 3*YL, 8.f, 132);
		Owner.CurrentStyle.DrawRectBox(X-XL/3,  Y+3*YL, XL/3, 4*YL, 8.f, 133);
		Owner.CurrentStyle.DrawRectBox(X+YL*14, Y,      XL/3, 3*YL, 8.f, 131);
		Owner.CurrentStyle.DrawRectBox(X+YL*14, Y+3*YL, XL/3, 4*YL, 8.f, 130);

		Canvas.SetDrawColor(250, 250, 250, 255);
		// the row keeps its map's index: rows are filtered by game mode and can be sorted
		PreviewItem = MapList.GetFromIndex(MapList.SelectedRowIndex);
		if(PreviewItem != None && PreviewItem.Value >= 0 && PreviewItem.Value < RepInfo.Maps.Length)
		{
			DrawMapPreview(GetMapPreviewPath(RepInfo.Maps[PreviewItem.Value].MapName), X, Y, YL);
			DrawMapInfo(PreviewItem.Value, X - XL/3, Y + 7.4*YL, 0.28*Canvas.ClipX - XL/3, FontScalar, YL);
		}
		else
			DrawMapPreview("UI_MapPreview_TEX.UI_MapPreview_Placeholder", X, Y, YL);
	}

	//	Button Side
	X = 0.332 * Canvas.ClipX;
	Y = TeamAward.CompPos[1];
	W = 0.032 * Canvas.ClipX;
	H = TeamAward.CompPos[3];
	Owner.CurrentStyle.DrawPanel(X, Y, W, H, class'CDTheme'.default.Raised);
	X = 0.908 * Canvas.ClipX - W;
	Owner.CurrentStyle.DrawPanel(X, Y, W, H, class'CDTheme'.default.Raised);

	//	Server Name and IP
	if(GetCDPC().WorldInfo.NetMode != NM_StandAlone)
	{
		Y += H + 0.005 * Canvas.ClipY;
		Canvas.SetDrawColor(250, 250, 250, 255);
		DrawTextShadowHRightVCenter(class'WorldInfo'.static.GetWorldInfo().GetAddressURL(), X, Y, W, FontScalar);
	}
}

/*
 * Trends (#28): one small chart per wave attempt, damage dealt every SeriesStep seconds
 * as bars and health as a line, in the area the detail lists use.
 */
/* FontScalar, made smaller when S would be wider than MaxW (a long translation, or many cycle names) */
final function float FitFont(string S, float MaxW, float FontScalar)
{
	local float XL, YL;

	Canvas.TextSize(S, XL, YL, FontScalar, FontScalar);
	return (XL > MaxW && XL > 0.f) ? FontScalar * MaxW / XL : FontScalar;
}

final function DrawTrends(float FontScalar, float YL)
{
	local CD_PlayerController PC;
	local float AX, AY, AW, AH, PX, PY, PW, PH, gap, LX;
	local int N, Cols, Rows, k;
	local Color C;

	PC = GetCDPC();
	AX = 0.340 * Canvas.ClipX;
	AY = 0.240 * Canvas.ClipY;
	AW = 0.560 * Canvas.ClipX;
	AH = 0.620 * Canvas.ClipY;

	// the team wiped: why (#36) in the lower part, the charts above it
	if ( PC.DetailRows.Length > 11 && PC.DetailRows[11] != "" )
	{
		DrawWipePanel(PC.DetailRows[11] $ ((PC.DetailRows.Length > 12 && PC.DetailRows[12] != "") ? "|" $ PC.DetailRows[12] : ""),
			AX, AY + AH * 0.46, AW, AH * 0.54, FontScalar, YL);
		AH = AH * 0.46 - YL * 0.5;
	}
	// no wipe: only the sides of the team in the latest wave (#44)
	else if ( PC.DetailRows.Length > 12 && PC.DetailRows[12] != "" )
	{
		DrawWipePanel(PC.DetailRows[12], AX, AY + AH - YL * 2.4, AW, YL * 2.4, FontScalar, YL);
		AH = AH - YL * 2.9;
	}

	// legend, to the right of the tab title
	LX = AX + AW * 0.22;
	C = class'CDTheme'.default.Accent;
	Owner.CurrentStyle.FillBox(LX, AY - YL * 1.1, YL * 0.7, YL * 0.7, C);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	DrawTextShadowHLeftVCenter(TrendsDamageString $ " (" $ PC.SeriesStep $ "s)", LX + YL, AY - YL * 1.45, FontScalar);
	LX += AW * 0.30;
	Owner.CurrentStyle.FillBox(LX, AY - YL * 0.85, YL * 0.7, YL * 0.2, class'CDTheme'.default.Positive);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	DrawTextShadowHLeftVCenter(TrendsHealthString, LX + YL, AY - YL * 1.45, FontScalar);

	N = PC.SeriesViews.Length;
	if ( N == 0 )
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftVCenter(PC.SeriesExpected == 0 ? TrendsNoneString : DetailWaitingString, AX, AY + YL, FontScalar);
		return;
	}
	Cols = N <= 1 ? 1 : (N <= 4 ? 2 : (N <= 9 ? 3 : 4));
	Rows = (N + Cols - 1) / Cols;
	gap = YL * 0.5;
	PW = (AW - gap * (Cols - 1)) / Cols;
	PH = (AH - gap * (Rows - 1)) / Rows;
	for ( k = 0; k < N; k++ )
	{
		PX = AX + (k % Cols) * (PW + gap);
		PY = AY + (k / Cols) * (PH + gap);
		DrawTrendPanel(PC.SeriesViews[k], PC.SeriesStep, PX, PY, PW, PH, FontScalar, YL);
	}
}

final function DrawTrendPanel(CD_PlayerController.SeriesView V, int Step, float X, float Y, float W, float H, float FontScalar, float YL)
{
	local float PX, PY, PW, PH, BW, BH, X1, Y1, X2, Y2, FS;
	local int k, Buckets, MaxDmg;
	local string S;
	local Color C;

	Owner.CurrentStyle.DrawPanel(X, Y, W, H, class'CDTheme'.default.Surface, class'CDTheme'.default.Border);
	FS = FontScalar * FMin(1.f, H / (YL * 6.f));

	// title: wave, loop, attempt
	S = V.bBoss ? TrendsBossString : (WaveColumnString @ V.Wave);
	if ( V.Loop > 1 )
	{
		S $= "  " $ Repl(TrendsLoopString, "%n", V.Loop);
	}
	if ( V.Attempt > 1 )
	{
		S $= "  " $ Repl(TrendsAttemptString, "%n", V.Attempt);
	}
	if ( V.bRunning )
	{
		S $= "  " $ TrendsRunningString;
	}
	else if ( V.Score >= 0 )
	{
		S $= "  " $ Repl(TrendsScoreString, "%n", V.Score);
	}
	Canvas.DrawColor = class'CDTheme'.default.Text;
	DrawTextShadowHLeftVCenter(S, X + YL * 0.4, Y + YL * 0.1, FS);

	Buckets = Max(V.Dmg.Length, V.HP.Length);
	for ( k = 0; k < V.Dmg.Length; k++ )
	{
		MaxDmg = Max(MaxDmg, V.Dmg[k]);
	}
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	S = Repl(Repl(TrendsMaxString, "%d", class'CD_Object'.static.AddCommaToInt(MaxDmg)), "%t", MinSec(Buckets * Step));
	DrawTextShadowHRightVCenter(S, X, Y + YL * 0.1, W - YL * 0.4, FS);

	PX = X + YL * 0.4;
	PY = Y + YL * 1.3;
	PW = W - YL * 0.8;
	PH = H - YL * 1.7;
	Owner.CurrentStyle.FillBox(PX, PY, PW, PH, class'CDTheme'.default.Sunken);
	if ( Buckets == 0 )
	{
		return;
	}
	BW = PW / Buckets;

	// damage bars, with a 1px gap when there is room
	C = class'CDTheme'.default.Accent;
	for ( k = 0; k < V.Dmg.Length; k++ )
	{
		if ( V.Dmg[k] <= 0 || MaxDmg <= 0 )
		{
			continue;
		}
		BH = PH * 0.92 * V.Dmg[k] / float(MaxDmg);
		Owner.CurrentStyle.FillBox(PX + k * BW + (BW > 4 ? 1 : 0), PY + PH - BH, FMax(1.f, BW - (BW > 4 ? 2 : 0)), BH, C);
	}

	// health (0-100 and over with armor ignored), drawn twice for a 2px line
	C = class'CDTheme'.default.Positive;
	for ( k = 1; k < V.HP.Length; k++ )
	{
		X1 = PX + (k - 0.5) * BW;
		X2 = PX + (k + 0.5) * BW;
		Y1 = PY + PH * (1.f - FClamp(V.HP[k - 1] / 100.f, 0.f, 1.f));
		Y2 = PY + PH * (1.f - FClamp(V.HP[k] / 100.f, 0.f, 1.f));
		Canvas.Draw2DLine(X1, Y1, X2, Y2, C);
		Canvas.Draw2DLine(X1, Y1 + 1, X2, Y2 + 1, C);
	}
	if ( V.HP.Length == 1 )
	{
		Y1 = PY + PH * (1.f - FClamp(V.HP[0] / 100.f, 0.f, 1.f));
		Owner.CurrentStyle.FillBox(PX, Y1, BW, 2, C);
	}
}

/* The wipe analysis (CD_WipeAnalysis.Build): "kind\ntime\ntext" rows, H the title, E a timed line, F the causes */
final function DrawWipePanel(string Rows, float X, float Y, float W, float H, float FontScalar, float YL)
{
	local array<string> R, Cols;
	local float LH, TX, TW, FS, CY;
	local int k, Shown;

	if ( Rows != WipeRowsSeen )
	{
		WipeRowsSeen = Rows;
		WipeKinds.Length = 0;
		WipeTimes.Length = 0;
		WipeTexts.Length = 0;
		ParseStringIntoArray(Rows, R, "|", true);
		for ( k = 0; k < R.Length; k++ )
		{
			ParseStringIntoArray(R[k], Cols, "\n", false);
			if ( Cols.Length >= 3 )
			{
				WipeKinds.AddItem(Cols[0]);
				WipeTimes.AddItem(Cols[1]);
				WipeTexts.AddItem(Cols[2]);
			}
		}
	}
	Owner.CurrentStyle.DrawPanel(X, Y, W, H, class'CDTheme'.default.Surface, class'CDTheme'.default.Border);
	if ( WipeTexts.Length == 0 )
	{
		return;
	}
	// the title, the latest timed lines that fit, and the causes
	LH = FMin(YL * 1.05, FMax(H / 11.f, YL * 0.9));
	FS = FontScalar * FMin(1.f, LH / YL);
	Shown = Max(1, int((H - LH * (WipeKinds.Find("N") != INDEX_NONE ? 4.4 : 3.2)) / LH));
	TX = X + YL * 0.5;
	TW = W - YL;
	CY = Y + LH * 0.6;
	for ( k = 0; k < WipeKinds.Length; k++ )
	{
		if ( WipeKinds[k] == "H" )
		{
			Canvas.DrawColor = class'CDTheme'.default.Accent;
			DrawTextShadowHLeftVCenter(WipeTexts[k], TX, CY - LH * 0.5, FitFont(WipeTexts[k], TW, FS));
			CY += LH * 1.2;
		}
	}
	// the sides of the team (#44), under the title
	for ( k = 0; k < WipeKinds.Length; k++ )
	{
		if ( WipeKinds[k] == "N" )
		{
			Canvas.DrawColor = class'CDTheme'.default.Text;
			DrawTextShadowHLeftVCenter(WipeTexts[k], TX, CY - LH * 0.5, FitFont(WipeTexts[k], TW, FS));
			CY += LH * 1.2;
		}
	}
	// when there are too many timed lines, the earliest are left out
	for ( k = 0; k < WipeKinds.Length; k++ )
	{
		if ( WipeKinds[k] != "E" )
		{
			continue;
		}
		if ( CountKindFrom(k, "E") > Shown )
		{
			continue;
		}
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftVCenter(WipeTimes[k], TX, CY - LH * 0.5, FS);
		Canvas.DrawColor = class'CDTheme'.default.Text;
		DrawTextShadowHLeftVCenter(WipeTexts[k], TX + YL * 2.6, CY - LH * 0.5, FitFont(WipeTexts[k], TW - YL * 2.6, FS));
		CY += LH;
	}
	for ( k = 0; k < WipeKinds.Length; k++ )
	{
		if ( WipeKinds[k] == "F" )
		{
			Canvas.DrawColor = class'CDTheme'.default.Accent;
			DrawTextShadowHLeftVCenter(WipeTexts[k], TX, Y + H - LH * 1.1 - LH * 0.5, FitFont(WipeTexts[k], TW, FS));
		}
	}
}

/* rows of kind Kind from k to the end */
final function int CountKindFrom(int From, string Kind)
{
	local int n, k;

	for ( k = From; k < WipeKinds.Length; k++ )
	{
		if ( WipeKinds[k] == Kind )
		{
			n++;
		}
	}
	return n;
}

static final function string MinSec(int Secs)
{
	return (Secs / 60) $ ":" $ Right("0" $ (Secs % 60), 2);
}

final function FillDetailList(KFGUI_ColumnList L, int Section)
{
	local array<string> Rows;
	local int i;

	L.EmptyList();
	if(Section < GetCDPC().DetailRows.Length && GetCDPC().DetailRows[Section] != "")
	{
		ParseStringIntoArray(GetCDPC().DetailRows[Section], Rows, "|", true);
		for(i=0; i<Rows.Length; i++)
			L.AddLine(Rows[i]);
	}
}

/* Everyone's indices: the perk column comes as a class name and is shown in the player's language */
final function FillContribList()
{
	local array<string> Rows, Cols;
	local int i;
	local class<KFPerk> PerkClass;

	ContribList.EmptyList();
	if(GetCDPC().DetailRows.Length > 4 && GetCDPC().DetailRows[4] != "")
	{
		ParseStringIntoArray(GetCDPC().DetailRows[4], Rows, "|", true);
		for(i=0; i<Rows.Length; i++)
		{
			ParseStringIntoArray(Rows[i], Cols, "\n", false);
			if(Cols.Length > 1 && Left(Cols[1], 7) == "KFPerk_")
			{
				PerkClass = class<KFPerk>(DynamicLoadObject("KFGame." $ Cols[1], class'Class', true));
				if(PerkClass != None)
					Cols[1] = PerkClass.default.PerkName;
			}
			ContribList.AddLine(JoinCols(Cols));
		}
	}
	ContribNote.SetText(ChoicePRIs.Length <= 1 ? ContribSoloNoteString : ContribNoteString);
}

/* Perk detail (#37): the numbers of the player's main perk, and for their own the average of their past matches on it */
final function FillPerkList()
{
	local array<string> Rows, Cols;
	local int i;
	local name Perk;
	local class<KFPerk> PerkClass;
	local bool bOwn;

	PerkList.EmptyList();
	if(GetCDPC().DetailRows.Length < 11 || GetCDPC().DetailRows[10] == "")
		return;
	ParseStringIntoArray(GetCDPC().DetailRows[10], Rows, "|", true);
	if(Rows.Length < 2)
		return;
	Perk = name(Rows[0]);
	PerkClass = class<KFPerk>(DynamicLoadObject("KFGame." $ Rows[0], class'Class', true));
	PerkList.AddLine((PerkClass != None ? PerkClass.default.PerkName : Rows[0]) $ "\n\n");
	bOwn = !ViewingOther();
	for(i=1; i<Rows.Length; i++)
	{
		ParseStringIntoArray(Rows[i], Cols, "\n", false);
		if(Cols.Length < 3)
			continue;
		PerkList.AddLine(Cols[0] $ "\n" $ Cols[1] $ "\n" $ ((bOwn && i <= 3) ? PerkPast(Perk, i - 1, Cols.Length > 3 ? Cols[3] : "") : ""));
	}
	if(bOwn)
		NotePerkHistory(Perk, Rows);
}

/* Average of one of the first three perk numbers over the player's past matches on that perk */
final function string PerkPast(name Perk, int Which, string Unit)
{
	local CD_PlayerController PC;
	local int i, n, Last;
	local float Sum, V;
	local string s;

	PC = GetCDPC();
	Last = PC.MatchHistory.Length - (PC.bMatchHistorySaved ? 1 : 0);
	for(i=0; i<Last; i++)
	{
		if(PC.MatchHistory[i].Perk != Perk)
			continue;
		V = Which == 0 ? PC.MatchHistory[i].PerkStat1 : (Which == 1 ? PC.MatchHistory[i].PerkStat2 : PC.MatchHistory[i].PerkStat3);
		if(V < 0.f)
			continue;
		Sum += V;
		n++;
	}
	if(n == 0)
		return "-";
	s = class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(float(Round(Sum / n * 10.f)) / 10.f);
	if(Unit == "s")
		s $= Localize("CD_DetailStats", "SecondsString", "CDEvolved");
	else if(Unit == "%")
		s $= "%";
	else if(Unit == "/min")
		s $= Localize("CD_DetailStats", "PerMinString", "CDEvolved");
	return s $ " (" $ n $ ")";
}

/* Keep the player's own perk numbers for the history; once the match is over, they go into its entry */
final function NotePerkHistory(name Perk, const out array<string> Rows)
{
	local CD_PlayerController PC;
	local array<string> Cols;
	local int i, Last;

	PC = GetCDPC();
	PC.PendingPerk = Perk;
	PC.PendingPerkStats.Length = 0;
	for(i=1; i<Rows.Length && i<=3; i++)
	{
		ParseStringIntoArray(Rows[i], Cols, "\n", false);
		PC.PendingPerkStats.AddItem(Cols.Length > 2 ? float(Cols[2]) : -1.f);
	}
	Last = PC.MatchHistory.Length - 1;
	if(PC.bMatchHistorySaved && GetCDGRI().bMatchIsOver && Last >= 0)
	{
		PC.MatchHistory[Last].Perk = Perk;
		PC.MatchHistory[Last].PerkStat1 = PC.PendingPerkStats.Length > 0 ? PC.PendingPerkStats[0] : -1.f;
		PC.MatchHistory[Last].PerkStat2 = PC.PendingPerkStats.Length > 1 ? PC.PendingPerkStats[1] : -1.f;
		PC.MatchHistory[Last].PerkStat3 = PC.PendingPerkStats.Length > 2 ? PC.PendingPerkStats[2] : -1.f;
		PC.SaveConfig();
	}
}

/* Player Stats from this machine's own numbers */
final function FillOwnPlayerStats(bool bHeadshotsPerPellet)
{
	local CD_PlayerController PC;
	local EphemeralMatchStats MS;
	local CD_EphemeralMatchStats CMS;
	local array<ZedKillType> ZedKills;
	local array<WeaponDamage> WDL;
	local int Headshots;

	PC = GetCDPC();
	MS = PC.MatchStats;
	CMS = CD_EphemeralMatchStats(MS);
	Headshots = bHeadshotsPerPellet ? PC.ShotsHitHeadshot : MS.TotalHeadShots + MS.GetHeadShotsInWave();
	ZedKills = MS.ZedKillsArray;
	WDL = MS.WeaponDamageList;
	bComparePast = true;
	FillPlayerStatsLists(PC.GetCDPRI().Kills, PC.ShotsFired, PC.ShotsHit, Headshots,
		MS.TotalDamageDealt + MS.GetDamageDealtInWave(), MS.TotalDamageTaken + MS.GetDamageTakenInWave(),
		MS.TotalAmountHealGiven + MS.GetHealGivenInWave(), MS.TotalAmountHealReceived + MS.GetHealReceivedInWave(),
		MS.TotalDoshEarned + MS.GetDoshEarnedInWave(), PC.GetCDPRI().Deaths,
		MS.TotalLargeZedKills, CMS != None ? CMS.MediumKills : 0, CMS != None ? CMS.TrashKills : 0,
		CMS != None ? CMS.RobotKills : 0, CMS != None ? CMS.BossKills : 0, ZedKills, WDL);
	bComparePast = false;
	if(GetCDGRI().bMatchIsOver)
		SaveOwnMatchHistory(bHeadshotsPerPellet);
}

/* This machine's own numbers for the ended match, saved once */
final function SaveOwnMatchHistory(bool bHeadshotsPerPellet)
{
	local CD_PlayerController PC;
	local EphemeralMatchStats MS;

	PC = GetCDPC();
	MS = PC.MatchStats;
	if(MS == None)
		return;
	SaveMatchHistory(PC.ShotsFired, PC.ShotsHit, bHeadshotsPerPellet ? PC.ShotsHitHeadshot : MS.TotalHeadShots + MS.GetHeadShotsInWave(),
		MS.TotalDamageDealt + MS.GetDamageDealtInWave(), MS.TotalDamageTaken + MS.GetDamageTakenInWave(),
		MS.TotalAmountHealGiven + MS.GetHealGivenInWave(), PC.GetCDPRI().Kills, PC.GetCDPRI().Deaths);
}

/* The ended match goes into the player's own history once (CDEvolved_LocalData) */
final function SaveMatchHistory(int Fired, int Hit, int Headshots, int Dealt, int Taken, int HealGiven, int Kills, int Deaths)
{
	local CD_PlayerController PC;
	local CD_PlayerController.MatchHistoryEntry E;

	PC = GetCDPC();
	if(PC.bMatchHistorySaved || (Fired == 0 && Dealt == 0 && Kills == 0))
		return;
	PC.bMatchHistorySaved = true;
	E.Map = PC.WorldInfo.GetMapName(true);
	E.Cycle = GetCDGRI().CDFinalParams.SC;
	E.Accuracy = Fired > 0 ? 100.f * float(Hit) / float(Fired) : -1.f;
	E.HSAccuracy = Fired > 0 ? 100.f * float(Headshots) / float(Fired) : -1.f;
	E.Dealt = Dealt;
	E.Taken = Taken;
	E.HealGiven = HealGiven;
	E.Kills = Kills;
	E.Deaths = Deaths;
	E.Perk = PC.PendingPerk;
	E.PerkStat1 = PC.PendingPerkStats.Length > 0 ? PC.PendingPerkStats[0] : -1.f;
	E.PerkStat2 = PC.PendingPerkStats.Length > 1 ? PC.PendingPerkStats[1] : -1.f;
	E.PerkStat3 = PC.PendingPerkStats.Length > 2 ? PC.PendingPerkStats[2] : -1.f;
	PC.MatchHistory.AddItem(E);
	if(PC.MatchHistory.Length > class'CD_PlayerController'.const.MATCH_HISTORY_MAX)
		PC.MatchHistory.Remove(0, PC.MatchHistory.Length - class'CD_PlayerController'.const.MATCH_HISTORY_MAX);
	PC.SaveConfig();
}

/* "avg 1,234 (+12%)" against the player's past matches, leaving out this one once it is saved */
final function string PastCompare(int Which, float Now)
{
	local CD_PlayerController PC;
	local float Sum, V, Avg;
	local int i, n, Last;
	local string s;

	if(!bComparePast)
		return "";
	PC = GetCDPC();
	Last = PC.MatchHistory.Length - (PC.bMatchHistorySaved ? 1 : 0);
	for(i=0; i<Last; i++)
	{
		switch(Which)
		{
			case 0: V = PC.MatchHistory[i].Accuracy; break;
			case 1: V = PC.MatchHistory[i].HSAccuracy; break;
			case 2: V = PC.MatchHistory[i].Dealt; break;
			case 3: V = PC.MatchHistory[i].Taken; break;
			case 4: V = PC.MatchHistory[i].HealGiven; break;
			case 5: V = PC.MatchHistory[i].Deaths; break;
		}
		if(V < 0.f)
			continue;
		Sum += V;
		n++;
	}
	if(n == 0)
		return "-";
	Avg = Sum / float(n);
	s = (Which <= 1) ? class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(Avg) $ "%" : class'CD_Object'.static.AddCommaToInt(Round(Avg));
	if(Avg > 0.f && Which != 5)
	{
		V = 100.f * (Now - Avg) / Avg;
		s $= " (" $ (V >= 0.f ? "+" : "") $ Round(V) $ "%)";
	}
	return s $ " /" $ n;
}

/* Player Stats of another player, from the numbers the server sent (CD_DetailStats.SendPlayerStatsTo) */
final function FillOtherPlayerStats()
{
	local array<string> Rows, Cols, N, Cat;
	local array<ZedKillType> ZedKills;
	local array<WeaponDamage> WDL;
	local ZedKillType ZK;
	local WeaponDamage WD;
	local int i;

	if(GetCDPC().DetailRows.Length < 10)
	{
		return;
	}
	ParseStringIntoArray(GetCDPC().DetailRows[6], N, "\n", false);
	ParseStringIntoArray(GetCDPC().DetailRows[7], Cat, "\n", false);
	if(N.Length < 10)
	{
		return;
	}
	Cat.Length = 5;

	ParseStringIntoArray(GetCDPC().DetailRows[9], Rows, "|", true);
	for(i=0; i<Rows.Length; i++)
	{
		ParseStringIntoArray(Rows[i], Cols, "\n", false);
		if(Cols.Length < 2)
			continue;
		ZK.MonsterClass = class<KFPawn_Monster>(DynamicLoadObject(Cols[0], class'Class', true));
		ZK.KillCount = int(Cols[1]);
		if(ZK.MonsterClass != None)
			ZedKills.AddItem(ZK);
	}

	ParseStringIntoArray(GetCDPC().DetailRows[8], Rows, "|", true);
	for(i=0; i<Rows.Length; i++)
	{
		ParseStringIntoArray(Rows[i], Cols, "\n", false);
		if(Cols.Length < 5)
			continue;
		WD.WeaponDef = class<KFWeaponDefinition>(DynamicLoadObject(Cols[0], class'Class', true));
		WD.DamageAmount = int(Cols[1]);
		WD.HeadShots = int(Cols[2]);
		WD.LargeZedKills = int(Cols[3]);
		WD.Kills = int(Cols[4]);
		if(WD.WeaponDef != None)
			WDL.AddItem(WD);
	}

	FillPlayerStatsLists(int(N[0]), int(N[1]), int(N[2]), int(N[3]), int(N[4]), int(N[5]), int(N[6]), int(N[7]), int(N[8]), int(N[9]),
		int(Cat[0]), int(Cat[1]), int(Cat[2]), int(Cat[3]), int(Cat[4]), ZedKills, WDL);
}

final function FillPlayerStatsLists(int TotalKills, int Fired, int Hit, int Headshots, int Dealt, int Taken, int HealGiven, int HealReceived,
	int Dosh, int Deaths, int LargeKills, int MediumKills, int TrashKills, int RobotKills, int BossKills,
	const out array<ZedKillType> ZedKills, const out array<WeaponDamage> WDL)
{
	local int i;
	local string WeapName;
	local array<string> Use, DoshN;

	StatsList.EmptyList();
	CategoryKillList.EmptyList();
	ZedKillList.EmptyList();
	WeapDmgList.EmptyList();

	//	Stats
	if(Fired > 0)
	{
		StatsList.AddLine(HitAccuracyString $ "\n" $
			class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(100*float(Hit)/float(Fired)) $ "%" $ "\n" $ PastCompare(0, 100*float(Hit)/float(Fired)));
	}
	if(Hit > 0)
	{
		StatsList.AddLine(HSAccuracyString $ "\n" $
			class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(100*float(Headshots)/float(Fired)) $ "%" $ "\n" $ PastCompare(1, 100*float(Headshots)/float(Fired)));
	}
	StatsList.AddLine(DamageDealtString $ "\n" $ class'CD_Object'.static.AddCommaToInt(Dealt) $ "\n" $ PastCompare(2, Dealt));
	StatsList.AddLine(DamageTakenString $ "\n" $ class'CD_Object'.static.AddCommaToInt(Taken) $ "\n" $ PastCompare(3, Taken));
	StatsList.AddLine(HealsGivenString $ "\n" $ class'CD_Object'.static.AddCommaToInt(HealGiven) $ "\n" $ PastCompare(4, HealGiven));
	StatsList.AddLine(HealsReceivedString $ "\n" $ class'CD_Object'.static.AddCommaToInt(HealReceived));
	StatsList.AddLine(ParseLocalizedPropertyPath("KFGame.EphemeralMatchStats.EPB_Dosh") $ "\n" $ class'CD_Object'.static.AddCommaToInt(Dosh));
	// the server's Dosh numbers (#51, CD_DetailStats.DoshRow): spent, tossed, picked up, left when a wave began
	if(GetCDPC().DetailRows.Length > 14)
		ParseStringIntoArray(GetCDPC().DetailRows[14], DoshN, "\n", false);
	if(DoshN.Length >= 7)
	{
		StatsList.AddLine(DoshSpentString $ "\n" $ class'CD_Object'.static.AddCommaToInt(int(DoshN[1])));
		StatsList.AddLine(DoshTossedString $ "\n" $ class'CD_Object'.static.AddCommaToInt(int(DoshN[2])));
		StatsList.AddLine(DoshPickedString $ "\n" $ class'CD_Object'.static.AddCommaToInt(int(DoshN[3])));
		if(int(DoshN[6]) >= 0)
			StatsList.AddLine(DoshCarriedString $ "\n" $ class'CD_Object'.static.AddCommaToInt(int(DoshN[6])));
	}
	StatsList.AddLine(DeathsString $ "\n" $ string(Deaths) $ "\n" $ PastCompare(5, Deaths));

	if(TotalKills > 0)
	{
		//	Category Kills
		CategoryKillList.AddLine(TotalKillsString $ "\n" $ string(TotalKills));
		CategoryKillList.AddLine(LargeKillsString $ "\n" $ string(LargeKills) $ "\n" $ KillShare(LargeKills, TotalKills));
		CategoryKillList.AddLine(MediumKillsString $ "\n" $ string(MediumKills) $ "\n" $ KillShare(MediumKills, TotalKills));
		CategoryKillList.AddLine(TrashKillsString $ "\n" $ string(TrashKills) $ "\n" $ KillShare(TrashKills, TotalKills));
		if(RobotKills > 0)
			CategoryKillList.AddLine(RobotKillsString $ "\n" $ string(RobotKills) $ "\n" $ KillShare(RobotKills, TotalKills));
		if(BossKills > 0)
			CategoryKillList.AddLine(BossKillsString $ "\n" $ string(BossKills) $ "\n" $ KillShare(BossKills, TotalKills));

		//	Zed Kills
		for(i=0; i<ZedKills.length; i++)
		{
			if(ZedKills[i].MonsterClass == None)
				continue;
			ZedKillList.AddLine(ZedKills[i].MonsterClass.static.GetLocalizedName() $ "\n" $
								string(ZedKills[i].KillCount) $ "\n" $ KillShare(ZedKills[i].KillCount, TotalKills));
		}
	}

	//	Weapon Damage, with the server's numbers of each weapon (#46, CD_DetailStats.WeaponUseRows)
	if(GetCDPC().DetailRows.Length > 13)
		ParseStringIntoArray(GetCDPC().DetailRows[13], Use, "|", true);
	for(i=0; i<WDL.length; i++)
	{
		WeapName = class'CD_Object'.static.GetWeapName(WDL[i].WeaponDef);
		if(WeapName == "")
			continue;
		WeapDmgList.AddLine(WeapName $ "\n" $ class'CD_Object'.static.AddCommaToInt(WDL[i].DamageAmount) $ "\n" $
							string(WDL[i].Headshots) $ "\n" $ string(WDL[i].LargeZedKills) $ "\n" $ string(WDL[i].Kills) $ "\n" $
							WeaponUseCells(Use, WDL[i].WeaponDef, WDL[i].DamageAmount));
	}
}

/* DPS, damage per round and large-kill seconds of one weapon, "-" where there is nothing to divide by */
static final function string WeaponUseCells(const out array<string> Use, class<KFWeaponDefinition> Def, int Damage)
{
	local array<string> Cols;
	local string Path;
	local int i;

	if(Def != None)
	{
		Path = Locs(Def.default.WeaponClassPath);
		for(i=0; i<Use.Length; i++)
		{
			if(Left(Use[i], Len(Path) + 1) == (Path $ "\n"))
			{
				ParseStringIntoArray(Use[i], Cols, "\n", false);
				break;
			}
		}
	}
	if(Cols.Length < 6)
		return "-\n-\n-";
	return (int(Cols[1]) > 0 ? class'CD_Object'.static.AddCommaToInt(Round(Damage / float(Cols[1]))) : "-") $ "\n" $
		(int(Cols[2]) > 0 ? class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(Damage / float(Cols[2])) : "-") $ "\n" $
		(int(Cols[5]) > 0 ? class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(float(Cols[4]) / 10.f / float(Cols[5])) $ "s" : "-");
}

static final function string KillShare(int Part, int Whole)
{
	return class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(float(Part*100)/float(Whole));
}

/* ------------------------------------------------- whose numbers the stats tabs show */
final function bool StatsShared()
{
	return GetCDGRI() != None && GetCDGRI().bShareStats;
}

final function bool ViewingOther()
{
	return ViewPRI != None && ViewPRI != GetPlayer().PlayerReplicationInfo && StatsShared();
}

/* The players to pick from: you first, then the others in the game (not spectators) */
final function RefreshPlayerChoices()
{
	local array<PlayerReplicationInfo> L;
	local PlayerReplicationInfo PRI, Me;
	local int i;
	local bool bSame;

	Me = GetPlayer().PlayerReplicationInfo;
	if(Me == None || GetCDGRI() == None)
		return;
	L.AddItem(Me);
	for(i=0; i<GetCDGRI().PRIArray.Length; i++)
	{
		PRI = GetCDGRI().PRIArray[i];
		if(PRI != None && PRI != Me && !PRI.bOnlySpectator && !PRI.bBot)
			L.AddItem(PRI);
	}
	bSame = L.Length == ChoicePRIs.Length && PlayerChoice.Values.Length == L.Length;
	for(i=0; bSame && i<L.Length; i++)
	{
		bSame = L[i] == ChoicePRIs[i] && PlayerChoice.Values[i] == L[i].PlayerName;
	}
	if(bSame)
		return;

	ChoicePRIs = L;
	PlayerChoice.Values.Length = L.Length;
	for(i=0; i<L.Length; i++)
	{
		PlayerChoice.Values[i] = L[i].PlayerName;
	}
	if(ViewPRI == None || ChoicePRIs.Find(ViewPRI) == INDEX_NONE)
	{
		// the player shown left: back to your own numbers
		bSame = ViewPRI != None;
		ViewPRI = Me;
		if(bSame)
			RequestStats();
	}
	PlayerChoice.SelectedIndex = ChoicePRIs.Find(ViewPRI);
}

function PlayerChosen(KFGUI_ComboBox Sender)
{
	if(Sender.SelectedIndex < 0 || Sender.SelectedIndex >= ChoicePRIs.Length)
		return;
	if(ChoicePRIs[Sender.SelectedIndex] == ViewPRI)
		return;
	ViewPRI = ChoicePRIs[Sender.SelectedIndex];
	RequestStats();
}

/* Ask the server for the numbers the current tab shows, for the player picked */
final function RequestStats()
{
	bListUpdate = false;
	// Player Stats asks too for the player's own numbers: the weapon (#46) and Dosh (#51) numbers come from the server
	if(CurState == 'Details' || CurState == 'Contrib' || CurState == 'Trends' || CurState == 'PlayerStats')
	{
		StatsList.EmptyList();
		CategoryKillList.EmptyList();
		ZedKillList.EmptyList();
		WeapDmgList.EmptyList();
		TakenList.EmptyList();
		LargeList.EmptyList();
		WaveList.EmptyList();
		DeathList.EmptyList();
		ContribList.EmptyList();
		ContribItemList.EmptyList();
		PerkList.EmptyList();
		GetCDPC().RequestDetailStats(ViewingOther() ? ViewPRI : None);
	}
}

static final function string JoinCols(array<string> Cols)
{
	local string S;

	JoinArray(Cols, S, "\n", false);
	return S;
}

final function ToggleComponents()
{
	TeamAward.bDisabled   = CurState == 'TeamAward' || !GetCDGRI().bMatchIsOver;
	PlayerStats.bDisabled = CurState == 'PlayerStats' || GetCDGRI().WaveNum < 1;
	TeamAward.bSelected   = CurState == 'TeamAward';
	PlayerStats.bSelected = CurState == 'PlayerStats';
	Details.bDisabled     = CurState == 'Details' || GetCDGRI().WaveNum < 1;
	Details.bSelected     = CurState == 'Details';

	TakenList.bVisible = CurState == 'Details';
	LargeList.bVisible = CurState == 'Details';
	WaveList.bVisible  = CurState == 'Details';
	DeathList.bVisible = CurState == 'Details';
	Trends.bDisabled      = CurState == 'Trends' || GetCDGRI().WaveNum < 1;
	Trends.bSelected      = CurState == 'Trends';
	Contrib.bDisabled     = CurState == 'Contrib' || GetCDGRI().WaveNum < 1;
	Contrib.bSelected     = CurState == 'Contrib';
	ContribList.bVisible     = CurState == 'Contrib';
	ContribItemList.bVisible = CurState == 'Contrib';
	ContribNote.bVisible     = CurState == 'Contrib';
	PerkList.bVisible        = CurState == 'Contrib';
	MapVote.bDisabled     = CurState == 'MapVote';
	MapVote.bSelected = MapVote.bDisabled;

	StatsList.bVisible        = CurState == 'PlayerStats';
	CategoryKillList.bVisible = CurState == 'PlayerStats';
	WeapDmgList.bVisible      = CurState == 'PlayerStats';
	ZedKillList.bVisible      = CurState == 'PlayerStats';

	CurrentVotes.bVisible  = CurState == 'MapVote';
	MapList.bVisible       = CurState == 'MapVote';
	GameModeCombo.bVisible = CurState == 'MapVote';

	RefreshPlayerChoices();
	PlayerChoice.bVisible = (CurState == 'PlayerStats' || CurState == 'Details' || CurState == 'Contrib' || CurState == 'Trends')
		&& StatsShared() && ChoicePRIs.Length > 1;
}

function DrawTeamAwardIcon(string IconPath, float X, float Y, float YL)
{
	Canvas.SetPos(X, Y);
	Canvas.DrawTile(Texture(class'CD_Object'.static.SafeLoadObject(IconPath, class'Texture')), 4*YL, 4*YL, 0, 0, 256, 256);
}

// One award entry: a card with a thin outline, an accent stripe on the left
// and an inset square behind the award icon (the icon is 4*YL wide).
function DrawAwardFrame(float X, float Y, float YL)
{
	local float Pad, CardW, CardH;
	local GUIStyleBase Style;

	Style = Owner.CurrentStyle;
	Pad = YL/2;
	CardW = 17*YL + 2*Pad;
	CardH = 4*YL + 2*Pad;

	Style.DrawPanel(X-Pad, Y-Pad, CardW, CardH, class'CDTheme'.default.Surface);
	Style.FillBox(X-Pad, Y-Pad, Style.Px(3), CardH, class'CDTheme'.default.Accent);
	Style.FillBox(X, Y, 4*YL, 4*YL, class'CDTheme'.default.Sunken);
	Style.OutlineBox(X, Y, 4*YL, 4*YL, class'CDTheme'.default.Border);
}

/* How the map went on this server (#43): asked for once per map, under the preview */
final function DrawMapInfo(int M, float X, float Y, float W, float FontScalar, float YL)
{
	local array<string> P;
	local string Raw, S;
	local int k, Matches;

	if ( RepInfo.MapInfoAsked.Find(M) == INDEX_NONE )
	{
		RepInfo.MapInfoAsked.AddItem(M);
		RepInfo.ServerRequestMapInfo(M);
	}
	Raw = M < RepInfo.MapInfos.Length ? RepInfo.MapInfos[M] : "";
	if ( M != MapInfoFor || Raw != MapInfoSeen || MapInfoLines.Length == 0 )
	{
		MapInfoFor = M;
		MapInfoSeen = Raw;
		MapInfoLines.Length = 0;
		if ( Raw == "" )
		{
			MapInfoLines.AddItem(DetailWaitingString);
		}
		else
		{
			ParseStringIntoArray(Raw, P, "|", false);
			MapInfoLines.AddItem(Repl(MapInfoTitle, "%1", class'KFCommon_LocalizedStrings'.static.GetLengthString(int(P[1]))));
			if ( P.Length < 10 || int(P[2]) <= 0 )
			{
				MapInfoLines.AddItem(MapInfoNone);
			}
			else
			{
				Matches = int(P[2]);
				switch ( int(P[9]) )
				{
					case 1:  S = MapLevelEasy;   break;
					case 2:  S = MapLevelNormal; break;
					case 3:  S = MapLevelHard;   break;
					default: S = MapLevelFew;
				}
				MapInfoLines.AddItem(Repl(Repl(Repl(MapInfoMatches, "%1", string(Matches)), "%2", string(Round(100.f * int(P[3]) / Matches))), "%3", S));
				S = class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(int(P[4]) / 10.f);
				if ( int(P[7]) > 0 )
					S = Repl(Repl(Repl(MapInfoWaves, "%1", S), "%2", P[7]), "%3", P[8]);
				else
					S = Repl(MapInfoWavesNoWipe, "%1", S);
				MapInfoLines.AddItem(Repl(S, "%4", class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(int(P[5]) / 10.f)));
			}
			S = Repl(MapInfoPlays, "%1", string(RepInfo.Maps[M].NumPlays));
			if ( P.Length >= 10 && P[6] != "" )
				S $= Repl(MapInfoLast, "%1", P[6]);
			MapInfoLines.AddItem(S);
		}
	}
	for ( k = 0; k < MapInfoLines.Length; k++ )
	{
		Canvas.DrawColor = (k == 0 && MapInfoLines.Length > 1) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text;
		DrawTextShadowHLeftVCenter(MapInfoLines[k], X, Y + k * YL * 1.1, FitFont(MapInfoLines[k], W, FontScalar));
	}
}

final function DrawMapPreview(string IconPath, float X, float Y, float YL)
{
	Canvas.SetPos(X, Y);
	Canvas.DrawTile(Texture(class'CD_Object'.static.SafeLoadObject(IconPath, class'Texture')), 14*YL, 7*YL, 0, 0, 512, 256);
}

static function string GetMapPreviewPath(string MapName)
{
	local KFMapSummary MapData;

	MapData = class'KFUIDataStore_GameResource'.static.GetMapSummaryFromMapName(MapName);

	if ( MapData != none && MapData.ScreenshotPathName != "")
	{
		return MapData.ScreenshotPathName;
	}
	else
	{
     	return "UI_MapPreview_TEX.UI_MapPreview_Placeholder";
	}
}

final function UpdateList()
{
	local int i,g,m,Sel;
	local float V;
	local KFGUI_ListItem Item,SItem;

	if (GameModeCombo.Values.Length!=RepInfo.GameModes.Length)
	{
		GameModeCombo.Values.Length = RepInfo.GameModes.Length;
		for (i=0; i<GameModeCombo.Values.Length; ++i)
			GameModeCombo.Values[i] = RepInfo.GameModes[i].GameName;
		if (!bFirstTime)
		{
			bFirstTime = true;
			GameModeCombo.SelectedIndex = RepInfo.ClientCurrentGame;
		}
		ModeChanged(GameModeCombo);
	}

	//	CurrentVotes
	Item = CurrentVotes.GetFromIndex(CurrentVotes.SelectedRowIndex);
	Sel = (Item!=None ? Item.Value : -1);
	CurrentVotes.EmptyList();
	for (i=0; i<RepInfo.ActiveVotes.Length; ++i)
	{
		g = RepInfo.ActiveVotes[i].GameIndex;
		m = RepInfo.ActiveVotes[i].MapIndex;
		if (RepInfo.Maps[m].NumPlays==0)
			Item = CurrentVotes.AddLine(RepInfo.GameModes[g].GameName$"\n"$RepInfo.Maps[m].MapTitle$"\n"$RepInfo.ActiveVotes[i].NumVotes$"\n** NEW **",m,
										RepInfo.GameModes[g].GameName$"\n"$RepInfo.Maps[m].MapTitle$"\n"$MakeSortStr(RepInfo.ActiveVotes[i].NumVotes)$"\n"$MakeSortStr(0));
		else
		{
			V = (float(RepInfo.Maps[m].UpVotes) / float(RepInfo.Maps[m].UpVotes+RepInfo.Maps[m].DownVotes)) * 100.f;
			Item = CurrentVotes.AddLine(RepInfo.GameModes[g].GameName$"\n"$RepInfo.Maps[m].MapTitle$"\n"$RepInfo.ActiveVotes[i].NumVotes$"\n"$int(V)$"% ("$RepInfo.Maps[m].UpVotes$"/"$(RepInfo.Maps[m].UpVotes+RepInfo.Maps[m].DownVotes)$")",m,
										RepInfo.GameModes[g].GameName$"\n"$RepInfo.Maps[m].MapTitle$"\n"$MakeSortStr(RepInfo.ActiveVotes[i].NumVotes)$"\n"$MakeSortStr(int(V*100.f)));
		}
		if (Sel>=0 && Sel==m)
			SItem = Item;
	}

	// Keep same row selected if possible.
	CurrentVotes.SelectedRowIndex = (SItem!=None ? SItem.Index : -1);
}

function ChangeToMaplist(int Index)
{
	local int i,g;
	local float V;

	if (RepInfo!=None)
	{
		MapList.EmptyList();
		g = Index;
		for (i=0; i<RepInfo.Maps.Length; ++i)
		{
			if (!BelongsToPrefix(RepInfo.Maps[i].MapName,RepInfo.GameModes[g].Prefix))
				continue;
			if (RepInfo.Maps[i].NumPlays==0)
				MapList.AddLine(RepInfo.Maps[i].MapTitle$"\n"$RepInfo.Maps[i].NumPlays$"\n"$RepInfo.Maps[i].Sequence$"\n** NEW **",i,
								RepInfo.Maps[i].MapTitle$"\n"$MakeSortStr(RepInfo.Maps[i].NumPlays)$"\n"$MakeSortStr(RepInfo.Maps[i].Sequence)$"\n"$MakeSortStr(0));
			else
			{
				V = RepInfo.Maps[i].UpVotes+RepInfo.Maps[i].DownVotes;
				if (V==0)
					V = 100.f;
				else V = (float(RepInfo.Maps[i].UpVotes) / V) * 100.f;
				MapList.AddLine(RepInfo.Maps[i].MapTitle$"\n"$RepInfo.Maps[i].NumPlays$"\n"$RepInfo.Maps[i].Sequence$"\n"$int(V)$"% ("$RepInfo.Maps[i].UpVotes$"/"$(RepInfo.Maps[i].UpVotes+RepInfo.Maps[i].DownVotes)$")",i,
								RepInfo.Maps[i].MapTitle$"\n"$MakeSortStr(RepInfo.Maps[i].NumPlays)$"\n"$MakeSortStr(RepInfo.Maps[i].Sequence)$"\n"$MakeSortStr(int(V*100.f)));
			}
		}
	}
}

static final function bool BelongsToPrefix(string MN, string Prefix)
{
	return (Prefix=="" || Left(MN,Len(Prefix))~=Prefix);
}

function ButtonClicked(KFGUI_Button Sender)
{
	switch (Sender.ID)
	{
		case 'Close':
			DoClose();
			break;
		case 'Records':
			// on top of this screen: closing it comes back here
			Owner.OpenMenu(GetCDPC().default.RecordsMenuClass);
			break;
		case 'TeamAward':
			CurState = 'TeamAward';
			break;
		case 'PlayerStats':
			CurState = 'PlayerStats';
			RequestStats();
			break;
		case 'Details':
			CurState = 'Details';
			RequestStats();
			break;
		case 'Contrib':
			CurState = 'Contrib';
			RequestStats();
			break;
		case 'Trends':
			CurState = 'Trends';
			RequestStats();
			break;
		case 'MapVote':
			CurState = 'MapVote';
			break;
	}
}

function ClickedRow(int RowNum)
{
	if (RowNum==0) // Vote this map.
	{
		RepInfo.ServerCastVote(SelectedModeIndex,SelectedMapIndex,false);
	}
	else // Admin force this map.
	{
		RepInfo.ServerCastVote(SelectedModeIndex,SelectedMapIndex,true);
	}
}

function SelectedVoteRow(KFGUI_ListItem Item, int Row, bool bRight, bool bDblClick)
{
	if (bRight)
	{
		SelectedMapIndex = Item.Value;
		MapRightClick.ItemRows[1].bDisabled = (!GetPlayer().PlayerReplicationInfo.bAdmin);
		MapRightClick.OpenMenu(Self);
	}
	else if (bDblClick)
		RepInfo.ServerCastVote(SelectedModeIndex,Item.Value,false);
}

function SelectedModeRow(KFGUI_ListItem Item, int Row, bool bRight, bool bDblClick)
{
	if(Row>=0)
	{
		SelectedModeIndex = Row;
		ChangeToMaplist(SelectedModeIndex);
	}
	GameModeList.SelectedRowIndex = SelectedModeIndex;
}

function SetWindowDrag(bool bDrag)
{
	bDragWindow = false;
}

function DoClose()
{
	bListUpdate=false;
	super.DoClose();
}

function IgnoreClick(int Index, bool bRight, int MouseX, int MouseY)
{
	return;
}

function ModeChanged(KFGUI_ComboBox Sender)
{
	SelectedModeIndex = Sender.SelectedIndex;
	ChangeToMaplist(Sender.SelectedIndex);
}

defaultproperties
{
	XPosition=0
	YPosition=0
	XSize=1
	YSize=1
	bHide=true
	bHideNavigation=true
	
//	Player Stats
	Begin Object Class=KFGUI_ColumnList Name=StatsList
		XPosition=0.340
		YPosition=0.295
		XSize=0.183
		YSize=0.277
		ID="Stats"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=CategoryKillList
		XPosition=0.533
		YPosition=0.295
		XSize=0.174
		YSize=0.277
		ID="CategoryKill"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=WeapDmgList
		XPosition=0.340
		YPosition=0.583
		XSize=0.367
		YSize=0.277
		ID="WeapDmg"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=ZedKillList
		XPosition=0.717
		YPosition=0.200
		XSize=0.183
		YSize=0.660
		ID="ZedKill"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object

//	Details (ROADMAP #23)
	Begin Object Class=KFGUI_ColumnList Name=TakenList
		XPosition=0.340
		YPosition=0.240
		XSize=0.367
		YSize=0.332
		ID="Taken"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=DeathList
		XPosition=0.717
		YPosition=0.240
		XSize=0.183
		YSize=0.332
		ID="Death"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=LargeList
		XPosition=0.340
		YPosition=0.583
		XSize=0.240
		YSize=0.277
		ID="Large"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=WaveList
		XPosition=0.590
		YPosition=0.583
		XSize=0.310
		YSize=0.277
		ID="Wave"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object

//	Contribution (ROADMAP #23)
	Begin Object Class=KFGUI_ColumnList Name=ContribTeamList
		XPosition=0.340
		YPosition=0.240
		XSize=0.560
		YSize=0.200
		ID="ContribTeam"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=ContribItemsList
		XPosition=0.340
		YPosition=0.583
		XSize=0.275
		YSize=0.277
		ID="ContribItems"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_ColumnList Name=ContribPerkList
		XPosition=0.625
		YPosition=0.583
		XSize=0.275
		YSize=0.277
		ID="ContribPerk"
		bCanSortColumn=false
		OnClickedItem=IgnoreClick
		OnDblClickedItem=IgnoreClick
	End Object
	Begin Object Class=KFGUI_TextField Name=ContribNoteBox
		ID="ContribNote"
		Text=""
		TextColor=(R=150, G=160, B=173, A=255) // CDTheme.TextMuted
		FontScale=0.90
		XPosition=0.340
		YPosition=0.448
		XSize=0.560
		YSize=0.128
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
	End Object

//	MapVote
	Begin Object Class=KFGUI_ColumnList Name=CurrentVotesList
		XPosition=0.340 //0.015
		YPosition=0.620 //0.495, below the map info (#43)
		XSize=0.280 //0.98
		YSize=0.240 //0.365
		ID="Votes"
		OnSelectedRow=SelectedVoteRow
		bShouldSortList=true
		bLastSortedReverse=true
		LastSortedColumn=2
	End Object
	Begin Object Class=KFGUI_ColumnList Name=MapList
		XPosition=0.630 //0.015
		YPosition=0.280 //0.165 //0.375
		XSize=0.270 //0.58
		YSize=0.580 //0.56
		ID="Maps"
		OnSelectedRow=SelectedVoteRow
		bCanSortColumn=false
	End Object
	Begin Object Class=KFGUI_ColumnList Name=GameModeList
		XPosition=0.630 //0.6
		YPosition=0.200 //0.375
		XSize=0.270 //0.39
		YSize=0.073 //0.28
		ID="Modes"
		OnSelectedRow=SelectedModeRow
		bCanSortColumn=false
	End Object
	Begin Object Class=KFGUI_ComboBox Name=PlayerChoiceCombo
		XPosition=0.525
		YPosition=0.196
		XSize=0.182
		YSize=0.038
		OnComboChanged=PlayerChosen
		ID="PlayerChoice"
	End Object

	Begin Object Class=KFGUI_ComboBox Name=GameModeCombo
		XPosition=0.630
		YPosition=0.220
		XSize=0.270
		YSize=0.073
		OnComboChanged=ModeChanged
		ID="Filter"
	End Object
	
//	Button
	Begin Object Class=KFGUI_Button Name=TeamAward
		XPosition=0.333
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="TeamAward"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=PlayerStats
		XPosition=0.405
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="PlayerStats"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=Details
		XPosition=0.477
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="Details"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=Trends
		XPosition=0.549
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="Trends"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=Contrib
		XPosition=0.621
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="Contrib"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=MapVote
		XPosition=0.693
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="MapVote"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=Records
		XPosition=0.765
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="Records"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

	Begin Object Class=KFGUI_Button Name=Close
		XPosition=0.837
		YPosition=0.896
		XSize=0.070
		YSize=0.045
		FontScale=1.2
		ID="Close"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object

//	Components
	Components.Add(StatsList)
	Components.Add(CategoryKillList)
	Components.Add(WeapDmgList)
	Components.Add(ZedKillList)
	Components.Add(TakenList)
	Components.Add(LargeList)
	Components.Add(WaveList)
	Components.Add(DeathList)
	Components.Add(Details)
	Components.Add(ContribTeamList)
	Components.Add(ContribItemsList)
	Components.Add(ContribPerkList)
	Components.Add(ContribNoteBox)
	Components.Add(Contrib)
	Components.Add(Trends)
	Components.Add(CurrentVotesList)
	Components.Add(MapList)
	Components.Add(GameModeCombo)
	Components.Add(PlayerChoiceCombo)
	Components.Add(TeamAward)
	Components.Add(PlayerStats)
	Components.Add(MapVote)
	Components.Add(Records)
	Components.Add(Close)

//	Right Clicker
	Begin Object Class=KFGUI_RightClickMenu Name=MapRClicker
		ID="RClick"
		OnSelectedItem=ClickedRow
	End Object
	MapRightClick=MapRClicker
}
