class xUI_ClientMenu_Others extends KFGUI_MultiComponent
	within xUI_ClientMenu;

`include(CD_Log.uci)

var KFGUI_CheckBox AntiOvercapBox;

var KFGUI_CheckBox PlayerDeathSoundBox;
var KFGUI_CheckBox LargeKillSoundBox;

var KFGUI_CheckBox HideDualBox;
var KFGUI_CheckBox DropItemBox;

var KFGUI_CheckBox LargeKillTickerBox;
var KFGUI_CheckBox HideTraderPathsBox;
var KFGUI_CheckBox WaveEndStatsBox;
var KFGUI_CheckBox AlertUnusualSettingsBox;
var KFGUI_CheckBox DisplayCDTipsBox;
var KFGUI_CheckBox ShowPickupInfoBox;
var KFGUI_CheckBox UseVanillaScoreboardBox;
var KFGUI_CheckBox PracticeHUDBox;
var KFGUI_CheckBox DeathRecapBox;
var KFGUI_CheckBox ChatTranslationBox;
var KFGUI_CheckBox ChatHistoryBox;
var KFGUI_CheckBox TeamPlanBox, TeamHUDBox;

var KFGUI_Button PlayPlayerDeathSoundButton;
var KFGUI_Button PlayLargeKillSoundButton;

var KFGUI_EditBox PlayerDeathSoundVolumeEditBox;
var KFGUI_EditBox LargeKillSoundVolumeEditBox;
var editinline export KFGUI_TextLabel VolumeTextLabel_0, VolumeTextLabel_1;

var KFGUI_ComboBox ScoreboardSortComboBox;
var KFGUI_ComboBox ZedHatTypeComboBox;
var KFGUI_ComboBox MatchEndComboBox;

var localized string TeamPlanString, TeamPlanToolTip, TeamHUDString, TeamHUDToolTip;
var localized string SamplePlayButtonText;
var localized string SamplePlayToolTip;
var localized string VolumeString;
var localized string VolumeToolTip;
var localized string ScoreboardSortLabelString;
var localized string ScoreboardSortToolTip;
var localized string ZedHatTypeLabelString;
var localized string ZedHatTypeToolTip;
var localized string MatchEndLabelString;
var localized string MatchEndToolTip;
var localized string MatchEndNames[5];   // as CD_PlayerController.MatchEndResultsMode

function InitMenu()
{
	ScoreboardSortComboBox = KFGUI_ComboBox(FindComponentID('ScoreboardSort'));
	ScoreboardSortComboBox.LabelString = ScoreboardSortLabelString;
	ScoreboardSortComboBox.ToolTip = ScoreboardSortToolTip;

	ZedHatTypeComboBox = KFGUI_ComboBox(FindComponentID('ZedHatType'));
	ZedHatTypeComboBox.LabelString = ZedHatTypeLabelString;
	ZedHatTypeComboBox.ToolTip = ZedHatTypeToolTip;

	MatchEndComboBox = KFGUI_ComboBox(FindComponentID('MatchEnd'));
	MatchEndComboBox.LabelString = MatchEndLabelString;
	MatchEndComboBox.ToolTip = MatchEndToolTip;

	Super.InitMenu();

	PlayerDeathSoundVolumeEditBox = KFGUI_EditBox(FindComponentID('PlayerDeathSoundVolume'));
	PlayerDeathSoundVolumeEditBox.SetText(string(GetCDPC().PlayerDeathSoundVolumeMultiplier));
	PlayerDeathSoundVolumeEditBox.ToolTip = VolumeToolTip;

	LargeKillSoundVolumeEditBox = KFGUI_EditBox(FindComponentID('LargeKillSoundVolume'));
	LargeKillSoundVolumeEditBox.SetText(string(GetCDPC().LargeKillSoundVolumeMultiplier));
	LargeKillSoundVolumeEditBox.ToolTip = VolumeToolTip;

	VolumeTextLabel_0.SetText(VolumeString);
	AddComponent(VolumeTextLabel_0);
	VolumeTextLabel_1.SetText(VolumeString);
	AddComponent(VolumeTextLabel_1);

	InitScoreboardComboBox();
	InitZedHatTypeComboBox();
	InitMatchEndComboBox();
}

protected function InitMatchEndComboBox()
{
	local int i;

	MatchEndComboBox.Values.length = 0;
	for (i = 0; i < 5; i++)
	{
		MatchEndComboBox.Values.AddItem(MatchEndNames[i]);
	}
	MatchEndComboBox.SelectedIndex = Min(GetCDPC().MatchEndResultsMode, 4);
}

protected function InitScoreboardComboBox()
{
	local class<KFScoreboard> ScoreboardClass;

	ScoreboardClass = CD_GFxHudWrapper(GetCDPC().myHUD).ScoreboardClass;
	if (ScoreboardClass == None)
	{
		ScoreboardClass = class'KFScoreboard';
	}

	if (ScoreboardSortComboBox.Values.length != 2)
	{
		ScoreboardSortComboBox.Values.length = 0;
		ScoreboardSortComboBox.Values.AddItem(ScoreboardClass.default.Kills);
		ScoreboardSortComboBox.Values.AddItem(ScoreboardClass.default.DamageDealt);
	}

	ScoreboardSortComboBox.SelectedIndex = ScoreboardClass.default.PlayerSortOrder;
}

protected function InitZedHatTypeComboBox()
{
	ZedHatTypeComboBox.Values.length = 0;
	ZedHatTypeComboBox.Values.AddItem("None");
	ZedHatTypeComboBox.Values.AddItem("Cowboy");
	ZedHatTypeComboBox.Values.AddItem("Xmas");
	ZedHatTypeComboBox.Values.AddItem("Halloween");
	ZedHatTypeComboBox.Values.AddItem("Random");

	ZedHatTypeComboBox.SelectedIndex = GetCDPC().ZedHatType;
}

function DrawMenu()
{
	local CD_PlayerController CDPC;
	local float YL, XL, FontScalar;

	super.DrawMenu();

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);

	CDPC = GetCDPC();

	AntiOvercapBox = KFGUI_CheckBox(FindComponentID('AntiOvercap'));
	AntiOvercapBox.bChecked = CDPC.ClientAntiOvercap;
	AntiOvercapBox.ToolTip=AntiOvercapToolTip;
	DrawBoxDescription(AntiOvercapString, AntiOvercapBox, 0.4);

	PlayerDeathSoundBox = KFGUI_CheckBox(FindComponentID('PlayerDeathSound'));
	PlayerDeathSoundBox.bChecked = CDPC.PlayerDeathSound;
	PlayerDeathSoundBox.ToolTip=PlayerDeathSoundToolTip;
	DrawBoxDescription(PlayerDeathSoundString, PlayerDeathSoundBox, 0.4);

	LargeKillSoundBox = KFGUI_CheckBox(FindComponentID('LargeKillSound'));
	LargeKillSoundBox.bChecked = CDPC.LargeKillSound;
	LargeKillSoundBox.ToolTip=LargeKillSoundToolTip;
	DrawBoxDescription(LargeKillSoundString, LargeKillSoundBox, 0.4);

	PlayPlayerDeathSoundButton = KFGUI_Button(FindComponentID('PlayPlayerDeathSound'));
	PlayPlayerDeathSoundButton.ButtonText = SamplePlayButtonText;
	PlayPlayerDeathSoundButton.ToolTip = SamplePlayToolTip;

	PlayLargeKillSoundButton = KFGUI_Button(FindComponentID('PlayLargeKillSound'));
	PlayLargeKillSoundButton.ButtonText = SamplePlayButtonText;
	PlayLargeKillSoundButton.ToolTip = SamplePlayToolTip;

	LargeKillTickerBox = KFGUI_CheckBox(FindComponentID('LargeKillTicker'));
	LargeKillTickerBox.bChecked = CDPC.LargeKillTicker;
	LargeKillTickerBox.ToolTip=LargeKillTickerToolTip;
	DrawBoxDescription(LargeKillTickerString, LargeKillTickerBox, 0.9);

	HideTraderPathsBox = KFGUI_CheckBox(FindComponentID('HideTraderPaths'));
	HideTraderPathsBox.bChecked = CDPC.bHideTraderPaths;
	HideTraderPathsBox.ToolTip=HideTraderPathsToolTip;
	DrawBoxDescription(HideTraderPathString, HideTraderPathsBox, 0.9);

	HideDualBox = KFGUI_CheckBox(FindComponentID('HideDual'));
	HideDualBox.bChecked = CDPC.HideDualPistol;
	HideDualBox.ToolTip=HideDualToolTip;
	DrawBoxDescription(TraderHideDualString, HideDualBox, 0.9);
	
	DropItemBox = KFGUI_CheckBox(FindComponentID('DropItem'));
	DropItemBox.bChecked = CDPC.DropItem;
	DropItemBox.ToolTip=DropItemToolTip;
	DrawBoxDescription(DropItemString, DropItemBox, 0.9);

	WaveEndStatsBox = KFGUI_CheckBox(FindComponentID('WaveEndStats'));
	WaveEndStatsBox.bChecked = CDPC.WaveEndStats;
	WaveEndStatsBox.ToolTip=WaveEndStatsToolTip;
	DrawBoxDescription(WaveEndStatsString, WaveEndStatsBox, 0.9);

	AlertUnusualSettingsBox = KFGUI_CheckBox(FindComponentID('AlertUnusualSettings'));
	AlertUnusualSettingsBox.bChecked = CDPC.AlertUnusualSettings;
	AlertUnusualSettingsBox.ToolTip=AlertUnusualSettingsToolTip;
	DrawBoxDescription(AlertUnusualSettingsString, AlertUnusualSettingsBox, 0.9);

	DisplayCDTipsBox = KFGUI_CheckBox(FindComponentID('DisplayCDTips'));
	DisplayCDTipsBox.bChecked = CDPC.DisplayCDTips;
	DisplayCDTipsBox.ToolTip=DisplayCDTipsToolTip;
	DrawBoxDescription(DisplayCDTipsString, DisplayCDTipsBox, 0.9);

	ShowPickupInfoBox = KFGUI_CheckBox(FindComponentID('ShowPickupInfo'));
	ShowPickupInfoBox.bChecked = CDPC.ShowPickupInfo;
	ShowPickupInfoBox.ToolTip=ShowPickupInfoToolTip;
	DrawBoxDescription(ShowPickupInfoString, ShowPickupInfoBox, 0.9);

	UseVanillaScoreboardBox = KFGUI_CheckBox(FindComponentID('UseVanillaScoreboard'));
	UseVanillaScoreboardBox.bChecked = CDPC.UseVanillaScoreboard;
	UseVanillaScoreboardBox.ToolTip=UseVanillaScoreboardToolTip;
	DrawBoxDescription(UseVanillaScoreboardString, UseVanillaScoreboardBox, 0.9);

	PracticeHUDBox = KFGUI_CheckBox(FindComponentID('PracticeHUD'));
	PracticeHUDBox.bChecked = CDPC.ShowPracticeHUD;
	PracticeHUDBox.ToolTip=PracticeHUDToolTip;
	DrawBoxDescription(PracticeHUDString, PracticeHUDBox, 0.9);

	DeathRecapBox = KFGUI_CheckBox(FindComponentID('DeathRecap'));
	DeathRecapBox.bChecked = CDPC.ShowDeathRecap;
	DeathRecapBox.ToolTip=DeathRecapToolTip;
	DrawBoxDescription(DeathRecapString, DeathRecapBox, 0.4);

	ChatTranslationBox = KFGUI_CheckBox(FindComponentID('ChatTranslation'));
	ChatTranslationBox.bChecked = !CDPC.bHideChatTranslation;
	ChatTranslationBox.ToolTip=ChatTranslationToolTip;
	DrawBoxDescription(ChatTranslationString, ChatTranslationBox, 0.4);

	ChatHistoryBox = KFGUI_CheckBox(FindComponentID('ChatHistory'));
	ChatHistoryBox.bChecked = !CDPC.bNoChatHistory;
	ChatHistoryBox.ToolTip=ChatHistoryToolTip;
	DrawBoxDescription(ChatHistoryString, ChatHistoryBox, 0.4);

	TeamPlanBox = KFGUI_CheckBox(FindComponentID('TeamPlan'));
	TeamPlanBox.bChecked = !CDPC.bHideTeamPlan;
	TeamPlanBox.ToolTip=TeamPlanToolTip;
	DrawBoxDescription(TeamPlanString, TeamPlanBox, 0.4);

	TeamHUDBox = KFGUI_CheckBox(FindComponentID('TeamHUD'));
	TeamHUDBox.bChecked = CDPC.bShowTeamHUD;
	TeamHUDBox.ToolTip=TeamHUDToolTip;
	DrawBoxDescription(TeamHUDString, TeamHUDBox, 0.4);
}

function ToggleCheckBox(KFGUI_CheckBox Sender)
{
	local CD_PlayerController CDPC;

	CDPC = GetCDPC();

	switch (Sender.ID)
	{
		case 'AntiOvercap':
			CDPC.ClientAntiOvercap = Sender.bChecked;
			CDPC.SendPickupInfo();
			break;
		case 'PlayerDeathSound':
			CDPC.PlayerDeathSound = Sender.bChecked;
			break;
		case 'LargeKillSound':
			CDPC.LargeKillSound = Sender.bChecked;
			break;
		case 'LargeKillTicker':
			CDPC.LargeKillTicker = Sender.bChecked;
			break;
		case 'HideTraderPaths':
			CDPC.bHideTraderPaths = Sender.bChecked;
			break;
		case 'HideDual':
			CDPC.HideDualPistol = Sender.bChecked;
			break;
		case 'DropItem':
			CDPC.DropItem = Sender.bChecked;
			break;
		case 'WaveEndStats':
			CDPC.WaveEndStats = Sender.bChecked;
			break;
		case 'AlertUnusualSettings':
			CDPC.AlertUnusualSettings = Sender.bChecked;
			break;
		case 'DisplayCDTips':
			CDPC.DisplayCDTips = Sender.bChecked;
			break;
		case 'ShowPickupInfo':
			CDPC.ShowPickupInfo = Sender.bChecked;
			break;
		case 'PracticeHUD':
			CDPC.ShowPracticeHUD = Sender.bChecked;
			break;
		case 'DeathRecap':
			CDPC.ShowDeathRecap = Sender.bChecked;
			break;
		case 'UseVanillaScoreboard':
			CDPC.UseVanillaScoreboard = Sender.bChecked;
			break;
		case 'ChatTranslation':
			CDPC.bHideChatTranslation = !Sender.bChecked;
			CDPC.ServerSetChatLang(CDPC.GetLanguage(), Sender.bChecked);
			break;
		case 'ChatHistory':
			CDPC.bNoChatHistory = !Sender.bChecked;
			break;
		case 'TeamPlan':
			CDPC.bHideTeamPlan = !Sender.bChecked;
			break;
		case 'TeamHUD':
			CDPC.bShowTeamHUD = Sender.bChecked;
			break;
		default:
			`cdlog("xUI_ClientMenu_Others: ToggleCheckBox: Unknown Sender ID: " @ Sender.ID);
			return;
	}

	CDPC.SaveConfig();
}

protected function ButtonClicked(KFGUI_Button Sender)
{
	switch(Sender.ID)
	{
		case 'PlayPlayerDeathSound':
			GetCDPC().PlayPlayerDeathSound();
			break;
		case 'PlayLargeKillSound':
			GetCDPC().PlayLargeKillSound();
			break;
		default:
			`cdlog("xUI_ClientMenu_Others.ButtonClicked: Unknown button ID: " $ Sender.ID);
			return;
	}
}

protected function PlayerHitEnter(KFGUI_EditBox Sender, string inputString)
{
	local CD_PlayerController CDPC;

	CDPC = GetCDPC();

	switch(Sender.ID)
	{
		case 'PlayerDeathSoundVolume':
			CDPC.PlayerDeathSoundVolumeMultiplier = float(inputString);
			break;
		case 'LargeKillSoundVolume':
			CDPC.LargeKillSoundVolumeMultiplier = float(inputString);
			break;
		default:
			`cdlog("xUI_AdminMenu_PlayerStart: PlayerHitEnter: Unknown sender ID: " $ Sender.ID);
			return;
	}

	CDPC.SaveConfig();
}

protected function ComboChanged(KFGUI_ComboBox Sender)
{
	local KFScoreboard Scoreboard;

	switch(Sender.ID)
	{
		case'ScoreboardSort':
			Scoreboard = CD_GFxHudWrapper(GetCDPC().myHUD).Scoreboard;
			
			if (Scoreboard == None)
			{
				`cdlog("xUI_ClientMenu_Others.ComboChanged: Scoreboard is None!");
				return;
			}

			Scoreboard.PlayerSortOrder = Sender.SelectedIndex;
			Scoreboard.SaveConfig();
			break;
		case'ZedHatType':
			GetCDPC().ZedHatType = Sender.SelectedIndex;
			GetCDPC().SaveConfig();
			break;
		case'MatchEnd':
			GetCDPC().MatchEndResultsMode = Sender.SelectedIndex;
			GetCDPC().SaveConfig();
			break;
		default:
			`cdlog("xUI_ClientMenu_Others.ComboChanged: Unknown sender ID: " $ Sender.ID);
			return;
	}
}

defaultproperties
{
	ID="ClientMenu_Others"

	Begin Object Class=KFGUI_CheckBox Name=AntiOvercap
		XPosition=0.05
		YPosition=0.05
		ID="AntiOvercap"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(AntiOvercap)

//	Sound
	Begin Object Class=KFGUI_CheckBox Name=PlayerDeathSound
		XPosition=0.05
		YPosition=0.15
		ID="PlayerDeathSound"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(PlayerDeathSound)

	Begin Object Class=KFGUI_TextLabel Name=VolumeTextLabel_0
		AlignX=0
		AlignY=1
		TextFontInfo=(bClipText=true, bEnableShadow=true)
		XPosition=0.05
		YPosition=0.20
		XSize=0.075
		YSize=0.05
	End Object
	VolumeTextLabel_0=VolumeTextLabel_0

	Begin Object Class=KFGUI_EditBox Name=PlayerDeathSoundVolume
    	ID="PlayerDeathSoundVolume"
        bDrawBackground=true
		bFloatOnly=true
		bNoClearOnEnter=true
        FontColor=(R=232, G=235, B=239, A=255) // CDTheme.Text
        BackgroundColor=(R=10, G=12, B=16, A=220) // CDTheme.Sunken
        CursorColor=(R=245, G=166, B=35, A=255) // CDTheme.Accent
        MaxWidth=2048
        XPosition=0.125
        YPosition=0.20
        XSize=0.10
        YSize=0.05
        OnTextFinished=PlayerHitEnter
    End Object
    Components.Add(PlayerDeathSoundVolume)

	Begin Object Class=KFGUI_Button Name=PlayPlayerDeathSound
		XPosition=0.25
		YPosition=0.20
		XSize=0.14
		YSize=0.05
		ID="PlayPlayerDeathSound"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(PlayPlayerDeathSound)

	Begin Object Class=KFGUI_CheckBox Name=LargeKillSound
		XPosition=0.05
		YPosition=0.30
		ID="LargeKillSound"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(LargeKillSound)

	Begin Object Class=KFGUI_TextLabel Name=VolumeTextLabel_1
		AlignX=0
		AlignY=1
		TextFontInfo=(bClipText=true, bEnableShadow=true)
		XPosition=0.05
		YPosition=0.35
		XSize=0.075
		YSize=0.05
	End Object
	VolumeTextLabel_1=VolumeTextLabel_1

	Begin Object Class=KFGUI_EditBox Name=LargeKillSoundVolume
    	ID="LargeKillSoundVolume"
        bDrawBackground=true
		bFloatOnly=true
		bNoClearOnEnter=true
        FontColor=(R=232, G=235, B=239, A=255) // CDTheme.Text
        BackgroundColor=(R=10, G=12, B=16, A=220) // CDTheme.Sunken
        CursorColor=(R=245, G=166, B=35, A=255) // CDTheme.Accent
        MaxWidth=2048
        XPosition=0.125
        YPosition=0.35
        XSize=0.10
        YSize=0.05
        OnTextFinished=PlayerHitEnter
    End Object
    Components.Add(LargeKillSoundVolume)

	Begin Object Class=KFGUI_Button Name=PlayLargeKillSound
		XPosition=0.25
		YPosition=0.35
		XSize=0.14
		YSize=0.05
		ID="PlayLargeKillSound"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(PlayLargeKillSound)

//	Trader
	Begin Object Class=KFGUI_CheckBox Name=HideDual
		XPosition=0.55
		YPosition=0.05
		ID="HideDual"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(HideDual)
	
	Begin Object Class=KFGUI_CheckBox Name=DropItem
		XPosition=0.55
		YPosition=0.10
		ID="DropItem"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(DropItem)	

//	Display
	Begin Object Class=KFGUI_CheckBox Name=LargeKillTicker
		XPosition=0.55
		YPosition=0.20
		ID="LargeKillTicker"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(LargeKillTicker)

	Begin Object Class=KFGUI_CheckBox Name=HideTraderPaths
		XPosition=0.55
		YPosition=0.25
		ID="HideTraderPaths"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(HideTraderPaths)

	Begin Object Class=KFGUI_CheckBox Name=WaveEndStats
		XPosition=0.55
		YPosition=0.30
		ID="WaveEndStats"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(WaveEndStats)

	Begin Object Class=KFGUI_CheckBox Name=AlertUnusualSettings
		XPosition=0.55
		YPosition=0.35
		ID="AlertUnusualSettings"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(AlertUnusualSettings)

	Begin Object Class=KFGUI_CheckBox Name=DisplayCDTips
		XPosition=0.55
		YPosition=0.40
		ID="DisplayCDTips"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(DisplayCDTips)

	Begin Object Class=KFGUI_CheckBox Name=ShowPickupInfo
		XPosition=0.55
		YPosition=0.45
		ID="ShowPickupInfo"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(ShowPickupInfo)

	Begin Object Class=KFGUI_CheckBox Name=UseVanillaScoreboard
		XPosition=0.55
		YPosition=0.55
		ID="UseVanillaScoreboard"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(UseVanillaScoreboard)

	Begin Object Class=KFGUI_CheckBox Name=PracticeHUD
		XPosition=0.55
		YPosition=0.50
		ID="PracticeHUD"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(PracticeHUD)

	Begin Object Class=KFGUI_CheckBox Name=DeathRecap
		XPosition=0.05
		YPosition=0.45
		ID="DeathRecap"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(DeathRecap)

	Begin Object Class=KFGUI_CheckBox Name=ChatTranslation
		XPosition=0.05
		YPosition=0.50
		ID="ChatTranslation"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(ChatTranslation)

	Begin Object Class=KFGUI_CheckBox Name=ChatHistory
		XPosition=0.05
		YPosition=0.55
		ID="ChatHistory"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(ChatHistory)

	Begin Object Class=KFGUI_CheckBox Name=TeamPlan
		XPosition=0.05
		YPosition=0.60
		ID="TeamPlan"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(TeamPlan)

	Begin Object Class=KFGUI_CheckBox Name=TeamHUD
		XPosition=0.05
		YPosition=0.65
		ID="TeamHUD"
		OnCheckChange=ToggleCheckBox
	End Object
	Components.Add(TeamHUD)

	Begin Object Class=KFGUI_ComboBox Name=ScoreboardSort
		XPosition=0.55
		YPosition=0.60
		XSize=0.350
		YSize=0.073
		OnComboChanged=ComboChanged
		ID="ScoreboardSort"
	End Object
	Components.Add(ScoreboardSort)

	Begin Object Class=KFGUI_ComboBox Name=ZedHatType
		XPosition=0.55
		YPosition=0.65
		XSize=0.350
		YSize=0.073
		OnComboChanged=ComboChanged
		ID="ZedHatType"
	End Object
	Components.Add(ZedHatType)

	Begin Object Class=KFGUI_ComboBox Name=MatchEnd
		XPosition=0.55
		YPosition=0.70
		XSize=0.350
		YSize=0.073
		OnComboChanged=ComboChanged
		ID="MatchEnd"
	End Object
	Components.Add(MatchEnd)
}
