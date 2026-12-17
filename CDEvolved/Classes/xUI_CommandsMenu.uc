//=============================================================================
// xUI_CommandsMenu
//=============================================================================
// Every chat command as a list to pick from: what it does, its parameters,
// the values they take, and a button that runs it.  A look-up's answer is
// shown in the page (only this player sees it) unless "Show everyone" is
// ticked; other commands answer in the chat as usual.  Nothing here needs
// typing, but the same line works in the chat and the command bar.
//=============================================================================

class xUI_CommandsMenu extends xUI_MenuBase;

var protected CD_CommandIndex Index;
var protected KFGUI_ComboBox CategoryBox, ChoiceBox;
var protected KFGUI_EditBox SearchEdit, ParamEdit;
var protected KFGUI_List CommandList;
var protected KFGUI_TextField DetailText, ReplyText;
var protected KFGUI_CheckBox ShareCheck;
var protected KFGUI_Button RunButton, BarButton;

var protected array<int> Shown;     // Index.Commands rows in the list
var protected int Picked;           // the command picked, or INDEX_NONE
var protected array<string> Choices;
var protected string StatusText;

var localized string CategoryNames[6];   // all, info, server, client, fun, settings
var localized string SearchLabel, ParamLabel, ChoiceLabel, ShareLabel, RunText, BarText;
var localized string NoParamsText, PickText, SentText, ChatText, AdminOnlyText, ReplyLabel;

const CATS = "|info|server|client|fun|settings|";

function InitMenu()
{
	local int i;

	Super.InitMenu();
	CategoryBox = KFGUI_ComboBox(FindComponentID('Category'));
	ChoiceBox = KFGUI_ComboBox(FindComponentID('Choices'));
	SearchEdit = KFGUI_EditBox(FindComponentID('Search'));
	ParamEdit = KFGUI_EditBox(FindComponentID('Params'));
	CommandList = KFGUI_List(FindComponentID('Commands'));
	DetailText = KFGUI_TextField(FindComponentID('Detail'));
	ReplyText = KFGUI_TextField(FindComponentID('Reply'));
	ShareCheck = KFGUI_CheckBox(FindComponentID('Share'));
	RunButton = KFGUI_Button(FindComponentID('Run'));
	BarButton = KFGUI_Button(FindComponentID('Bar'));

	CategoryBox.Values.Length = 0;
	for (i = 0; i < 6; i++)
	{
		CategoryBox.Values.AddItem(CategoryNames[i]);
	}
	CategoryBox.SelectedIndex = 0;
	CategoryBox.OnComboChanged = FilterChanged;
	ChoiceBox.OnComboChanged = ChoicePicked;
	SearchEdit.OnChange = SearchChanged;
	ParamEdit.OnChange = ParamsChanged;
	ParamEdit.OnTextFinished = ParamsFinished;
	CommandList.OnDrawItem = DrawCommand;
	CommandList.OnClickedItem = CommandClicked;
	CommandList.OnDblClickedItem = CommandDoubleClicked;
	RunButton.ButtonText = RunText;
	BarButton.ButtonText = BarText;
	Picked = INDEX_NONE;
}

function ShowMenu()
{
	Super.ShowMenu();
	Index = GetCDPC().GetCommandIndex();
	GetCDPC().GetRPCHandler().RequestMatchSettings();
	Refilter();
}

/* ---- the list ---- */

function FilterChanged(KFGUI_ComboBox Sender)
{
	Refilter();
}

function SearchChanged(KFGUI_EditBox Sender)
{
	Refilter();
}

protected function Refilter()
{
	local array<int> Found;
	local string Cat;
	local int i, Keep;

	Cat = "";
	if (CategoryBox.SelectedIndex > 0)
	{
		Cat = Mid(CATS, 1);
		for (i = 1; i < CategoryBox.SelectedIndex; i++)
		{
			Cat = Mid(Cat, InStr(Cat, "|") + 1);
		}
		Cat = Left(Cat, InStr(Cat, "|"));
	}
	Index.FindMatches(class'CD_ChatText'.static.NormalizeChat(SearchEdit.GetText()), Found);
	if (SearchEdit.GetText() == "")
	{
		// no search: the catalog's order
		Found.Length = 0;
		for (i = 0; i < Index.Commands.Length; i++)
		{
			Found.AddItem(i);
		}
	}
	Shown.Length = 0;
	Keep = INDEX_NONE;
	for (i = 0; i < Found.Length; i++)
	{
		if (Cat == "" || Index.Commands[Found[i]].Cat == Cat)
		{
			if (Found[i] == Picked)
			{
				Keep = Shown.Length;
			}
			Shown.AddItem(Found[i]);
		}
	}
	CommandList.ChangeListSize(Shown.Length);
	if (Keep == INDEX_NONE)
	{
		Pick(Shown.Length > 0 ? Shown[0] : INDEX_NONE);
	}
}

function DrawCommand(Canvas C, int Row, float YOffset, float Height, float Width, bool bFocus)
{
	local float FS, XL, YL, NameW, X;
	local int Cmd;
	local string S;

	Cmd = Shown[Row];
	if (Cmd == Picked)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.AccentSoft);
		Owner.CurrentStyle.FillBox(0, YOffset, Owner.CurrentStyle.Px(3), Height, class'CDTheme'.default.Accent);
	}
	else if (bFocus)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.Hover);
	}
	C.Font = Owner.CurrentStyle.PickFont(FS);
	FS *= 0.9;
	C.TextSize("Ag", XL, YL, FS, FS);
	X = YL * 0.5;
	NameW = Width * 0.36;
	S = (Index.Commands[Cmd].Cat == "settings") ? Index.Commands[Cmd].Summary : Index.BestName(Cmd, "");
	C.DrawColor = (Cmd == Picked) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text;
	C.SetPos(X, YOffset + (Height - YL) * 0.5);
	C.DrawText(Clip(C, S, NameW - X - YL * 0.3, FS), false, FS, FS);
	S = (Index.Commands[Cmd].Cat == "settings") ? Index.BestName(Cmd, "") : Index.Commands[Cmd].Summary;
	if (Index.Commands[Cmd].Auth > 0)
	{
		S = "[" $ AdminOnlyText $ "] " $ S;
	}
	C.DrawColor = class'CDTheme'.default.TextMuted;
	C.SetPos(NameW, YOffset + (Height - YL) * 0.5);
	C.DrawText(Clip(C, S, Width - NameW - X, FS), false, FS, FS);
}

protected function string Clip(Canvas C, string S, float W, float FS)
{
	local float XL, YL;
	local int n;

	C.TextSize(S, XL, YL, FS, FS);
	if (XL <= W)
	{
		return S;
	}
	n = Len(S);
	while (n > 0)
	{
		n--;
		C.TextSize(Left(S, n) $ "...", XL, YL, FS, FS);
		if (XL <= W)
		{
			break;
		}
	}
	return Left(S, n) $ "...";
}

function CommandClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	if (Row >= 0 && Row < Shown.Length)
	{
		Pick(Shown[Row]);
	}
}

function CommandDoubleClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	if (Row >= 0 && Row < Shown.Length)
	{
		Pick(Shown[Row]);
		Run();
	}
}

/* ---- the picked command ---- */

protected function Pick(int Cmd)
{
	local string S, Cur, Staged;

	if (Cmd != Picked)
	{
		ParamEdit.SetText("", true, true);
		StatusText = "";
	}
	Picked = Cmd;
	if (Cmd == INDEX_NONE)
	{
		DetailText.SetText(PickText);
		UpdateChoices();
		return;
	}
	// "!cdinfo [full|basic]   / !cdi", then what it does
	S = "#{F5A623}" $ Index.BestName(Cmd, "") $ "#{DEF}";
	S @= Signature(Cmd);
	if (Index.Commands[Cmd].Names.Length > 1)
	{
		S $= "   #{8A9099}(" $ Aliases(Cmd) $ ")#{DEF}";
	}
	S $= "<LINEBREAK>";
	if (Index.Commands[Cmd].Cat == "settings")
	{
		S $= Index.Commands[Cmd].Summary;
		if (GetCDPC().SettingValue(Index.Commands[Cmd].Option, Cur, Staged))
		{
			S $= "   #{F5A623}" $ class'xUI_CommandBar'.default.CurrentText @ Cur;
			if (Staged != "" && Staged != Cur)
			{
				S $= "   " $ class'xUI_CommandBar'.default.NextWaveText @ Staged;
			}
			S $= "#{DEF}";
		}
		S $= "<LINEBREAK>";
	}
	S $= Index.Commands[Cmd].Details != "" ? Index.Commands[Cmd].Details : Index.Commands[Cmd].Summary;
	DetailText.SetText(Repl(S, "\n", "<LINEBREAK>"));
	UpdateChoices();
}

protected function string Signature(int Cmd)
{
	local string S;
	local int i;

	for (i = 0; i < Index.Commands[Cmd].Params.Length; i++)
	{
		S $= (i > 0 ? " " : "") $ "[" $ Index.Commands[Cmd].Params[i] $ "]";
	}
	return S;
}

protected function string Aliases(int Cmd)
{
	local string Best, S;
	local int i;

	Best = Index.BestName(Cmd, "");
	for (i = 0; i < Index.Commands[Cmd].Names.Length; i++)
	{
		if (Index.Commands[Cmd].Names[i] != Best)
		{
			S $= (S == "" ? "" : ", ") $ Index.Commands[Cmd].Names[i];
		}
	}
	return S;
}

function ParamsChanged(KFGUI_EditBox Sender)
{
	UpdateChoices();
}

function ParamsFinished(KFGUI_EditBox Sender, string S)
{
	Run();
}

// The parameter being typed (the last one, or the next after a space)
protected function int CurrentParam(out array<string> Toks)
{
	local string T;

	T = class'CD_ChatText'.static.NormalizeChat(ParamEdit.GetText());
	ParseStringIntoArray(T, Toks, " ", true);
	return (T == "" || Right(T, 1) == " ") ? Toks.Length : Toks.Length - 1;
}

// The choice box offers the values of the parameter being typed.
protected function UpdateChoices()
{
	local array<string> Toks;
	local GameReplicationInfo GRI;
	local string Hint, N;
	local int i;

	Choices.Length = 0;
	if (Picked != INDEX_NONE)
	{
		Hint = Index.HintOf(Picked, CurrentParam(Toks));
		if (Locs(Hint) == "player")
		{
			GRI = GetCDPC().WorldInfo.GRI;
			for (i = 0; GRI != None && i < GRI.PRIArray.Length; i++)
			{
				N = GRI.PRIArray[i].PlayerName;
				if (InStr(N, " ") != INDEX_NONE)
				{
					N = Left(N, InStr(N, " "));
				}
				if (N != "" && Choices.Find(N) == INDEX_NONE)
				{
					Choices.AddItem(N);
				}
			}
		}
		else if (Hint != "")
		{
			class'CD_CommandIndex'.static.ChoicesOf(Hint, Choices);
		}
	}
	ChoiceBox.Values = Choices;
	ChoiceBox.SelectedIndex = -1;
	ChoiceBox.bVisible = Choices.Length > 0;
	ParamEdit.bDisabled = Picked == INDEX_NONE || Index.HintOf(Picked, 0) == "";
	ShareCheck.bDisabled = Picked == INDEX_NONE || !Index.CanShare(Picked, 1) && !Index.CanShare(Picked, 0);
	RunButton.bDisabled = Picked == INDEX_NONE;
	BarButton.bDisabled = Picked == INDEX_NONE;
}

// A value from the choice box replaces the parameter being typed.
function ChoicePicked(KFGUI_ComboBox Sender)
{
	local array<string> Toks;
	local int Cur, i;
	local string T;

	if (Sender.SelectedIndex < 0 || Sender.SelectedIndex >= Choices.Length)
	{
		return;
	}
	Cur = CurrentParam(Toks);
	for (i = 0; i < Cur && i < Toks.Length; i++)
	{
		T $= Toks[i] $ " ";
	}
	T $= Choices[Sender.SelectedIndex];
	if (Index.HintOf(Picked, Cur + 1) != "")
	{
		T $= " ";
	}
	ParamEdit.SetText(T, true, true);
	UpdateChoices();
}

/* ---- running it ---- */

protected function string LineOf()
{
	local string T;

	T = class'CD_ChatText'.static.NormalizeChat(ParamEdit.GetText());
	while (Right(T, 1) == " ")
	{
		T = Left(T, Len(T) - 1);
	}
	return Index.BestName(Picked, "") $ (T != "" ? " " $ T : "");
}

protected function Run()
{
	local array<string> Toks;
	local string Line;

	if (Picked == INDEX_NONE)
	{
		return;
	}
	Line = LineOf();
	ParseStringIntoArray(Line, Toks, " ", true);
	if (ShareCheck.bChecked && !ShareCheck.bDisabled && Index.CanShare(Picked, Toks.Length - 1))
	{
		Line @= "all";
	}
	GetCDPC().RememberCommand(Line);
	StatusText = SentText @ Line;
	ReplyText.SetText("");
	GetCDPC().GetRPCHandler().RunCommandFromMenu(Line);
}

function ReceiveReply(string S)
{
	S = Repl(S, Chr(13), "");
	if (S == "")
	{
		S = ChatText;
	}
	ReplyText.SetText(Repl(S, "\n", "<LINEBREAK>"));
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;
	local string Line;

	switch (Sender.ID)
	{
		case 'Run':
			Run();
			break;
		case 'Bar':
			if (Picked != INDEX_NONE)
			{
				PC = GetCDPC();
				Line = LineOf();
				if (Index.HintOf(Picked, 0) != "" && ParamEdit.GetText() == "")
				{
					Line $= " ";
				}
				DoClose();
				PC.OpenCommandBar(Line);
			}
			break;
	}
}

/* ---- drawing ---- */

function DrawMenu()
{
	local float FS, XL, YL, X;

	Super.DrawMenu();
	DrawField(SearchEdit);
	DrawField(ParamEdit);
	Canvas.Font = Owner.CurrentStyle.PickFont(FS);
	Canvas.TextSize("Ag", XL, YL, FS, FS);
	X = 0.025 * CompPos[2];
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftVCenter(SearchLabel, 0.40 * CompPos[2], 0.075 * CompPos[3], FS);
	DrawTextShadowHLeftVCenter(ParamLabel, X, 0.705 * CompPos[3], FS);
	if (ChoiceBox.bVisible)
	{
		DrawTextShadowHLeftVCenter(ChoiceLabel, 0.47 * CompPos[2], 0.705 * CompPos[3], FS);
	}
	DrawTextShadowHLeftVCenter(ShareLabel, 0.055 * CompPos[2], 0.775 * CompPos[3], FS);
	Canvas.DrawColor = class'CDTheme'.default.Accent;
	DrawTextShadowHLeftVCenter(ReplyLabel, X, 0.825 * CompPos[3], FS * 0.9);
	if (StatusText != "")
	{
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		Canvas.TextSize(StatusText, XL, YL, FS * 0.9, FS * 0.9);
		DrawTextShadowHLeftVCenter(StatusText, 0.975 * CompPos[2] - XL, 0.825 * CompPos[3], FS * 0.9);
	}
	Owner.CurrentStyle.FillBox(X, 0.81 * CompPos[3], 0.95 * CompPos[2], Owner.CurrentStyle.Px(1), class'CDTheme'.default.Border);
}

// the box behind an edit field (KFGUI_EditBox draws only its text)
protected function DrawField(KFGUI_EditBox B)
{
	local float X, Y, W, H;

	X = B.XPosition * CompPos[2];
	Y = B.YPosition * CompPos[3];
	W = B.XSize * CompPos[2];
	H = B.YSize * CompPos[3];
	Owner.CurrentStyle.FillBox(X, Y, W, H, class'CDTheme'.default.Sunken);
	Owner.CurrentStyle.OutlineBox(X, Y, W, H, B.bDisabled ? class'CDTheme'.default.Border : class'CDTheme'.default.Accent);
}

defaultproperties
{
	ID="CommandsMenu"
	Version="0.1.0"

	Begin Object Class=KFGUI_ComboBox Name=CategoryComboBox
		ID="Category"
		XPosition=0.025
		YPosition=0.05
		XSize=0.20
		YSize=0.05
	End Object
	Components.Add(CategoryComboBox)

	Begin Object Class=KFGUI_EditBox Name=SearchEditBox
		ID="Search"
		XPosition=0.52
		YPosition=0.05
		XSize=0.455
		YSize=0.05
		MaxWidth=40
		bNoClearOnEnter=true
	End Object
	Components.Add(SearchEditBox)

	Begin Object Class=KFGUI_List Name=CommandListBox
		ID="Commands"
		XPosition=0.025
		YPosition=0.115
		XSize=0.95
		YSize=0.34
		ListItemsPerPage=11
		bClickable=true
	End Object
	Components.Add(CommandListBox)

	Begin Object Class=KFGUI_TextField Name=DetailTextBox
		ID="Detail"
		Text=""
		TextColor=(R=232, G=235, B=239, A=255)
		FontScale=0.90
		XPosition=0.025
		YPosition=0.47
		XSize=0.95
		YSize=0.205
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
		MaxHistory=256
	End Object
	Components.Add(DetailTextBox)

	Begin Object Class=KFGUI_EditBox Name=ParamEditBox
		ID="Params"
		XPosition=0.13
		YPosition=0.68
		XSize=0.32
		YSize=0.05
		MaxWidth=127
		bNoClearOnEnter=true
	End Object
	Components.Add(ParamEditBox)

	Begin Object Class=KFGUI_ComboBox Name=ChoiceComboBox
		ID="Choices"
		XPosition=0.57
		YPosition=0.68
		XSize=0.20
		YSize=0.05
	End Object
	Components.Add(ChoiceComboBox)

	Begin Object Class=KFGUI_CheckBox Name=ShareCheckBox
		ID="Share"
		XPosition=0.025
		YPosition=0.755
		YSize=0.04
	End Object
	Components.Add(ShareCheckBox)

	Begin Object Class=KFGUI_Button Name=RunButtonBox
		ID="Run"
		XPosition=0.62
		YPosition=0.75
		XSize=0.17
		YSize=0.05
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(RunButtonBox)

	Begin Object Class=KFGUI_Button Name=BarButtonBox
		ID="Bar"
		XPosition=0.805
		YPosition=0.75
		XSize=0.17
		YSize=0.05
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(BarButtonBox)

	Begin Object Class=KFGUI_TextField Name=ReplyTextBox
		ID="Reply"
		Text=""
		TextColor=(R=232, G=235, B=239, A=255)
		FontScale=0.85
		XPosition=0.025
		YPosition=0.845
		XSize=0.95
		YSize=0.14
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
		MaxHistory=512
		bUseOutlineText=true
	End Object
	Components.Add(ReplyTextBox)
}
