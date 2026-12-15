//=============================================================================
// xUI_ActionsMenu
//=============================================================================
// "Actions" page (ROADMAP #22): buttons for what used to need a chat command.
// Every button sends the chat command it stands for (CD_RPCHandler.RunAction),
// so permissions and the messages in chat are the same as typing it; the
// button's tooltip shows that command.  The information buttons show their
// text in the page instead of the chat (CD_RPCHandler.RequestInfo).
//=============================================================================

class xUI_ActionsMenu extends xUI_MenuBase;

`include(CD_Log.uci)

var protected array<KFGUI_Button> Buttons;
var protected KFGUI_ComboBox TierChoices, StatsChoices;
var protected KFGUI_TextField InfoText;
var protected string StatusText;

var localized string VoteSection, TraderSection, SelfSection, RoomSection, InfoSection;
var localized string NoVoteText, VoteRetryText, VoteProfileText, VoteCountText, VotedText;
var localized string TierLabel, InfoPlaceholder, LoadingText, SentText;
var localized string ButtonTexts[17];
var localized string StatsLabels[12];

// The order of ButtonTexts, and what each button sends
var const name ButtonIDs[17];
var const string ButtonCommands[17];
var const string StatsCodes[12];

function InitMenu()
{
	local int i;

	Super.InitMenu();

	for (i = 0; i < ArrayCount(ButtonIDs); i++)
	{
		Buttons.AddItem(KFGUI_Button(FindComponentID(ButtonIDs[i])));
	}
	TierChoices = KFGUI_ComboBox(FindComponentID('TierChoices'));
	TierChoices.Values.AddItem("S");
	TierChoices.Values.AddItem("A");
	TierChoices.Values.AddItem("B");
	TierChoices.Values.AddItem("C");
	TierChoices.Values.AddItem("D");
	TierChoices.SelectedIndex = 1;

	StatsChoices = KFGUI_ComboBox(FindComponentID('StatsChoices'));
	for (i = 0; i < ArrayCount(StatsCodes); i++)
	{
		StatsChoices.Values.AddItem(StatsLabels[i] != "" ? StatsLabels[i] : StatsCodes[i]);
	}
	StatsChoices.SelectedIndex = 2;

	InfoText = KFGUI_TextField(FindComponentID('InfoText'));
}

function ShowMenu()
{
	Super.ShowMenu();
	StatusText = "";
	InfoText.SetText(InfoPlaceholder);
}

function ReceiveInfo(string S)
{
	S = Repl(S, Chr(13), "");
	InfoText.SetText(Repl(S, "\n", "<LINEBREAK>"));
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController CDPC;

	CDPC = GetCDPC();
	StatusText = SentText;
	switch (Sender.ID)
	{
		case 'VoteYes':
			CDPC.CDVoteYes();
			break;
		case 'TierCycle':
			CDPC.GetRPCHandler().RunAction('TierCycle', TierChoices.GetCurrent());
			break;
		case 'InfoSettings':
			RequestInfo('Settings', "full");
			break;
		case 'InfoPlayers':
			RequestInfo('Players', "");
			break;
		case 'InfoRPW':
			RequestInfo('RPW', "");
			break;
		case 'InfoVersion':
			RequestInfo('Version', "");
			break;
		case 'InfoLeaderboard':
			RequestInfo('Leaderboard', "");
			break;
		case 'InfoStats':
			if (StatsChoices.SelectedIndex >= 0 && StatsChoices.SelectedIndex < ArrayCount(StatsCodes))
				RequestInfo('Stats', StatsCodes[StatsChoices.SelectedIndex]);
			break;
		default:
			CDPC.GetRPCHandler().RunAction(Sender.ID, "");
			break;
	}
}

protected function RequestInfo(name Info, string Arg)
{
	StatusText = "";
	InfoText.SetText(LoadingText);
	GetCDPC().GetRPCHandler().RequestInfo(Info, Arg);
}

function DrawMenu()
{
	local float FontScalar, XL, YL, X;
	local CD_PlayerController CDPC;
	local CD_GameReplicationInfo CDGRI;
	local string S;
	local int i;

	Super.DrawMenu();

	CDPC = GetCDPC();
	CDGRI = GetCDGRI();

	for (i = 0; i < Buttons.Length; i++)
	{
		Buttons[i].ButtonText = ButtonTexts[i];
		Buttons[i].ToolTip = ButtonCommands[i];
	}
	Buttons[0].bDisabled = !CDPC.HasCDVoteToAnswer();
	Buttons[3].bDisabled = !CDPC.hasAdminLevel();   // skip trader: admins only, as the command

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
	X = 0.025 * CompPos[2];

	DrawSection(VoteSection, 0.045, FontScalar);
	DrawSection(TraderSection, 0.205, FontScalar);
	DrawSection(SelfSection, 0.325, FontScalar);
	DrawSection(RoomSection, 0.445, FontScalar);
	DrawSection(InfoSection, 0.565, FontScalar);

	// The running vote
	if (CDGRI != None && CDGRI.VoteInfo.Kind != 0)
	{
		S = Repl(CDGRI.VoteInfo.Kind == 1 ? VoteRetryText : VoteProfileText, "%s", CDGRI.VoteInfo.Subject);
		S @= Repl(Repl(Repl(VoteCountText, "%y", string(CDGRI.VoteInfo.Yes)), "%n", string(CDGRI.VoteInfo.Needed)), "%t", string(CDGRI.VoteInfo.SecondsLeft));
		if (!CDPC.HasCDVoteToAnswer())
		{
			S @= VotedText;
		}
		Canvas.DrawColor = class'CDTheme'.default.Accent;
	}
	else
	{
		S = NoVoteText;
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	}
	DrawTextShadowHLeftVCenter(S, X, 0.09 * CompPos[3], FontScalar);

	// Tier label in front of its choice box
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftVCenter(TierLabel, X, 0.495 * CompPos[3], FontScalar);

	// Result of the last button (the command's own message is in the chat)
	if (StatusText != "")
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		Canvas.TextSize(StatusText, XL, YL, FontScalar, FontScalar);
		DrawTextShadowHLeftVCenter(StatusText, 0.975 * CompPos[2] - XL, 0.045 * CompPos[3], FontScalar);
	}
}

protected function DrawSection(string Label, float Y, float FontScalar)
{
	local float X, W, H;

	X = 0.025 * CompPos[2];
	W = 0.95 * CompPos[2];
	H = Owner.CurrentStyle.Px(1);
	Canvas.DrawColor = class'CDTheme'.default.Accent;
	DrawTextShadowHLeftVCenter(Label, X, Y * CompPos[3], FontScalar);
	Owner.CurrentStyle.FillBox(X, (Y + 0.022) * CompPos[3], W, H, class'CDTheme'.default.Border);
}

defaultproperties
{
	ID="ActionsMenu"
	Version="0.1.0"
	ButtonIDs(0)="VoteYes"
	ButtonIDs(1)="PauseTrader"
	ButtonIDs(2)="UnpauseTrader"
	ButtonIDs(3)="SkipTrader"
	ButtonIDs(4)="Ready"
	ButtonIDs(5)="Unready"
	ButtonIDs(6)="SwitchRole"
	ButtonIDs(7)="FillSpares"
	ButtonIDs(8)="ToggleDual"
	ButtonIDs(9)="TierCycle"
	ButtonIDs(10)="ResetSettings"
	ButtonIDs(11)="InfoSettings"
	ButtonIDs(12)="InfoPlayers"
	ButtonIDs(13)="InfoRPW"
	ButtonIDs(14)="InfoVersion"
	ButtonIDs(15)="InfoStats"
	ButtonIDs(16)="InfoLeaderboard"
	ButtonCommands(0)="F1 / !cdretry / !cdyes"
	ButtonCommands(1)="!cdpt"
	ButtonCommands(2)="!cdupt"
	ButtonCommands(3)="!cdst"
	ButtonCommands(4)="!cdr"
	ButtonCommands(5)="!cdur"
	ButtonCommands(6)="!cdsr"
	ButtonCommands(7)="!cdfs"
	ButtonCommands(8)="!tdd"
	ButtonCommands(9)="!cdsc tier:X"
	ButtonCommands(10)="!cdrs"
	ButtonCommands(11)="!cdinfo full"
	ButtonCommands(12)="!cdpi"
	ButtonCommands(13)="!rpwinfo"
	ButtonCommands(14)="!cdversion"
	ButtonCommands(15)="!cds"
	ButtonCommands(16)="!cdlb"
	StatsCodes(0)="acc"
	StatsCodes(1)="dmgd"
	StatsCodes(2)="dmgt"
	StatsCodes(3)="dosh"
	StatsCodes(4)="hs"
	StatsCodes(5)="hsacc"
	StatsCodes(6)="healsg"
	StatsCodes(7)="healsr"
	StatsCodes(8)="larg"
	StatsCodes(9)="hu"
	StatsCodes(10)="shotsf"
	StatsCodes(11)="shotsh"

	Begin Object Class=KFGUI_Button Name=BtnVoteYes
		ID="VoteYes"
		XPosition=0.025
		YPosition=0.125
		XSize=0.220
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnVoteYes)

	Begin Object Class=KFGUI_Button Name=BtnPauseTrader
		ID="PauseTrader"
		XPosition=0.025
		YPosition=0.245
		XSize=0.180
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnPauseTrader)

	Begin Object Class=KFGUI_Button Name=BtnUnpauseTrader
		ID="UnpauseTrader"
		XPosition=0.215
		YPosition=0.245
		XSize=0.180
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnUnpauseTrader)

	Begin Object Class=KFGUI_Button Name=BtnSkipTrader
		ID="SkipTrader"
		XPosition=0.405
		YPosition=0.245
		XSize=0.180
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnSkipTrader)

	Begin Object Class=KFGUI_Button Name=BtnReady
		ID="Ready"
		XPosition=0.595
		YPosition=0.245
		XSize=0.180
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnReady)

	Begin Object Class=KFGUI_Button Name=BtnUnready
		ID="Unready"
		XPosition=0.785
		YPosition=0.245
		XSize=0.190
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnUnready)

	Begin Object Class=KFGUI_Button Name=BtnSwitchRole
		ID="SwitchRole"
		XPosition=0.025
		YPosition=0.365
		XSize=0.300
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnSwitchRole)

	Begin Object Class=KFGUI_Button Name=BtnFillSpares
		ID="FillSpares"
		XPosition=0.335
		YPosition=0.365
		XSize=0.300
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnFillSpares)

	Begin Object Class=KFGUI_Button Name=BtnToggleDual
		ID="ToggleDual"
		XPosition=0.645
		YPosition=0.365
		XSize=0.330
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnToggleDual)

	Begin Object Class=KFGUI_Button Name=BtnTierCycle
		ID="TierCycle"
		XPosition=0.150
		YPosition=0.485
		XSize=0.300
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnTierCycle)

	Begin Object Class=KFGUI_Button Name=BtnResetSettings
		ID="ResetSettings"
		XPosition=0.645
		YPosition=0.485
		XSize=0.330
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnResetSettings)

	Begin Object Class=KFGUI_Button Name=BtnInfoSettings
		ID="InfoSettings"
		XPosition=0.025
		YPosition=0.605
		XSize=0.115
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoSettings)

	Begin Object Class=KFGUI_Button Name=BtnInfoPlayers
		ID="InfoPlayers"
		XPosition=0.148
		YPosition=0.605
		XSize=0.115
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoPlayers)

	Begin Object Class=KFGUI_Button Name=BtnInfoRPW
		ID="InfoRPW"
		XPosition=0.271
		YPosition=0.605
		XSize=0.115
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoRPW)

	Begin Object Class=KFGUI_Button Name=BtnInfoVersion
		ID="InfoVersion"
		XPosition=0.394
		YPosition=0.605
		XSize=0.115
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoVersion)

	Begin Object Class=KFGUI_Button Name=BtnInfoLeaderboard
		ID="InfoLeaderboard"
		XPosition=0.517
		YPosition=0.605
		XSize=0.115
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoLeaderboard)

	Begin Object Class=KFGUI_Button Name=BtnInfoStats
		ID="InfoStats"
		XPosition=0.830
		YPosition=0.605
		XSize=0.145
		YSize=0.050
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(BtnInfoStats)

	Begin Object Class=KFGUI_ComboBox Name=TierChoiceBox
		ID="TierChoices"
		XPosition=0.070
		YPosition=0.485
		XSize=0.070
		YSize=0.050
	End Object
	Components.Add(TierChoiceBox)

	Begin Object Class=KFGUI_ComboBox Name=StatsChoiceBox
		ID="StatsChoices"
		XPosition=0.640
		YPosition=0.605
		XSize=0.180
		YSize=0.050
	End Object
	Components.Add(StatsChoiceBox)

	Begin Object Class=KFGUI_TextField Name=InfoTextBox
		ID="InfoText"
		Text=""
		TextColor=(R=232, G=235, B=239, A=255) // CDTheme.Text
		FontScale=0.90
		XPosition=0.025
		YPosition=0.675
		XSize=0.95
		YSize=0.30
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
		MaxHistory=512
		bUseOutlineText=true
	End Object
	Components.Add(InfoTextBox)
}
