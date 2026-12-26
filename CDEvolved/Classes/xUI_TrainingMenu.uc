//=============================================================================
// xUI_TrainingMenu (#68)
//=============================================================================
// The Free Practice window, made to be used without knowing a command: the top
// row goes on from last time, a preset starts with one press, and the row under
// it is for an own drill. Below, one of three pages: the course of the perk
// (three levels with lent weapons, CD_TrainCourse), the progress (best, average
// of the last runs and their bars) or the details (order, rest, a list of
// drills, the aids, a wave to practice, the kept team wipes #70). A player
// without any record gets the course first.
//
// A loop is sent as one text (CD_PlayerController.StartTrainLoop, read by
// CD_TrainLoop.StartText); the other buttons send the words of !cdtrain.
// The window opens and closes with the L key, opens from the CD menu or with !cdtrain, and holds
// a running loop while it is open.
//=============================================================================

class xUI_TrainingMenu extends xUI_MenuBase
	DependsOn(CD_TrainCourse);

const MAX_LIST = 5;        // CD_TrainLoop.MAX_DRILLS

enum ETrainPage
{
	TP_Course,
	TP_Progress,
	TP_Details
};

var protected KFGUI_ComboBox KindBox, CountBox, DistBox, RepsBox, RestBox, WaveBox, SceneBox, AreaBox;
var protected KFGUI_Button LastButton, ResumeButton, NextButton, StopButton, StartButton, CourseTabButton, ProgressTabButton, DetailsTabButton;
var protected KFGUI_Button OrderButton, DownButton, AddDrillButton, ClearButton, GodButton, AmmoButton;
var protected array<KFGUI_Base> DetailParts;
var protected KFGUI_Button LevelButtons[3];
var protected ETrainPage Page;
var protected int WavesListed;
var protected float LabelLift;           // how far above its control a label starts (of the window's height)
var protected bool bRandomOrder, bStopWhenDown;
var protected array<string> DrillList;   // "SC+FP:2:15"
var protected array<int> DistValues;     // what DistBox offers; 0: this area has one distance

var localized string ZedLabel, CountLabel, DistLabel, AidLabel, WaveLabel, SceneLabel, LastLabel, NoLastText, NoSceneText;
var localized string StartText, StopText, GodText, AmmoText, HealText, DoshText, WaveText, SceneText, OnText, OffText;
var localized string QuickLabel, LastSetupText, ResumeText, NextText, MixText, TrashText, RepsLabel, RunsText, EndlessText, RestLabel, SecsText;
var localized string OrderLabel, OrderInText, OrderRandomText, DownLabel, DownGoText, DownStopText, AddText, ClearText, ListLabel;
var localized string AreaText, MovingText, AreaTakedown, AreaRange, AreaRangeMove, AreaMelee, AreaLaneStraight, AreaLaneCorner, AreaLaneMulti, AreaLaneHeight;
var localized string ProgressTab, DetailsTab, BestText, RecentText, RateText, NoProgressText, OtherDiffText;
var localized string CourseTab, CourseIntroText, LendText, NextBadge, PassedBadge, CourseNameText;

var const array<string> KindCodes;
var const array<int> Distances, RepCounts, Rests;
var const array<string> Presets;         // what the preset buttons start

function InitMenu()
{
	local int i;

	Super.InitMenu();

	LastButton = AddButton('Last', 0.04, 0.070, 0.92, 0.062, "");
	ResumeButton = AddButton('Resume', 0.04, 0.070, 0.36, 0.062, ResumeText);
	NextButton = AddButton('Next', 0.41, 0.070, 0.27, 0.062, NextText);
	StopButton = AddButton('Stop', 0.69, 0.070, 0.27, 0.062, StopText);

	for (i = 0; i < Presets.Length; i++)
	{
		// the sliding target needs the range of the practice map
		if (AreaOf(Presets[i]) != "" && AreaIndex(AreaOf(Presets[i])) < 0)
			continue;
		AddButton(name("Preset" $ i), 0.04 + (i % 3) * 0.31, 0.190 + (i / 3) * 0.072, 0.30, 0.064, PresetName(i)).ToolTip = SetupName(Presets[i]);
	}

	KindBox = AddCombo('Kind', 0.04, 0.390, 0.33);
	CountBox = AddCombo('Count', 0.38, 0.390, 0.11);
	DistBox = AddCombo('Dist', 0.50, 0.390, 0.14);
	RepsBox = AddCombo('Reps', 0.65, 0.390, 0.14);
	StartButton = AddButton('Start', 0.80, 0.387, 0.16, 0.062, StartText);

	CourseTabButton = AddButton('CourseTab', 0.04, 0.480, 0.30, 0.050, CourseTab);
	ProgressTabButton = AddButton('ProgressTab', 0.35, 0.480, 0.30, 0.050, ProgressTab);
	DetailsTabButton = AddButton('DetailsTab', 0.66, 0.480, 0.30, 0.050, DetailsTab);

	// --- the course page
	for (i = 0; i < 3; i++)
		LevelButtons[i] = AddButton(name("Level" $ (i + 1)), 0.04, 0.625 + i * 0.112, 0.20, 0.090, class'CD_TrainCourse'.static.LevelName(i + 1));

	// --- the details page
	OrderButton = AddButton('Order', 0.04, 0.580, 0.32, 0.055, "", true);
	RestBox = AddCombo('Rest', 0.37, 0.583, 0.16, true);
	DownButton = AddButton('Down', 0.54, 0.580, 0.42, 0.055, "", true);
	if (GetCDPC().TrainAreas.Length > 0)
	{
		AddDrillButton = AddButton('AddDrill', 0.04, 0.645, 0.32, 0.055, "", true);
		ClearButton = AddButton('ClearList', 0.37, 0.645, 0.16, 0.055, ClearText, true);
		AreaBox = AddCombo('Area', 0.54, 0.648, 0.42, true);
		for (i = 0; i < GetCDPC().TrainAreas.Length; i++)
			AreaBox.Values.AddItem(Repl(AreaText, "%n", AreaName(AreaCode(i))));
		AreaBox.OnComboChanged = AreaChanged;
	}
	else
	{
		AddDrillButton = AddButton('AddDrill', 0.04, 0.645, 0.49, 0.055, "", true);
		ClearButton = AddButton('ClearList', 0.54, 0.645, 0.42, 0.055, ClearText, true);
	}
	GodButton = AddButton('God', 0.04, 0.780, 0.27, 0.055, "", true);
	AmmoButton = AddButton('Ammo', 0.32, 0.780, 0.27, 0.055, "", true);
	AddButton('Heal', 0.60, 0.780, 0.17, 0.055, HealText, true);
	AddButton('Dosh', 0.78, 0.780, 0.18, 0.055, DoshText, true);
	WaveBox = AddCombo('Wave', 0.04, 0.893, 0.10, true);
	AddButton('StartWave', 0.15, 0.890, 0.24, 0.055, WaveText, true);
	SceneBox = AddCombo('Scene', 0.41, 0.893, 0.37, true);
	AddButton('StartScene', 0.79, 0.890, 0.17, 0.055, SceneText, true);

	for (i = 0; i < KindCodes.Length; i++)
		KindBox.Values.AddItem(KindName(KindCodes[i]));
	for (i = 1; i <= class'CD_Module_Training'.const.MAX_ZEDS; i++)
		CountBox.Values.AddItem(string(i));
	for (i = 0; i < RepCounts.Length; i++)
		RepsBox.Values.AddItem(RepsName(RepCounts[i]));
	for (i = 0; i < Rests.Length; i++)
		RestBox.Values.AddItem(Repl(SecsText, "%n", string(Rests[i])));
	FillDistances(10);
	RepsBox.SelectedIndex = 1;
	RestBox.SelectedIndex = 1;

	KindBox.OnComboChanged = DrillChanged;
	CountBox.OnComboChanged = DrillChanged;
	DistBox.OnComboChanged = DrillChanged;

	SceneBox.Values = GetCDPC().TrainScenes;
	if (SceneBox.Values.Length == 0)
		SceneBox.Values.AddItem(NoSceneText);
	ReadSetup(GetCDPC().TrainSetup);
	GetCDPC().ServerTrainShown(GetCDPC().TrainSetup);
	ShowPage(GetCDPC().bTrainFirst ? TP_Course : TP_Progress);
}

/* However it closes, the loop it held goes on */
function CloseMenu()
{
	Super.CloseMenu();
	if (GetCDPC() != None)
		GetCDPC().ServerTrain("closed");
}

protected function KFGUI_Button AddButton(name NewID, float X, float Y, float W, float H, string Text, optional bool bDetail)
{
	local KFGUI_Button B;

	B = new(None) class'KFGUI_Button';
	Place(B, NewID, X, Y, W, H, bDetail);
	B.ButtonText = Text;
	B.TextColor = MakeColor(255, 255, 255, 255);
	B.OnClickLeft = ButtonClicked;
	AddComponent(B);
	return B;
}

protected function KFGUI_ComboBox AddCombo(name NewID, float X, float Y, float W, optional bool bDetail)
{
	local KFGUI_ComboBox B;

	B = new(None) class'KFGUI_ComboBox';
	Place(B, NewID, X, Y, W, 0.055, bDetail);
	AddComponent(B);
	return B;
}

private function Place(KFGUI_Base B, name NewID, float X, float Y, float W, float H, bool bDetail)
{
	B.ID = NewID;
	B.XPosition = X;
	B.YPosition = Y;
	B.XSize = W;
	B.YSize = H;
	if (bDetail)
		DetailParts.AddItem(B);
}

protected function ShowPage(ETrainPage NewPage)
{
	local int i;

	Page = NewPage;
	for (i = 0; i < DetailParts.Length; i++)
		DetailParts[i].SetVisibility(Page == TP_Details);
	for (i = 0; i < 3; i++)
		LevelButtons[i].SetVisibility(Page == TP_Course);
	CourseTabButton.bSelected = Page == TP_Course;
	ProgressTabButton.bSelected = Page == TP_Progress;
	DetailsTabButton.bSelected = Page == TP_Details;
}

/* ---------------------------------------------------------------- the texts of a setup: "reps,rest,random,stopdown/SC+FP:2:15/..." */

/* ---- the areas of the practice map (CD_PlayerController.TrainAreas, "RANGE:5,10,20,30" or "MELEE:~4-13") */

function string AreaCode(int i)
{
	return Left(GetCDPC().TrainAreas[i], InStr(GetCDPC().TrainAreas[i], ":"));
}

function int AreaIndex(string Code)
{
	local int i;

	for (i = 0; i < GetCDPC().TrainAreas.Length; i++)
	{
		if (AreaCode(i) ~= Code)
			return i;
	}
	return -1;
}

/* The area a setup asks for, "" for none */
function string AreaOf(string Setup)
{
	local array<string> L, F;

	ParseStringIntoArray(Setup, L, "/", true);
	if (L.Length == 0)
		return "";
	ParseStringIntoArray(L[0], F, ",", false);
	return F.Length > 4 ? F[4] : "";
}

function string AreaName(string Code)
{
	switch (Caps(Code))
	{
		case "TAKEDOWN":      return AreaTakedown;
		case "RANGE":         return AreaRange;
		case "RANGE_MOVE":    return AreaRangeMove;
		case "MELEE":         return AreaMelee;
		case "LANE_STRAIGHT": return AreaLaneStraight;
		case "LANE_CORNER":   return AreaLaneCorner;
		case "LANE_MULTI":    return AreaLaneMulti;
		case "LANE_HEIGHT":   return AreaLaneHeight;
	}
	return Code;
}

function AreaChanged(KFGUI_ComboBox Sender)
{
	FillDistances(DistValues[DistBox.SelectedIndex]);
	DrillChanged(Sender);
}

/* Another drill is in the boxes: the progress page shows that one, also while a loop waits for the window to close */
function DrillChanged(KFGUI_ComboBox Sender)
{
	GetCDPC().ServerTrainShown(ChosenOptions() $ "/" $ ChosenDrill(), true);
}

/* The distances of the chosen area, the nearest to Want selected */
protected function FillDistances(int Want)
{
	local array<string> F;
	local string S;
	local int i, Best;

	DistValues.Length = 0;
	DistBox.Values.Length = 0;
	if (AreaBox != None)
	{
		S = GetCDPC().TrainAreas[AreaBox.SelectedIndex];
		S = Mid(S, InStr(S, ":") + 1);
		if (Left(S, 1) == "~")
		{
			DistValues.AddItem(0);
			DistBox.Values.AddItem(Mid(S, 1) $ " m");
		}
		else
		{
			ParseStringIntoArray(S, F, ",", true);
			for (i = 0; i < F.Length; i++)
				DistValues.AddItem(int(F[i]));
		}
	}
	if (DistValues.Length == 0)
		DistValues = Distances;
	for (i = 0; i < DistValues.Length; i++)
	{
		if (DistValues[i] > 0)
			DistBox.Values.AddItem(DistValues[i] $ " m");
		if (Abs(DistValues[i] - Want) < Abs(DistValues[Best] - Want))
			Best = i;
	}
	DistBox.SelectedIndex = Best;
}

/* "SC+FP" -> the game's own names, "Scrake + Fleshpound" */
function string KindName(string Codes)
{
	local array<string> L;
	local string S;
	local int i;

	ParseStringIntoArray(Codes, L, "+", true);
	for (i = 0; i < L.Length; i++)
		S $= (i > 0 ? " + " : "") $ class'CD_Module_Training'.static.ZedClass(L[i]).static.GetLocalizedName();
	return S;
}

/* "Suicidal", the game's own name */
function string DifficultyName(int D)
{
	return class'KFCommon_LocalizedStrings'.static.GetDifficultyString(D);
}

function string RepsName(int N)
{
	return N > 0 ? Repl(RunsText, "%n", string(N)) : EndlessText;
}

/* The distance an area has for the one asked for, like CD_TrainArea.NearestRow; 0 where the zeds come from one place */
function int MetersIn(int Area, int Meters)
{
	local array<string> F;
	local string S;
	local int i, Best;

	S = GetCDPC().TrainAreas[Area];
	S = Mid(S, InStr(S, ":") + 1);
	if (Left(S, 1) == "~")
		return 0;
	ParseStringIntoArray(S, F, ",", true);
	for (i = 1; i < F.Length; i++)
	{
		if (Abs(int(F[i]) - Meters) < Abs(int(F[Best]) - Meters))
			Best = i;
	}
	return F.Length > 0 ? int(F[Best]) : Meters;
}

/* "SC+FP:2:15" -> "Scrake + Fleshpound x2, 15 m"; with an area, the distance there is */
function string DrillName(string S, optional int Area = -1)
{
	local array<string> F;

	ParseStringIntoArray(S, F, ":", false);
	F.Length = 3;
	if (Area >= 0)
		F[2] = string(MetersIn(Area, int(F[2])));
	return KindName(F[0]) $ " x" $ F[1] $ (int(F[2]) > 0 ? ", " $ F[2] $ " m" : "");
}

/* All drills of a setup and how often; after Most drills only how many more */
function string SetupName(string Setup, optional int Most = MAX_LIST)
{
	local array<string> L;
	local string S;
	local int i, Area;

	if (class'CD_TrainCourse'.static.LevelOf(Setup) > 0)
		return CourseName(class'CD_TrainCourse'.static.LevelOf(Setup));
	Area = AreaIndex(AreaOf(Setup));
	if (Area < 0)
		Area = AreaIndex("TAKEDOWN");   // where a setup without a place is played, if the map has places
	ParseStringIntoArray(Setup, L, "/", true);
	for (i = 1; i < L.Length && i <= Most; i++)
		S $= (i > 1 ? " / " : "") $ DrillName(L[i], Area);
	if (L.Length - 1 > Most)
		S $= " +" $ (L.Length - 1 - Most);
	return S $ " - " $ RepsName(int(L[0])) $ (AreaIndex(AreaOf(Setup)) >= 0 ? ", " $ AreaName(AreaOf(Setup)) : "");
}

/* "Commando - Beginner": the course is always the one of the perk of now */
function string CourseName(int Level)
{
	return Repl(Repl(CourseNameText, "%n", PerkTitle()), "%m", class'CD_TrainCourse'.static.LevelName(Level));
}

function string PerkTitle()
{
	return GetCDPC().GetPerk() != None ? GetCDPC().GetPerk().PerkName : "";
}

/* The difficulty on which a level of this perk was passed, -1 when it was not */
function int PassedOn(int Level)
{
	local string S, Key;
	local int i;

	if (GetCDPC().GetPerk() == None)
		return -1;
	S = ";" $ GetCDPC().TrainPasses;
	Key = ";" $ GetCDPC().GetPerk().Class.Name $ "^" $ Level $ "=";
	i = InStr(S, Key);
	return i < 0 ? -1 : int(Mid(S, i + Len(Key), 1));
}

/* What a level brings: each kind of zed once, and how many come at a time, "Scrake, Fleshpound  x1-2" */
function string CourseZeds(CourseLevel L)
{
	local array<string> F, K, Seen;
	local string S;
	local int i, j, Low, High;

	Low = 99;
	for (i = 0; i < L.Drills.Length; i++)
	{
		ParseStringIntoArray(L.Drills[i], F, ":", false);
		Low = Min(Low, int(F[1]));
		High = Max(High, int(F[1]));
		ParseStringIntoArray(F[0], K, "+", true);
		for (j = 0; j < K.Length; j++)
		{
			if (Seen.Find(K[j]) == INDEX_NONE)
			{
				Seen.AddItem(K[j]);
				S $= (S != "" ? ", " : "") $ KindName(K[j]);
			}
		}
	}
	return S $ "  x" $ Low $ (High > Low ? "-" $ High : "");
}

function string PresetName(int i)
{
	local array<string> L, F;

	ParseStringIntoArray(Presets[i], L, "/", true);
	if (AreaOf(Presets[i]) != "")
		return MovingText;
	if (L.Length > 2)
		return MixText;
	ParseStringIntoArray(L[1], F, ":", false);
	if (int(F[1]) >= 10)
		return TrashText;
	return KindName(F[0]) $ (int(F[1]) > 1 ? " x" $ F[1] : "");
}

/* The boxes as they were at the last start; the zeds only when they are in the list */
protected function ReadSetup(string Setup)
{
	local array<string> L, F;

	ParseStringIntoArray(Setup, L, "/", true);
	if (L.Length < 2)
		return;
	ParseStringIntoArray(L[0], F, ",", false);
	F.Length = 4;
	Pick(RepsBox, RepCounts.Find(int(F[0])));
	Pick(RestBox, Rests.Find(int(F[1])));
	bRandomOrder = F[2] == "1";
	bStopWhenDown = F[3] == "1";
	ParseStringIntoArray(L[1], F, ":", false);
	F.Length = 3;
	Pick(KindBox, KindCodes.Find(F[0]));
	Pick(CountBox, int(F[1]) - 1);
	if (AreaBox != None)
		Pick(AreaBox, AreaIndex(AreaOf(Setup)));
	FillDistances(int(F[2]));
}

private function Pick(KFGUI_ComboBox Combo, int Index)
{
	if (Index >= 0 && Index < Combo.Values.Length)
		Combo.SelectedIndex = Index;
}

/* The drill in the boxes */
protected function string ChosenDrill()
{
	return KindCodes[KindBox.SelectedIndex] $ ":" $ (CountBox.SelectedIndex + 1) $ ":" $ DistValues[DistBox.SelectedIndex];
}

/* How it is played and where: the first part of a setup */
protected function string ChosenOptions()
{
	return RepCounts[RepsBox.SelectedIndex] $ "," $ Rests[RestBox.SelectedIndex] $ "," $ (bRandomOrder ? 1 : 0) $ "," $ (bStopWhenDown ? 1 : 0)
		$ (AreaBox != None ? "," $ AreaCode(AreaBox.SelectedIndex) : "");
}

/* The boxes and the page of details, as one text */
protected function string ChosenSetup()
{
	local string S;
	local int i;

	S = ChosenOptions();
	if (DrillList.Length == 0)
		return S $ "/" $ ChosenDrill();
	for (i = 0; i < DrillList.Length; i++)
		S $= "/" $ DrillList[i];
	return S;
}

/* ---------------------------------------------------------------- drawing */

function DrawMenu()
{
	local CD_PlayerController PC;
	local float FontScalar, XL, YL;
	local bool bLoop, bBusy;
	local int i;

	Super.DrawMenu();
	PC = GetCDPC();
	WindowTitle = Title;

	bLoop = GetCDGRI().TrainInfo.LoopPhase != 0;
	bBusy = bLoop || GetCDGRI().TrainInfo.Total != 0;
	LastButton.SetVisibility(!bBusy && PC.TrainSetup != "");
	ResumeButton.SetVisibility(bLoop);
	NextButton.SetVisibility(bLoop);
	StopButton.SetVisibility(bBusy);
	if (LastButton.bVisible)
		LastButton.ButtonText = Repl(LastSetupText, "%n", SetupName(PC.TrainSetup, 2));

	if (WavesListed != PC.TrainWaves && PC.TrainWaves > 0)
	{
		WavesListed = PC.TrainWaves;
		WaveBox.Values.Length = 0;
		for (i = 1; i <= WavesListed; i++)
			WaveBox.Values.AddItem(string(i));
		WaveBox.SelectedIndex = WavesListed - 1;
	}

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
	LabelLift = YL / CompPos[3] + 0.004;
	Label(QuickLabel, 0.04, 0.190 - LabelLift, FontScalar);
	Label(ZedLabel, 0.04, 0.390 - LabelLift, FontScalar);
	Label(CountLabel, 0.38, 0.390 - LabelLift, ScaleToFit(CountLabel, 0.11, FontScalar));
	Label(DistLabel, 0.50, 0.390 - LabelLift, ScaleToFit(DistLabel, 0.14, FontScalar));
	Label(RepsLabel, 0.65, 0.390 - LabelLift, ScaleToFit(RepsLabel, 0.14, FontScalar));

	switch (Page)
	{
		case TP_Course:   DrawCourse(PC, FontScalar); break;
		case TP_Progress: DrawProgress(PC, FontScalar, YL); break;
		case TP_Details:  DrawDetails(PC, FontScalar); break;
	}
}

/* The perk's three levels: what comes, the lent weapons, and which one to take now */
protected function DrawCourse(CD_PlayerController PC, float FontScalar)
{
	local CourseLevel L;
	local array< class<KFWeapon> > Weapons;
	local string S;
	local float Y;
	local int i, k, Passed;
	local bool bAdvised;

	S = Repl(Repl(Repl(CourseIntroText, "%n", PerkTitle()), "%k", string(class'CD_TrainCourse'.const.RUNS)), "%m", string(class'CD_TrainCourse'.const.NEEDED));
	Label(S, 0.04, 0.565, ScaleToFit(S, 0.92, FontScalar), true);
	for (i = 0; i < 3; i++)
	{
		LevelButtons[i].bDisabled = PC.GetPerk() == None || !class'CD_TrainCourse'.static.Read(PC.GetPerk().Class.Name, i + 1, L, Weapons);
		if (LevelButtons[i].bDisabled)
			continue;
		Y = 0.625 + i * 0.112;
		S = CourseZeds(L);
		Label(S, 0.26, Y + 0.006, ScaleToFit(S, 0.45, FontScalar), true);
		S = "";
		for (k = 0; k < Weapons.Length; k++)
			S $= (k > 0 ? " + " : "") $ Weapons[k].default.ItemName;
		S = Repl(LendText, "%n", S);
		Label(S, 0.26, Y + 0.050, ScaleToFit(S, 0.70, FontScalar));

		Passed = PassedOn(i + 1);
		S = "";
		if (Passed >= 0)
		{
			S = Repl(PassedBadge, "%n", DifficultyName(Passed));
			Canvas.DrawColor = class'CDTheme'.default.Positive;
		}
		else if (!bAdvised)
		{
			// the lowest one not passed yet
			bAdvised = true;
			S = NextBadge;
			Canvas.DrawColor = class'CDTheme'.default.Accent;
		}
		if (S != "")
			DrawTextShadowHLeftVCenter(S, 0.73 * CompPos[2], (Y + 0.006) * CompPos[3], ScaleToFit(S, 0.23, FontScalar));
	}
}

private function Label(string S, float X, float Y, float FontScalar, optional bool bBright)
{
	Canvas.DrawColor = bBright ? class'CDTheme'.default.Text : class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftVCenter(S, X * CompPos[2], Y * CompPos[3], FontScalar);
}

protected function DrawDetails(CD_PlayerController PC, float FontScalar)
{
	local string S;
	local int i;

	OrderButton.ButtonText = bRandomOrder ? OrderRandomText : OrderInText;
	DownButton.ButtonText = bStopWhenDown ? DownStopText : DownGoText;
	AddDrillButton.ButtonText = Repl(Repl(AddText, "%n", string(DrillList.Length)), "%m", string(MAX_LIST));
	AddDrillButton.bDisabled = DrillList.Length >= MAX_LIST;
	ClearButton.bDisabled = DrillList.Length == 0;
	GodButton.ButtonText = GodText $ ": " $ (PC.bTrainGod ? OnText : OffText);
	AmmoButton.ButtonText = AmmoText $ ": " $ (PC.bTrainAmmo ? OnText : OffText);

	Label(OrderLabel, 0.04, 0.580 - LabelLift, FontScalar);
	Label(RestLabel, 0.37, 0.580 - LabelLift, ScaleToFit(RestLabel, 0.16, FontScalar));
	Label(DownLabel, 0.54, 0.580 - LabelLift, FontScalar);
	for (i = 0; i < DrillList.Length; i++)
		S $= (i > 0 ? "  /  " : "") $ DrillName(DrillList[i]);
	if (S != "")
		Label(ListLabel $ ": " $ S, 0.04, 0.782 - 2 * LabelLift, ScaleToFit(ListLabel $ ": " $ S, 0.92, FontScalar), true);
	Label(AidLabel, 0.04, 0.780 - LabelLift, ScaleToFit(AidLabel, 0.92, FontScalar));
	Label(WaveLabel, 0.04, 0.890 - LabelLift, ScaleToFit(WaveLabel, 0.35, FontScalar));
	Label(SceneLabel, 0.41, 0.890 - LabelLift, ScaleToFit(SceneLabel, 0.55, FontScalar));
}

/* The scale that keeps a line inside Width (of the window) */
private function float ScaleToFit(string S, float Width, float FontScalar)
{
	local float XL, YL;

	Canvas.TextSize(S, XL, YL, FontScalar, FontScalar);
	return XL > Width * CompPos[2] ? FontScalar * Width * CompPos[2] / XL : FontScalar;
}

/* PC.TrainProgress: "drill|best|tenths|runs|passed|recent|before|score,score,...|area|difficulty|others|course", see CD_TrainLoop.ProgressOf */
protected function DrawProgress(CD_PlayerController PC, float FontScalar, float YL)
{
	local array<string> F, Bars, L;
	local float X, Y, W, H, Top;
	local string S;
	local int i, Diff;

	ParseStringIntoArray(PC.TrainProgress, F, "|", false);
	if (F.Length >= 8)
	{
		// "SC+FP x2, 15m": the game's names instead of the codes
		i = InStr(F[0], " x");
		S = i > 0 ? KindName(Left(F[0], i)) $ Mid(F[0], i) : F[0];
		if (F.Length > 8 && F[8] != "")
			S $= " - " $ AreaName(F[8]);
		// the records are kept for each difficulty
		if (F.Length > 9 && int(F[9]) >= 0)
			S $= " - " $ DifficultyName(int(F[9]));
		// with lent weapons: other records than the ones of a free practice
		if (F.Length > 11 && int(F[11]) > 0)
			S = CourseName(int(F[11])) $ ": " $ S;
		Label(S, 0.04, 0.565, ScaleToFit(S, 0.92, FontScalar), true);
	}
	if (F.Length < 8 || int(F[3]) == 0)
	{
		Label(NoProgressText, 0.04, 0.615, ScaleToFit(NoProgressText, 0.92, FontScalar));
		if (F.Length > 10 && F[10] != "")
		{
			ParseStringIntoArray(F[10], L, ",", true);
			S = "";
			for (i = 0; i < L.Length; i++)
				S $= (i > 0 ? ", " : "") $ DifficultyName(int(L[i]));
			S = Repl(OtherDiffText, "%n", S);
			Label(S, 0.04, 0.660, ScaleToFit(S, 0.92, FontScalar), true);
		}
	}
	else
	{
		if (int(F[1]) >= 0)
		{
			S = Repl(Repl(BestText, "%n", F[1]), "%s", class'CD_Module_Training'.static.Num(int(F[2]) / 10.0));
			Label(S, 0.04, 0.605, ScaleToFit(S, 0.31, FontScalar), true);
		}
		if (int(F[5]) >= 0)
		{
			S = Repl(RecentText, "%n", F[5]);
			if (int(F[6]) >= 0)
			{
				Diff = int(F[5]) - int(F[6]);
				S $= " (" $ class'CD_TrainLoop'.static.Signed(Diff) $ ")";
			}
			Label(S, 0.36, 0.605, ScaleToFit(S, 0.33, FontScalar), true);
		}
		S = Repl(Repl(RateText, "%n", F[4]), "%m", F[3]);
		Label(S, 0.70, 0.605, ScaleToFit(S, 0.26, FontScalar));

		// the newest 20 scores, oldest first
		ParseStringIntoArray(F[7], Bars, ",", true);
		W = 0.92 * CompPos[2] / 20.0;
		Top = 0.640 * CompPos[3];
		H = 0.135 * CompPos[3];
		Owner.CurrentStyle.FillBox(0.04 * CompPos[2], Top, 0.92 * CompPos[2], H, class'CDTheme'.default.Sunken);
		for (i = 0; i < Bars.Length && i < 20; i++)
		{
			X = 0.04 * CompPos[2] + i * W;
			Y = FMax(H * int(Bars[i]) / 100.0, 1.0);
			Owner.CurrentStyle.FillBox(X + W * 0.12, Top + H - Y, W * 0.76, Y,
				int(Bars[i]) >= int(F[1]) ? class'CDTheme'.default.Positive : class'CDTheme'.default.Accent);
		}
	}

	Label(LastLabel, 0.04, 0.808, FontScalar);
	ParseStringIntoArray(PC.TrainLast != "" ? PC.LocalizeSentence(PC.TrainLast) : NoLastText, L, "\n", true);
	for (i = 0; i < L.Length; i++)
		Label(L[i], 0.04, 0.847 + i * YL * 1.2 / CompPos[3], ScaleToFit(L[i], 0.92, FontScalar), true);
}

/* ---------------------------------------------------------------- the buttons */

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;
	local int i;

	PC = GetCDPC();
	if (Left(string(Sender.ID), 5) ~= "Level")
	{
		PC.StartTrainLoop(class'CD_TrainCourse'.static.SetupOf(int(Mid(string(Sender.ID), 5))));
		DoClose();
		return;
	}
	if (Left(string(Sender.ID), 6) ~= "Preset")
	{
		i = int(Mid(string(Sender.ID), 6));
		PC.StartTrainLoop(Presets[i]);
		DoClose();
		return;
	}
	switch (Sender.ID)
	{
		case 'Last':
			PC.StartTrainLoop(PC.TrainSetup);
			DoClose();
			break;
		case 'Resume':
			PC.ServerTrain("resume");
			DoClose();
			break;
		case 'Next':
			PC.ServerTrain("next");
			DoClose();
			break;
		case 'Start':
			PC.StartTrainLoop(ChosenSetup());
			DoClose();
			break;
		case 'Stop':
			PC.ServerTrain("stop");
			break;
		case 'CourseTab':
			ShowPage(TP_Course);
			break;
		case 'ProgressTab':
			ShowPage(TP_Progress);
			break;
		case 'DetailsTab':
			ShowPage(TP_Details);
			break;
		case 'Order':
			bRandomOrder = !bRandomOrder;
			break;
		case 'Down':
			bStopWhenDown = !bStopWhenDown;
			break;
		case 'AddDrill':
			if (DrillList.Length < MAX_LIST)
				DrillList.AddItem(ChosenDrill());
			break;
		case 'ClearList':
			DrillList.Length = 0;
			break;
		case 'God':
			PC.ServerTrain("god");
			break;
		case 'Ammo':
			PC.ServerTrain("ammo");
			break;
		case 'Heal':
			PC.ServerTrain("heal");
			break;
		case 'Dosh':
			PC.ServerTrain("dosh");
			break;
		case 'StartWave':
			PC.ServerTrain("wave" @ (WaveBox.SelectedIndex + 1));
			DoClose();
			break;
		case 'StartScene':
			if (PC.TrainScenes.Length == 0)
				break;
			// the id, not the place in the list: a newer wipe may have come since
			PC.ServerTrain("scene" @ Left(PC.TrainScenes[SceneBox.SelectedIndex], InStr(PC.TrainScenes[SceneBox.SelectedIndex], " ")));
			DoClose();
			break;
	}
}

defaultproperties
{
	ID="TrainingMenu"
	Version="2.0.0"
	bHideNavigation=true
	bTrainKeyCloses=true
	XPosition=0.24
	YPosition=0.12
	XSize=0.52
	YSize=0.76

	KindCodes=("SC","FP","QP","SC+FP","SC+FP+QP","HU","SI","HU+SI","BL","GF","CR","ST","CY","AL","BO","BA","TR","CY+GF+CR")
	Distances=(5,10,15,20,30)
	RepCounts=(5,10,20,0)
	Rests=(2,3,5,10)
	Presets=("10,3,0,0/SC:1:10","10,3,0,0/FP:1:15","10,3,1,0/SC:1:10/FP:1:15/SC+FP:2:15","10,3,0,0/HU+SI:4:20","10,3,0,0/CY+GF+CR:10:10","10,3,0,0,RANGE_MOVE/SC:1:15")
}
