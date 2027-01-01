class xUI_Navigation extends KFGUI_MultiComponent
	within xUI_MenuBase;

`include(CD_Log.uci)

var KFGUI_Button ClientMenuButton;
var KFGUI_Button AutoTraderMenuButton;
var KFGUI_Button CycleMenuButton;
var KFGUI_Button MatchSettingsMenuButton;
var KFGUI_Button ActionsMenuButton;
var KFGUI_Button CommandsMenuButton;
var KFGUI_Button PlayersMenuButton;
var KFGUI_Button RecordsMenuButton;
var KFGUI_Button AdminMenuButton;
var KFGUI_Button TrainingMenuButton;
var KFGUI_Button CloseButton;

var const string BrandText;   // shown at the top of the rail
var const float RailStart;    // rail left edge, as a fraction of this component's width
var const float FirstItemY;   // top of the first page button

public function InitMenu()
{
	local float XPos, Width;

	Super.InitMenu();

	Width = Outer.XPosition / Outer.XSize;
	XPos = Width * -1;
	Self.XPosition = XPos;
	Self.XSize = Width;
}

public function DrawMenu()
{
	local CD_PlayerController CDPC;

	Super.DrawMenu();
	DrawRail();

	CDPC = GetCDPC();

	// the buttons and their titles do not change: looked up once, only the state below is per frame

	if (ClientMenuButton == None)
	{
		ClientMenuButton = KFGUI_Button(FindComponentID('ClientMenuButton'));
		ClientMenuButton.ButtonText = CDPC.default.ClientMenuClass.default.Title;
	}
	ClientMenuButton.bDisabled = isThisMenu(CDPC.default.ClientMenuClass);
	ClientMenuButton.bSelected = ClientMenuButton.bDisabled;

	if (AutoTraderMenuButton == None)
	{
		AutoTraderMenuButton = KFGUI_Button(FindComponentID('AutoTraderMenuButton'));
		AutoTraderMenuButton.ButtonText = CDPC.default.AutoTraderMenuClass.default.Title;
	}
	AutoTraderMenuButton.bDisabled = isThisMenu(CDPC.default.AutoTraderMenuClass);
	AutoTraderMenuButton.bSelected = AutoTraderMenuButton.bDisabled;

	if (CycleMenuButton == None)
	{
		CycleMenuButton = KFGUI_Button(FindComponentID('CycleMenuButton'));
		CycleMenuButton.ButtonText = CDPC.default.CycleMenuClass.default.Title;
	}
	CycleMenuButton.bDisabled = isThisMenu(CDPC.default.CycleMenuClass);
	CycleMenuButton.bSelected = CycleMenuButton.bDisabled;

	if (MatchSettingsMenuButton == None)
	{
		MatchSettingsMenuButton = KFGUI_Button(FindComponentID('MatchSettingsMenuButton'));
		MatchSettingsMenuButton.ButtonText = CDPC.default.MatchSettingsMenuClass.default.Title;
	}
	MatchSettingsMenuButton.bDisabled = isThisMenu(CDPC.default.MatchSettingsMenuClass);
	MatchSettingsMenuButton.bSelected = MatchSettingsMenuButton.bDisabled;

	if (ActionsMenuButton == None)
	{
		ActionsMenuButton = KFGUI_Button(FindComponentID('ActionsMenuButton'));
		ActionsMenuButton.ButtonText = CDPC.default.ActionsMenuClass.default.Title;
	}
	ActionsMenuButton.bDisabled = isThisMenu(CDPC.default.ActionsMenuClass);
	ActionsMenuButton.bSelected = ActionsMenuButton.bDisabled;

	if (CommandsMenuButton == None)
	{
		CommandsMenuButton = KFGUI_Button(FindComponentID('CommandsMenuButton'));
		CommandsMenuButton.ButtonText = CDPC.default.CommandsMenuClass.default.Title;
	}
	CommandsMenuButton.bDisabled = isThisMenu(CDPC.default.CommandsMenuClass);
	CommandsMenuButton.bSelected = CommandsMenuButton.bDisabled;

	if (PlayersMenuButton == None)
	{
		PlayersMenuButton = KFGUI_Button(FindComponentID('PlayersMenuButton'));
		PlayersMenuButton.ButtonText = CDPC.default.PlayersMenuClass.default.Title;
	}
	PlayersMenuButton.bDisabled = isThisMenu(CDPC.default.PlayersMenuClass);
	PlayersMenuButton.bSelected = PlayersMenuButton.bDisabled;

	if (RecordsMenuButton == None)
	{
		RecordsMenuButton = KFGUI_Button(FindComponentID('RecordsMenuButton'));
		RecordsMenuButton.ButtonText = CDPC.default.RecordsMenuClass.default.Title;
	}
	RecordsMenuButton.bDisabled = isThisMenu(CDPC.default.RecordsMenuClass);
	RecordsMenuButton.bSelected = RecordsMenuButton.bDisabled;

	if (AdminMenuButton == None)
	{
		AdminMenuButton = KFGUI_Button(FindComponentID('AdminMenuButton'));
		AdminMenuButton.ButtonText = CDPC.default.AdminMenuClass.default.Title;
	}
	AdminMenuButton.bVisible = CDPC.hasAdminLevel();
	AdminMenuButton.bDisabled = isThisMenu(CDPC.default.AdminMenuClass);
	AdminMenuButton.bSelected = AdminMenuButton.bDisabled;

	// only in a Training match: the practice window or the trials
	if (TrainingMenuButton == None)
	{
		TrainingMenuButton = KFGUI_Button(FindComponentID('TrainingMenuButton'));
	}
	TrainingMenuButton.bVisible = GetCDGRI() != None && GetCDGRI().TrainInfo.bOn;
	if (TrainingMenuButton.bVisible)
	{
		TrainingMenuButton.ButtonText = GetCDGRI().TrainInfo.bCert ? class'xUI_CertMenu'.default.Title : class'xUI_TrainingMenu'.default.Title;
	}

	if (CloseButton == None)
	{
		CloseButton = KFGUI_Button(FindComponentID('CloseButton'));
		CloseButton.ButtonText = Outer.default.CloseButtonText;
	}
}

// The navigation rail sits flush against the left edge of the window:
// a panel with the mod name on top and the page buttons stacked below it.
private function DrawRail()
{
	local float X, W, H, BrandH, XL, YL, Sc;
	local GUIStyleBase Style;

	Style = Owner.CurrentStyle;
	X = CompPos[2] * RailStart;
	W = CompPos[2] - X;
	H = CompPos[3];
	BrandH = H * (FirstItemY - 0.01);

	Style.DrawPanel(X, 0, W, H, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Surface, 250));
	Style.FillBox(X, 0, W, BrandH, class'CDTheme'.default.Raised);
	Style.FillBox(X, BrandH - Style.Px(2), W, Style.Px(2), class'CDTheme'.default.Accent);

	Canvas.Font = Style.PickFont(Sc);
	Canvas.TextSize(BrandText, XL, YL, Sc, Sc);
	Canvas.DrawColor = class'CDTheme'.default.Accent;
	Canvas.SetPos(X + (W - XL) * 0.5, (BrandH - YL) * 0.5);
	Canvas.DrawText(BrandText, , Sc, Sc);
}

private function ButtonClicked(KFGUI_Button Sender)
{
	local CD_PlayerController CDPC;

	CDPC = GetCDPC();

	switch(Sender.ID)
	{
		case('ClientMenuButton'):
			if(!isThisMenu(CDPC.default.ClientMenuClass))
			{
				Owner.OpenMenu(CDPC.default.ClientMenuClass, true);
				DoClose();
			}
			break;
		case('AutoTraderMenuButton'):
			if(!isThisMenu(CDPC.default.AutoTraderMenuClass))
			{
				Owner.OpenMenu(CDPC.default.AutoTraderMenuClass, true);
				DoClose();
			}
			break;
		case('CycleMenuButton'):
			if(!isThisMenu(CDPC.default.CycleMenuClass))
			{
				Owner.OpenMenu(CDPC.default.CycleMenuClass, true);
				DoClose();
			}
			break;
		case('ActionsMenuButton'):
			if(!isThisMenu(CDPC.default.ActionsMenuClass))
			{
				Owner.OpenMenu(CDPC.default.ActionsMenuClass, true);
				DoClose();
			}
			break;
		case('MatchSettingsMenuButton'):
			if(!isThisMenu(CDPC.default.MatchSettingsMenuClass))
			{
				Owner.OpenMenu(CDPC.default.MatchSettingsMenuClass, true);
				DoClose();
			}
			break;
		case('CommandsMenuButton'):
			if(!isThisMenu(CDPC.default.CommandsMenuClass))
			{
				Owner.OpenMenu(CDPC.default.CommandsMenuClass, true);
				DoClose();
			}
			break;
		case('PlayersMenuButton'):
			if(!isThisMenu(CDPC.default.PlayersMenuClass))
			{
				Owner.OpenMenu(CDPC.default.PlayersMenuClass, true);
				DoClose();
			}
			break;
		case('RecordsMenuButton'):
			if(!isThisMenu(CDPC.default.RecordsMenuClass))
			{
				Owner.OpenMenu(CDPC.default.RecordsMenuClass, true);
				DoClose();
			}
			break;
		case('AdminMenuButton'):
			if(CDPC.hasAdminLevel() && !isThisMenu(CDPC.default.AdminMenuClass))
			{
				Owner.OpenMenu(CDPC.default.AdminMenuClass, true);
				DoClose();
			}
			break;
		case('TrainingMenuButton'):
			// the server sends what the window shows and opens it
			DoClose();
			CDPC.ServerTrain("");
			break;
		case('CloseButton'):
			DoClose();
			break;
		default:
			`cdlog("invalid button clicked: " $ Sender.ID);
			break;
	}
}

private function bool isThisMenu(class<KFGUI_Page> MenuClass)
{
	return Outer.default.ID == MenuClass.default.ID;
}

defaultproperties
{
	ID="NavigationBar"
	BrandText="CD EVOLVED"
	RailStart=0.08
	FirstItemY=0.075

	Begin Object Class=KFGUI_Button Name=ClientMenu
		XPosition=0.08
		YPosition=0.075
		XSize=0.92
		YSize=0.058
		ID="ClientMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(ClientMenu)

	Begin Object Class=KFGUI_Button Name=AutoTraderMenu
		XPosition=0.08
		YPosition=0.133
		XSize=0.92
		YSize=0.058
		ID="AutoTraderMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(AutoTraderMenu)

	Begin Object Class=KFGUI_Button Name=CycleMenu
		XPosition=0.08
		YPosition=0.191
		XSize=0.92
		YSize=0.058
		ID="CycleMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(CycleMenu)

	Begin Object Class=KFGUI_Button Name=MatchSettingsMenu
		XPosition=0.08
		YPosition=0.249
		XSize=0.92
		YSize=0.058
		ID="MatchSettingsMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(MatchSettingsMenu)

	Begin Object Class=KFGUI_Button Name=ActionsMenu
		XPosition=0.08
		YPosition=0.307
		XSize=0.92
		YSize=0.058
		ID="ActionsMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(ActionsMenu)

	Begin Object Class=KFGUI_Button Name=CommandsMenu
		XPosition=0.08
		YPosition=0.365
		XSize=0.92
		YSize=0.058
		ID="CommandsMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(CommandsMenu)

	Begin Object Class=KFGUI_Button Name=PlayersMenu
		XPosition=0.08
		YPosition=0.423
		XSize=0.92
		YSize=0.058
		ID="PlayersMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(PlayersMenu)

	Begin Object Class=KFGUI_Button Name=RecordsMenu
		XPosition=0.08
		YPosition=0.481
		XSize=0.92
		YSize=0.058
		ID="RecordsMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(RecordsMenu)

	Begin Object Class=KFGUI_Button Name=AdminMenu
		XPosition=0.08
		YPosition=0.539
		XSize=0.92
		YSize=0.058
		ID="AdminMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(AdminMenu)

	Begin Object Class=KFGUI_Button Name=TrainingMenu
		XPosition=0.08
		YPosition=0.597
		XSize=0.92
		YSize=0.058
		ID="TrainingMenuButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(TrainingMenu)

	Begin Object Class=KFGUI_Button Name=CloseButton
		XPosition=0.08
		YPosition=0.942
		XSize=0.92
		YSize=0.058
		ID="CloseButton"
		OnClickLeft=ButtonClicked
		TextColor=(R=255, G=255, B=255, A=255)
	End Object
	Components.Add(CloseButton)
}
