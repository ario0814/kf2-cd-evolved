//=============================================================================
// xUI_RecordsMenu
//=============================================================================
// This server's past matches and rankings, at any time: in the lobby, during
// a match and after it (!cdrecords, or "Records" in the menu's side bar and on
// the result screen).  The server sends one page at a time
// (CD_RPCHandler.RequestRecords); a click on a row shows more of it below.
// Without ShareStats the server sends no names or numbers of other players.
//=============================================================================

class xUI_RecordsMenu extends xUI_MenuBase;

// the pages, as CD_RPCHandler.RequestRecords knows them
const VIEW_MATCHES = 0;
const VIEW_MINE = 1;
const VIEW_FAST = 2;
const VIEW_HARD = 3;
const VIEW_OFF = 4;
const NUM_VIEWS = 5;
const PAGE_ROWS = 12;

var protected KFGUI_ComboBox ViewBox;
var protected KFGUI_List RowList;
var protected KFGUI_TextField DetailText;
var protected KFGUI_Button PrevButton, NextButton;

var protected int View, From, Total;
var protected bool bWaiting, bOff, bShared;
var protected float AskedAt;
var protected int Picked;
var protected array<string> Rows;       // as the server sent them, fields split by "|"
var protected string DetailHead;

var localized string ViewNames[5];
var localized string ColDate, ColMap, ColResult, ColCycle, ColSettings, ColTime, ColPlayers, ColScore, ColTeam, ColWhy;
var localized string PrevText, NextText, PageText, NoneText, PickText, WaitText;
var localized string AtClearText, AtEndText, JoinedText, LeftEarlyText, MoreText;
var localized string WonText, LostText, LeftText, OwnOnlyText, FileText, OffText;

function InitMenu()
{
	local int i;

	Super.InitMenu();
	ViewBox = KFGUI_ComboBox(FindComponentID('View'));
	RowList = KFGUI_List(FindComponentID('Rows'));
	DetailText = KFGUI_TextField(FindComponentID('Detail'));
	PrevButton = KFGUI_Button(FindComponentID('Prev'));
	NextButton = KFGUI_Button(FindComponentID('Next'));

	ViewBox.Values.Length = 0;
	for (i = 0; i < NUM_VIEWS; i++)
	{
		ViewBox.Values.AddItem(ViewNames[i]);
	}
	ViewBox.SelectedIndex = 0;
	ViewBox.OnComboChanged = ViewPicked;
	RowList.OnDrawItem = DrawRow;
	RowList.OnClickedItem = RowClicked;
	PrevButton.ButtonText = PrevText;
	NextButton.ButtonText = NextText;
}

function ShowMenu()
{
	Super.ShowMenu();
	Ask(View, 0);
}

/* ---- asking the server ---- */

protected function Ask(int NewView, int NewFrom)
{
	View = NewView;
	From = Max(NewFrom, 0);
	Rows.Length = 0;
	RowList.ChangeListSize(0);
	Picked = INDEX_NONE;
	DetailText.SetText("");
	bWaiting = true;
	AskedAt = GetCDPC().WorldInfo.RealTimeSeconds;
	GetCDPC().GetRPCHandler().RequestRecords(byte(View), From);
}

function ViewPicked(KFGUI_ComboBox Sender)
{
	Ask(Sender.SelectedIndex, 0);
}

function ButtonClicked(KFGUI_Button Sender)
{
	switch (Sender.ID)
	{
		case 'Prev':
			Ask(View, From - PAGE_ROWS);
			break;
		case 'Next':
			Ask(View, From + PAGE_ROWS);
			break;
	}
}

/* The head of a page; its rows follow, one by one */
function ReceivePage(int NewView, int NewFrom, int NewTotal, bool bFeatureOff, bool bShareStats)
{
	if (NewView != View || NewFrom != From)
	{
		return; // of a page left in the meantime
	}
	Total = NewTotal;
	bOff = bFeatureOff;
	bShared = bShareStats;
	bWaiting = false;
	Rows.Length = 0;
	RowList.ChangeListSize(0);
	DetailText.SetText(Total > 0 ? PickText : "");
}

function ReceiveRow(int RowView, int RowFrom, string Row)
{
	if (RowView != View || RowFrom != From || bWaiting)
	{
		return;
	}
	Rows.AddItem(Row);
	RowList.ChangeListSize(Rows.Length);
}

/* ---- the rows ---- */

/* Fields of a match: 0 number  1 time  2 map  3 cycle  4 W, L or A  5 wave  6 last wave  7 length  8 difficulty
   9 MM  10 WSF  11 seconds in waves  12 players in the server when it ended ("5+": at least, an old line)
   13 deaths  14 why it is not ranked  15 HP fakes  16 players in all, those who left before the end too
   Fields of a clear: 0 rank  1 time  2 map  3 cycle  4 MM  5 WSF  6 difficulty  7 length  8 CS  9 wave time
   10 score  11 team  12 why it is not ranked  13 players  14 HP fakes */
protected function bool IsMatches()
{
	return View == VIEW_MATCHES || View == VIEW_MINE;
}

protected function Cells(int Row, out array<string> C)
{
	local array<string> F;

	C.Length = 0;
	ParseStringIntoArray(Rows[Row], F, "|", false);
	if (IsMatches())
	{
		F.Length = 16;
		C.AddItem(ShortTime(F[1]));
		C.AddItem(MapName(F[2]));
		C.AddItem(ResultText(F));
		C.AddItem(F[3]);
		C.AddItem(SettingsText(F[8], F[7], F[9], F[10], "", F[15]));
		C.AddItem(class'CD_Leaderboard'.static.FormatTime(float(F[11])));
		C.AddItem(F[4] == "A" ? "-" : F[12]);
		return;
	}
	F.Length = 15;
	C.AddItem(View == VIEW_OFF ? ShortTime(F[1]) : F[0]);
	C.AddItem(F[9]);
	C.AddItem(View == VIEW_OFF ? WhyText(F[12]) : F[10]);
	C.AddItem(F[3]);
	C.AddItem(SettingsText(F[6], F[7], F[4], F[5], F[13], F[14]));
	C.AddItem(F[11]);
	C.AddItem(MapName(F[2]));
}

protected function Heads(out array<string> C)
{
	C.Length = 0;
	if (IsMatches())
	{
		C.AddItem(ColDate);
		C.AddItem(ColMap);
		C.AddItem(ColResult);
		C.AddItem(ColCycle);
		C.AddItem(ColSettings);
		C.AddItem(ColTime);
		C.AddItem(ColPlayers);
		return;
	}
	C.AddItem(View == VIEW_OFF ? ColDate : "#");
	C.AddItem(ColTime);
	C.AddItem(View == VIEW_OFF ? ColWhy : ColScore);
	C.AddItem(ColCycle);
	C.AddItem(ColSettings);
	C.AddItem(ColTeam);
	C.AddItem(ColMap);
}

/* Where a column starts, as a part of the list's width */
protected function float ColX(int Col)
{
	switch (Col)
	{
		case 0: return 0.f;
		case 1: return (IsMatches() || View == VIEW_OFF) ? 0.155 : 0.045;
		case 2: return IsMatches() ? 0.32 : (View == VIEW_OFF ? 0.235 : 0.125);
		case 3: return IsMatches() ? 0.45 : (View == VIEW_OFF ? 0.38 : 0.225);
		case 4: return IsMatches() ? 0.60 : (View == VIEW_OFF ? 0.51 : 0.385);
		case 5: return IsMatches() ? 0.845 : (View == VIEW_OFF ? 0.725 : 0.615);
		case 6: return IsMatches() ? 0.935 : 0.865;
	}
	return 1.f;
}

protected function DrawCells(Canvas C, const out array<string> S, float X, float Y, float Width, float FS, float Gap)
{
	local int i;

	for (i = 0; i < S.Length; i++)
	{
		C.SetPos(X + ColX(i) * Width + Gap, Y);
		C.DrawText(Clip(C, S[i], (ColX(i + 1) - ColX(i)) * Width - Gap * 1.5, FS), false, FS, FS);
	}
}

function DrawRow(Canvas C, int Row, float YOffset, float Height, float Width, bool bFocus)
{
	local array<string> S;
	local float FS, XL, YL;

	if (Row >= Rows.Length)
	{
		return;
	}
	if (Row == Picked)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.AccentSoft);
		Owner.CurrentStyle.FillBox(0, YOffset, Owner.CurrentStyle.Px(3), Height, class'CDTheme'.default.Accent);
	}
	else if (bFocus)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.Hover);
	}
	Cells(Row, S);
	C.Font = Owner.CurrentStyle.PickFont(FS);
	FS *= 0.8;
	C.TextSize("Ag", XL, YL, FS, FS);
	C.DrawColor = (Row == Picked) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text;
	DrawCells(C, S, 0, YOffset + (Height - YL) * 0.5, Width, FS, YL * 0.4);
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
	// start near the length that fits: a team of six is a long line
	n = Min(Len(S), int(Len(S) * W / XL) + 3);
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

/* "2026/12/16 - 00:50:35" -> "2026/12/16 00:50" */
protected function string ShortTime(string S)
{
	return Left(Repl(S, " - ", " "), 16);
}

protected function string MapName(string S)
{
	return class'CD_Object'.static.GetCustomMapName(class'KFCommon_LocalizedStrings'.static.GetFriendlyMapName(S));
}

protected function string ResultText(const out array<string> F)
{
	if (F[4] == "W")
	{
		return WonText;
	}
	return (F[4] == "A" ? LeftText : LostText) $ "  " $ F[5] $ "/" $ F[6];
}

/* "MM32 WSF12 4P HPF3  Hell on Earth Long": the MM first, so a narrow column never cuts it */
protected function string SettingsText(string Diff, string Length, string MM, string WSF, string NumPlayers, string HPF)
{
	local string S;

	S = "MM" $ MM $ " WSF" $ WSF $ (NumPlayers != "" ? " " $ NumPlayers $ "P" : "")
		$ (HPF != "" ? class'CD_Leaderboard'.static.HPMark(int(HPF)) : "") $ "  ";
	S $= (Diff == "" || int(Diff) < 0) ? "?" : ParseLocalizedPropertyPath("CDEvolved.CD_Leaderboard.Diff" $ int(Diff));
	return S $ " " $ ParseLocalizedPropertyPath("CDEvolved.CD_Leaderboard.Len" $ Clamp(int(Length), 0, 2));
}

protected function string WhyText(string Off)
{
	local array<string> R;
	local string S;
	local int i;

	ParseStringIntoArray(Off, R, ",", true);
	for (i = 0; i < R.Length; i++)
	{
		S $= (i > 0 ? ", " : "") $ ParseLocalizedPropertyPath("CDEvolved.CD_Leaderboard.Off_" $ R[i]);
	}
	return S;
}

/* ---- the picked row ---- */

function RowClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	local array<string> F;

	if (Row < 0 || Row >= Rows.Length)
	{
		return;
	}
	Picked = Row;
	ParseStringIntoArray(Rows[Row], F, "|", false);
	if (IsMatches())
	{
		F.Length = 17;
		DetailHead = Strong(ShortTime(F[1]) $ "  " $ MapName(F[2])) $ "  " $ ResultText(F) $ "  " $ PeopleText(F) $ "<LINEBREAK>"
			$ F[3] $ "  " $ SettingsText(F[8], F[7], F[9], F[10], "", F[15]) $ "  " $ class'xUI_MapVote'.default.DeathsString $ " " $ F[13];
		if (F[14] != "")
		{
			DetailHead $= "<LINEBREAK>" $ ParseLocalizedPropertyPath("CDEvolved.CD_Leaderboard.NotRankedText") $ " " $ WhyText(F[14]);
		}
		DetailText.SetText(DetailHead);
		GetCDPC().GetRPCHandler().RequestRecordPlayers(int(F[0]));
		return;
	}
	F.Length = 15;
	DetailHead = Strong(ShortTime(F[1]) $ "  " $ MapName(F[2])) $ "  " $ F[9] $ (F[10] != "" ? "  " $ ColScore $ " " $ F[10] : "") $ "<LINEBREAK>"
		$ F[3] $ "  " $ SettingsText(F[6], F[7], F[4], F[5], F[13], F[14]) $ " CS" $ F[8];
	if (F[11] != "")
	{
		DetailHead $= "<LINEBREAK>" $ F[11];
	}
	if (F[12] != "")
	{
		DetailHead $= "<LINEBREAK>" $ ParseLocalizedPropertyPath("CDEvolved.CD_Leaderboard.NotRankedText") $ " " $ WhyText(F[12]);
	}
	DetailText.SetText(DetailHead);
}

protected function string Strong(string S)
{
	return "#{F5A623}" $ S $ "#{DEF}";
}

protected function string Faint(string S)
{
	return "#{8A9099}" $ S $ "#{DEF}";
}

/* "6 at the clear (11 took part in all, some left early)": who was in the server when the match ended, and, when
   players left before that, how many played in all. A player who left and came back counts once. */
protected function string PeopleText(array<string> F)
{
	local string S;

	if (F[4] != "A")
	{
		S = Repl(F[4] == "W" ? AtClearText : AtEndText, "%1", F[12]);
		if (int(F[16]) <= int(F[12]))
		{
			return S;
		}
	}
	return int(F[16]) > 0 ? S $ (S != "" ? " (" : "") $ Repl(JoinedText, "%1", F[16]) $ (S != "" ? ")" : "") : S;
}

/* The players of the picked match, one per line, those there at the end first:
   "how,perk,kills,deaths,damage,taken,healed,large,shots,hits,headshots,name", how "L" for one who left before
   the end; a last line "#3" when three more did not fit */
function ReceivePlayers(int Match, string Lines)
{
	local array<string> L, F, P;
	local string S, PlayerName;
	local int i, k;

	if (Picked < 0 || Picked >= Rows.Length || !IsMatches())
	{
		return;
	}
	ParseStringIntoArray(Rows[Picked], F, "|", false);
	if (int(F[0]) != Match)
	{
		return;
	}
	S = DetailHead;
	ParseStringIntoArray(Lines, L, Chr(10), true);
	for (i = 0; i < L.Length; i++)
	{
		if (Left(L[i], 1) == "#")
		{
			S $= "<LINEBREAK>" $ Faint(Repl(MoreText, "%1", Mid(L[i], 1)));
			continue;
		}
		ParseStringIntoArray(L[i], P, ",", false);
		if (P.Length < 12)
		{
			continue;
		}
		PlayerName = P[11];
		for (k = 12; k < P.Length; k++)
		{
			PlayerName $= "," $ P[k]; // a comma in the name
		}
		S $= "<LINEBREAK>" $ Strong(PlayerName) $ (P[1] != "" ? " (" $ PerkText(P[1]) $ ")" : "")
			$ ((P[0] == "L" && F[4] != "A") ? "  " $ Faint(LeftEarlyText) : "") // "everyone left" says it for all
			$ "  " $ class'xUI_MapVote'.default.KillsString $ " " $ P[2]
			$ "  " $ class'xUI_MapVote'.default.LargeKillsString $ " " $ P[7]
			$ "  " $ class'xUI_MapVote'.default.DamageDealtString $ " " $ P[4]
			$ "  " $ class'xUI_MapVote'.default.DamageTakenString $ " " $ P[5]
			$ "  " $ class'xUI_MapVote'.default.HealsGivenString $ " " $ P[6]
			$ "  " $ class'xUI_MapVote'.default.HitAccuracyString $ " " $ Percent(P[9], P[8])
			$ "  " $ class'xUI_MapVote'.default.HSAccuracyString $ " " $ Percent(P[10], P[9])
			$ "  " $ class'xUI_MapVote'.default.DeathsString $ " " $ P[3];
	}
	if (!bShared)
	{
		S $= "<LINEBREAK>" $ OwnOnlyText;
	}
	DetailText.SetText(S $ "<LINEBREAK>#{8A9099}" $ FileText $ "#{DEF}");
}

protected function string Percent(string Part, string Whole)
{
	return int(Whole) > 0 ? Round(100.f * float(Part) / float(Whole)) $ "%" : "-";
}

protected function string PerkText(string Perk)
{
	local class<KFPerk> PerkClass;

	PerkClass = class<KFPerk>(DynamicLoadObject("KFGame.KFPerk_" $ Perk, class'Class', true));
	return PerkClass != None ? PerkClass.default.PerkName : Perk;
}

/* ---- drawing ---- */

function DrawMenu()
{
	local array<string> S;
	local float FS, XL, YL, X, W;
	local string Text;

	Super.DrawMenu();
	// an answer that never came (the player was travelling, or asked too fast): ask again
	if (bWaiting && GetCDPC().WorldInfo.RealTimeSeconds - AskedAt > 2.f)
	{
		Ask(View, From);
	}
	PrevButton.bDisabled = bWaiting || From <= 0;
	NextButton.bDisabled = bWaiting || From + PAGE_ROWS >= Total;

	Canvas.Font = Owner.CurrentStyle.PickFont(FS);
	FS *= 0.8;
	Canvas.TextSize("Ag", XL, YL, FS, FS);
	X = RowList.XPosition * CompPos[2];
	W = RowList.XSize * CompPos[2] - RowList.ScrollBar.CompPos[2];
	Heads(S);
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawCells(Canvas, S, X, 0.118 * CompPos[3], W, FS, YL * 0.4);
	Owner.CurrentStyle.FillBox(X, 0.152 * CompPos[3], RowList.XSize * CompPos[2], Owner.CurrentStyle.Px(1), class'CDTheme'.default.Border);

	Canvas.DrawColor = class'CDTheme'.default.TextMuted;	// FillBox leaves its own
	if (bWaiting)
	{
		Text = WaitText;
	}
	else if (bOff)
	{
		Text = OffText;
	}
	else if (Total == 0)
	{
		Text = NoneText;
	}
	if (Text != "")
	{
		DrawTextShadowHLeftVCenter(Text, X + YL * 0.4, 0.17 * CompPos[3], FS);
		return;
	}
	Text = Repl(Repl(Repl(PageText, "%1", From + 1), "%2", Min(From + PAGE_ROWS, Total)), "%3", Total);
	Canvas.TextSize(Text, XL, YL, FS, FS);
	DrawTextShadowHLeftVCenter(Text, 0.60 * CompPos[2] - XL, 0.063 * CompPos[3], FS);
}

defaultproperties
{
	ID="RecordsMenu"
	Version="0.1.0"
	Picked=-1

	Begin Object Class=KFGUI_ComboBox Name=ViewComboBox
		ID="View"
		XPosition=0.025
		YPosition=0.05
		XSize=0.36
		YSize=0.05
	End Object
	Components.Add(ViewComboBox)

	Begin Object Class=KFGUI_Button Name=PrevButtonBox
		ID="Prev"
		XPosition=0.625
		YPosition=0.05
		XSize=0.17
		YSize=0.05
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(PrevButtonBox)

	Begin Object Class=KFGUI_Button Name=NextButtonBox
		ID="Next"
		XPosition=0.805
		YPosition=0.05
		XSize=0.17
		YSize=0.05
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(NextButtonBox)

	Begin Object Class=KFGUI_List Name=RowListBox
		ID="Rows"
		XPosition=0.025
		YPosition=0.155
		XSize=0.95
		YSize=0.44
		ListItemsPerPage=12
		bClickable=true
	End Object
	Components.Add(RowListBox)

	Begin Object Class=KFGUI_TextField Name=DetailTextBox
		ID="Detail"
		Text=""
		TextColor=(R=232, G=235, B=239, A=255)
		FontScale=0.85
		XPosition=0.025
		YPosition=0.61
		XSize=0.95
		YSize=0.375
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
		MaxHistory=256
	End Object
	Components.Add(DetailTextBox)
}
