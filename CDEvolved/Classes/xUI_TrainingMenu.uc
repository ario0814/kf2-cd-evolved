//=============================================================================
// xUI_TrainingMenu (#68)
//=============================================================================
// The Free Practice window: which zeds, how many and how far; start, again and
// remove; the aids (invincible, ammo, heal, Dosh); a wave to practice; and the
// kept team wipes to play again (#70).
// Every button sends the words of !cdtrain (CD_PlayerController.ServerTrain),
// so the window and the chat do the same. !cdtrain opens it.
//=============================================================================

class xUI_TrainingMenu extends xUI_MenuBase;

var protected KFGUI_ComboBox KindBox, CountBox, DistBox, WaveBox, SceneBox;
var protected KFGUI_Button GodButton, AmmoButton;
var protected int WavesListed;

var localized string ZedLabel, CountLabel, DistLabel, AidLabel, WaveLabel, SceneLabel, LastLabel, NoLastText, NoSceneText;
var localized string StartText, AgainText, StopText, GodText, AmmoText, HealText, DoshText, WaveText, SceneText, OnText, OffText;

var const array<string> KindCodes;
var const array<int> Distances;

function InitMenu()
{
	local int i;

	Super.InitMenu();
	KindBox = KFGUI_ComboBox(FindComponentID('Kind'));
	CountBox = KFGUI_ComboBox(FindComponentID('Count'));
	DistBox = KFGUI_ComboBox(FindComponentID('Dist'));
	WaveBox = KFGUI_ComboBox(FindComponentID('Wave'));
	SceneBox = KFGUI_ComboBox(FindComponentID('Scene'));
	GodButton = KFGUI_Button(FindComponentID('God'));
	AmmoButton = KFGUI_Button(FindComponentID('Ammo'));

	for (i = 0; i < KindCodes.Length; i++)
		KindBox.Values.AddItem(KindName(KindCodes[i]));
	KindBox.SelectedIndex = 0;
	for (i = 1; i <= class'CD_Module_Training'.const.MAX_ZEDS; i++)
		CountBox.Values.AddItem(string(i));
	CountBox.SelectedIndex = 0;
	for (i = 0; i < Distances.Length; i++)
		DistBox.Values.AddItem(Distances[i] $ " m");
	DistBox.SelectedIndex = 1;

	KFGUI_Button(FindComponentID('Start')).ButtonText = StartText;
	KFGUI_Button(FindComponentID('Again')).ButtonText = AgainText;
	KFGUI_Button(FindComponentID('Stop')).ButtonText = StopText;
	KFGUI_Button(FindComponentID('Heal')).ButtonText = HealText;
	KFGUI_Button(FindComponentID('Dosh')).ButtonText = DoshText;
	KFGUI_Button(FindComponentID('StartWave')).ButtonText = WaveText;
	KFGUI_Button(FindComponentID('StartScene')).ButtonText = SceneText;

	SceneBox.Values = GetCDPC().TrainScenes;
	if (SceneBox.Values.Length == 0)
		SceneBox.Values.AddItem(NoSceneText);
	SceneBox.SelectedIndex = 0;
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

function DrawMenu()
{
	local CD_PlayerController PC;
	local float FontScalar, XL, YL;
	local array<string> L;
	local int i;

	Super.DrawMenu();
	PC = GetCDPC();
	WindowTitle = Title;

	if (WavesListed != PC.TrainWaves && PC.TrainWaves > 0)
	{
		WavesListed = PC.TrainWaves;
		WaveBox.Values.Length = 0;
		for (i = 1; i <= WavesListed; i++)
			WaveBox.Values.AddItem(string(i));
		WaveBox.SelectedIndex = WavesListed - 1;
	}
	GodButton.ButtonText = GodText $ ": " $ (PC.bTrainGod ? OnText : OffText);
	AmmoButton.ButtonText = AmmoText $ ": " $ (PC.bTrainAmmo ? OnText : OffText);

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
	DrawTextShadowHLeftVCenter(ZedLabel, 0.04 * CompPos[2], 0.077 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(CountLabel, 0.52 * CompPos[2], 0.077 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(DistLabel, 0.75 * CompPos[2], 0.077 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(AidLabel, 0.04 * CompPos[2], 0.336 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(WaveLabel, 0.04 * CompPos[2], 0.495 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(SceneLabel, 0.04 * CompPos[2], 0.660 * CompPos[3], FontScalar);
	DrawTextShadowHLeftVCenter(LastLabel, 0.04 * CompPos[2], 0.830 * CompPos[3], FontScalar);

	Canvas.DrawColor = class'CDTheme'.default.Text;
	ParseStringIntoArray(PC.TrainLast != "" ? PC.LocalizeSentence(PC.TrainLast) : NoLastText, L, "\n", true);
	for (i = 0; i < L.Length; i++)
		DrawTextShadowHLeftVCenter(L[i], 0.04 * CompPos[2], 0.880 * CompPos[3] + i * YL * 1.2, FontScalar);
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;

	PC = GetCDPC();
	switch (Sender.ID)
	{
		case 'Start':
			PC.ServerTrain(KindCodes[KindBox.SelectedIndex] @ (CountBox.SelectedIndex + 1) @ Distances[DistBox.SelectedIndex]);
			DoClose();
			break;
		case 'Again':
			PC.ServerTrain("again");
			DoClose();
			break;
		case 'Stop':
			PC.ServerTrain("stop");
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
	Version="1.0.0"
	bHideNavigation=true
	XPosition=0.27
	YPosition=0.18
	XSize=0.46
	YSize=0.62

	KindCodes=("SC","FP","QP","SC+FP","SC+FP+QP","HU","SI","HU+SI","BL","GF","CR","ST","CY","AL","BO","BA","TR")
	Distances=(5,10,15,20,30)

	Begin Object Class=KFGUI_ComboBox Name=KindSel
		ID="Kind"
		XPosition=0.04
		YPosition=0.126
		XSize=0.45
		YSize=0.067
	End Object
	Components.Add(KindSel)

	Begin Object Class=KFGUI_ComboBox Name=CountSel
		ID="Count"
		XPosition=0.52
		YPosition=0.126
		XSize=0.20
		YSize=0.067
	End Object
	Components.Add(CountSel)

	Begin Object Class=KFGUI_ComboBox Name=DistSel
		ID="Dist"
		XPosition=0.75
		YPosition=0.126
		XSize=0.21
		YSize=0.067
	End Object
	Components.Add(DistSel)

	Begin Object Class=KFGUI_Button Name=StartBtn
		ID="Start"
		XPosition=0.04
		YPosition=0.222
		XSize=0.36
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(StartBtn)

	Begin Object Class=KFGUI_Button Name=AgainBtn
		ID="Again"
		XPosition=0.42
		YPosition=0.222
		XSize=0.26
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(AgainBtn)

	Begin Object Class=KFGUI_Button Name=StopBtn
		ID="Stop"
		XPosition=0.70
		YPosition=0.222
		XSize=0.26
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(StopBtn)

	Begin Object Class=KFGUI_Button Name=GodBtn
		ID="God"
		XPosition=0.04
		YPosition=0.382
		XSize=0.27
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(GodBtn)

	Begin Object Class=KFGUI_Button Name=AmmoBtn
		ID="Ammo"
		XPosition=0.33
		YPosition=0.382
		XSize=0.27
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(AmmoBtn)

	Begin Object Class=KFGUI_Button Name=HealBtn
		ID="Heal"
		XPosition=0.62
		YPosition=0.382
		XSize=0.16
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(HealBtn)

	Begin Object Class=KFGUI_Button Name=DoshBtn
		ID="Dosh"
		XPosition=0.80
		YPosition=0.382
		XSize=0.16
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(DoshBtn)

	Begin Object Class=KFGUI_ComboBox Name=WaveSel
		ID="Wave"
		XPosition=0.04
		YPosition=0.545
		XSize=0.20
		YSize=0.067
	End Object
	Components.Add(WaveSel)

	Begin Object Class=KFGUI_Button Name=WaveBtn
		ID="StartWave"
		XPosition=0.27
		YPosition=0.541
		XSize=0.40
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(WaveBtn)

	Begin Object Class=KFGUI_ComboBox Name=SceneSel
		ID="Scene"
		XPosition=0.04
		YPosition=0.710
		XSize=0.62
		YSize=0.067
	End Object
	Components.Add(SceneSel)

	Begin Object Class=KFGUI_Button Name=SceneBtn
		ID="StartScene"
		XPosition=0.68
		YPosition=0.706
		XSize=0.28
		YSize=0.076
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(SceneBtn)
}
