//=============================================================================
// xUI_Welcome
// The welcome screen after joining (sent by CD_Welcome): a picture with the
// server's name, the main settings, the server's message, buttons to the
// newcomer guide and the chat command list (web pages of CD_GuideWeb, opened in
// the Steam overlay), a quick start, a language choice (English by default,
// texts from the [xUI_Welcome] section of every language, baked into
// CD_WebText by tools/Make-WebText.ps1) and "don't show again on this server".
// The picture changes with each join (CD_Welcome.ImageOrder; chosen by
// CD_PlayerController.PickWelcomePicture, KF2's own popup gets the same one).
// For the "banner" turn, while the picture downloads, or without one, it draws
// its own moving waveform.
// The server can give a title and message for each language, sections with a
// heading (rules, news) under the message, up to six link buttons and blocks to
// leave out (CD_Welcome).  The left column scrolls with the mouse wheel when it
// holds more than fits.
//=============================================================================
class xUI_Welcome extends KFGUI_Page;

var protected KFGUI_Button LangButtons[12];
var protected KFGUI_Button GuideButton, CommandsButton, MenuButton, PlayButton, HideButton;
var protected KFGUI_Button LinkButtons[6];
var protected array<string> LinkURLs;  // of the buttons shown, in order
var protected float ScrollY;          // the left column, scrolled by the mouse wheel
var protected float ScrollMax;
var protected float ScrollStep;
var protected float ClipTop, ClipBottom;  // while drawing the left column: rows outside are skipped (ClipBottom 0: no limit)
var protected KFGUI_Button CopyButton; // copies the guide's address, for a player's own browser or phone
var protected float CopiedTime;        // when it was copied: the button says so for a moment
var protected KFHTTPImageDownloader Downloader;
var protected Texture2D Picture;
var protected float PictureTime;
var protected bool bPictureAsked;
var protected float OpenTime;
var protected string TextLang;
var protected array<string> TextKeys, TextValues;

// line breaks of the texts DrawWrapped drew last
struct WrapEntry
{
	var string S;
	var float W, Sc;
	var int MaxLines;
	var Font F;
	var array<string> Lines;
};
var protected transient array<WrapEntry> WrapCache;

var const string LangCodes[12];
var const string LangFolders[12];
var const string LangNames[12];

function InitMenu()
{
	local int i;

	Super.InitMenu();
	for (i = 0; i < ArrayCount(LangButtons); i++)
	{
		LangButtons[i] = NewButton(name("Lang" $ i));
		LangButtons[i].ButtonText = class'CD_StatsWeb'.static.Decode(LangNames[i]);
		LangButtons[i].DrawOverride = DrawChip;
	}
	GuideButton = NewButton('Guide');
	GuideButton.DrawOverride = DrawPrimary;
	GuideButton.TextColor = class'CDTheme'.default.OnAccent;
	CommandsButton = NewButton('Commands');
	MenuButton = NewButton('Menu');
	for (i = 0; i < ArrayCount(LinkButtons); i++)
	{
		LinkButtons[i] = NewButton(name("Link" $ i));
		LinkButtons[i].bVisible = false;
	}
	CopyButton = NewButton('CopyURL');
	CopyButton.DrawOverride = DrawChip;
	PlayButton = NewButton('Play');
	PlayButton.DrawOverride = DrawPrimary;
	PlayButton.TextColor = class'CDTheme'.default.OnAccent;
	HideButton = NewButton('Hide');
	HideButton.ButtonText = "";
	HideButton.DrawOverride = DrawToggle;
}

protected function KFGUI_Button NewButton(name ButtonID)
{
	local KFGUI_Button B;

	B = new(Self) class'KFGUI_Button';
	B.ID = ButtonID;
	B.OnClickLeft = ButtonClicked;
	AddComponent(B);
	return B;
}

function ShowMenu()
{
	local CD_PlayerController PC;

	Super.ShowMenu();
	OpenTime = GetPlayer().WorldInfo.RealTimeSeconds;
	PC = CD_PlayerController(GetPlayer());
	if (PC != None && !bPictureAsked && PC.WelcomePicture != "" && !(PC.WelcomePicture ~= "banner"))
	{
		bPictureAsked = true;
		Downloader = new(Self) class'KFHTTPImageDownloader';
		Downloader.DownloadImageFromURL(PC.ResolveServerURL(PC.WelcomePicture), PictureDone);
	}
}

function PictureDone(bool bWasSuccessful)
{
	if (bWasSuccessful && Downloader != None && Downloader.TheTexture != None
		&& Downloader.TheTexture.SizeX > 0 && Downloader.TheTexture.SizeY > 0)
	{
		Picture = Downloader.TheTexture;
		PictureTime = GetPlayer().WorldInfo.RealTimeSeconds;
	}
	Downloader = None;
}

/* A picture cropped to fill the box, slowly zooming out over Dur seconds */
protected function DrawPicture(Texture2D Tex, float X, float Y, float W, float H, float Age, float Dur, float A)
{
	local float TexA, HeroA, UL, VL, U0, V0, Z;

	if (Tex == None || A <= 0.f)
	{
		return;
	}
	TexA = float(Tex.SizeX) / float(Tex.SizeY);
	HeroA = W / H;
	if (TexA > HeroA)
	{
		VL = Tex.SizeY;
		UL = VL * HeroA;
	}
	else
	{
		UL = Tex.SizeX;
		VL = UL / HeroA;
	}
	Z = 1.07 - 0.07 * FMin(Age / Dur, 1.f);
	UL /= Z;
	VL /= Z;
	U0 = (Tex.SizeX - UL) * 0.5;
	V0 = (Tex.SizeY - VL) * 0.4;
	Canvas.SetPos(X, Y);
	Canvas.DrawColor = MakeColor(255, 255, 255, byte(255 * FClamp(A, 0.f, 1.f)));
	Canvas.DrawTile(Tex, W, H, U0, V0, UL, VL);
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;
	local int i;

	PC = CD_PlayerController(GetPlayer());
	if (PC == None)
	{
		return;
	}
	for (i = 0; i < ArrayCount(LangButtons); i++)
	{
		if (Sender == LangButtons[i])
		{
			PC.WelcomeLang = LangCodes[i];
			PC.SaveConfig();
			ScrollY = 0;
			return;
		}
	}
	for (i = 0; i < ArrayCount(LinkButtons); i++)
	{
		if (Sender == LinkButtons[i])
		{
			if (i < LinkURLs.Length && LinkURLs[i] != "")
				PC.OnlineSub.OpenURL(LinkURLs[i]);
			return;
		}
	}
	switch (Sender.ID)
	{
		case 'Guide':
			// the guide inside the game (its web version: the URL chip, or its own button)
			DoClose();
			PC.OpenGuideMenu();
			break;
		case 'Commands':
			DoClose();
			PC.GetGUIController().OpenMenu(PC.CommandsMenuClass);
			break;
		case 'Menu':
			DoClose();
			PC.ClientOption();
			break;
		case 'CopyURL':
			PC.CopyToClipboard(PC.WelcomeGuideURL(""));
			CopiedTime = PC.WorldInfo.RealTimeSeconds;
			break;
		case 'Hide':
			PC.SetWelcomeHidden(!PC.IsWelcomeHidden());
			break;
		case 'Play':
			DoClose();
			break;
	}
}

/* ---------------------------------------------------------------------------
   Texts in the chosen language
   --------------------------------------------------------------------------- */

/* One text of the [xUI_Welcome] section in a language of LangCodes (English when missing) */
static function string TextFor(string LangCode, string Key)
{
	local string Folder, L, Chosen, Eng;
	local int i, Into;
	local bool bChosen;

	Folder = "INT";
	for (i = 0; i < ArrayCount(default.LangCodes); i++)
	{
		if (default.LangCodes[i] ~= LangCode)
		{
			Folder = default.LangFolders[i];
		}
	}
	Key = "U." $ Key;
	for (i = 0; i < class'CD_WebText'.default.Entries.Length; i++)
	{
		if (class'CD_WebText'.default.Entries[i].K == "")
		{
			if (Into == 1)
				Eng $= class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
			else if (Into == 2)
				Chosen $= class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
			continue;
		}
		Into = 0;
		if (class'CD_WebText'.default.Entries[i].K != Key)
			continue;
		L = class'CD_WebText'.default.Entries[i].L;
		if (L == Folder)
		{
			Chosen = class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
			bChosen = true;
			Into = 2;
		}
		else if (L == "INT")
		{
			Eng = class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
			Into = 1;
		}
	}
	return bChosen ? Chosen : Eng;
}

protected function int LangIndex()
{
	local CD_PlayerController PC;
	local int i;

	PC = CD_PlayerController(GetPlayer());
	if (PC != None)
	{
		for (i = 0; i < ArrayCount(LangCodes); i++)
		{
			if (LangCodes[i] ~= PC.WelcomeLang)
				return i;
		}
	}
	return 0;
}

protected function LoadTexts()
{
	local string Folder, L, K;
	local int i, j, Last;

	Folder = LangFolders[LangIndex()];
	if (TextLang == Folder)
	{
		return;
	}
	TextLang = Folder;
	TextKeys.Length = 0;
	TextValues.Length = 0;
	Last = INDEX_NONE;
	for (i = 0; i < class'CD_WebText'.default.Entries.Length; i++)
	{
		K = class'CD_WebText'.default.Entries[i].K;
		if (K == "")
		{
			if (Last != INDEX_NONE)
				TextValues[Last] $= class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
			continue;
		}
		Last = INDEX_NONE;
		L = class'CD_WebText'.default.Entries[i].L;
		if (Left(K, 2) != "U." || (L != Folder && L != "INT"))
			continue;
		K = Mid(K, 2);
		j = TextKeys.Find(K);
		if (j == INDEX_NONE)
		{
			j = TextKeys.Length;
			TextKeys.AddItem(K);
			TextValues.AddItem("");
		}
		else if (L == "INT" && Folder != "INT")
		{
			continue;   // the chosen language is already there
		}
		TextValues[j] = class'CD_StatsWeb'.static.Decode(class'CD_WebText'.default.Entries[i].T);
		Last = j;
	}
}

protected function string U(string Key)
{
	local int i;

	i = TextKeys.Find(Key);
	return (i != INDEX_NONE) ? TextValues[i] : Key;
}

/* In a solo (offline) game: the "Solo" text of a key when there is one (no server to talk about) */
protected function string SU(string Key)
{
	local int i;

	if (IsSolo())
	{
		i = TextKeys.Find("Solo" $ Key);
		if (i != INDEX_NONE)
			return TextValues[i];
	}
	return U(Key);
}

protected function bool IsSolo()
{
	local PlayerController PC;

	PC = GetPlayer();
	return PC != None && PC.WorldInfo.NetMode == NM_Standalone;
}

/* ---------------------------------------------------------------------------
   Drawing
   --------------------------------------------------------------------------- */

protected function Color Fade(Color C, float A)
{
	C.A = byte(float(C.A) * A);
	return C;
}

protected function Place(KFGUI_Button B, float X, float Y, float W, float H)
{
	B.XPosition = X / CompPos[2];
	B.YPosition = Y / CompPos[3];
	B.XSize = W / CompPos[2];
	B.YSize = H / CompPos[3];
}

function DrawMenu()
{
	local CD_PlayerController PC;
	local float SW, SH, PW, PH, PX, PY, HH, A, T, Pad, FS, XL, YL, X, Y, W, LW, RX, RW, BarH, BH, CW, Sc, BS, BL;
	local float Y0, BodyB, H, TW, Gap, LX0, LX1, LBW;
	local int i, n;
	local string S, LangCode;
	local bool bPanel;

	PC = CD_PlayerController(GetPlayer());
	if (PC == None)
	{
		return;
	}
	LoadTexts();

	SW = CompPos[2];
	SH = CompPos[3];
	T = PC.WorldInfo.RealTimeSeconds - OpenTime;
	A = FClamp(T / 0.35, 0.f, 1.f);
	Canvas.Font = Owner.CurrentStyle.PickFont(FS);
	Canvas.TextSize("Ag", XL, YL, FS, FS);

	PW = FMin(SW * 0.74, SH * 1.5);
	PH = FMin(SH * 0.88, PW * 0.68);
	PX = (SW - PW) * 0.5;
	PY = (SH - PH) * 0.5 + (1.f - A) * SH * 0.02;
	Pad = PW * 0.022;
	HH = PW * 0.30;

	// dim the game behind
	Owner.CurrentStyle.FillBox(0, 0, SW, SH, MakeColor(4, 6, 9, byte(205 * A)));
	Owner.CurrentStyle.FillBox(PX, PY, PW, PH, Fade(class'CDTheme'.default.Backdrop, A));

	DrawHero(PC, PX, PY, PW, HH, T, A, FS, YL);

	// language chips in two rows, top right of the picture: as wide as the longest name
	CW = YL * 3.6;
	for (i = 0; i < ArrayCount(LangButtons); i++)
	{
		Canvas.TextSize(LangButtons[i].ButtonText, TW, H, FS, FS);
		CW = FMax(CW, TW + YL * 1.2);
	}
	for (i = 0; i < ArrayCount(LangButtons); i++)
	{
		Place(LangButtons[i], PX + PW - Pad - (i < 6 ? 6 - i : ArrayCount(LangButtons) - i) * (CW + Owner.CurrentStyle.Px(4)),
			PY + Pad * 0.8 + (i < 6 ? 0.f : YL * 1.35 + Owner.CurrentStyle.Px(4)), CW, YL * 1.35);
		LangButtons[i].bSelected = (i == LangIndex());
	}

	// body: overview, message and sections on the left (they scroll), newcomer panel on the right
	BarH = YL * 2.6;
	Y0 = PY + HH + Pad;
	BodyB = PY + PH - BarH - Pad;
	bPanel = PC.WelcomeShows("newcomer");
	LW = bPanel ? PW * 0.55 - Pad * 1.5 : PW - Pad * 2;
	X = PX + Pad;
	RX = X + LW + Pad;
	RW = PX + PW - Pad - RX;
	LangCode = LangCodes[LangIndex()];

	ScrollStep = YL * 3;
	ClipTop = Y0;
	ClipBottom = BodyB;
	Y = Y0 - ScrollY;
	if (PC.WelcomeShows("overview"))
	{
		Y = DrawSectionHead(SU("OverviewHead"), X, Y, LW, YL, FS, A);
		Y = DrawOverview(PC, X, Y, LW, YL, FS, A) + YL * 0.6;
	}
	S = PC.WelcomeTextFor(LangCode, true);
	if (S != "")
	{
		Y = DrawSectionHead(U("MotdHead"), X, Y, LW, YL, FS, A);
		Canvas.DrawColor = Fade(class'CDTheme'.default.Text, A);
		Y = DrawWrapped(S, X + Pad * 0.4, Y + YL * 0.2, LW - Pad * 0.8, FS, YL * 1.15, 0) + YL * 0.6;
	}
	// the server's sections: for every language, or for the chosen one
	for (i = 0; i < PC.WelcomeItems.Length; i++)
	{
		if (PC.WelcomeItems[i].Kind != 1 || !(PC.WelcomeItems[i].Lang == "" || PC.WelcomeItems[i].Lang ~= LangCode))
			continue;
		if (PC.WelcomeItems[i].A != "")
			Y = DrawSectionHead(PC.WelcomeItems[i].A, X, Y, LW, YL, FS, A);
		if (PC.WelcomeItems[i].B != "")
		{
			Canvas.DrawColor = Fade(class'CDTheme'.default.Text, A);
			Y = DrawWrapped(PC.WelcomeItems[i].B, X + Pad * 0.4, Y + YL * 0.2, LW - Pad * 0.8, FS, YL * 1.15, 0);
		}
		Y += YL * 0.6;
	}
	ClipBottom = 0;
	// how far the column scrolls, and a thin bar showing where it is
	ScrollMax = FMax(0.f, Y + ScrollY - BodyB);
	ScrollY = FClamp(ScrollY, 0.f, ScrollMax);
	if (ScrollMax > 0.f)
	{
		H = BodyB - Y0;
		Owner.CurrentStyle.FillBox(X + LW + Pad * 0.3, Y0, Owner.CurrentStyle.Px(2), H, Fade(class'CDTheme'.default.Surface, A));
		Owner.CurrentStyle.FillBox(X + LW + Pad * 0.3, Y0 + H * ScrollY / (ScrollMax + H), Owner.CurrentStyle.Px(2),
			H * H / (ScrollMax + H), Fade(class'CDTheme'.default.Accent, A));
	}

	// newcomer panel
	GuideButton.bVisible = bPanel;
	CommandsButton.bVisible = bPanel;
	MenuButton.bVisible = bPanel;
	CopyButton.bVisible = bPanel && PC.HasWelcomeGuide();
	if (bPanel)
	{
		Y = Y0;
		H_Panel(RX, Y, RW, BodyB - Y, A);
		Canvas.DrawColor = Fade(class'CDTheme'.default.Accent, A);
		Owner.CurrentStyle.DrawTextShadow(SU("NewHead"), RX + Pad, Y + YL * 0.6, 1, FS * 1.15);
		Canvas.DrawColor = Fade(class'CDTheme'.default.TextMuted, A);
		Y = DrawWrapped(SU("NewText"), RX + Pad, Y + YL * 2.1, RW - Pad * 2, FS * 0.92, YL * 1.05, 3);
		BH = YL * 2.2;
		Y += YL * 0.6;
		W = RW - Pad * 2;
		Place(GuideButton, RX + Pad, Y, W, BH);
		GuideButton.ButtonText = U("BtnGuide");
		GuideButton.bDisabled = false;
		Y += BH + Owner.CurrentStyle.Px(6);
		Place(CommandsButton, RX + Pad, Y, (W - Owner.CurrentStyle.Px(6)) * 0.5, BH * 0.8);
		CommandsButton.ButtonText = U("BtnCommands");
		CommandsButton.bDisabled = false;
		Place(MenuButton, RX + Pad + (W + Owner.CurrentStyle.Px(6)) * 0.5, Y, (W - Owner.CurrentStyle.Px(6)) * 0.5, BH * 0.8);
		MenuButton.ButtonText = U("BtnMenu");
		Y += BH * 0.8 + YL * 0.3;
		Canvas.DrawColor = Fade(class'CDTheme'.default.TextDisabled, A);
		S = (CopiedTime > 0 && PC.WorldInfo.RealTimeSeconds - CopiedTime < 2.5) ? U("Copied") : U("BtnCopyURL");
		Canvas.Font = Owner.CurrentStyle.PickFont(BS);   // the font the button draws its text with
		Canvas.TextSize(S, CW, BL, BS, BS);
		Place(CopyButton, RX + RW - Pad - CW * 1.25, Y - BL * 0.15, CW * 1.25, BL * 1.25);
		// the line about the web version ends before the "copy URL" chip
		Canvas.Font = Owner.CurrentStyle.PickFont(FS);
		Sc = FS * 0.8;
		Canvas.TextSize(U("WebNote"), TW, H, Sc, Sc);
		if (TW > W - CW * 1.25 - YL * 0.4)
		{
			Sc *= FMax((W - CW * 1.25 - YL * 0.4) / TW, 0.6);
		}
		Owner.CurrentStyle.DrawTextShadow(PC.HasWelcomeGuide() ? U("WebNote") : "", RX + Pad, Y, 1, Sc);
		CopyButton.ButtonText = S;
		Y += YL * 1.3;
		// as many quick start lines as fit in the panel
		n = int((BodyB - Y - YL * 1.6) / (YL * 1.45));
		if (n > 0 && PC.WelcomeShows("quick"))
		{
			Y = DrawSectionHead(U("QuickHead"), RX + Pad, Y, W, YL, FS, A);
			for (i = 1; i <= Min(n, 4); i++)
			{
				Y = DrawQuick(SU("Quick" $ i), RX + Pad, Y, W, YL, FS, A);
			}
		}
	}

	// bottom bar: "don't show again", the server's link buttons, Play
	Y = PY + PH - BarH;
	Owner.CurrentStyle.FillBox(PX, Y, PW, BarH, Fade(class'CDTheme'.default.Surface, A));
	Owner.CurrentStyle.FillBox(PX, Y, PW, Owner.CurrentStyle.Px(1), Fade(class'CDTheme'.default.Border, A));
	BH = BarH * 0.62;
	Canvas.Font = Owner.CurrentStyle.PickFont(BS);
	Canvas.TextSize(SU("DontShow"), XL, BL, BS * 0.9, BS * 0.9);
	TW = BH * 0.62 * 1.5 + XL + Pad;
	Place(PlayButton, PX + PW - Pad - PW * 0.16, Y + (BarH - BH) * 0.5, PW * 0.16, BH);
	PlayButton.ButtonText = U("BtnPlay");
	LinkURLs.Length = 0;
	n = 0;
	for (i = 0; i < PC.WelcomeItems.Length && n < ArrayCount(LinkButtons); i++)
	{
		if (PC.WelcomeItems[i].Kind == 2 && PC.WelcomeItems[i].B != "")
		{
			LinkButtons[n].ButtonText = PC.WelcomeItems[i].A != "" ? PC.WelcomeItems[i].A : "Link";
			LinkURLs.AddItem(PC.WelcomeItems[i].B);
			n++;
		}
	}
	if (n == 0 && PC.WelcomeLinkURL != "")
	{
		// from a server that sends no items
		LinkButtons[0].ButtonText = PC.WelcomeLinkName != "" ? PC.WelcomeLinkName : "Link";
		LinkURLs.AddItem(PC.WelcomeLinkURL);
		n = 1;
	}
	// without link buttons the bar is as it always was: a wide toggle and the !cdw note at 46%
	Place(HideButton, PX + Pad, Y + (BarH - BH) * 0.5, (n > 0) ? TW : PW * 0.42, BH);
	Gap = Owner.CurrentStyle.Px(6);
	LX0 = PX + Pad + TW + Pad;
	LX1 = PX + PW - Pad * 2 - PW * 0.16;
	LBW = (n > 0) ? FMin(PW * 0.14, (LX1 - LX0 - (n - 1) * Gap) / n) : 0.f;
	for (i = 0; i < ArrayCount(LinkButtons); i++)
	{
		LinkButtons[i].bVisible = i < n;
		if (i < n)
			Place(LinkButtons[i], LX1 - (n - i) * LBW - (n - 1 - i) * Gap, Y + (BarH - BH) * 0.5, LBW, BH);
	}
	if (n == 0)
	{
		Canvas.Font = Owner.CurrentStyle.PickFont(FS);
		Canvas.DrawColor = Fade(class'CDTheme'.default.TextDisabled, A);
		Canvas.TextSize(U("Reopen"), XL, BL, FS * 0.8, FS * 0.8);
		Owner.CurrentStyle.DrawTextShadow(U("Reopen"), PX + PW * 0.46, Y + (BarH - BL) * 0.5, 1, FS * 0.8);
	}

	// frame on top of everything
	Owner.CurrentStyle.OutlineBox(PX, PY, PW, PH, Fade(class'CDTheme'.default.Border, A));
}

function ScrollMouseWheel(bool bUp)
{
	ScrollY = FClamp(ScrollY + (bUp ? -ScrollStep : ScrollStep), 0.f, ScrollMax);
}

protected function H_Panel(float X, float Y, float W, float H, float A)
{
	Owner.CurrentStyle.FillBox(X, Y, W, H, Fade(class'CDTheme'.default.Surface, A));
	Owner.CurrentStyle.OutlineBox(X, Y, W, H, Fade(class'CDTheme'.default.Border, A));
	Owner.CurrentStyle.FillBox(X, Y, Owner.CurrentStyle.Px(3), H, Fade(class'CDTheme'.default.Accent, A));
}

/* The picture (cropped to fill, slowly zooming out) or a drawn banner, the
   name and the tag line */
protected function DrawHero(CD_PlayerController PC, float X, float Y, float W, float H, float T, float A, float FS, float YL)
{
	local float Sc, XL, TL, F, BarW, BarH, TNow, Fd;
	local int i, Steps;
	local string ServerTitle;

	TNow = PC.WorldInfo.RealTimeSeconds;
	Fd = Picture != None ? FClamp((TNow - PictureTime) / 1.2, 0.f, 1.f) : 0.f;
	if (Fd < 1.f)
	{
		// a drawn banner: dark surface with rising "wave" bars in amber
		Owner.CurrentStyle.FillBox(X, Y, W, H, Fade(class'CDTheme'.default.Surface, A));
		// 44 bars from 42% of the width to the frame's right edge (a small margin), never past it
		Sc = (W * 0.56) / 44.f;   // one bar and its gap
		BarW = Sc / 1.3;
		for (i = 0; i < 44; i++)
		{
			F = 0.5 + 0.5 * Sin(i * 0.9 + T * 0.8) * Cos(i * 0.37 - T * 0.5);
			BarH = H * (0.12 + 0.55 * F * (float(i) / 44.f));
			Owner.CurrentStyle.FillBox(X + W * 0.42 + i * Sc, Y + H - BarH, BarW, BarH,
				MakeColor(245, 166, 35, byte((18 + 40 * F) * A)));
		}
		// a light sweeping down
		F = (T % 5.f) / 5.f;
		Owner.CurrentStyle.FillBox(X, Y + H * F, W, Owner.CurrentStyle.Px(2), MakeColor(245, 166, 35, byte(40 * A * (1.f - F))));
	}
	// the picture fades in over the waveform when it has arrived
	DrawPicture(Picture, X, Y, W, H, TNow - PictureTime, 12.f, A * Fd);

	// shade at the bottom for the text
	Steps = 24;
	for (i = 0; i < Steps; i++)
	{
		F = float(i + 1) / float(Steps);
		Owner.CurrentStyle.FillBox(X, Y + H * (0.40 + 0.60 * float(i) / float(Steps)), W, H * 0.60 / float(Steps) + 1,
			MakeColor(16, 19, 24, byte(235 * F * F * A)));
	}
	// shade at the top for the chips
	Owner.CurrentStyle.FillBox(X, Y, W, H * 0.28, MakeColor(16, 19, 24, byte(90 * A)));

	// tag line and name
	Canvas.DrawColor = Fade(class'CDTheme'.default.Accent, A);
	Owner.CurrentStyle.DrawTextShadow("CD EVOLVED", X + W * 0.022, Y + W * 0.018, 1, FS * 0.95);
	ServerTitle = PC.WelcomeTextFor(LangCodes[LangIndex()], false);
	if (ServerTitle == "")
		ServerTitle = IsSolo() ? U("SoloTitle") : PC.WorldInfo.GRI.ServerName;
	Sc = FS * 2.1;
	Canvas.TextSize(ServerTitle, XL, TL, Sc, Sc);
	if (XL > W * 0.9)
	{
		Sc *= (W * 0.9) / XL;
		Canvas.TextSize(ServerTitle, XL, TL, Sc, Sc);
	}
	Canvas.DrawColor = Fade(class'CDTheme'.default.Text, A);
	Owner.CurrentStyle.DrawTextShadow(ServerTitle, X + W * 0.022, Y + H - TL - YL * 1.9, 2, Sc);
	Canvas.DrawColor = Fade(class'CDTheme'.default.TextMuted, A);
	Owner.CurrentStyle.DrawTextShadow(SU("Tagline"), X + W * 0.022, Y + H - YL * 1.65, 1, FS);
	// accent bar along the bottom edge, growing in
	Owner.CurrentStyle.FillBox(X, Y + H - Owner.CurrentStyle.Px(3), W * 0.22 * FMin(T / 0.6, 1.f), Owner.CurrentStyle.Px(3), Fade(class'CDTheme'.default.Accent, A));
}

/* Whether a row from Y, H high, is inside the scrolling column (always outside it) */
protected function bool Shown(float Y, float H)
{
	return ClipBottom <= 0 || (Y >= ClipTop - 1 && Y + H <= ClipBottom + 1);
}

protected function float DrawSectionHead(string Label, float X, float Y, float W, float YL, float FS, float A)
{
	if (!Shown(Y, YL * 1.1))
		return Y + YL * 1.45;
	Canvas.DrawColor = Fade(class'CDTheme'.default.Accent, A);
	Owner.CurrentStyle.DrawTextShadow(Caps(Label), X, Y, 1, FS * 0.85);
	Owner.CurrentStyle.FillBox(X, Y + YL * 1.05, W, Owner.CurrentStyle.Px(1), Fade(class'CDTheme'.default.Border, A));
	return Y + YL * 1.45;
}

protected function float DrawOverview(CD_PlayerController PC, float X, float Y, float W, float YL, float FS, float A)
{
	local CD_GameReplicationInfo GRI;
	local CDInfoForFrontend I;
	local int n, k;
	local string S;

	GRI = CD_GameReplicationInfo(PC.WorldInfo.GRI);
	if (GRI == None)
	{
		return Y;
	}
	I = GRI.CDInfoParams;
	Y = DrawRow(U("RowCycle"), I.SC, X, Y, W, YL, FS, A, true);
	if (GRI.CycleTier != "")
	{
		S = "Tier " $ GRI.CycleTier $ "  " $ GRI.CycleScore $ "  (" $ Repl(U("VsHoE"), "%r", GRI.CycleVsHoE) $ ")";
		Y = DrawRow(U("RowTier"), S, X, Y, W, YL, FS, A, true);
	}
	Y = DrawRow(U("RowMM"), I.MM, X, Y, W, YL, FS, A, true);
	Y = DrawRow(U("RowWSF"), I.WSF, X, Y, W, YL, FS, A, true);
	Y = DrawRow(U("RowSpawn"), I.CS $ " / " $ I.SP, X, Y, W, YL, FS, A, false);
	S = U("Diff" $ Clamp(GRI.GameDifficulty, 0, 3)) $ "  /  " $ U("Len" $ Clamp(GRI.GameLength, 0, 2));
	Y = DrawRow(U("RowMatch"), S, X, Y, W, YL, FS, A, false);
	Y = DrawRow(U("RowRules"), RulesText(GRI), X, Y, W, YL, FS, A, false);
	for (k = 0; k < GRI.PRIArray.Length; k++)
	{
		if (GRI.PRIArray[k] != None && !GRI.PRIArray[k].bBot && !GRI.PRIArray[k].bOnlySpectator)
			n++;
	}
	if (!IsSolo())
		Y = DrawRow(U("RowPlayers"), string(n) $ (GRI.MaxHumanCount > 0 ? " / " $ GRI.MaxHumanCount : ""), X, Y, W, YL, FS, A, false);
	return Y;
}

/* #61: family, template or difficulty mode, and whether the match counts: "Classic / Standard  (official ranking)" */
protected function string RulesText(CD_GameReplicationInfo GRI)
{
	local array<string> R;
	local string S, Fam, Why;
	local int i;

	Fam = (GRI.MatchFamily != "") ? GRI.MatchFamily : "classic";
	if (GRI.MatchTemplate != "")
		S = U("Fam_" $ Fam) $ " / " $ class'CD_Templates'.static.MatchName(GRI.MatchTemplate, GRI.MatchMix, GRI.MatchRuleset);
	else
		S = U("Fam_classic") $ " / " $ U(GRI.DiffInfo.Mode == 1 ? "Mode_adaptive" : (GRI.DiffInfo.Mode == 2 ? "Mode_progressive" : "Mode_standard"));
	if (GRI.RankOff != "")
	{
		ParseStringIntoArray(GRI.RankOff, R, ",", true);
		for (i = 0; i < R.Length; i++)
			Why $= (i > 0 ? ", " : "") $ U("OffR_" $ R[i]);
		return S $ "  (" $ Repl(U("RankOff"), "%r", Why) $ ")";
	}
	return S $ "  (" $ U(GRI.MatchTemplate != "" ? "RankLabs" : "RankOfficial") $ ")";
}

protected function float DrawRow(string Label, string Value, float X, float Y, float W, float YL, float FS, float A, bool bStrong)
{
	local float XL, TL, Sc, Room;

	if (!Shown(Y, YL * 1.25))
		return Y + YL * 1.4;
	Canvas.DrawColor = Fade(class'CDTheme'.default.TextMuted, A);
	Owner.CurrentStyle.DrawTextShadow(Label, X + W * 0.01, Y, 1, FS * 0.92);
	Canvas.TextSize(Label, XL, TL, FS * 0.92, FS * 0.92);
	Room = FMax(W * 0.5, W * 0.95 - XL);   // a long value may use all that the label leaves
	Sc = bStrong ? FS * 1.05 : FS * 0.95;
	if (Value == "")
		Value = "-";
	Canvas.TextSize(Value, XL, TL, Sc, Sc);
	if (XL > Room)
	{
		Sc *= Room / XL;
		Canvas.TextSize(Value, XL, TL, Sc, Sc);
	}
	Canvas.DrawColor = Fade(bStrong ? class'CDTheme'.default.Text : class'CDTheme'.default.TextMuted, A);
	if (bStrong)
		Canvas.DrawColor = Fade(class'CDTheme'.default.Text, A);
	Owner.CurrentStyle.DrawTextShadow(Value, X + W - XL - W * 0.01, Y + (YL - TL) * 0.5, 1, Sc);
	Owner.CurrentStyle.FillBox(X, Y + YL * 1.2, W, Owner.CurrentStyle.Px(1), Fade(class'CDTheme'.default.Surface, A));
	return Y + YL * 1.4;
}

/* "!cdm|text": a key cap and its meaning */
protected function float DrawQuick(string Line, float X, float Y, float W, float YL, float FS, float A)
{
	local int i;
	local string KeyText, Desc;
	local float XL, TL, Sc, CapW;

	i = InStr(Line, "|");
	if (i == INDEX_NONE)
		return Y;
	KeyText = Left(Line, i);
	Desc = Mid(Line, i + 1);
	Sc = FS * 0.9;
	Canvas.TextSize(KeyText, XL, TL, Sc, Sc);
	CapW = FMax(XL + YL * 0.8, YL * 3.6);
	Owner.CurrentStyle.DrawPanel(X, Y, CapW, YL * 1.3, Fade(class'CDTheme'.default.Sunken, A), Fade(class'CDTheme'.default.Border, A));
	Owner.CurrentStyle.FillBox(X, Y + YL * 1.3 - Owner.CurrentStyle.Px(2), CapW, Owner.CurrentStyle.Px(2), Fade(class'CDTheme'.default.Accent, A * 0.7));
	Canvas.DrawColor = Fade(class'CDTheme'.default.Accent, A);
	Owner.CurrentStyle.DrawTextShadow(KeyText, X + (CapW - XL) * 0.5, Y + (YL * 1.3 - TL) * 0.5, 1, Sc);
	Canvas.DrawColor = Fade(class'CDTheme'.default.Text, A);
	Sc = FS * 0.88;
	Canvas.TextSize(Desc, XL, TL, Sc, Sc);
	if (XL > W - CapW - YL * 0.6)
		Sc *= (W - CapW - YL * 0.6) / XL;
	Owner.CurrentStyle.DrawTextShadow(Desc, X + CapW + YL * 0.5, Y + (YL * 1.3 - TL) * 0.5, 1, Sc);
	return Y + YL * 1.45;
}

/* Wraps at spaces, or between any two characters when a word does not fit
   (Japanese, Chinese).  Returns the Y below the last line.
   The line breaks cost one TextSize per character, so they are kept until the
   text, the width, the scale, the line limit or the font changes. */
protected function float DrawWrapped(string S, float X, float Y, float W, float Sc, float LineH, int MaxLines)
{
	local array<string> Lines;
	local int e, i;

	for (e = 0; e < WrapCache.Length; e++)
	{
		if (WrapCache[e].W == W && WrapCache[e].Sc == Sc && WrapCache[e].MaxLines == MaxLines
			&& WrapCache[e].F == Canvas.Font && WrapCache[e].S == S)
			break;
	}
	if (e == WrapCache.Length)
	{
		if (e >= 16)
		{
			WrapCache.Length = 0;
			e = 0;
		}
		WrapLines(S, W, Sc, MaxLines, Lines);
		WrapCache.Length = e + 1;
		WrapCache[e].S = S;
		WrapCache[e].W = W;
		WrapCache[e].Sc = Sc;
		WrapCache[e].MaxLines = MaxLines;
		WrapCache[e].F = Canvas.Font;
		WrapCache[e].Lines = Lines;
	}
	for (i = 0; i < WrapCache[e].Lines.Length; i++)
	{
		if (WrapCache[e].Lines[i] == Chr(10))
		{
			// an empty paragraph: half a line
			Y += LineH * 0.5;
			continue;
		}
		if (Shown(Y, LineH))
			Owner.CurrentStyle.DrawTextShadow(WrapCache[e].Lines[i], X, Y, 1, Sc);
		Y += LineH;
	}
	return Y;
}

/* The lines DrawWrapped draws, in order; Chr(10) stands for the gap of an empty paragraph */
protected function WrapLines(string S, float W, float Sc, int MaxLines, out array<string> Result)
{
	local array<string> Paras;
	local string P, Line, Ch;
	local int i, j, LastSpace, Lines;
	local float XL, YL;

	ParseStringIntoArray(Repl(S, Chr(13), ""), Paras, Chr(10), false);
	for (i = 0; i < Paras.Length && (MaxLines <= 0 || Lines < MaxLines); i++)
	{
		P = Paras[i];
		while (P != "" && (MaxLines <= 0 || Lines < MaxLines))
		{
			Line = "";
			LastSpace = INDEX_NONE;
			for (j = 0; j < Len(P); j++)
			{
				Ch = Mid(P, j, 1);
				Canvas.TextSize(Line $ Ch, XL, YL, Sc, Sc);
				if (XL > W && Line != "")
					break;
				if (Ch == " ")
					LastSpace = j;
				Line $= Ch;
			}
			if (j < Len(P) && LastSpace > 0)
			{
				Line = Left(P, LastSpace);
				j = LastSpace + 1;
			}
			Result.AddItem(Line);
			Lines++;
			P = Mid(P, j);
		}
		if (P == "" && Paras[i] == "")
			Result.AddItem(Chr(10));
	}
}

/* ---------------------------------------------------------------------------
   Button looks
   --------------------------------------------------------------------------- */

function bool DrawPrimary(Canvas C, KFGUI_Button B)
{
	local Color Col;

	Col = class'CDTheme'.default.Accent;
	if (B.bDisabled)
	{
		Owner.CurrentStyle.DrawPanel(0, 0, B.CompPos[2], B.CompPos[3], class'CDTheme'.default.Sunken, class'CDTheme'.default.Raised);
		return true;
	}
	if (B.bFocused || B.bIsHighlighted)
	{
		Col = MakeColor(255, 190, 80, 255);
	}
	Owner.CurrentStyle.FillBox(0, 0, B.CompPos[2], B.CompPos[3], Col);
	Owner.CurrentStyle.FillBox(0, B.CompPos[3] - Owner.CurrentStyle.Px(3), B.CompPos[2], Owner.CurrentStyle.Px(3), MakeColor(0, 0, 0, 60));
	return true;
}

function bool DrawChip(Canvas C, KFGUI_Button B)
{
	if (B.bSelected)
	{
		Owner.CurrentStyle.FillBox(0, 0, B.CompPos[2], B.CompPos[3], class'CDTheme'.default.AccentSoft);
		Owner.CurrentStyle.OutlineBox(0, 0, B.CompPos[2], B.CompPos[3], class'CDTheme'.default.Accent);
	}
	else
	{
		Owner.CurrentStyle.FillBox(0, 0, B.CompPos[2], B.CompPos[3], MakeColor(10, 12, 16, (B.bFocused || B.bIsHighlighted) ? 230 : 170));
		Owner.CurrentStyle.OutlineBox(0, 0, B.CompPos[2], B.CompPos[3], (B.bFocused || B.bIsHighlighted) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Border);
	}
	return true;
}

/* "Don't show again": a box with a check and the label */
function bool DrawToggle(Canvas C, KFGUI_Button B)
{
	local CD_PlayerController PC;
	local float H, BoxSize, FS, XL, YL;
	local string Label;

	PC = CD_PlayerController(GetPlayer());
	H = B.CompPos[3];
	BoxSize = H * 0.62;
	Owner.CurrentStyle.DrawPanel(0, (H - BoxSize) * 0.5, BoxSize, BoxSize, class'CDTheme'.default.Sunken,
		(B.bFocused || B.bIsHighlighted) ? class'CDTheme'.default.Accent : class'CDTheme'.default.Border);
	if (PC != None && PC.IsWelcomeHidden())
	{
		Owner.CurrentStyle.FillBox(BoxSize * 0.22, (H - BoxSize) * 0.5 + BoxSize * 0.22, BoxSize * 0.56, BoxSize * 0.56, class'CDTheme'.default.Accent);
	}
	C.Font = Owner.CurrentStyle.PickFont(FS);
	Label = SU("DontShow");
	C.TextSize(Label, XL, YL, FS * 0.9, FS * 0.9);
	C.DrawColor = class'CDTheme'.default.Text;
	Owner.CurrentStyle.DrawTextShadow(Label, BoxSize * 1.5, (H - YL) * 0.5, 1, FS * 0.9);
	return true;
}

defaultproperties
{
	ID="WelcomeMenu"
	XPosition=0
	YPosition=0
	XSize=1
	YSize=1
	bNoBackground=true
	bAlwaysTop=true
	bOnlyThisFocus=true
	bUnique=true
	LangCodes(0)="en"
	LangCodes(1)="ja"
	LangCodes(2)="fr"
	LangCodes(3)="it"
	LangCodes(4)="de"
	LangCodes(5)="es"
	LangCodes(6)="pl"
	LangCodes(7)="pt-BR"
	LangCodes(8)="ru"
	LangCodes(9)="zh-CN"
	LangCodes(10)="zh-TW"
	LangCodes(11)="ko"
	LangFolders(0)="INT"
	LangFolders(1)="JPN"
	LangFolders(2)="FRA"
	LangFolders(3)="ITA"
	LangFolders(4)="DEU"
	LangFolders(5)="ESN"
	LangFolders(6)="POL"
	LangFolders(7)="PTB"
	LangFolders(8)="RUS"
	LangFolders(9)="CHN"
	LangFolders(10)="CHT"
	LangFolders(11)="KOR"
	LangNames(0)="English"
	LangNames(1)="%u65E5%u672C%u8A9E"
	LangNames(2)="Fran%u00E7ais"
	LangNames(3)="Italiano"
	LangNames(4)="Deutsch"
	LangNames(5)="Espa%u00F1ol"
	LangNames(6)="Polski"
	LangNames(7)="Portugu%u00EAs"
	LangNames(8)="%u0420%u0443%u0441%u0441%u043A%u0438%u0439"
	LangNames(9)="%u7B80%u4F53%u4E2D%u6587"
	LangNames(10)="%u7E41%u9AD4%u4E2D%u6587"
	LangNames(11)="%uD55C%uAD6D%uC5B4"
}
