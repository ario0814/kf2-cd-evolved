//=============================================================================
// xUI_MatchSettingsMenu
//=============================================================================
// Game settings page (ROADMAP #22).  Lists every CD setting (CD_BasicSetting
// and CD_DynamicSetting) as the server reports it, lets the player queue
// changes, and applies them all at once.  Applying goes through the same chat
// command handler as typing "!cdmm 32" in chat, so permissions, staging and
// the moment a change takes effect never differ between chat and this page.
//=============================================================================

class xUI_MatchSettingsMenu extends xUI_MenuBase;

`include(CD_Log.uci)

struct MatchSettingRow
{
	var string OptionName;
	var string Command;   // chat write command, e.g. "!cdmaxmonsters"
	var string Current;   // value in effect now
	var string Staged;    // value from the next wave (equal to Current when nothing is staged)
	var string Hint;      // accepted values, as shown by the chat help
	var string Pending;   // queued in this page, not sent yet ("" when none)
	var string Help;      // what the setting does ([CD_SettingHelp] in the localization file)
	var string DefaultValue; // the default of a basic setting; "" for dynamic settings
};

var protected array<MatchSettingRow> Rows;
var protected array<MatchSettingRow> IncomingRows;
var protected int SelectedRow;
var protected string StatusText;
var protected bool bWaitingForList;

var protected KFGUI_ColumnList SettingsList;
var protected KFGUI_EditBox ValueEdit;
var protected KFGUI_ComboBox ValueChoices;
var protected KFGUI_CheckBox ValueCheck;   // true/false settings (#22)
var protected KFGUI_Slider ValueSlider;     // settings with a range (#22)
var protected float SliderMin, SliderStep;
var protected bool bSliderInt, bFillingEditor;
var protected KFGUI_Button DefaultButton, QueueButton, ApplyButton, DiscardButton, ReloadButton, CopyCodeButton, PasteCodeButton, VoteButton;
var protected KFGUI_ComboBox ProfileChoices;

// Wrapped lines of the help panel, rebuilt only when its text or width changes
var protected array<string> HelpLines;
var protected string HelpLinesKey;

var localized string NameHeader;
var localized string CurrentHeader;
var localized string NextWaveHeader;
var localized string PendingHeader;
var localized string GuideText;
var localized string AcceptsText;
var localized string NoSelectionText;
var localized string QueueButtonText;
var localized string ApplyButtonText;
var localized string DiscardButtonText;
var localized string ReloadButtonText;
var localized string DefaultButtonText, NoDefaultText;
var localized string LoadingText;
var localized string PendingCountText;
var localized string NothingPendingText;
var localized string SentText;
var localized string InvalidValueText;
var localized string CopyCodeButtonText;
var localized string PasteCodeButtonText;
var localized string CopyCodeToolTip;
var localized string PasteCodeToolTip;
var localized string CopiedText;
var localized string PastedText;
var localized string PasteSkippedText;
var localized string PasteEmptyText;
var localized string ProfileLabelText;
var localized string RecommendedLabelText; // #25
var localized string VoteButtonText;
var localized string VoteToolTip;
var localized string VoteSentText;
var localized string HelpPlaceholderText;

function InitMenu()
{
	Super.InitMenu();

	SettingsList = KFGUI_ColumnList(FindComponentID('Settings'));
	SettingsList.Columns.AddItem(newFColumnItem(NameHeader, 0.28f));
	SettingsList.Columns.AddItem(newFColumnItem(CurrentHeader, 0.24f));
	SettingsList.Columns.AddItem(newFColumnItem(NextWaveHeader, 0.24f));
	SettingsList.Columns.AddItem(newFColumnItem(PendingHeader, 0.24f));

	ValueEdit = KFGUI_EditBox(FindComponentID('ValueEdit'));
	ValueChoices = KFGUI_ComboBox(FindComponentID('ValueChoices'));
	ValueCheck = KFGUI_CheckBox(FindComponentID('ValueCheck'));
	ValueSlider = KFGUI_Slider(FindComponentID('ValueSlider'));
	ValueCheck.bVisible = false;
	ValueSlider.bVisible = false;
	QueueButton = KFGUI_Button(FindComponentID('QueueButton'));
	ApplyButton = KFGUI_Button(FindComponentID('ApplyButton'));
	DiscardButton = KFGUI_Button(FindComponentID('DiscardButton'));
	ReloadButton = KFGUI_Button(FindComponentID('ReloadButton'));
	DefaultButton = KFGUI_Button(FindComponentID('DefaultButton'));
	CopyCodeButton = KFGUI_Button(FindComponentID('CopyCodeButton'));
	PasteCodeButton = KFGUI_Button(FindComponentID('PasteCodeButton'));
	VoteButton = KFGUI_Button(FindComponentID('VoteButton'));
	ProfileChoices = KFGUI_ComboBox(FindComponentID('ProfileChoices'));

	SelectedRow = INDEX_NONE;
}

function ShowMenu()
{
	Super.ShowMenu();
	// The page object is reused when it is opened again: start each visit
	// without the previous visit's status message.
	StatusText = "";
	RequestList();
}

/* ------------------------------------------------------------------------------------------------
 *	Data from the server
 * ------------------------------------------------------------------------------------------------ */

protected function RequestList()
{
	bWaitingForList = true;
	IncomingRows.Length = 0;
	GetCDPC().GetRPCHandler().RequestMatchSettings();
}

// Called by CD_RPCHandler once per setting.  The list is swapped in when the
// last row arrives, keeping any change still queued in this page.
function ReceiveSetting(int Index, int Total, string OptionName, string Command, string Current, string Staged, string Hint, string DefaultValue)
{
	local MatchSettingRow Row;
	local int i;

	if (Index == 0)
	{
		IncomingRows.Length = 0;
	}

	Row.OptionName = OptionName;
	Row.Command = Command;
	Row.Current = Current;
	Row.Staged = Staged;
	Row.Hint = Hint;
	Row.DefaultValue = DefaultValue;
	Row.Help = GetHelp(OptionName);

	i = FindRow(OptionName);
	if (i != INDEX_NONE && Rows[i].Pending != "" && !(Rows[i].Pending ~= Staged))
	{
		Row.Pending = Rows[i].Pending;
	}

	IncomingRows.AddItem(Row);

	if (Index == Total - 1)
	{
		Rows = IncomingRows;
		IncomingRows.Length = 0;
		bWaitingForList = false;
		RebuildList();
		if (SelectedRow != INDEX_NONE && SelectedRow < Rows.Length)
		{
			FillEditor(SelectedRow);
		}
	}
}

protected function int FindRow(string OptionName)
{
	local int i;

	for (i = 0; i < Rows.Length; i++)
	{
		if (Rows[i].OptionName ~= OptionName)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

protected function RebuildList()
{
	local int i;
	local string Line;

	SettingsList.EmptyList();
	for (i = 0; i < Rows.Length; i++)
	{
		Line = Rows[i].OptionName;
		Line $= "\n" $ Rows[i].Current;
		Line $= "\n" $ ((Rows[i].Staged != Rows[i].Current) ? Rows[i].Staged : "");
		Line $= "\n" $ ((Rows[i].Pending != "") ? Rows[i].Pending : "");
		SettingsList.AddLine(Line);
	}

	if (SelectedRow != INDEX_NONE && SelectedRow < Rows.Length)
	{
		SettingsList.SelectedRowIndex = SelectedRow;
	}
}

// Explanation of a setting, read on the client in the player's language.
// Returns "" when the localization file has none.
protected function string GetHelp(string OptionName)
{
	local string S;

	S = Localize("CD_SettingHelp", OptionName, "CDEvolved");
	if (S == "" || Left(S, 2) == "<?")
	{
		return "";
	}
	return S;
}

/* ------------------------------------------------------------------------------------------------
 *	Help panel
 * ------------------------------------------------------------------------------------------------ */

// The row under the mouse, or else the selected row.
protected function int HelpRow()
{
	local int Hover;

	Hover = SettingsList.FocusMouseItem;
	if (Hover >= 0 && Hover < Rows.Length)
	{
		return Hover;
	}
	if (SelectedRow >= 0 && SelectedRow < Rows.Length)
	{
		return SelectedRow;
	}
	return INDEX_NONE;
}

protected function bool IsNoBreakStart(string Ch)
{
	// Japanese punctuation stays at the end of the line before it.
	return Ch == Chr(0x3001) || Ch == Chr(0x3002) || Ch == Chr(0xFF09) || Ch == Chr(0xFF0C)
		|| Ch == ")" || Ch == "," || Ch == ".";
}

// Greedy wrap: breaks at the last space for spaced languages and between
// any two characters for Japanese and Chinese.
protected function WrapHelp(string S, float MaxWidth, float FontScalar)
{
	local string Line, Ch;
	local int i, Space;
	local float XL, YL;

	HelpLines.Length = 0;
	Line = "";
	for (i = 0; i < Len(S); i++)
	{
		Ch = Mid(S, i, 1);
		Canvas.TextSize(Line $ Ch, XL, YL, FontScalar, FontScalar);
		if (XL <= MaxWidth || Line == "" || IsNoBreakStart(Ch))
		{
			Line $= Ch;
			continue;
		}
		Space = InStr(Line, " ", true);
		if (Ch == " ")
		{
			HelpLines.AddItem(Line);
			Line = "";
		}
		else if (Space > 0)
		{
			HelpLines.AddItem(Left(Line, Space));
			Line = Mid(Line, Space + 1) $ Ch;
		}
		else
		{
			HelpLines.AddItem(Line);
			Line = Ch;
		}
	}
	if (Line != "")
	{
		HelpLines.AddItem(Line);
	}
}

protected function DrawHelpPanel(float FontScalar, float YL)
{
	local float X, Y, W, H, TextX, LineY;
	local int i, Row, MaxLines;
	local string HelpTitle, Text, Key;

	X = 0.025 * CompPos[2];
	Y = 0.555 * CompPos[3];
	W = 0.95 * CompPos[2];
	H = 0.105 * CompPos[3];

	Owner.CurrentStyle.FillBox(X, Y, W, H, class'CDTheme'.default.Surface);
	Owner.CurrentStyle.FillBox(X, Y, Owner.CurrentStyle.Px(3), H, class'CDTheme'.default.Accent);

	TextX = X + Owner.CurrentStyle.Px(12);
	Row = HelpRow();
	if (Row == INDEX_NONE)
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftVCenter(HelpPlaceholderText, TextX, Y + H * 0.5, FontScalar);
		return;
	}

	HelpTitle = Rows[Row].OptionName;
	Text = Rows[Row].Help;
	if (Text == "")
	{
		Text = AcceptsText @ Rows[Row].Hint;
	}

	// Title on the first line, the explanation after it.
	Key = HelpTitle $ "|" $ string(int(W));
	if (HelpLinesKey != Key)
	{
		HelpLinesKey = Key;
		WrapHelp(Text, W - Owner.CurrentStyle.Px(24), FontScalar);
	}

	LineY = Y + Owner.CurrentStyle.Px(4) + YL * 0.5;
	Canvas.DrawColor = class'CDTheme'.default.Accent;
	DrawTextShadowHLeftVCenter(HelpTitle, TextX, LineY, FontScalar);

	MaxLines = Max(1, int((H - Owner.CurrentStyle.Px(8)) / YL) - 1);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	for (i = 0; i < HelpLines.Length && i < MaxLines; i++)
	{
		LineY += YL;
		DrawTextShadowHLeftVCenter((i == MaxLines - 1 && i < HelpLines.Length - 1) ? HelpLines[i] $ "..." : HelpLines[i], TextX, LineY, FontScalar);
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Editing
 * ------------------------------------------------------------------------------------------------ */

function SelectedSettingRow(KFGUI_ListItem Item, int Row, bool bRight, bool bDblClick)
{
	if (Row < 0 || Row >= Rows.Length)
	{
		return;
	}

	SelectedRow = Row;
	FillEditor(Row);
}

protected function FillEditor(int i)
{
	local array<string> Choices;
	local int c;

	ValueEdit.SetText((Rows[i].Pending != "") ? Rows[i].Pending : Rows[i].Staged, true, true);

	Choices = GetChoices(Rows[i].Hint);
	ValueChoices.Values = Choices;
	ValueChoices.SelectedIndex = 0;
	for (c = 0; c < Choices.Length; c++)
	{
		if (Choices[c] ~= ValueEdit.GetText())
		{
			ValueChoices.SelectedIndex = c;
			break;
		}
	}
	ValueChoices.bVisible = Choices.Length > 0;

	// A true/false setting gets a checkbox, a setting with a range a slider
	bFillingEditor = true;
	ValueCheck.bVisible = Choices.Length == 2 && (Choices[0] ~= "true" || Choices[0] ~= "false") && (Choices[1] ~= "true" || Choices[1] ~= "false");
	if (ValueCheck.bVisible)
	{
		ValueCheck.bChecked = ValueEdit.GetText() ~= "true";
		ValueChoices.bVisible = false;
	}
	ValueSlider.bVisible = !ValueCheck.bVisible && ParseRange(Rows[i].Hint);
	if (ValueSlider.bVisible)
	{
		ValueChoices.bVisible = false;
		ValueSlider.SetValue(Round((float(ValueEdit.GetText()) - SliderMin) / SliderStep));
		ValueSlider.UpdateListVis();
	}
	bFillingEditor = false;
}

/* "<float 0.5-2.0>" or "<int 1-5>" in a hint: the slider's range */
protected function bool ParseRange(string Hint)
{
	local array<string> Tokens, MinMax;
	local int i, p;
	local string S;
	local float Lo, Hi;

	ParseStringIntoArray(Hint, Tokens, "|", true);
	for (i = 0; i < Tokens.Length; i++)
	{
		S = Tokens[i];
		if (Left(S, 7) ~= "<float " || Left(S, 5) ~= "<int ")
		{
			bSliderInt = Left(S, 5) ~= "<int ";
			p = InStr(S, " ");
			S = Repl(Mid(S, p + 1), ">", "");
			ParseStringIntoArray(S, MinMax, "-", true);
			if (MinMax.Length != 2)
			{
				continue;
			}
			Lo = float(MinMax[0]);
			Hi = float(MinMax[1]);
			if (Hi <= Lo)
			{
				continue;
			}
			SliderMin = Lo;
			SliderStep = bSliderInt ? 1.f : 0.05f;
			ValueSlider.MinValue = 0;
			ValueSlider.MaxValue = Round((Hi - Lo) / SliderStep);
			return true;
		}
	}
	return false;
}

function CheckChanged(KFGUI_CheckBox Sender)
{
	if (bFillingEditor)
	{
		return;
	}
	ValueEdit.SetText(Sender.bChecked ? "true" : "false", true, true);
	QueueSelected();
}

function SliderChanged(KFGUI_Slider Sender, int Value)
{
	local float V;
	local string S;

	if (bFillingEditor || !Sender.bVisible)
	{
		return;
	}
	V = SliderMin + float(Value) * SliderStep;
	if (bSliderInt)
	{
		S = string(Round(V));
	}
	else
	{
		// two decimals, without trailing zeros (1.25, 1.5, 2)
		S = string(Round(V * 100.f));
		while (Len(S) < 3)
		{
			S = "0" $ S;
		}
		S = Left(S, Len(S) - 2) $ "." $ Right(S, 2);
		if (Right(S, 1) == "0")
		{
			S = Left(S, Len(S) - 1);
		}
		if (Right(S, 1) == "0")
		{
			S = Left(S, Len(S) - 2);
		}
	}
	ValueEdit.SetText(S, true, true);
	QueueSelected();
}

// Picks the literal values out of a chat hint such as "true|false" or
// "volter|patriarch|...|all".  Placeholders ("int", "<func>", "1~4",
// "name_of_spawn_cycle") are skipped; those are typed into the edit box.
protected function array<string> GetChoices(string Hint)
{
	local array<string> Tokens, Choices;
	local int i;

	ParseStringIntoArray(Hint, Tokens, "|", true);
	for (i = 0; i < Tokens.Length; i++)
	{
		if (InStr(Tokens[i], "<") != INDEX_NONE || InStr(Tokens[i], ";") != INDEX_NONE
			|| InStr(Tokens[i], " ") != INDEX_NONE || InStr(Tokens[i], "~") != INDEX_NONE
			|| InStr(Tokens[i], "_") != INDEX_NONE || Tokens[i] ~= "int" || Tokens[i] ~= "float")
		{
			continue;
		}
		Choices.AddItem(Tokens[i]);
	}
	return Choices;
}

function ChoiceChanged(KFGUI_ComboBox Sender)
{
	if (Sender.SelectedIndex >= 0 && Sender.SelectedIndex < Sender.Values.Length)
	{
		ValueEdit.SetText(Sender.Values[Sender.SelectedIndex], true, true);
		QueueSelected();
	}
}

function ValueEntered(KFGUI_EditBox Sender, string S)
{
	QueueSelected();
}

// Queues the edit box value for the selected setting.  Nothing is sent until
// Apply is pressed.
protected function QueueSelected()
{
	local string Value;

	if (SelectedRow == INDEX_NONE || SelectedRow >= Rows.Length)
	{
		return;
	}

	Value = Locs(ValueEdit.GetText());
	if (Value == "" || InStr(Value, " ") != INDEX_NONE)
	{
		StatusText = InvalidValueText;
		return;
	}

	Rows[SelectedRow].Pending = (Value ~= Rows[SelectedRow].Staged) ? "" : Value;
	StatusText = "";
	RebuildList();
}

/* Queues the selected setting's default value (#22) */
protected function QueueDefault()
{
	if (SelectedRow == INDEX_NONE || SelectedRow >= Rows.Length)
	{
		return;
	}
	if (Rows[SelectedRow].DefaultValue == "")
	{
		StatusText = NoDefaultText;
		return;
	}
	ValueEdit.SetText(Rows[SelectedRow].DefaultValue);
	Rows[SelectedRow].Pending = (Rows[SelectedRow].DefaultValue ~= Rows[SelectedRow].Staged) ? "" : Rows[SelectedRow].DefaultValue;
	StatusText = "";
	RebuildList();
}

protected function int CountPending()
{
	local int i, n;

	for (i = 0; i < Rows.Length; i++)
	{
		if (Rows[i].Pending != "")
		{
			n++;
		}
	}
	return n;
}

protected function ApplyPending()
{
	local string Lines;
	local int i;

	for (i = 0; i < Rows.Length; i++)
	{
		if (Rows[i].Pending == "" || Rows[i].Command == "")
		{
			continue;
		}
		if (Lines != "")
		{
			Lines $= Chr(10);
		}
		Lines $= Rows[i].Command @ Rows[i].Pending;
		Rows[i].Pending = "";
	}

	if (Lines == "")
	{
		StatusText = NothingPendingText;
		return;
	}

	bWaitingForList = true;
	GetCDPC().GetRPCHandler().ApplyMatchSettings(Lines);
	StatusText = SentText;
	RebuildList();
}

protected function DiscardPending()
{
	local int i;

	for (i = 0; i < Rows.Length; i++)
	{
		Rows[i].Pending = "";
	}
	StatusText = "";
	RebuildList();
	if (SelectedRow != INDEX_NONE && SelectedRow < Rows.Length)
	{
		FillEditor(SelectedRow);
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Room profiles (#8)
 * ------------------------------------------------------------------------------------------------ */

function ReceiveProfileNames(string Names)
{
	local array<string> List;

	ParseStringIntoArray(Names, List, ",", true);
	ProfileChoices.Values = List;
	if (ProfileChoices.SelectedIndex >= List.Length)
	{
		ProfileChoices.SelectedIndex = 0;
	}
}

// Starts (or joins) a vote; the progress is announced in chat.
protected function VoteForSelectedProfile()
{
	if (ProfileChoices.SelectedIndex < 0 || ProfileChoices.SelectedIndex >= ProfileChoices.Values.Length)
	{
		return;
	}
	GetCDPC().GetRPCHandler().VoteForProfile(ProfileChoices.Values[ProfileChoices.SelectedIndex]);
	StatusText = VoteSentText;
}

/* ------------------------------------------------------------------------------------------------
 *	Settings code (#6)
 * ------------------------------------------------------------------------------------------------ */

// The server builds the code (it knows the defaults); the answer arrives in
// ReceiveSettingsCode and goes to the clipboard.
protected function CopySettingsCode()
{
	GetCDPC().GetRPCHandler().RequestSettingsCode();
}

function ReceiveSettingsCode(string Code)
{
	GetCDPC().CopyToClipboard(Code);
	// Long codes are cut in the status line only; the clipboard has all of it.
	StatusText = CopiedText @ ((Len(Code) > 60) ? (Left(Code, 60) $ "...") : Code);
}

// Reads a code from the clipboard into the "change" column.  Nothing is
// sent until Apply, so the player can look the changes over first.
protected function PasteSettingsCode()
{
	local array<string> Keys, Values;
	local int i, r, Bad, Queued;

	if (Rows.Length == 0)
	{
		return;
	}

	Bad = class'CD_SettingsCode'.static.Parse(GetCDPC().PasteFromClipboard(), Keys, Values);
	for (i = 0; i < Keys.Length; i++)
	{
		for (r = 0; r < Rows.Length; r++)
		{
			if (class'CD_SettingsCode'.static.KeyOfCommand(Rows[r].Command) == Keys[i])
			{
				break;
			}
		}
		if (r == Rows.Length)
		{
			Bad++;
			continue;
		}
		Rows[r].Pending = (Values[i] ~= Rows[r].Staged) ? "" : Values[i];
		Queued++;
	}

	if (Queued == 0)
	{
		StatusText = PasteEmptyText;
	}
	else
	{
		StatusText = Repl(PastedText, "%d", string(Queued));
		if (Bad > 0)
		{
			StatusText @= Repl(PasteSkippedText, "%d", string(Bad));
		}
	}
	RebuildList();
	if (SelectedRow != INDEX_NONE && SelectedRow < Rows.Length)
	{
		FillEditor(SelectedRow);
	}
}

function ButtonClicked(KFGUI_Button Sender)
{
	switch (Sender.ID)
	{
		case 'VoteButton':
			VoteForSelectedProfile();
			break;
		case 'CopyCodeButton':
			CopySettingsCode();
			break;
		case 'PasteCodeButton':
			PasteSettingsCode();
			break;
		case 'QueueButton':
			QueueSelected();
			break;
		case 'DefaultButton':
			QueueDefault();
			break;
		case 'ApplyButton':
			ApplyPending();
			break;
		case 'DiscardButton':
			DiscardPending();
			break;
		case 'ReloadButton':
			StatusText = "";
			RequestList();
			break;
		default:
			`cdlog("xUI_MatchSettingsMenu.ButtonClicked: unknown button " $ Sender.ID);
			break;
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Drawing
 * ------------------------------------------------------------------------------------------------ */

function DrawMenu()
{
	local float FontScalar, XL, YL, X, Y;
	local string S;
	local int Pending;

	Super.DrawMenu();

	QueueButton.ButtonText = QueueButtonText;
	ApplyButton.ButtonText = ApplyButtonText;
	DiscardButton.ButtonText = DiscardButtonText;
	ReloadButton.ButtonText = ReloadButtonText;
	DefaultButton.ButtonText = DefaultButtonText;
	CopyCodeButton.ButtonText = CopyCodeButtonText;
	CopyCodeButton.ToolTip = CopyCodeToolTip;
	PasteCodeButton.ButtonText = PasteCodeButtonText;
	PasteCodeButton.ToolTip = PasteCodeToolTip;
	PasteCodeButton.bDisabled = bWaitingForList || Rows.Length == 0;
	VoteButton.ButtonText = VoteButtonText;
	VoteButton.ToolTip = VoteToolTip;
	VoteButton.bDisabled = ProfileChoices.Values.Length == 0;
	ProfileChoices.bVisible = ProfileChoices.Values.Length > 0;

	Pending = CountPending();
	ApplyButton.bDisabled = Pending == 0;
	DiscardButton.bDisabled = Pending == 0;
	QueueButton.bDisabled = SelectedRow == INDEX_NONE;
	ValueEdit.bDisabled = SelectedRow == INDEX_NONE;
	if (SelectedRow == INDEX_NONE)
	{
		ValueChoices.bVisible = false;
	}

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);

	// Guide line above the list
	X = 0.025 * CompPos[2];
	Y = 0.045 * CompPos[3];
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftVCenter(bWaitingForList ? LoadingText : GuideText, X, Y, FontScalar);

	// What the setting under the mouse (or the selected one) does
	DrawHelpPanel(FontScalar, YL);

	// Selected setting and the values it accepts
	Y = 0.675 * CompPos[3];
	if (SelectedRow != INDEX_NONE && SelectedRow < Rows.Length)
	{
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		DrawTextShadowHLeftVCenter(Rows[SelectedRow].OptionName, X, Y, FontScalar);
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftVCenter(AcceptsText @ Rows[SelectedRow].Hint, X + 0.30 * CompPos[2], Y, FontScalar);
	}
	else
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftVCenter(NoSelectionText, X, Y, FontScalar);
	}

	// Label of the profile row
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftVCenter(ProfileLabelText, X, 0.80 * CompPos[3], FontScalar);

	// Recommended cycles (#25), right of the profile row
	if (GetCDPC().RecommendedCycles != "")
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		DrawTextShadowHLeftFit(RecommendedLabelText @ GetCDPC().RecommendedCycles, X + 0.55 * CompPos[2], 0.86 * CompPos[3], 0.42 * CompPos[2], FontScalar);
	}

	// Status line above the bottom buttons
	Y = 0.86 * CompPos[3];
	if (StatusText != "")
	{
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		S = StatusText;
	}
	else
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		S = (Pending > 0) ? Repl(PendingCountText, "%d", string(Pending)) : "";
	}
	if (S != "")
	{
		DrawTextShadowHLeftVCenter(S, X, Y, FontScalar);
	}
}

defaultproperties
{
	ID="MatchSettingsMenu"
	Version="0.1.0"
	SelectedRow=-1

	Begin Object Class=KFGUI_ColumnList Name=Settings
		XPosition=0.025
		YPosition=0.09
		XSize=0.95
		YSize=0.45
		ID="Settings"
		OnSelectedRow=SelectedSettingRow
		bCanSortColumn=false
		bOpaque=true
	End Object
	Components.Add(Settings)

	Begin Object Class=KFGUI_EditBox Name=ValueEditBox
		ID="ValueEdit"
		bDrawBackground=true
		bNoClearOnEnter=true
		FontColor=(R=232, G=235, B=239, A=255) // CDTheme.Text
		BackgroundColor=(R=10, G=12, B=16, A=220) // CDTheme.Sunken
		CursorColor=(R=245, G=166, B=35, A=255) // CDTheme.Accent
		MaxWidth=2048
		XPosition=0.025
		YPosition=0.725
		XSize=0.40
		YSize=0.05
		OnTextFinished=ValueEntered
	End Object
	Components.Add(ValueEditBox)

	Begin Object Class=KFGUI_CheckBox Name=ValueCheckBox
		ID="ValueCheck"
		XPosition=0.44
		YPosition=0.73
		YSize=0.04
		OnCheckChange=CheckChanged
	End Object
	Components.Add(ValueCheckBox)

	Begin Object Class=KFGUI_Slider Name=ValueSliderBar
		ID="ValueSlider"
		XPosition=0.44
		YPosition=0.735
		XSize=0.25
		YSize=0.05
		OnValueChanged=SliderChanged
	End Object
	Components.Add(ValueSliderBar)

	Begin Object Class=KFGUI_ComboBox Name=ValueChoiceBox
		ID="ValueChoices"
		XPosition=0.44
		YPosition=0.725
		XSize=0.25
		YSize=0.05
		OnComboChanged=ChoiceChanged
	End Object
	Components.Add(ValueChoiceBox)

	Begin Object Class=KFGUI_Button Name=QueueChange
		ID="QueueButton"
		XPosition=0.705
		YPosition=0.725
		XSize=0.13
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(QueueChange)

	Begin Object Class=KFGUI_ComboBox Name=ProfileChoiceBox
		ID="ProfileChoices"
		XPosition=0.20
		YPosition=0.79
		XSize=0.25
		YSize=0.05
	End Object
	Components.Add(ProfileChoiceBox)

	Begin Object Class=KFGUI_Button Name=VoteProfile
		ID="VoteButton"
		XPosition=0.465
		YPosition=0.79
		XSize=0.225
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(VoteProfile)

	Begin Object Class=KFGUI_Button Name=ApplyChanges
		ID="ApplyButton"
		XPosition=0.025
		YPosition=0.925
		XSize=0.14
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(ApplyChanges)

	Begin Object Class=KFGUI_Button Name=DiscardChanges
		ID="DiscardButton"
		XPosition=0.190
		YPosition=0.925
		XSize=0.14
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(DiscardChanges)

	Begin Object Class=KFGUI_Button Name=CopyCode
		ID="CopyCodeButton"
		XPosition=0.355
		YPosition=0.925
		XSize=0.19
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(CopyCode)

	Begin Object Class=KFGUI_Button Name=PasteCode
		ID="PasteCodeButton"
		XPosition=0.57
		YPosition=0.925
		XSize=0.19
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(PasteCode)

	Begin Object Class=KFGUI_Button Name=ReloadSettings
		ID="ReloadButton"
		XPosition=0.835
		YPosition=0.925
		XSize=0.14
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(ReloadSettings)

	Begin Object Class=KFGUI_Button Name=DefaultSetting
		ID="DefaultButton"
		XPosition=0.845
		YPosition=0.725
		XSize=0.13
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(DefaultSetting)
}
