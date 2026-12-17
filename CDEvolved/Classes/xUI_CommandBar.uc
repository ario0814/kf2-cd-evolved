//=============================================================================
// xUI_CommandBar
//=============================================================================
// The command bar: a box at the top of the screen to type a chat command in.
// It suggests commands as you type (Tab completes), shows the parameters of
// the command like a spreadsheet shows a function's (the one being typed is
// highlighted) and the values a parameter can take.  Enter sends the line
// to the chat, where the server runs it; Shift+Enter shows a look-up to
// everyone.  Opens with the / key (CD_PlayerController.CommandBarKey), "!"
// alone in chat, !cdbar, or the Commands page.
//=============================================================================

class xUI_CommandBar extends KFGUI_Page;

var protected KFGUI_EditBox Edit;
var protected KFGUI_List List;
var protected CD_CommandIndex Index;

// A row under the box: a command, a value for the parameter, or a recent line
struct BarRow
{
	var byte Kind;     // 0 command, 1 value, 2 recent line
	var int Cmd;       // Index.Commands index (Kind 0)
	var string Text;   // the value or the line (Kind 1, 2)
};
var protected array<BarRow> Rows;
var protected int Selected;
var protected int CurCmd;        // the command shown above the list, or INDEX_NONE
var protected int CurParam;      // the parameter being typed, -1 while typing the name
var protected int ParamCount;    // parameters typed
var protected string CurToken;   // what was typed of the name or the parameter
var protected string CurName;    // the command name as typed
var protected bool bShift, bEnterDown;
var protected float OpenTime, LastAsk;
var protected float PanelX, PanelY, PanelW, PanelH;

var localized string Placeholder, RecentTag, ValueTag, SettingTag, AdminTag, OnlyYouTag, EveryoneTag;
var localized string CurrentText, NextWaveText, TooManyText, NoMatchText, KeysText, ShareKeyText;

const MAX_ROWS = 8;

function InitMenu()
{
	Super.InitMenu();
	Edit = KFGUI_EditBox(FindComponentID('BarEdit'));
	List = KFGUI_List(FindComponentID('BarList'));
	Edit.OnChange = TextChanged;
	Edit.bForceShowCaret = true;
	List.OnDrawItem = DrawRow;
	List.OnClickedItem = RowClicked;
	List.OnDblClickedItem = RowDoubleClicked;
	CurCmd = INDEX_NONE;
}

function ShowMenu()
{
	local CD_PlayerController PC;

	Super.ShowMenu();
	PC = CD_PlayerController(GetPlayer());
	OpenTime = PC.WorldInfo.RealTimeSeconds;
	Index = PC.GetCommandIndex();
	bShift = false;
	bEnterDown = false;
	// the settings' values, for the line under a setting (at most every 5 s)
	if (LastAsk == 0.f || OpenTime - LastAsk > 5.f)
	{
		LastAsk = OpenTime;
		PC.GetRPCHandler().RequestMatchSettings();
	}
	SetInput("!");
	SetTimer(0.02, false, 'TakeFocus');
}

function TakeFocus()
{
	Owner.GrabInputFocus(Self, true);
}

function SetInput(string S)
{
	Edit.SetText(S, true, true);
	Selected = 0;
	Refresh();
}

function TextChanged(KFGUI_EditBox Sender)
{
	Selected = 0;
	Refresh();
}

/* ---- what the box shows ---- */

protected function Refresh()
{
	local string T;
	local array<string> Toks, Choices;
	local array<int> Found;
	local bool bTrailing;
	local int i;

	Rows.Length = 0;
	T = class'CD_ChatText'.static.NormalizeChat(Edit.GetText());
	bTrailing = Right(T, 1) == " ";
	ParseStringIntoArray(T, Toks, " ", true);
	CurCmd = INDEX_NONE;
	CurParam = -1;
	ParamCount = 0;
	CurToken = "";
	CurName = (Toks.Length > 0) ? Toks[0] : "";

	if (Toks.Length == 0 || (Toks.Length == 1 && !bTrailing) || Index.FindByName(Toks[0]) == INDEX_NONE)
	{
		// typing the name: the lines used last, then the commands that fit
		CurToken = (Toks.Length > 0) ? Toks[0] : "";
		if (CurToken == "" || CurToken == "!")
		{
			AddRecent();
		}
		Index.FindMatches(CurToken, Found);
		for (i = 0; i < Found.Length; i++)
		{
			AddRow(0, Found[i], "");
		}
	}
	else
	{
		CurCmd = Index.FindByName(Toks[0]);
		ParamCount = Toks.Length - 1;
		CurParam = bTrailing ? Toks.Length - 1 : Toks.Length - 2;
		CurToken = bTrailing ? "" : Toks[Toks.Length - 1];
		// the values of this parameter that start with what was typed
		ChoicesFor(CurCmd, CurParam, Choices);
		for (i = 0; i < Choices.Length; i++)
		{
			if (CurToken == "" || Left(Locs(Choices[i]), Len(CurToken)) == Locs(CurToken))
			{
				AddRow(1, CurCmd, Choices[i]);
			}
		}
	}
	List.ChangeListSize(Rows.Length);
	Selected = Clamp(Selected, 0, Max(Rows.Length - 1, 0));
	ShowSelected();
}

protected function AddRow(byte Kind, int Cmd, string Text)
{
	local BarRow R;

	R.Kind = Kind;
	R.Cmd = Cmd;
	R.Text = Text;
	Rows.AddItem(R);
}

protected function AddRecent()
{
	local CD_PlayerController PC;
	local int i;

	PC = CD_PlayerController(GetPlayer());
	for (i = 0; i < PC.RecentCommands.Length && i < 5; i++)
	{
		AddRow(2, Index.FindByName(Left(PC.RecentCommands[i], InStr(PC.RecentCommands[i] $ " ", " "))), PC.RecentCommands[i]);
	}
}

protected function ChoicesFor(int Cmd, int Param, out array<string> Choices)
{
	local string Hint;
	local GameReplicationInfo GRI;
	local string N;
	local int i;

	Choices.Length = 0;
	Hint = Index.HintOf(Cmd, Param);
	if (Hint == "")
	{
		return;
	}
	if (Locs(Hint) == "player")
	{
		GRI = GetPlayer().WorldInfo.GRI;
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
		return;
	}
	class'CD_CommandIndex'.static.ChoicesOf(Hint, Choices);
}

// the row the arrows are on stays in view
protected function ShowSelected()
{
	if (List.ScrollBar == None || Rows.Length == 0)
	{
		return;
	}
	if (Selected < List.ScrollBar.CurrentScroll)
	{
		List.ScrollBar.SetValue(Selected);
	}
	else if (Selected >= List.ScrollBar.CurrentScroll + List.ListItemsPerPage)
	{
		List.ScrollBar.SetValue(Selected - List.ListItemsPerPage + 1);
	}
}

/* ---- keys ---- */

function bool NotifyInputKey(int ControllerId, name Key, EInputEvent Event, float AmountDepressed, bool bGamepad)
{
	switch (Key)
	{
		case 'LeftShift':
		case 'RightShift':
			bShift = (Event != IE_Released);
			return true;
		case 'MouseScrollUp':
		case 'MouseScrollDown':
			return false;   // the list under the mouse scrolls
		case 'Escape':
			if (Event == IE_Pressed)
			{
				DoClose();
			}
			return true;
		case 'Up':
		case 'Down':
			if (Event == IE_Pressed || Event == IE_Repeat)
			{
				Move(Key == 'Up' ? -1 : 1);
			}
			return true;
		case 'Tab':
			if (Event == IE_Pressed)
			{
				Complete();
			}
			return true;
		case 'Enter':
			// a release with no press here is the Enter that sent "!" in chat
			if (Event == IE_Pressed)
			{
				bEnterDown = true;
			}
			else if (Event == IE_Released && bEnterDown)
			{
				bEnterDown = false;
				Submit(bShift);
			}
			return true;
	}
	return Edit.NotifyInputKey(ControllerId, Key, Event, AmountDepressed, bGamepad);
}

function bool NotifyInputChar(int Key, string Unicode)
{
	local string S;

	S = (Unicode != "") ? Unicode : Chr(Key);
	if (Asc(S) < 32)
	{
		return true;
	}
	// the / key that opened the bar also types its character
	if (S == "/" && Edit.GetText() == "!" && GetPlayer().WorldInfo.RealTimeSeconds - OpenTime < 0.4)
	{
		return true;
	}
	return Edit.NotifyInputChar(Key, Unicode);
}

protected function Move(int Delta)
{
	if (Rows.Length == 0)
	{
		return;
	}
	Selected = (Selected + Delta + Rows.Length) % Rows.Length;
	ShowSelected();
}

// Tab: the chosen row goes into the box.
protected function Complete()
{
	local string T, Before;
	local int p;

	if (Rows.Length == 0)
	{
		return;
	}
	switch (Rows[Selected].Kind)
	{
		case 0:
			T = Index.BestName(Rows[Selected].Cmd, CurToken);
			if (Index.Commands[Rows[Selected].Cmd].Params.Length > 0)
			{
				T $= " ";
			}
			break;
		case 1:
			T = class'CD_ChatText'.static.NormalizeChat(Edit.GetText());
			// replace what was typed of the parameter
			p = InStr(T, " ", true);
			Before = (CurToken == "") ? T : Left(T, p + 1);
			T = Before $ Rows[Selected].Text $ " ";
			break;
		case 2:
			T = Rows[Selected].Text;
			break;
	}
	Edit.SetText(T, true, true);
	Selected = 0;
	Refresh();
}

// Enter: send the line to the chat (the server runs it), with "all" to show
// a look-up to everyone.
protected function Submit(bool bShare)
{
	local CD_PlayerController PC;
	local array<string> Toks;
	local string T;
	local int Cmd;

	T = class'CD_ChatText'.static.NormalizeChat(Edit.GetText());
	while (Right(T, 1) == " ")
	{
		T = Left(T, Len(T) - 1);
	}
	ParseStringIntoArray(T, Toks, " ", true);
	Cmd = (Toks.Length > 0) ? Index.FindByName(Toks[0]) : INDEX_NONE;
	if (Cmd == INDEX_NONE)
	{
		// not a command yet: take the chosen row first
		if (Rows.Length == 0)
		{
			return;
		}
		Complete();
		T = class'CD_ChatText'.static.NormalizeChat(Edit.GetText());
		if (Right(T, 1) == " ")
		{
			return;   // it takes parameters: type them
		}
		ParseStringIntoArray(T, Toks, " ", true);
		Cmd = Index.FindByName(Toks[0]);
		if (Cmd == INDEX_NONE)
		{
			return;
		}
	}
	if (Left(T, 1) != "!")
	{
		T = "!" $ T;
	}
	if (bShare && Index.CanShare(Cmd, Toks.Length - 1))
	{
		T @= "all";
	}
	PC = CD_PlayerController(GetPlayer());
	PC.RememberCommand(T);
	DoClose();
	PC.Say(T);
}

function RowClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	if (Row >= 0 && Row < Rows.Length)
	{
		Selected = Row;
		Complete();
	}
	TakeFocus();
}

function RowDoubleClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	if (Row >= 0 && Row < Rows.Length)
	{
		Selected = Row;
		Submit(false);
	}
}

function MouseClick(bool bRight)
{
	// a click outside the panel closes the bar
	if (Owner.MousePosition.X < PanelX || Owner.MousePosition.Y < PanelY ||
	    Owner.MousePosition.X > PanelX + PanelW || Owner.MousePosition.Y > PanelY + PanelH)
	{
		DoClose();
	}
}

/* ---- drawing ---- */

function DrawMenu()
{
	local float SW, SH, FS, XL, YL, Pad, X, Y, W, InputH, RowH, HintH, ListH, FootH;
	local array<string> Lines;
	local int Shown, i, Focus;
	local string S;

	SW = CompPos[2];
	SH = CompPos[3];
	Canvas.Font = Owner.CurrentStyle.PickFont(FS);
	Canvas.TextSize("Ag", XL, YL, FS, FS);

	PanelW = FClamp(SW * 0.5, FMin(YL * 34, SW * 0.92), SW * 0.92);
	PanelX = (SW - PanelW) * 0.5;
	PanelY = SH * 0.1;
	Pad = YL * 0.6;
	W = PanelW - Pad * 2;
	InputH = YL * 1.9;
	RowH = YL * 1.5;
	FootH = YL * 1.4;

	// the command to explain: the one typed, else the chosen row's
	Focus = CurCmd;
	if (Focus == INDEX_NONE && Rows.Length > 0 && Rows[Selected].Kind != 1)
	{
		Focus = Rows[Selected].Cmd;
	}
	HintH = 0;
	if (Focus != INDEX_NONE)
	{
		DescLines(Focus, W, FS * 0.9, Lines);
		HintH = YL * 1.5 + Lines.Length * YL * 0.95 + Pad * 0.5;
	}
	Shown = Min(Rows.Length, MAX_ROWS);
	ListH = (Shown > 0) ? Shown * RowH : YL * 1.4;
	PanelH = Pad + InputH + Pad * 0.6 + HintH + ListH + FootH + Pad * 0.4;

	// panel
	Owner.CurrentStyle.FillBox(PanelX, PanelY, PanelW, PanelH, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Backdrop, 245));
	Owner.CurrentStyle.OutlineBox(PanelX, PanelY, PanelW, PanelH, class'CDTheme'.default.Border);
	Owner.CurrentStyle.FillBox(PanelX, PanelY, PanelW, Owner.CurrentStyle.Px(2), class'CDTheme'.default.Accent);

	// input box
	X = PanelX + Pad;
	Y = PanelY + Pad;
	Owner.CurrentStyle.FillBox(X, Y, W, InputH, class'CDTheme'.default.Sunken);
	Owner.CurrentStyle.OutlineBox(X, Y, W, InputH, class'CDTheme'.default.Accent);
	DrawTextAt(">", X + YL * 0.45, Y + (InputH - YL) * 0.5, class'CDTheme'.default.Accent, FS);
	Place(Edit, X + YL * 1.2, Y, W - YL * 1.4, InputH);
	if (Edit.GetText() == "" || Edit.GetText() == "!")
	{
		Canvas.TextSize(Edit.GetText(), XL, YL, FS, FS);
		DrawTextAt(Placeholder, X + YL * 1.2 + Owner.CurrentStyle.ScreenScale(4.f) + XL + YL * 0.4, Y + (InputH - YL) * 0.5, class'CDTheme'.default.TextDisabled, FS);
		Canvas.TextSize("Ag", XL, YL, FS, FS);
	}
	Y += InputH + Pad * 0.6;

	// the command's parameters and what it does
	if (Focus != INDEX_NONE)
	{
		DrawSignature(Focus, X, Y, W, FS, YL);
		Y += YL * 1.5;
		for (i = 0; i < Lines.Length; i++)
		{
			DrawTextAt(Lines[i], X, Y, (i == Lines.Length - 1 && Index.Commands[Focus].Cat == "settings" && Left(Lines[i], Len(CurrentText)) == CurrentText)
				? class'CDTheme'.default.Accent : class'CDTheme'.default.TextMuted, FS * 0.9);
			Y += YL * 0.95;
		}
		Y += Pad * 0.5;
		Owner.CurrentStyle.FillBox(X, Y - Pad * 0.3, W, Owner.CurrentStyle.Px(1), class'CDTheme'.default.Border);
	}

	// the rows
	List.bVisible = Shown > 0;
	if (Shown > 0)
	{
		if (List.ListItemsPerPage != Shown)
		{
			List.ListItemsPerPage = Shown;
			List.UpdateListVis();
		}
		Place(List, X, Y, W, ListH);
	}
	else
	{
		DrawTextAt(NoMatchText, X + YL * 0.4, Y + YL * 0.2, class'CDTheme'.default.TextMuted, FS * 0.9);
	}
	Y += ListH;

	// the keys
	S = KeysText;
	if (Focus != INDEX_NONE && Index.CanShare(Focus, ParamCount))
	{
		S $= "   " $ ShareKeyText;
	}
	DrawTextAt(Fit(S, W, FS * 0.8), X, Y + (FootH - YL * 0.8) * 0.5, class'CDTheme'.default.TextMuted, FS * 0.8);
}

// "!cdinfo [full|basic|...]" with the parameter being typed in the accent
// colour, the ones typed in the text colour and the rest dimmed; then who
// sees the reply and whether it needs an admin.
protected function DrawSignature(int Cmd, float X, float Y, float W, float FS, float YL)
{
	local float XL, YL2, RightX;
	local string S, Tag;
	local int i, n, Cur;
	local bool bRest;
	local Color Col;

	RightX = X + W;
	// tags on the right
	if (Index.Commands[Cmd].Auth > 0)
	{
		RightX = DrawTag(AdminTag, RightX, Y, FS * 0.8, class'CDTheme'.default.Negative);
	}
	if (Index.Commands[Cmd].Cat == "settings")
	{
		RightX = DrawTag(SettingTag, RightX, Y, FS * 0.8, class'CDTheme'.default.TextMuted);
	}
	Tag = Index.IsPrivate(Cmd, ParamCount) ? OnlyYouTag : EveryoneTag;
	RightX = DrawTag(Tag, RightX, Y, FS * 0.8, Index.IsPrivate(Cmd, ParamCount) ? class'CDTheme'.default.TextMuted : class'CDTheme'.default.Accent);

	S = Index.BestName(Cmd, (CurCmd == Cmd) ? CurName : CurToken);
	DrawTextAt(S, X, Y, class'CDTheme'.default.Text, FS);
	Canvas.TextSize(S $ " ", XL, YL2, FS, FS);
	X += XL;

	n = Index.Commands[Cmd].Params.Length;
	Cur = (CurCmd == Cmd) ? CurParam : -1;
	if (n > 0 && Cur >= n && Right(Index.Commands[Cmd].Params[n - 1], 3) == "...")
	{
		Cur = n - 1;   // the reason takes the rest of the line
	}
	for (i = 0; i < n; i++)
	{
		S = "[" $ Index.Commands[Cmd].Params[i] $ "]";
		Canvas.TextSize(S, XL, YL2, FS, FS);
		if (X + XL > RightX - YL)
		{
			S = Fit(S, RightX - YL - X, FS);
			Canvas.TextSize(S, XL, YL2, FS, FS);
			bRest = true;
		}
		if (i == Cur)
		{
			Col = class'CDTheme'.default.Accent;
			Owner.CurrentStyle.FillBox(X, Y + YL * 1.05, XL, Owner.CurrentStyle.Px(2), Col);
		}
		else
		{
			Col = (Cur > i) ? class'CDTheme'.default.Text : class'CDTheme'.default.TextMuted;
		}
		DrawTextAt(S, X, Y, Col, FS);
		X += XL + YL * 0.4;
		if (bRest)
		{
			break;
		}
	}
	if (CurCmd == Cmd && Cur >= n && ParamCount > n)
	{
		DrawTextAt(TooManyText, X, Y, class'CDTheme'.default.Negative, FS * 0.85);
	}
}

// A small label right-aligned at Right; returns its left edge.
protected function float DrawTag(string S, float Right, float Y, float FS, Color Col)
{
	local float XL, YL, P;

	Canvas.TextSize(S, XL, YL, FS, FS);
	P = YL * 0.35;
	Right -= XL + P * 2;
	Owner.CurrentStyle.OutlineBox(Right, Y, XL + P * 2, YL * 1.15, Col);
	DrawTextAt(S, Right + P, Y + YL * 0.07, Col, FS);
	return Right - P;
}

// The text under the signature: the summary (a setting: its help), and for a
// setting its value now and from the next wave.
protected function DescLines(int Cmd, float W, float FS, out array<string> Lines)
{
	local CD_PlayerController PC;
	local string S, Cur, Staged;

	Lines.Length = 0;
	if (Index.Commands[Cmd].Cat == "settings")
	{
		S = Index.Commands[Cmd].Summary;
		if (Index.Commands[Cmd].Details != "")
		{
			S $= ": " $ Index.Commands[Cmd].Details;
		}
		Wrap(S, W, FS, 3, Lines);
		PC = CD_PlayerController(GetPlayer());
		if (PC.SettingValue(Index.Commands[Cmd].Option, Cur, Staged))
		{
			S = CurrentText @ Cur;
			if (Staged != "" && Staged != Cur)
			{
				S $= "   " $ NextWaveText @ Staged;
			}
			Lines.AddItem(S);
		}
	}
	else
	{
		Wrap(Index.Commands[Cmd].Summary, W, FS, 2, Lines);
	}
}

function DrawRow(Canvas C, int Row, float YOffset, float Height, float Width, bool bFocus)
{
	local float FS, XL, YL, X, TY, NameW;
	local string S, Tag;
	local BarRow R;

	R = Rows[Row];
	if (Row == Selected)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.AccentSoft);
		Owner.CurrentStyle.FillBox(0, YOffset, Owner.CurrentStyle.Px(3), Height, class'CDTheme'.default.Accent);
	}
	else if (bFocus)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.Hover);
	}
	C.Font = Owner.CurrentStyle.PickFont(FS);
	C.TextSize("Ag", XL, YL, FS, FS);
	X = YL * 0.6;
	TY = YOffset + (Height - YL) * 0.5;

	switch (R.Kind)
	{
		case 0:
			S = Index.BestName(R.Cmd, CurToken);
			NameW = Width * 0.34;
			DrawTextAt(Fit(S, NameW - YL * 0.4, FS), X, TY, (Row == Selected) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text, FS);
			Tag = (Index.Commands[R.Cmd].Auth > 0) ? AdminTag : "";
			S = Index.Commands[R.Cmd].Summary;
			DrawTextAt(Fit(S, Width - NameW - X - YL * (Tag != "" ? 4.0 : 0.6), FS * 0.9), X + NameW, TY + YL * 0.05, class'CDTheme'.default.TextMuted, FS * 0.9);
			if (Tag != "")
			{
				DrawTag(Tag, Width - YL * 0.4, TY + YL * 0.05, FS * 0.75, class'CDTheme'.default.Negative);
			}
			break;
		case 1:
			DrawTextAt(R.Text, X, TY, (Row == Selected) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text, FS);
			DrawTag(ValueTag, Width - YL * 0.4, TY + YL * 0.05, FS * 0.75, class'CDTheme'.default.TextMuted);
			break;
		case 2:
			DrawTextAt(Fit(R.Text, Width - X - YL * 4, FS), X, TY, (Row == Selected) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text, FS);
			DrawTag(RecentTag, Width - YL * 0.4, TY + YL * 0.05, FS * 0.75, class'CDTheme'.default.TextMuted);
			break;
	}
}

/* ---- text helpers ---- */

protected function DrawTextAt(string S, float X, float Y, Color Col, float FS)
{
	Canvas.DrawColor = Col;
	Canvas.SetPos(X, Y);
	Canvas.DrawText(S, false, FS, FS);
}

// The most characters of S that fit in W.
protected function int FitCount(string S, float W, float FS)
{
	local int Lo, Hi, Mid;
	local float XL, YL;

	Lo = 0;
	Hi = Len(S);
	while (Lo < Hi)
	{
		Mid = (Lo + Hi + 1) / 2;
		Canvas.TextSize(Left(S, Mid), XL, YL, FS, FS);
		if (XL <= W)
		{
			Lo = Mid;
		}
		else
		{
			Hi = Mid - 1;
		}
	}
	return Lo;
}

// S cut to W, with "..." when cut.
protected function string Fit(string S, float W, float FS)
{
	local float XL, YL;

	Canvas.TextSize(S, XL, YL, FS, FS);
	if (XL <= W)
	{
		return S;
	}
	Canvas.TextSize("...", XL, YL, FS, FS);
	return Left(S, FitCount(S, W - XL, FS)) $ "...";
}

// S in lines of W: at a space when a line has one (else anywhere, for
// Chinese and Japanese), at most MaxLines (the last one cut with "...").
protected function Wrap(string S, float W, float FS, int MaxLines, out array<string> Lines)
{
	local int n, Sp;

	while (S != "" && Lines.Length < MaxLines)
	{
		if (Lines.Length == MaxLines - 1)
		{
			Lines.AddItem(Fit(S, W, FS));
			return;
		}
		n = FitCount(S, W, FS);
		if (n >= Len(S))
		{
			Lines.AddItem(S);
			return;
		}
		Sp = InStr(Left(S, n), " ", true);
		if (Sp > n / 2)
		{
			n = Sp + 1;
		}
		n = Max(n, 1);
		Lines.AddItem(Left(S, n));
		S = Mid(S, n);
		while (Left(S, 1) == " ")
		{
			S = Mid(S, 1);
		}
	}
}

protected function Place(KFGUI_Base B, float X, float Y, float W, float H)
{
	B.XPosition = X / CompPos[2];
	B.YPosition = Y / CompPos[3];
	B.XSize = W / CompPos[2];
	B.YSize = H / CompPos[3];
}

defaultproperties
{
	ID="CommandBar"
	XPosition=0
	YPosition=0
	XSize=1
	YSize=1
	bNoBackground=true
	bAlwaysTop=true
	bOnlyThisFocus=true
	bUnique=true

	Begin Object Class=KFGUI_EditBox Name=BarEditBox
		ID="BarEdit"
		bDrawBackground=false
		FontColor=(R=232,G=235,B=239,A=255)
		CursorColor=(R=245,G=166,B=35,A=255)
		SelectedColor=(R=245,G=166,B=35,A=110)
		MaxWidth=127
		bNoClearOnEnter=true
	End Object
	Components.Add(BarEditBox)

	Begin Object Class=KFGUI_List Name=BarListBox
		ID="BarList"
		ListItemsPerPage=8
		bClickable=true
		bDrawBackground=false
	End Object
	Components.Add(BarListBox)
}
