//=============================================================================
// xUI_RogueliteMenu (#65)
//=============================================================================
// The 3 Roguelite cards of this trader time: a button each, with what the card
// adds and what that kind gives now, and the seconds left to pick. The server
// opens it (CD_PlayerController.ClientRogueOffer) and closes it when the card
// is taken or the time runs out; closing it by hand keeps the offer, and
// !cdcard opens it again.
//=============================================================================

class xUI_RogueliteMenu extends xUI_MenuBase;

var protected KFGUI_Button CardButtons[3];
var localized string NowText, TimeText, HintText;

function InitMenu()
{
	Super.InitMenu();
	CardButtons[0] = KFGUI_Button(FindComponentID('Card0'));
	CardButtons[1] = KFGUI_Button(FindComponentID('Card1'));
	CardButtons[2] = KFGUI_Button(FindComponentID('Card2'));
	KFGUI_TextLabel(FindComponentID('Hint')).SetText(HintText);
}

function DrawMenu()
{
	local CD_PlayerController PC;
	local int i, Kind, Left;
	local string S;

	Super.DrawMenu();
	PC = GetCDPC();
	Left = Max(0, int(PC.RogueEnds - PC.WorldInfo.TimeSeconds));
	WindowTitle = Title @ "-" @ Repl(TimeText, "%n", string(Left));
	for (i = 0; i < 3; i++)
	{
		if (i >= PC.RogueOffer.Length)
		{
			CardButtons[i].bDisabled = true;
			CardButtons[i].ButtonText = "-";
			continue;
		}
		Kind = PC.RogueOffer[i];
		S = (i + 1) $ ".  " $ Localize("CD_Module_Roguelite", "Card_" $ Kind, "CDEvolved")
			$ "  " $ Localize("CD_Module_Roguelite", "Effect_" $ Kind, "CDEvolved");
		if (Kind < PC.RogueTotals.Length && PC.RogueTotals[Kind] > 0)
			S $= "  " $ Repl(NowText, "%n", PC.RogueTotals[Kind] $ "%");
		CardButtons[i].bDisabled = (Left <= 0);
		CardButtons[i].ButtonText = S;
	}
	if (Left <= 0 && PC.RogueOffer.Length > 0)
		DoClose();
}

function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController PC;

	PC = GetCDPC();
	switch (Sender.ID)
	{
		case 'Card0': PC.ServerRogueChoose(PC.RogueWave, 0); break;
		case 'Card1': PC.ServerRogueChoose(PC.RogueWave, 1); break;
		case 'Card2': PC.ServerRogueChoose(PC.RogueWave, 2); break;
	}
}

defaultproperties
{
	ID="RogueliteMenu"
	Version="1.0.0"
	bHideNavigation=true
	XPosition=0.28
	YPosition=0.30
	XSize=0.44
	YSize=0.34

	Begin Object Class=KFGUI_TextLabel Name=HintLabel
		ID="Hint"
		XPosition=0.05
		YPosition=0.08
		XSize=0.90
		YSize=0.14
	End Object
	Components.Add(HintLabel)

	Begin Object Class=KFGUI_Button Name=Card0Box
		ID="Card0"
		XPosition=0.05
		YPosition=0.26
		XSize=0.90
		YSize=0.18
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Card0Box)

	Begin Object Class=KFGUI_Button Name=Card1Box
		ID="Card1"
		XPosition=0.05
		YPosition=0.49
		XSize=0.90
		YSize=0.18
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Card1Box)

	Begin Object Class=KFGUI_Button Name=Card2Box
		ID="Card2"
		XPosition=0.05
		YPosition=0.72
		XSize=0.90
		YSize=0.18
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(Card2Box)
}
