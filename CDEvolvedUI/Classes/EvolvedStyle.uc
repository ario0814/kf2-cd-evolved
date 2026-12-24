//=============================================================================
// EvolvedStyle
// The CD Evolved look for every KFGUI widget: flat dark panels with hairline
// borders and one amber accent (colours in CDTheme). Replaces the rounded,
// red ClassicStyle of the Combined Edition.
//=============================================================================
Class EvolvedStyle extends KF2Style;

`include(Build.uci)
`include(Logger.uci)

function RenderFramedWindow(KFGUI_FloatingWindow P)
{
	local float W, H, HeaderH, Pad, XL, YL, VL, FontScale;
	local string Title, Version;
	local int VPos;

	if (P.bHide)
		return;

	W = Canvas.ClipX - Canvas.OrgX;
	H = Canvas.ClipY - Canvas.OrgY;
	HeaderH = DefaultHeight;

	// Body and outline.
	FillBox(0, 0, W, H, class'CDTheme'.default.Backdrop);
	OutlineBox(0, 0, W, H, P.bWindowFocused ? class'CDTheme'.default.Border : class'CDTheme'.default.Raised);

	// Header: raised bar, accent stripe, hairline under it.
	DrawHeaderBar(0, 0, W, HeaderH);
	FillBox(0, HeaderH - 1, W, 1, class'CDTheme'.default.Border);

	if (P.WindowTitle == "")
		return;

	// "Title v1.2.3": title left-aligned, version dimmed on the right.
	Title = P.WindowTitle;
	VPos = InStr(Title, " v", true);
	if (VPos > 0)
	{
		Version = Mid(Title, VPos + 1);
		Title = Left(Title, VPos);
	}

	Canvas.Font = PickFont(FontScale);
	Pad = HeaderH * 0.5;
	Canvas.TextSize(Title, XL, YL, FontScale, FontScale);
	Canvas.DrawColor = P.bWindowFocused ? class'CDTheme'.default.Text : class'CDTheme'.default.TextMuted;
	Canvas.SetPos(Pad + Px(4), (HeaderH - YL) * 0.5);
	Canvas.DrawText(Title, , FontScale, FontScale);

	if (Version != "")
	{
		Canvas.TextSize(Version, VL, YL, FontScale * 0.8, FontScale * 0.8);
		Canvas.DrawColor = class'CDTheme'.default.TextMuted;
		Canvas.SetPos(W - Pad - VL, (HeaderH - YL) * 0.5);
		Canvas.DrawText(Version, , FontScale * 0.8, FontScale * 0.8);
	}
}

function RenderWindow(KFGUI_Page P)
{
	DrawPanel(0, 0, P.CompPos[2], P.CompPos[3], class'CDTheme'.default.Surface);
}

function RenderToolTip(KFGUI_Tooltip TT)
{
	local int i;
	local float X, Y, XS, YS, TX, TY, TS, Stripe;

	Canvas.Font = PickFont(TS);

	// Text box size.
	TY = DefaultHeight * TT.Lines.Length;
	for (i = 0; i < TT.Lines.Length; ++i)
	{
		if (TT.Lines[i] != "")
			Canvas.TextSize(TT.Lines[i], XS, YS);
		TX = FMax(XS, TX);
	}
	TX *= TS;

	Stripe = Px(3);
	TX += TOOLTIP_BORDER * 3 + Stripe;
	TY += TOOLTIP_BORDER * 2;

	X = TT.CompPos[0];
	Y = TT.CompPos[1] + 24.f;
	if ((X + TX) > TT.Owner.ScreenSize.X)
		X = TT.Owner.ScreenSize.X - TX;
	if ((Y + TY) > TT.Owner.ScreenSize.Y)
		Y = TT.CompPos[1] - TY;

	if (TT.CurrentAlpha < 255)
		TT.CurrentAlpha = Min(TT.CurrentAlpha + 25, 255);

	Canvas.SetOrigin(0, 0);
	Canvas.SetClip(TT.Owner.ScreenSize.X, TT.Owner.ScreenSize.Y);

	FillBox(X, Y, TX, TY, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Backdrop, Min(TT.CurrentAlpha, 245)));
	OutlineBox(X, Y, TX, TY, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Border, TT.CurrentAlpha));
	FillBox(X, Y, Stripe, TY, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Accent, TT.CurrentAlpha));

	Canvas.DrawColor = class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Text, TT.CurrentAlpha);
	X += Stripe + TOOLTIP_BORDER * 2;
	Y += TOOLTIP_BORDER;
	for (i = 0; i < TT.Lines.Length; ++i)
	{
		Canvas.SetPos(X, Y);
		Canvas.DrawText(TT.Lines[i], , TS, TS, TT.TextFontInfo);
		Y += DefaultHeight;
	}
}

function RenderScrollBar(KFGUI_ScrollBarBase S)
{
	local float A, Inset;
	local byte i;

	// Track.
	FillBox(0, 0, S.CompPos[2], S.CompPos[3], class'CDTheme'.default.Sunken);

	if (S.bDisabled)
		return;

	i = S.bVertical ? 3 : 2;
	S.SliderScale = FMax(S.PageStep * (S.CompPos[i] - 32.f) / (S.MaxRange + S.PageStep), S.CalcButtonScale);

	if (S.bGrabbedScroller)
	{
		// Track mouse.
		if (S.bVertical)
			A = S.Owner.MousePosition.Y - S.CompPos[1] - S.GrabbedOffset;
		else A = S.Owner.MousePosition.X - S.CompPos[0] - S.GrabbedOffset;

		A /= ((S.CompPos[i] - S.SliderScale) / float(S.MaxRange));
		S.SetValue(A);
	}

	A = float(S.CurrentScroll) / float(S.MaxRange);
	S.ButtonOffset = A * (S.CompPos[i] - S.SliderScale);

	if (S.bGrabbedScroller)
		Canvas.DrawColor = class'CDTheme'.default.Accent;
	else if (S.bFocused)
		Canvas.DrawColor = class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Accent, 190);
	else Canvas.DrawColor = class'CDTheme'.default.Border;

	// Thin thumb inside the track.
	Inset = Px(2);
	if (S.bVertical)
	{
		Canvas.SetPos(Inset, S.ButtonOffset);
		DrawWhiteBox(S.CompPos[2] - Inset * 2, S.SliderScale);
	}
	else
	{
		Canvas.SetPos(S.ButtonOffset, Inset);
		DrawWhiteBox(S.SliderScale, S.CompPos[3] - Inset * 2);
	}
}

function RenderColumnHeader(KFGUI_ColumnTop C, float XPos, float Width, int Index, bool bFocus, bool bSort)
{
	local float Pad, Sc;

	FillBox(XPos, 0, Width, C.CompPos[3], bFocus ? class'CDTheme'.default.Hover : class'CDTheme'.default.Raised);
	if (bSort)
		FillBox(XPos, C.CompPos[3] - Px(2), Width, Px(2), class'CDTheme'.default.Accent);

	Canvas.DrawColor = bSort ? class'CDTheme'.default.Accent : class'CDTheme'.default.Text;
	// a header wider than its column (a long translation) shrinks, and is cut at the column edge
	Pad = DefaultHeight * 0.25;
	Sc = C.ListOwner.HeaderScale(Index, Width - Pad * 2);
	Canvas.SetPos(XPos + Pad, (C.CompPos[3] - C.ListOwner.TextHeight * Sc) * 0.5f);
	C.ListOwner.DrawStrFitted(C.ListOwner.Columns[Index].Text, Sc, XPos, Width - Pad * 0.5);
}

function RenderCheckbox(KFGUI_CheckBox C)
{
	local float W, H, Inset;
	local Color Line;

	W = C.CompPos[2];
	H = C.CompPos[3];

	if (C.bDisabled)
		Line = class'CDTheme'.default.TextDisabled;
	else if (C.bFocused)
		Line = class'CDTheme'.default.Accent;
	else Line = class'CDTheme'.default.Border;

	FillBox(0, 0, W, H, class'CDTheme'.default.Sunken);
	OutlineBox(0, 0, W, H, Line, Px(C.bFocused ? 2 : 1));

	if (C.bChecked)
	{
		Inset = FMin(W, H) * 0.24;
		FillBox(Inset, Inset, W - Inset * 2, H - Inset * 2, C.bDisabled ? class'CDTheme'.default.TextDisabled : class'CDTheme'.default.Accent);
	}
}

function RenderComboBox(KFGUI_ComboBox C)
{
	local float ArrowW;
	local Color Line;

	if (C.bDisabled)
		Line = class'CDTheme'.default.Raised;
	else if (C.bPressedDown || C.bFocused || C.bSelectionStretched)
		Line = class'CDTheme'.default.Accent;
	else Line = class'CDTheme'.default.Border;

	DrawPanel(0, 0, C.CompPos[2], C.CompPos[3], class'CDTheme'.default.Sunken, Line);

	ArrowW = C.CompPos[3];
	DrawChevronDown(C.CompPos[2] - ArrowW * 0.5, C.CompPos[3] * 0.5, ArrowW * 0.35,
		C.bDisabled ? class'CDTheme'.default.TextDisabled : class'CDTheme'.default.TextMuted);

	if (C.SelectedIndex < C.Values.Length && C.Values[C.SelectedIndex] != "")
	{
		Canvas.SetPos(C.BorderSize, (C.CompPos[3] - C.TextHeight) * 0.5);
		Canvas.DrawColor = C.bDisabled ? class'CDTheme'.default.TextDisabled : C.TextColor;
		Canvas.Font = C.TextFont;
		Canvas.DrawText(CutToFit(C.Values[C.SelectedIndex], C.CompPos[2] - ArrowW - C.BorderSize, C.TextScale), , C.TextScale, C.TextScale, C.TextFontInfo);
	}
}

/* The mask regions of the Canvas do not hold text back, so a long one ends in "..." */
function string CutToFit(string S, float Width, float TextScale)
{
	local float XL, YL;
	local int Low, High, i;

	Canvas.TextSize(S, XL, YL, TextScale, TextScale);
	if (XL <= Width)
		return S;
	Low = 0;
	High = Len(S);
	while (Low < High)
	{
		i = (Low + High + 1) / 2;
		Canvas.TextSize(Left(S, i) $ "...", XL, YL, TextScale, TextScale);
		if (XL <= Width)
			Low = i;
		else High = i - 1;
	}
	return Left(S, Low) $ "...";
}

function RenderComboList(KFGUI_ComboSelector C)
{
	local float X, Y, YL, YP, Edge;
	local int i;
	local bool bCheckMouse;

	Edge = C.Combo.BorderSize;
	DrawPanel(0, 0, C.CompPos[2], C.CompPos[3], class'CDTheme'.default.Backdrop);

	// Find the row under the mouse while drawing.
	X = C.Owner.MousePosition.X - Canvas.OrgX;
	Y = C.Owner.MousePosition.Y - Canvas.OrgY;
	bCheckMouse = (X > 0.f && X < C.CompPos[2] && Y > 0.f && Y < C.CompPos[3]);

	Canvas.Font = C.Combo.TextFont;
	YL = C.Combo.TextHeight;
	YP = Edge;
	C.CurrentRow = -1;

	Canvas.PushMaskRegion(Canvas.OrgX, Canvas.OrgY, Canvas.ClipX, Canvas.ClipY);
	for (i = C.ScrollBar.CurrentScroll; i < Min(C.ScrollBar.CurrentScroll + C.PerPage, C.Combo.Values.Length); ++i)
	{
		if (bCheckMouse && Y >= YP && Y <= (YP + YL))
		{
			bCheckMouse = false;
			C.CurrentRow = i;
			FillBox(1, YP, C.CompPos[2] - 2, YL, class'CDTheme'.default.AccentSoft);
			FillBox(1, YP, Px(3), YL, class'CDTheme'.default.Accent);
		}

		Canvas.SetPos(Edge, YP);
		if (i == C.Combo.SelectedIndex)
			Canvas.DrawColor = class'CDTheme'.default.Accent;
		else Canvas.DrawColor = C.Combo.TextColor;
		Canvas.DrawText(CutToFit(C.Combo.Values[i], C.CompPos[2] - Edge * 2, C.Combo.TextScale), , C.Combo.TextScale, C.Combo.TextScale, C.Combo.TextFontInfo);

		YP += YL;
	}
	Canvas.PopMaskRegion();

	if (C.OldRow != C.CurrentRow)
	{
		C.OldRow = C.CurrentRow;
		C.PlayMenuSound(MN_DropdownChange);
	}
}

function RenderRightClickMenu(KFGUI_RightClickMenu C)
{
	local float X, Y, XL, YL, YP, Edge, TextScale;
	local int i;
	local bool bCheckMouse;
	local string S;

	Edge = C.EdgeSize;
	DrawPanel(0, 0, C.CompPos[2], C.CompPos[3], class'CDTheme'.default.Backdrop);

	X = C.Owner.MousePosition.X - Canvas.OrgX;
	Y = C.Owner.MousePosition.Y - Canvas.OrgY;
	bCheckMouse = (X > 0.f && X < C.CompPos[2] && Y > 0.f && Y < C.CompPos[3]);

	PickFont(TextScale);

	YP = Edge * 2;
	C.CurrentRow = -1;

	Canvas.PushMaskRegion(Canvas.OrgX, Canvas.OrgY, Canvas.ClipX, Canvas.ClipY);
	for (i = 0; i < C.ItemRows.Length; ++i)
	{
		S = C.ItemRows[i].bSplitter ? "-" : C.ItemRows[i].Text;
		Canvas.TextSize(S, XL, YL, TextScale, TextScale);

		if (C.ItemRows[i].bSplitter)
		{
			// A hairline instead of dashes.
			FillBox(Edge * 4, YP + YL * 0.5, C.CompPos[2] - Edge * 8, 1, class'CDTheme'.default.Border);
			YP += YL;
			continue;
		}

		if (bCheckMouse && Y >= YP && Y <= (YP + YL))
		{
			bCheckMouse = false;
			C.CurrentRow = i;
			FillBox(Edge, YP, C.CompPos[2] - (Edge * 2.f), YL, class'CDTheme'.default.AccentSoft);
			FillBox(Edge, YP, Px(3), YL, class'CDTheme'.default.Accent);
		}

		Canvas.SetPos(Edge * 6, YP);
		Canvas.DrawColor = C.ItemRows[i].bDisabled ? class'CDTheme'.default.TextDisabled : class'CDTheme'.default.Text;
		Canvas.DrawText(S, , TextScale, TextScale);

		YP += YL;
	}
	Canvas.PopMaskRegion();

	if (C.OldRow != C.CurrentRow)
	{
		C.OldRow = C.CurrentRow;
		C.PlayMenuSound(MN_FocusHover);
	}
}

function RenderButton(KFGUI_Button B)
{
	local float W, H, XL, YL, TS, AX, AY, GamepadTexSize, TexW, TexH;
	local Texture2D ButtonTex;
	local Color TextCol;

	W = B.CompPos[2];
	H = B.CompPos[3];

	// Text colour follows the state; the button's own colour is used when idle.
	if (B.bSelected)
		TextCol = class'CDTheme'.default.Accent;
	else if (B.bDisabled)
		TextCol = class'CDTheme'.default.TextDisabled;
	else if (B.bPressedDown)
		TextCol = class'CDTheme'.default.OnAccent;
	else TextCol = B.TextColor;

	if (!B.DrawOverride(Canvas, B))
	{
		if (B.bSelected)
		{
			FillBox(0, 0, W, H, class'CDTheme'.default.Hover);
			FillBox(0, 0, Px(4), H, class'CDTheme'.default.Accent);
		}
		else if (B.bDisabled)
		{
			DrawPanel(0, 0, W, H, class'CDTheme'.default.Sunken, class'CDTheme'.default.Raised);
		}
		else if (B.bPressedDown)
		{
			FillBox(0, 0, W, H, class'CDTheme'.default.Accent);
		}
		else if (B.bFocused || B.bIsHighlighted)
		{
			DrawPanel(0, 0, W, H, class'CDTheme'.default.Hover);
			FillBox(0, H - Px(2), W, Px(2), class'CDTheme'.default.Accent);
		}
		else
		{
			DrawPanel(0, 0, W, H, class'CDTheme'.default.Raised);
		}

		if (B.OverlayTexture.Texture != None)
		{
			Canvas.DrawColor = B.bDisabled ? class'CDTheme'.default.TextDisabled : class'CDTheme'.default.Text;

			// Fit the icon inside the button, keeping its aspect ratio.
			if (W / B.OverlayTexture.UL < H / B.OverlayTexture.VL)
			{
				TexW = W;
				TexH = W * (B.OverlayTexture.VL / B.OverlayTexture.UL);
			}
			else
			{
				TexW = H * (B.OverlayTexture.UL / B.OverlayTexture.VL);
				TexH = H;
			}
			Canvas.SetPos((W - TexW) / 2, (H - TexH) / 2);
			Canvas.DrawTile(B.OverlayTexture.Texture, TexW, TexH, B.OverlayTexture.U, B.OverlayTexture.V, B.OverlayTexture.UL, B.OverlayTexture.VL);
		}
	}

	if (B.ButtonText == "")
		return;

	Canvas.Font = MainFont;
	GamepadTexSize = H / 1.25;

	TS = GetFontScaler() * B.FontScale;
	if (B.FitText != B.ButtonText || B.FitW != W || B.FitH != H || B.FitStart != TS || B.FitFont != Canvas.Font)
	{
		// shrink until the text fits: only when something it depends on changed, not on every frame
		B.FitText = B.ButtonText;
		B.FitW = W;
		B.FitH = H;
		B.FitStart = TS;
		B.FitFont = Canvas.Font;
		while (true)
		{
			Canvas.TextSize(B.ButtonText, XL, YL, TS, TS);
			if (XL < (W * 0.88) && YL < (H * 0.9))
				break;
			TS -= 0.001;
		}
		B.FitTS = TS;
		B.FitXL = XL;
		B.FitYL = YL;
	}
	else
	{
		TS = B.FitTS;
		XL = B.FitXL;
		YL = B.FitYL;
	}

	Canvas.SetPos((W - XL) * 0.5, (H - YL) * 0.5);
	Canvas.DrawColor = TextCol;
	Canvas.DrawText(B.ButtonText, , TS, TS, B.TextFontInfo);

	if (B.GetUsingGamepad())
	{
		ButtonTex = Texture2D(DynamicLoadObject("UI_Controller." $ B.GamepadButtonName $ "_Asset", class'Texture2D'));
		if (ButtonTex != None)
		{
			B.GetRelativePos(AX, AY);
			while ((Canvas.CurX - (GamepadTexSize * 1.25)) < AX)
				GamepadTexSize *= 0.95;

			switch (ButtonTex.Name)
			{
				case 'XboxTypeS_A_Asset':
				case 'XboxTypeS_B_Asset':
				case 'XboxTypeS_X_Asset':
				case 'XboxTypeS_Y_Asset':
					Canvas.SetDrawColor(255, 255, 255, 145);
					break;
				default:
					Canvas.SetDrawColor(0, 0, 0, 145);
					break;
			}

			Canvas.SetPos(Canvas.CurX - (GamepadTexSize * 1.25), (H - GamepadTexSize) * 0.5);
			Canvas.DrawRect(GamepadTexSize, GamepadTexSize, ButtonTex);
		}
	}
}

defaultproperties
{
}
