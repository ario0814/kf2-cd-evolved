//=============================================================================
// xUI_MatchSettingsMenu
//=============================================================================
// Match settings page (ROADMAP #22).  Lists every CD setting (CD_BasicSetting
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
};

var protected array<MatchSettingRow> Rows;
var protected array<MatchSettingRow> IncomingRows;
var protected int SelectedRow;
var protected string StatusText;
var protected bool bWaitingForList;

var protected KFGUI_ColumnList SettingsList;
var protected KFGUI_EditBox ValueEdit;
var protected KFGUI_ComboBox ValueChoices;
var protected KFGUI_Button QueueButton, ApplyButton, DiscardButton, ReloadButton, CopyCodeButton, PasteCodeButton;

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
	QueueButton = KFGUI_Button(FindComponentID('QueueButton'));
	ApplyButton = KFGUI_Button(FindComponentID('ApplyButton'));
	DiscardButton = KFGUI_Button(FindComponentID('DiscardButton'));
	ReloadButton = KFGUI_Button(FindComponentID('ReloadButton'));
	CopyCodeButton = KFGUI_Button(FindComponentID('CopyCodeButton'));
	PasteCodeButton = KFGUI_Button(FindComponentID('PasteCodeButton'));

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
function ReceiveSetting(int Index, int Total, string OptionName, string Command, string Current, string Staged, string Hint)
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
		case 'CopyCodeButton':
			CopySettingsCode();
			break;
		case 'PasteCodeButton':
			PasteSettingsCode();
			break;
		case 'QueueButton':
			QueueSelected();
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
	CopyCodeButton.ButtonText = CopyCodeButtonText;
	CopyCodeButton.ToolTip = CopyCodeToolTip;
	PasteCodeButton.ButtonText = PasteCodeButtonText;
	PasteCodeButton.ToolTip = PasteCodeToolTip;
	PasteCodeButton.bDisabled = bWaitingForList || Rows.Length == 0;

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
		YSize=0.56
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
		XSize=0.27
		YSize=0.05
		OnClickLeft=ButtonClicked
	End Object
	Components.Add(QueueChange)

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
}
