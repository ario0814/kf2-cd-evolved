//=============================================================================
// xUI_GuideMenu
//=============================================================================
// The beginner's guide inside the game: its sections on the left, the text of
// the one picked on the right.  The text is the web guide's (page/guide,
// generated into CD_GuideText by page/guide/build-game.js), in the language
// picked on the welcome screen, else the game's.  Opens from the welcome
// screen, !cdh and !cdguide; the web guide stays the full version (its
// button opens it when the server or the published pages have it).
//=============================================================================

class xUI_GuideMenu extends xUI_MenuBase;

var protected KFGUI_List SectionList;
var protected KFGUI_TextField BodyText;
var protected KFGUI_Button CommandsButton, WebButton;

var protected array<string> Ids, Heads, Bodies;
var protected int Picked;
var protected string LoadedLang, GuideTitle;

var localized string WebText;

function InitMenu()
{
	Super.InitMenu();
	SectionList = KFGUI_List(FindComponentID('Sections'));
	BodyText = KFGUI_TextField(FindComponentID('Body'));
	CommandsButton = KFGUI_Button(FindComponentID('Commands'));
	WebButton = KFGUI_Button(FindComponentID('Web'));
	SectionList.OnDrawItem = DrawSection;
	SectionList.OnClickedItem = SectionClicked;
	WebButton.ButtonText = WebText;
	Picked = 0;
}

function ShowMenu()
{
	Super.ShowMenu();
	Load(GuideLang());
	WebButton.bDisabled = !GetCDPC().HasWelcomeGuide();
	Pick(Clamp(Picked, 0, Max(Ids.Length - 1, 0)));
}

/* The CD_GuideText language: the welcome screen's choice, else the game's (INT when the guide lacks it) */
protected function string GuideLang()
{
	local string L;

	switch (GetCDPC().WelcomeLang)
	{
		case "ja":    return "JPN";
		case "zh-CN": return "CHN";
		case "zh-TW": return "CHT";
		case "ko":    return "KOR";
		case "ru":    return "RUS";
		case "pt-BR": return "PTB";
		case "fr":    return "FRA";
		case "it":    return "ITA";
		case "de":    return "DEU";
		case "es":    return "ESN";
		case "pl":    return "POL";
		case "en":    return "INT";
	}
	L = Caps(GetLanguage());
	switch (L)
	{
		case "JPN":
		case "CHN":
		case "CHT":
		case "KOR":
		case "RUS":
		case "PTB":
		case "FRA":
		case "ITA":
		case "DEU":
		case "ESN":
		case "POL":
			return L;
	}
	return "INT";
}

protected function Load(string Lang)
{
	local array<string> Keys, Vals;
	local string K, TitleText, CmdsText;
	local int i, j;

	if (Lang == LoadedLang && Ids.Length > 0)
	{
		return;
	}
	LoadedLang = Lang;
	ReadTexts(Lang, Keys, Vals);
	if (Keys.Length == 0 && Lang != "INT")
	{
		ReadTexts("INT", Keys, Vals);
	}
	Ids.Length = 0;
	Heads.Length = 0;
	Bodies.Length = 0;
	for (i = 0; i < class'CD_GuideText'.default.Sections.Length; i++)
	{
		K = class'CD_GuideText'.default.Sections[i];
		Ids.AddItem(K);
		j = Keys.Find(K $ ".h");
		Heads.AddItem(j != INDEX_NONE ? Vals[j] : K);
		j = Keys.Find(K $ ".b");
		Bodies.AddItem(j != INDEX_NONE ? Vals[j] : "");
	}
	j = Keys.Find("title");
	TitleText = (j != INDEX_NONE) ? Vals[j] : "CD Evolved";
	j = Keys.Find("cmds");
	CmdsText = (j != INDEX_NONE) ? Vals[j] : "Commands";
	GuideTitle = TitleText;
	CommandsButton.ButtonText = CmdsText;
	SectionList.ChangeListSize(Ids.Length);
}

/* The texts of one language: an empty K continues the text before */
protected static function ReadTexts(string Lang, out array<string> Keys, out array<string> Vals)
{
	local int i;
	local bool bMine;

	Keys.Length = 0;
	Vals.Length = 0;
	bMine = false;
	for (i = 0; i < class'CD_GuideText'.default.Entries.Length; i++)
	{
		if (class'CD_GuideText'.default.Entries[i].K != "")
		{
			bMine = (class'CD_GuideText'.default.Entries[i].L == Lang);
			if (bMine)
			{
				Keys.AddItem(class'CD_GuideText'.default.Entries[i].K);
				Vals.AddItem(class'CD_GuideText'.default.Entries[i].T);
			}
		}
		else if (bMine && Vals.Length > 0)
		{
			Vals[Vals.Length - 1] $= class'CD_GuideText'.default.Entries[i].T;
		}
	}
	for (i = 0; i < Vals.Length; i++)
	{
		Vals[i] = class'CD_ChatText'.static.Decode(Vals[i]);
	}
}

/* The window title is the guide's, not "Title vN" */
function DrawMenu()
{
	Super.DrawMenu();
	if (GuideTitle != "")
	{
		WindowTitle = GuideTitle;
	}
}

protected function Pick(int Row)
{
	Picked = Row;
	BodyText.SetText((Row >= 0 && Row < Bodies.Length) ? Bodies[Row] : "");
}

function SectionClicked(int Row, bool bRight, int MouseX, int MouseY)
{
	if (Row >= 0 && Row < Ids.Length)
	{
		Pick(Row);
	}
}

function DrawSection(Canvas C, int Row, float YOffset, float Height, float Width, bool bFocus)
{
	local float FS, XL, YL, Fit;

	if (Row == Picked)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.AccentSoft);
		Owner.CurrentStyle.FillBox(0, YOffset, Owner.CurrentStyle.Px(3), Height, class'CDTheme'.default.Accent);
	}
	else if (bFocus)
	{
		Owner.CurrentStyle.FillBox(0, YOffset, Width, Height, class'CDTheme'.default.Hover);
	}
	C.Font = Owner.CurrentStyle.PickFont(FS);
	FS *= 0.95;
	C.TextSize("Ag", XL, YL, FS, FS);
	C.DrawColor = (Row == Picked) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text;
	// a long title gets smaller first; only past that it is cut
	C.TextSize(Heads[Row], XL, Fit, FS, FS);
	Fit = (XL > Width - YL) ? FMax((Width - YL) / XL * 0.99, 0.7) : 1.f;
	C.SetPos(YL * 0.6, YOffset + (Height - YL * Fit) * 0.5);
	C.DrawText(Clip(C, Heads[Row], Width - YL, FS * Fit), false, FS * Fit, FS * Fit);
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

function ButtonClicked(KFGUI_Button Sender)
{
	switch (Sender.ID)
	{
		case 'Commands':
			GetCDPC().GetGUIController().OpenMenu(GetCDPC().CommandsMenuClass);
			break;
		case 'Web':
			GetCDPC().OpenWelcomeGuide("");
			break;
	}
}

defaultproperties
{
	ID="GuideMenu"
	Version="1.0.0"

	Begin Object Class=KFGUI_List Name=SectionListBox
		ID="Sections"
		XPosition=0.025
		YPosition=0.05
		XSize=0.27
		YSize=0.82
		ListItemsPerPage=12
		bClickable=true
	End Object
	Components.Add(SectionListBox)

	Begin Object Class=KFGUI_TextField Name=BodyTextBox
		ID="Body"
		Text=""
		TextColor=(R=232, G=235, B=239, A=255)
		FontScale=0.95
		XPosition=0.31
		YPosition=0.05
		XSize=0.665
		YSize=0.82
		LineSplitter="<LINEBREAK>"
		bShowScrollbar=true
		MaxHistory=512
	End Object
	Components.Add(BodyTextBox)

	Begin Object Class=KFGUI_Button Name=CommandsButtonBox
		ID="Commands"
		XPosition=0.31
		YPosition=0.895
		XSize=0.32
		YSize=0.055
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(CommandsButtonBox)

	Begin Object Class=KFGUI_Button Name=WebButtonBox
		ID="Web"
		XPosition=0.655
		YPosition=0.895
		XSize=0.32
		YSize=0.055
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(WebButtonBox)
}
