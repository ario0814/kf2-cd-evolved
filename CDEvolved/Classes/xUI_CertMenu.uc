//=============================================================================
// xUI_CertMenu (#75)
//=============================================================================
// The Perk Certification window: a button per trial with the player's best time,
// reference grade and tries on this map, stop, and the last result. Every button
// sends the words of !cdtrain, as in xUI_TrainingMenu. !cdtrain opens it.
//=============================================================================

class xUI_CertMenu extends xUI_MenuBase;

var protected KFGUI_Button TrialButtons[3];
var localized string HintText, RuleText, BestText, NoBestText, TriesText, GradeText, StopText, LastLabel, NoLastText;

function InitMenu()
{
	local int i;

	Super.InitMenu();
	for (i = 0; i < 3; i++)
		TrialButtons[i] = KFGUI_Button(FindComponentID(name("Trial" $ i)));
	KFGUI_Button(FindComponentID('Stop')).ButtonText = StopText;
}

function DrawMenu()
{
	local CD_PlayerController PC;
	local array<string> F, L;
	local float FontScalar, XL, YL;
	local string S;
	local int i;

	Super.DrawMenu();
	PC = GetCDPC();
	WindowTitle = Title;
	for (i = 0; i < 3; i++)
	{
		S = class'CD_Module_Cert'.default.Trials[i].Perk.default.PerkName;
		F.Length = 0;
		if (i < PC.CertRows.Length)
			ParseStringIntoArray(PC.CertRows[i], F, ";", false);
		if (F.Length >= 3)
		{
			S $= "   " $ (F[0] == "-" ? NoBestText : Repl(BestText, "%n", F[0]));
			if (F[1] != "-")
				S $= "   " $ Repl(GradeText, "%n", F[1]);
			S $= "   " $ Repl(TriesText, "%n", F[2]);
		}
		TrialButtons[i].ButtonText = S;
	}

	Canvas.Font = Owner.CurrentStyle.PickFont(FontScalar);
	Canvas.TextSize("ABC", XL, YL, FontScalar, FontScalar);
	Canvas.DrawColor = class'CDTheme'.default.TextMuted;
	DrawTextShadowHLeftFit(HintText, 0.04 * CompPos[2], 0.085 * CompPos[3], 0.93 * CompPos[2], FontScalar);
	DrawTextShadowHLeftFit(RuleText, 0.04 * CompPos[2], 0.140 * CompPos[3], 0.93 * CompPos[2], FontScalar);
	DrawTextShadowHLeftVCenter(LastLabel, 0.04 * CompPos[2], 0.735 * CompPos[3], FontScalar);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	ParseStringIntoArray(PC.TrainLast != "" ? PC.LocalizeSentence(PC.TrainLast) : NoLastText, L, "\n", true);
	for (i = 0; i < L.Length; i++)
		DrawTextShadowHLeftVCenter(L[i], 0.04 * CompPos[2], 0.790 * CompPos[3] + i * YL * 1.2, FontScalar);
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;

	PC = GetCDPC();
	switch (Sender.ID)
	{
		case 'Trial0': PC.ServerTrain(class'CD_Module_Cert'.default.Trials[0].Id); break;
		case 'Trial1': PC.ServerTrain(class'CD_Module_Cert'.default.Trials[1].Id); break;
		case 'Trial2': PC.ServerTrain(class'CD_Module_Cert'.default.Trials[2].Id); break;
		case 'Stop':   PC.ServerTrain("stop"); break;
	}
	DoClose();
}

defaultproperties
{
	ID="CertMenu"
	Version="1.0.0"
	bHideNavigation=true
	bTrainKeyCloses=true
	XPosition=0.26
	YPosition=0.22
	XSize=0.48
	YSize=0.54

	Begin Object Class=KFGUI_Button Name=Trial0Btn
		ID="Trial0"
		XPosition=0.04
		YPosition=0.200
		XSize=0.92
		YSize=0.10
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Trial0Btn)

	Begin Object Class=KFGUI_Button Name=Trial1Btn
		ID="Trial1"
		XPosition=0.04
		YPosition=0.325
		XSize=0.92
		YSize=0.10
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Trial1Btn)

	Begin Object Class=KFGUI_Button Name=Trial2Btn
		ID="Trial2"
		XPosition=0.04
		YPosition=0.450
		XSize=0.92
		YSize=0.10
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Trial2Btn)

	Begin Object Class=KFGUI_Button Name=StopBtn
		ID="Stop"
		XPosition=0.04
		YPosition=0.585
		XSize=0.36
		YSize=0.09
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(StopBtn)
}
