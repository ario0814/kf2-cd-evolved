class CD_GFxHudWrapper extends CustomGFxHudWrapper;

var class<KFScoreBoard> ScoreboardClass;
var KFScoreBoard Scoreboard;

var transient OnlineSubsystem OnlineSub;
var transient array<byte> WasNewlyAdded;
var transient array<string> NewItems;
var transient bool bLoadedInitItems;

var class<xUI_Console> ConsoleClass;
var transient GameViewportClient ClientViewport;
var transient Console OrgConsole;
var transient xUI_Console NewConsole;

var CD_PlayerController CDPC;
var CD_GameReplicationInfo CDGRI;
var CD_DroppedPickup WeaponPickup;

var const FontRenderInfo MyFontRenderInfo;
var const Texture2D BackgroundTexture;
var const Texture2D WeaponAmmoIcon, WeaponWeightIcon;
var const float MaxWeaponPickupDist;
var const float WeaponPickupScanRadius;
var const float ZedScanRadius;
var const float WeaponIconSize;
var const float WeaponFontScale;
var const color WeaponIconColor,WeaponOverweightIconColor;

var Vector2D WaveInfoLoc, WaveInfoSize;
var float TextScale;

var string MyStats;
var float ReceivedTime;
var int VoteLeftTime;
var array<string> DefaultCDTips;
var string CurTip;
var float LastTipReloadTime;

var array<KFPathnode> PathnodeCache;

// Training: the distance lines of the practice map
/* A room of the practice map with distances on its floor. Back, Front, SideL and SideR (from the first player's place,
   looking along X) are a part with no wall in it: the lines are in it and only drawn for a player in it, so that none is
   seen through a wall, and no trace is needed. (TAKEDOWN has one, the screen the zeds come from, behind the last line) */
struct DistanceRoom
{
	var name Place;    // the tag of the first player's place
	var vector From;   // where that is; the distances are counted from here
	var float Back, Front, SideL, SideR;
	var int Last;      // the last line, in meters
	var float Half;    // a line goes at most this far to each side
};
var const array<DistanceRoom> DistanceRooms;
var array<DistanceRoom> RoomsHere;   // those of this map; empty on any other map
var bool bRoomsRead;
var const color DistanceLineColor, DistanceTextColor;

var localized string ItemDropPrefix;
var localized string SpectatorTitle, SpectatorDead, SpectatorWave, SpectatorLoop, SpectatorZeds;
var localized string WaveInfoBasic;
var localized string WaveInfoTrader;
var localized string WaveInfoBoss;
var localized string CDSettingsString;
var localized string SpectatorsString;
var localized array<string> CDTips;

// Practice HUD (ROADMAP #2) and death recap (ROADMAP #3)
var localized string TeamPlanTitle, TeamPlanNeedString, TeamPlanSpareString, TeamPlanNoneString, TeamPlanWeaponsString, TeamPlanHeavyString, TeamPlanHint;
var localized string DirState1, DirState2, DirState3, DirState4, DirPaceString, DirRoomString;
var localized string ModeReturnsString, ModeNoReturnString, ModeRetryString;
var localized string RushTitle, RushStageString, RushNextString, RushTimeString;
var localized string TrainTitle, TrainHintString, TrainLeftString, TrainTimeString;
var localized string TrainKeyString, TrainRunString, TrainRunEndlessString, TrainNowString, TrainResultString, TrainBestString, TrainLastString, TrainNextString, TrainPausedString, TrainReferenceString;
var localized string CertHintString, CertKeyString, CertStageString, CertDiffString; // #75
var localized string ChaosTitle, ChaosWarnString, ChaosLeftString, ChaosMarkString;
var localized string TeamHUDTitle, TeamHUDDeadString;
var localized string PracticeHUDTitle, PracticeAliveString, PracticeLargeString, PracticeRemainingString;
var localized string PracticeSpawnedString, PracticeNextString, PracticeRandomString, PracticeLeftoverString;
var localized string DeathRecapTitle;
// dynamic difficulty (#39)
var localized string DiffHUDTitle, DiffLoadString, DiffLastString, DiffGeneratedString;
var localized string DiffModeText[3];
var localized string DiffReasonText[11];
var localized string VoteTitle, VoteRetryString, VoteProfileString, VoteCountString, VoteKeyString, VoteDoneString;
var const float DeathRecapSeconds;

const MAX_DRAW_DISTANCE = 15;
const TIP_REFRESH_DELAY = 5.f;

simulated function PostBeginPlay()
{
	Super.PostBeginPlay();	

	CDPC = CD_PlayerController(Owner);
	SetupCDGRI();

	OnlineSub = class'GameEngine'.static.GetOnlineSubsystem();
	if (OnlineSub!=None)
	{
		OnlineSub.AddOnInventoryReadCompleteDelegate(SearchInventoryForNewItem);
		SetTimer(60,false,'SearchInventoryForNewItem');
	}
	
	SetTimer(240.f,false,'CheckForItems');
//	SetTimer(0.1, true, 'CheckForWeaponPickup');
}

function SetupCDGRI()
{
	CDGRI = CD_GameReplicationInfo(CDPC.WorldInfo.GRI);
	
	if(CDGRI == none)
	{
		SetTimer(1.f, false, 'SetupCDGRI');
	}
}

function bool MainMenuIsOpen()
{
	return CDPC != none && CDPC.MyGfxManager != none && CDPC.MyGFxManager.bMenusOpen && CDPC.MyGFxManager.bMenusActive && KFGFxMenu_Trader(CDPC.MyGFxManager.CurrentMenu) == None;
}

function PostRender()
{
	Super.PostRender();

	if(CDPC != none && CDGRI != none)
	{
		if(CDPC.myHUD.bShowHUD)
		{
			if(CDPC.bShowVolumes)
				DrawVolumesNumber();

			if( !CDPC.bCinematicMode && CDGRI.bTraderIsOpen && CDPC.ShowPickupInfo )
				DrawWeaponPickupInfo();
		}

		if(CDPC.bShowPathNodes)
			DrawPathsNumber();

		if(Scoreboard.bVisible || MainMenuIsOpen())
			DrawTips();

		if(MainMenuIsOpen())
		{
			if(CD_GFxMenu_StartGame(CDPC.MyGFxManager.CurrentMenu) != none)
			{
				DrawCDSettings();
				DrawSpectatorsInfo();
			}

			if(CDGRI.bMatchHasBegun && !CDGRI.bMatchIsOver && !CDGRI.bRoundIsOver && CDPC.PlayerReplicationInfo.bWaitingPlayer)
			{
				DrawWaveInfo();
			}
		}
		else if (!CDPC.PlayerReplicationInfo.bWaitingPlayer && CDPC.myHUD.bShowHUD)
		{
			// first, so that the panels lie over the lines
			if(CDGRI.TrainInfo.bOn && !CDGRI.TrainInfo.bCert && CDGRI.bTraderIsOpen && !CDGRI.bMatchIsOver && !AnythingIsOpen())
				DrawDistanceLines();

			if(!CDGRI.bWaveIsActive && CDPC.WaveEndStats && MyStats != "")
			{
				DrawExtraContainer(class'KFGame.KFGFxMenu_PostGameReport'.default.PlayerStatsString, MyStats);
			}
			DrawVoteLeftTime();

			if(CDPC.PlayerReplicationInfo.bOnlySpectator)
				DrawSpectatorOverlay();

			if(CDGRI.VoteInfo.Kind != 0)
				DrawCDVote();

			if(CDPC.ShowPracticeHUD && CDGRI.PracticeInfo.bActive)
				DrawPracticeHUD();

			if(CDGRI.DiffInfo.bLatched && !CDGRI.DiffInfo.bHide && (CDGRI.DiffInfo.Mode != 0 || CDGRI.DiffInfo.bGenerated) && !CDGRI.bMatchIsOver)
				DrawDifficultyHUD(CDPC.ShowPracticeHUD && CDGRI.PracticeInfo.bActive);

			if(CDGRI.ChaosInfo.Phase != 0)
				DrawChaos();

			if(CDGRI.RushInfo.Stages != 0 && CDGRI.RushInfo.Stage != 0 && !CDGRI.bMatchIsOver)
				DrawBossRush();

			if((CDGRI.ModeInfo.Kind != 0 || CDGRI.DirInfo.Kind != 0) && !CDGRI.bMatchIsOver)
				DrawModePanels();

			if(CDGRI.TrainInfo.bOn && CDGRI.bTraderIsOpen && !CDGRI.bMatchIsOver && !StandardScoresOpen())
				DrawTraining();

			if(CDGRI.bTraderIsOpen && !CDGRI.bMatchIsOver && !CDPC.bHideTeamPlan)
				DrawTeamPlan();

			if(CDGRI.bWaveIsActive && CDPC.bShowTeamHUD)
				DrawTeamHUD();

			if(CDPC.DeathRecapText != "" && CDPC.WorldInfo.TimeSeconds - CDPC.DeathRecapTime < DeathRecapSeconds
				&& (CDPC.Pawn == none || !CDPC.Pawn.IsAliveAndWell()))
				DrawContainer(DeathRecapTitle, CDPC.DeathRecapText, Canvas.ClipX * 0.70, Canvas.ClipY * 0.36); // right side: the chat sits on the left
		}
	}
}

function LaunchHUDMenus()
{
	Scoreboard = KFScoreBoard(GUIController.InitializeHUDWidget(ScoreboardClass));
	Scoreboard.SetVisibility(false);

	InitializeHUD();
}

function InitializeHUD()
{
    if(KFPlayerOwner == none || KFPlayerOwner.PlayerReplicationInfo == none || KFPlayerOwner.MyGFxManager == none || HudMovie == none)
    {
        if(KFPlayerOwner != none && KFPlayerOwner.PlayerReplicationInfo != none && KFPlayerOwner.MyGFxManager != none && KFPlayerOwner.PlayerReplicationInfo.bOnlySpectator && (KFPlayerOwner.MyGFxManager.PartyWidget == none || KFPlayerOwner.MyGFxManager.PartyWidget.PartyChatWidget == none))
        {
        	KFPlayerOwner.MyGFxManager.ToggleMenus();
        }
        SetTimer(1.0, false, 'InitializeHUD');
        return;
    }

    ClientViewport = LocalPlayer(PlayerOwner.Player).ViewportClient;
    
    if(ClientViewport != none)
    {
    	CreateAndSetConsoleReplacement();
    }
}

final protected function CreateAndSetConsoleReplacement()
{
    local xUI_Console LeftOver;

    if(ConsoleClass == none)
   		return;
    
    if(NewConsole == none)
    {
        // #24: a CD console left over from the previous map: go back to the engine's own first
        LeftOver = xUI_Console(ClientViewport.ViewportConsole);
        if(LeftOver != none && LeftOver.OriginalConsole != none)
        {
            ClientViewport.ViewportConsole = LeftOver.OriginalConsole;
            LeftOver.OriginalConsole.__OnReceivedNativeInputKey__Delegate = LeftOver.OriginalConsole.InputKey;
            LeftOver.OriginalConsole.__OnReceivedNativeInputChar__Delegate = LeftOver.OriginalConsole.InputChar;
        }
        NewConsole = new (ClientViewport) ConsoleClass;
        NewConsole.Initialized();
        OrgConsole = ClientViewport.ViewportConsole;
    }
    OrgConsole.__OnReceivedNativeInputKey__Delegate = NewConsole.InputKey;
    OrgConsole.__OnReceivedNativeInputChar__Delegate = NewConsole.InputChar;
    ClientViewport.ViewportConsole = NewConsole;   
}

exec function SetShowScores(bool bNewValue)
{
	if (Scoreboard != None && !CDPC.UseVanillaScoreboard && !(CDGRI != None && (CDGRI.FeatureOffMask & 1) != 0)){
		Scoreboard.SetVisibility(bNewValue);
	}
	else Super.SetShowScores(bNewValue);
}

/* ====================================================================
	 Item Drop during a match
	==================================================================== */


simulated function Destroyed()
{
	Super.Destroyed();
	ResetConsole();
	if(GUIController != none)
	{
		GUIController.Destroy();
	}

	NotifyLevelChange();
}

final function ResetConsole()
{
    if(OrgConsole == none || ClientViewport.ViewportConsole == OrgConsole)
    {
        return;
    }
    ClientViewport.ViewportConsole = OrgConsole;
    OrgConsole.__OnReceivedNativeInputKey__Delegate = OrgConsole.InputKey;
    OrgConsole.__OnReceivedNativeInputChar__Delegate = OrgConsole.InputChar;  
}

simulated final function NotifyLevelChange()
{
	if (OnlineSub!=None)
	{
		OnlineSub.ClearOnInventoryReadCompleteDelegate(SearchInventoryForNewItem);
		OnlineSub = None;
	}
}

simulated function SearchInventoryForNewItem()
{
	local int i,j;

	if (WasNewlyAdded.Length!=OnlineSub.CurrentInventory.Length)
		WasNewlyAdded.Length = OnlineSub.CurrentInventory.Length;
	for (i=0; i<OnlineSub.CurrentInventory.Length; ++i)
	{
		if (OnlineSub.CurrentInventory[i].NewlyAdded==1 && WasNewlyAdded[i]==0)
		{
			WasNewlyAdded[i] = 1;
			if (WorldInfo.TimeSeconds<80.f || !bLoadedInitItems) // Skip initial inventory.
				continue;
			j = OnlineSub.ItemPropertiesList.Find('Definition', OnlineSub.CurrentInventory[i].Definition);

			if (j != INDEX_NONE)
			{
				NewItems.Insert(0,1);
				NewItems[0] = OnlineSub.ItemPropertiesList[j].Name;
				CDPC.TeamMessage(none, ItemDropPrefix @ NewItems[0], 'System');
			}
		}
	}
	bLoadedInitItems = true;
}

simulated function CheckForItems()
{
	if (CDPC.DropItem && CDGRI!=none)
		CDGRI.ProcessChanceDrop();
	SetTimer(240.f,false,'CheckForItems');
}

/* ====================================================================
	 Additional Render System
	==================================================================== */

function DrawVolumesNumber()
{
	local KFSpawnVolume KFSV;

	foreach WorldInfo.AllActors(Class'KFSpawnVolume', KFSV)
	{
		DrawActorNumber(KFSV);
	}
}

function DrawPathsNumber()
{
	local KFPathnode N;

	if(PathnodeCache.length == 0)
	{
		CachePathnodes();
	}
	
	foreach PathnodeCache(N)
	{
		DrawActorNumber(N);
	}
}

function CachePathnodes()
{
	local KFPathnode N;
	
	ForEach WorldInfo.AllNavigationPoints( class 'KFPathnode', N )
	{
		PathnodeCache.AddItem(N);
	}
}

function DrawActorNumber(Actor A)
{
	local vector ScreenPos;
	local float Sc, Hight, Width, MarginX, MarginY;
	local string S;
	local Canvas C;

	if(!InDrawRange(A, ScreenPos))
	{
		return;
	}

	C = Canvas;
	S = string(A.name);

	C.Font = GUIStyle.PickFont(Sc);
	C.TextSize(S, Width, Hight, Sc, Sc);
	C.DrawColor = class'CDTheme'.default.Backdrop;
	MarginX = Width * 0.125 * 0.5;
	MarginY = Hight * 0.125 * 0.5;
	Width *= 1.125;
	Hight *= 1.125;
	GUIStyle.DrawRectBox(ScreenPos.X - MarginX, ScreenPos.Y - MarginY, Width, Hight, 8.f, 0);
	C.SetDrawColor(255, 255, 255, 255);
	DrawTextShadowHVCenter(S, ScreenPos.X - MarginX, ScreenPos.Y - MarginY, Width, Sc);
}

function DrawTextShadowHVCenter(string Str, float XPos, float YPos, float BoxWidth, float FontScalar)
{
	local float TextWidth;
	local float TextHeight;

	Canvas.TextSize(Str, TextWidth, TextHeight, FontScalar, FontScalar);

	GUIStyle.DrawTextShadow(Str, XPos + (BoxWidth - TextWidth)/2 , YPos, 1, FontScalar);
}

function bool InDrawRange(Actor A, out vector ScreenPos, optional vector PosOffset)
{
	local Canvas C;
	local vector CamLoc;
	local rotator CamRot;
	local float CamDot;

	C = Canvas;
	ScreenPos = C.Project(A.Location + PosOffset);

	if(ScreenPos.X < 0.f || ScreenPos.X > C.ClipX || ScreenPos.Y < 0.f || ScreenPos.Y > C.ClipY)
		return false;

	CDPC.GetPlayerViewPoint(CamLoc, CamRot);

	if(VSizeSq(A.location - CamLoc) > MAX_DRAW_DISTANCE*(10**5))
		return false; // Skip distant actors

	CamDot = vector(CamRot) Dot (A.location - CamLoc);
	if(CamDot < 0.5)
		return false; // Skip actors out of cam range

	return true;
}

/* ====================================================================
	 Weapon Pickup
	==================================================================== */

function DrawWeaponPickupInfo()
{
	local Canvas C;
	local CD_DroppedPickup CDDP;
	local vector ScreenPos, CamLoc;
	local rotator CamRot;
	local bool bHasAmmo, bCanCarry;
	local string WeapText, AmmoText, WeightText, OwnerText;
	local color IconColor, TextColor;
	local float IconSize, XL, YL, Sc, defaultSc;
	local array<float> tempXL, tempYL;
	local float PosX, PosY, Width, Height, OffsetX, OffsetY;
	local Texture2D WeapIcon, AmmoIcon, Avatar;
	local KFInventoryManager KFIM;
	local Inventory Inv;
	local class<KFWeapon> WeapClass;

	C = Canvas;
	C.Font = GUIStyle.PickFont(defaultSc);
	CDPC.GetPlayerViewPoint(CamLoc, CamRot);

	foreach CollidingActors(class'CDEvolved.CD_DroppedPickup', CDDP, MAX_DRAW_DISTANCE*100, CamLoc)
	{
		if(CDDP.Velocity.Z == 0 && InDrawRange(CDDP, ScreenPos, vect(0,0,25)) && CDDP.bGlowRef)
		{
			// Intro
			tempXL.length=0;
			tempYL.length=0;
			Sc = defaultSc * Lerp(1, 0.3, VSizeSq(CDDP.location - CamLoc)/(MAX_DRAW_DISTANCE*(10**5)));
			bHasAmmo = CDDP.MagazineAmmo[0] >= 0;
			C.TextSize("ABC", XL, IconSize, Sc, Sc);
			//ResModifier = CDDP.WorldInfo.static.GetResolutionBasedHUDScale();
			//IconSize = WeaponIconSize * WeaponFontScale * ResModifier * (Sc);
			Height = 0;

			// Weapon
			if(CDDP.InventoryClass.default.ItemName != "")
			{
				WeapText = CDDP.InventoryClass.default.ItemName;
				C.TextSize(WeapText, XL, YL, Sc, Sc);
				tempXL.AddItem(XL);
				Width = XL;
				tempYL.AddItem(FMax(IconSize, YL));
				Height += tempYL[tempYL.length-1];
			}
			// Ammo
			if (bHasAmmo)
			{
				AmmoText = CDDP.GetAmmoText();
				C.TextSize(AmmoText, XL, YL, Sc, Sc);
				tempXL.AddItem(XL);
				Width = FMax(Width, XL);
				tempYL.AddItem(FMax(IconSize, YL));
				Height += tempYL[tempYL.length-1];
			}
			// Weight
			WeightText = CDDP.GetWeightText(CDPC.Pawn);
			C.TextSize(WeightText, XL, YL, Sc, Sc);
			tempXL.AddItem(XL);
			Width = FMax(Width, XL);
			tempYL.AddItem(FMax(IconSize, YL));
			Height += tempYL[tempYL.length-1];
			// Owner
			if (CDDP.OriginalOwnerPlayerName != "")
			{
				OwnerText = CDDP.OriginalOwnerPlayerName;
				C.TextSize(OwnerText, XL, YL, Sc, Sc);
				tempXL.AddItem(XL);
				Width = FMax(Width, XL);
				tempYL.AddItem(FMax(IconSize, YL));
				Height += tempYL[tempYL.length-1];
			}

			// Background
			Width += IconSize*2.5;
			OffsetX = Width * 0.125;
			OffsetY = Height * 0.125;
			Width += OffsetX*2;
			Height += OffsetY*2;
			PosX = ScreenPos.X - Width*0.5;
			PosY = ScreenPos.Y - Height*0.5;
			if(C.ClipX < PosX + Width || PosX < 0)
			{
				continue;
			}

			GUIStyle.DrawPanel(PosX, PosY, Width, Height, class'CDTheme'.static.WithAlpha(class'CDTheme'.default.Backdrop, 190));

			PosY += OffsetY;
			// Weapon
			if(CDDP.InventoryClass.default.ItemName != "")
			{
				PosX = ScreenPos.X - (tempXL[0] + IconSize*2.5)*0.5;
				C.DrawColor = WeaponIconColor;
				C.SetPos(PosX, PosY);
				WeapIcon = Texture2D(class'CD_Object'.static.SafeLoadObject(CDDP.IconPath, class'Texture2D'));
				C.DrawTile(WeapIcon, IconSize*2, IconSize, 0, 0, 256, 128);

				C.SetDrawColor(250, 250, 250, 255);
				GUIStyle.DrawTextShadow(WeapText, PosX + IconSize*2.5, PosY, 1, Sc);
				tempXL.Remove(0,1);
				PosY += tempYL[0];
				tempYL.Remove(0,1);
			}

			// Ammo
			if(bHasAmmo)
			{
				if(CDDP.IsLowAmmo())
				{
					IconColor = WeaponOverweightIconColor;
					TextColor = WeaponOverweightIconColor;
				}
				else
				{
					IconColor = WeaponIconColor;
					TextColor = MakeColor(250, 250, 250, 255);
				}

				PosX = ScreenPos.X - (tempXL[0] + IconSize*1.5)*0.5;
				C.DrawColor = IconColor;
				C.SetPos(PosX, PosY + IconSize*0.25);
				if(KFWeapon(CDDP.Inventory) != none)
				{
					AmmoIcon = KFWeapon(CDDP.Inventory).FireModeIconPaths[0];
				}
				else
				{
					AmmoIcon = WeaponAmmoIcon;
				}
				C.DrawTile(AmmoIcon, IconSize, IconSize*0.5, 0, 0, 256, 128);

				C.DrawColor = TextColor;
				GUIStyle.DrawTextShadow(AmmoText, PosX + IconSize*1.5, PosY, 1, Sc);
				tempXL.Remove(0,1);
				PosY += tempYL[0];
				tempYL.Remove(0,1);
			}

			// Weight
			PosX = ScreenPos.X - (tempXL[0] + IconSize*1.5)*0.5;
			bCanCarry = true;
			if(CDPC.Pawn != none)
			{
				KFIM = KFInventoryManager(CDPC.Pawn.InvManager);
				if(KFIM != none)
				{
					WeapClass = class<KFWeapon>(CDDP.InventoryClass);
					if (KFIM.CanCarryWeapon(WeapClass, CDDP.UpgradeLevel))
					{
						if (WeapClass.default.DualClass != None)
							bCanCarry = !KFIM.ClassIsInInventory(WeapClass.default.DualClass, Inv);
						else
							bCanCarry = !KFIM.ClassIsInInventory(WeapClass, Inv);
					}
					else
					{
						bCanCarry = false;
					}
				}
			}

			C.DrawColor = bCanCarry ? WeaponIconColor : WeaponOverweightIconColor;
			C.SetPos(PosX, PosY);
			C.DrawTile(WeaponWeightIcon, IconSize, IconSize, 0, 0, 256, 256);

			C.DrawColor = bCanCarry ? MakeColor(250, 250, 250, 255) : WeaponOverweightIconColor;
			GUIStyle.DrawTextShadow(WeightText, PosX + IconSize*1.5, PosY, 1, Sc);
			tempXL.Remove(0,1);
			PosY += tempYL[0];
			tempYL.Remove(0,1);

			// Owner
			if (CDDP.OriginalOwnerPlayerName != "")
			{
				C.SetDrawColor(250, 250, 250, 255);
				Avatar = CDDP.OriginalOwner.Avatar;
				if( (Avatar != none && Avatar == class'KFScoreBoard'.default.DefaultAvatar) ||
					(Avatar == none && !CDDP.OriginalOwner.bBot) )
				{
					class'KFScoreBoard'.static.CheckAvatar(KFPlayerReplicationInfo(CDDP.OriginalOwner), CDPC);
				}

				PosX = ScreenPos.X - (tempXL[0] + IconSize*1.5)*0.5;
				C.SetPos(PosX, PosY);
				C.DrawTile(Avatar, IconSize, IconSize, 0, 0, CDDP.OriginalOwner.Avatar.SizeX, CDDP.OriginalOwner.Avatar.SizeY);
				GUIStyle.DrawTextShadow(OwnerText, PosX + IconSize*1.5, PosY, 1, Sc);
			}
		}
	}
}	

/* ====================================================================
	 Wave Info
	==================================================================== */

function DrawWaveInfo()
{
	local float RX, RY;
	local string WaveInfoText;
	local float FontScale, TextWidth, TextHeight, TextOffsetY;
	local Canvas C;

	C = Canvas;

	RX = Canvas.SizeX / 1920.0;
	RY = Canvas.SizeY / 1080.0;

	WaveInfoLoc.X = default.WaveInfoLoc.X * RX;
	WaveInfoLoc.Y = default.WaveInfoLoc.Y * RY;
	WaveInfoSize.X = default.WaveInfoSize.X * RX;
	WaveInfoSize.Y = default.WaveInfoSize.Y * RY;

	if(KFGRI == none) KFGRI = KFGameReplicationInfo(CDPC.WorldInfo.GRI);
	WaveInfoText = "(" $ KFGRI.WaveNum $ "/" $ KFGRI.GetFinalWaveNum() $ ")";
		
	if (KFGRI.bTraderIsOpen)
	{
		WaveInfoText @= (WaveInfoTrader @ GetTimeString(KFGRI.GetTraderTimeRemaining()));
	}
	else
	{
		// Check if this is an endless objective wave
		if (KFGRI.IsBossWave())
			WaveInfoText @= WaveInfoBoss;
		else
			WaveInfoText @= (WaveInfoBasic @ KFGRI.AIRemaining);
	}
	
	// Setup the font and scaling
	C.Font = GUIStyle.PickFont(FontScale);
	FontScale = class'KFGame.KFGameEngine'.static.GetKFFontScale() * TextScale;
	C.TextSize(WaveInfoText, TextWidth, TextHeight, FontScale, FontScale);
	TextOffsetY = (WaveInfoSize.Y - TextHeight) * 0.5;

	// Draw the info box
	GUIStyle.DrawPanel(WaveInfoLoc.X, WaveInfoLoc.Y, WaveInfoSize.X, WaveInfoSize.Y, class'CDTheme'.default.Backdrop);
	GUIStyle.FillBox(WaveInfoLoc.X, WaveInfoLoc.Y, GUIStyle.Px(4), WaveInfoSize.Y, class'CDTheme'.default.Accent);
	
	// And the text
	C.SetDrawColor(255, 255, 255, 255);
	GUIStyle.DrawTextShadow(WaveInfoText, WaveInfoLoc.X + (0.04 * WaveInfoSize.X), WaveInfoLoc.Y + TextOffsetY, 1, FontScale);
}

/* #66 Labs Chaos: the event announced or running, and a mark over the bounty */
function DrawChaos()
{
	local string Body, Key;
	local vector P;
	local float Sc, XL, YL;

	Key = string(CDGRI.ChaosInfo.Kind);
	Body = Localize("CD_Module_Chaos", "Name_" $ Key, "CDEvolved") $ "  "
		$ Repl(CDGRI.ChaosInfo.Phase == 1 ? ChaosWarnString : ChaosLeftString, "%n", string(CDGRI.ChaosInfo.Secs))
		$ "\n" $ Localize("CD_Module_Chaos", "Effect_" $ Key, "CDEvolved");
	if (CDGRI.ChaosInfo.Target != None)
		Body $= "\n" $ ChaosMarkString $ ": " $ CDGRI.ChaosInfo.Target.static.GetLocalizedName();
	DrawContainer(ChaosTitle, Body, Canvas.ClipX * 0.42, Canvas.ClipY * 0.05);

	if (CDGRI.ChaosInfo.Target != None && CDGRI.ChaosInfo.Target.IsAliveAndWell()
		&& InDrawRange(CDGRI.ChaosInfo.Target, P, vect(0,0,1) * (CDGRI.ChaosInfo.Target.GetCollisionHeight() + 30)))
	{
		Canvas.Font = GUIStyle.PickFont(Sc);
		Canvas.TextSize(ChaosMarkString, XL, YL, Sc, Sc);
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		GUIStyle.DrawTextShadow(ChaosMarkString, P.X - XL * 0.5, P.Y - YL, 1, Sc);
	}
}

/* Labs Boss Rush (#67): the stage and its boss (the next one while the trader is open), and the fight time.
   In the practice HUD's place, which a boss wave never shows; the game's boss bar is at the top. */
/* Labs Hardcore (own returns), Casual (the team's retries) and Director (the state of the wave) */
function DrawModePanels()
{
	local float X, Y;

	X = 0.023;
	Y = 0.36;
	if (CDPC.ShowPracticeHUD && CDGRI.PracticeInfo.bActive)
		Y += 0.17;
	if (CDGRI.DiffInfo.bLatched && !CDGRI.DiffInfo.bHide && (CDGRI.DiffInfo.Mode != 0 || CDGRI.DiffInfo.bGenerated))
		X = 0.2; // beside the difficulty panel: a third one below would cover the chat
	if (CDGRI.ModeInfo.Kind != 0)
	{
		DrawModeInfo(CDGRI.ModeInfo, X, Y);
		X += 0.15;
	}
	if (CDGRI.DirInfo.Kind != 0)
		DrawModeInfo(CDGRI.DirInfo, X, Y);
}

function DrawModeInfo(CD_GameReplicationInfo.ModeHUDInfo Info, float X, float Y)
{
	local string Body, Id;

	Id = "director";
	if (Info.Kind == 4)
	{
		switch (Info.Left)
		{
			case 1:  Body = DirState1; break;
			case 2:  Body = DirState2; break;
			case 3:  Body = DirState3; break;
			default: Body = DirState4; break;
		}
		Body $= "\n" $ Repl(DirPaceString, "%n", class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(Info.Max / 100.f));
		if (Info.Room != 255)
			Body $= "\n" $ Repl(DirRoomString, "%n", string(Info.Room));
	}
	else if (Info.Kind == 3)
		Body = Repl(Repl(ModeRetryString, "%n", string(Info.Left)), "%m", string(Info.Max));
	else if (Info.Max == 0 || CD_PlayerReplicationInfo(CDPC.PlayerReplicationInfo) == None)
		Body = ModeNoReturnString;
	else
		Body = Repl(Repl(ModeReturnsString, "%n", string(CD_PlayerReplicationInfo(CDPC.PlayerReplicationInfo).ReturnsLeft)), "%m", string(Info.Max));
	if (Info.Kind != 4)
		Id = Info.Kind == 3 ? "casual" : (Info.Kind == 2 ? "hardcore_x" : "hardcore");
	DrawContainer(class'CD_Templates'.static.DisplayName(Id), Body, Canvas.ClipX * X, Canvas.ClipY * Y);
}

function DrawBossRush()
{
	local string Body;

	Body = Repl(Repl(CDGRI.bTraderIsOpen ? RushNextString : RushStageString, "%n", string(CDGRI.RushInfo.Stage)), "%m", string(CDGRI.RushInfo.Stages))
		$ "\n" $ class'CD_Module_BossRush'.static.BossOf(CDGRI.RushInfo.Stage).static.GetLocalizedName()
		$ "\n" $ RushTimeString $ ": " $ class'CD_Module_BossRush'.static.TimeText(CDGRI.RushInfo.Secs);
	DrawContainer(RushTitle, Body, Canvas.ClipX * 0.023, Canvas.ClipY * 0.36);
}

/* Training (#68): the running drill, or how to open the window. In the practice HUD's place, which trader time never shows. */
function DrawTraining()
{
	local string Body;
	local TrainHUDInfo Info;

	if (CDGRI.TrainInfo.bCert)
	{
		if (CDGRI.TrainInfo.Stages == 0)
			Body = CDPC.TrainKeyShown != '' ? Repl(CertKeyString, "%k", string(CDPC.TrainKeyShown)) : CertHintString;
		else
		{
			Body = CDGRI.TrainInfo.What
				$ "\n" $ Repl(Repl(CertStageString, "%n", string(CDGRI.TrainInfo.Stage)), "%m", string(CDGRI.TrainInfo.Stages))
				$ "\n" $ TrainLeftString $ ": " $ CDGRI.TrainInfo.Alive $ " / " $ CDGRI.TrainInfo.Total
				$ "\n" $ TrainTimeString $ ": " $ class'CD_Module_BossRush'.static.TimeText(CDGRI.TrainInfo.Secs);
			if (CDGRI.TrainInfo.bDiff)
				Body $= "\n" $ Repl(CertDiffString, "%n", class'CD_Module_Cert'.static.DiffText(CDGRI.TrainInfo.Diff));
		}
		DrawContainer(class'CD_Templates'.static.DisplayName("cert"), Body, Canvas.ClipX * 0.023, Canvas.ClipY * 0.36);
		return;
	}
	Info = CDGRI.TrainInfo;
	if (Info.Rep != 0)
		Body = Repl(Repl(Info.Reps > 0 ? TrainRunString : TrainRunEndlessString, "%n", string(Info.Rep)), "%m", string(Info.Reps)) $ "\n";
	if (Info.LoopPhase == 3)
		Body $= TrainPausedString $ "\n";
	if (Info.Total != 0)
		Body $= Info.What
			$ "\n" $ TrainLeftString $ ": " $ Info.Alive $ " / " $ Info.Total
			$ "\n" $ TrainTimeString $ ": " $ class'CD_Module_BossRush'.static.TimeText(Info.Secs) $ "\n";
	if (Info.Score >= 0)
	{
		Body $= Repl(Info.LoopPhase == 2 ? TrainNowString : TrainResultString, "%n", string(Info.Score)) $ (Info.bReference ? " " $ TrainReferenceString : "") $ "\n";
		if (Info.LoopPhase != 2 && Info.Last >= 0)
			Body $= Repl(TrainLastString, "%n", class'CD_TrainLoop'.static.Signed(Info.Score - Info.Last)) $ "\n";
		if (Info.Best >= 0)
			Body $= Repl(TrainBestString, "%n", string(Info.Best)) $ " (" $ class'CD_TrainLoop'.static.Signed(Info.Score - Info.Best) $ ")\n";
	}
	if (Info.LoopPhase == 1)
		Body $= Repl(TrainNextString, "%n", string(Info.Next)) $ "\n";
	Body $= CDPC.TrainKeyShown != '' ? Repl(TrainKeyString, "%k", string(CDPC.TrainKeyShown)) : TrainHintString;
	DrawContainer(TrainTitle, Body, Canvas.ClipX * 0.023, Canvas.ClipY * 0.36);
}

/* KF2's own scoreboard (UseVanillaScoreboard, or CD's is off on this server). Its widget knows: bShowScores is never set in KF2 */
function bool StandardScoresOpen()
{
	return HudMovie != None && HudMovie.GfxScoreBoardPlayer != None && HudMovie.GfxScoreBoardPlayer.ScoreboardWidget != None
		&& HudMovie.GfxScoreBoardPlayer.ScoreboardWidget.bUpdateScoreboard;
}

/* A window of the game or of CD, the trader's too, or a scoreboard */
function bool AnythingIsOpen()
{
	return GUIController.bIsInMenuState || Scoreboard.bVisible || StandardScoresOpen() || CDPC.bCinematicMode
		|| (CDPC.MyGFxManager != None && CDPC.MyGFxManager.bMenusOpen);
}

/* The distances in the rooms of the practice map (DistanceRooms): a line on the floor each 5 m, only its two ends
   so that no zed is covered, and a small label at the left end. Counted from the first player's place like the rows of
   zeds (CD_TrainArea); those stand on a curve and the line is straight: it is exact in the middle, its ends are 6% farther. */
function DrawDistanceLines()
{
	local TargetPoint T;
	local DistanceRoom R;
	local vector At, Eye, Ahead, A, B, P;
	local rotator View;
	local float Sc, W, H, LastY;
	local string S;
	local int i, M;

	if (CDPC.Pawn == None || !CDPC.Pawn.IsAliveAndWell())
		return;
	if (!bRoomsRead)
	{
		bRoomsRead = true;
		foreach WorldInfo.AllActors(class'TargetPoint', T)
		{
			i = DistanceRooms.Find('Place', T.Tag);
			if (i != INDEX_NONE)
			{
				R = DistanceRooms[i];
				R.From = T.Location;
				RoomsHere.AddItem(R);
			}
		}
	}
	// the room the player is in
	for (i = 0; i < RoomsHere.Length; i++)
	{
		At = CDPC.Pawn.Location - RoomsHere[i].From;
		if (At.X > -RoomsHere[i].Back && At.X < RoomsHere[i].Front && At.Y > -RoomsHere[i].SideL && At.Y < RoomsHere[i].SideR)
			break;
	}
	if (i == RoomsHere.Length)
		return;
	R = RoomsHere[i];

	CDPC.GetPlayerViewPoint(Eye, View);
	Ahead = vector(View);
	Canvas.Font = GUIStyle.PickFont(Sc);
	LastY = Canvas.SizeY * 2;
	for (M = 5; M <= R.Last; M += 5)
	{
		A = R.From;
		A.X += M * 100;
		A.Z -= 92;   // the place is 96 above the floor
		B = A;
		A.Y -= FMin(M * 36, R.Half);
		B.Y += FMin(M * 36, R.Half);
		// each end by itself: turning away from one keeps the other
		DrawFloorLine(B, B + (A - B) * 0.23, Eye, Ahead, P);
		if (!DrawFloorLine(A, A + (B - A) * 0.23, Eye, Ahead, P) || M == 25)
			continue;   // no row of zeds is at 25 m, and there is no room for a label between 20 and 30
		S = M $ "m";
		Canvas.TextSize(S, W, H, Sc, Sc);
		if (LastY - P.Y < H * 0.75)   // the digits are lower than the line of text
			continue;   // far lines are close together: rather no label than one over the other
		LastY = P.Y;
		Canvas.DrawColor = DistanceTextColor;
		GUIStyle.DrawTextShadow(S, FMax(8, P.X - W - 8), P.Y - H * 0.5, 1, Sc);
	}
}

/* A line from A to B in the world, P is A on the screen. Returns whether A can be seen */
function bool DrawFloorLine(vector A, vector B, vector Eye, vector Ahead, out vector P)
{
	local vector Q;
	local int i, Thick;

	if (((A - Eye) dot Ahead) <= 10 || ((B - Eye) dot Ahead) <= 10)
		return false;
	P = Canvas.Project(A);
	Q = Canvas.Project(B);
	if (FMax(P.X, Q.X) < 0 || FMin(P.X, Q.X) >= Canvas.SizeX || FMax(P.Y, Q.Y) < 0 || FMin(P.Y, Q.Y) >= Canvas.SizeY)
		return false;
	Thick = Max(2, Round(Canvas.SizeY / 500.0));
	for (i = 0; i < Thick; i++)
		Canvas.Draw2DLine(P.X, P.Y + i, Q.X, Q.Y + i, DistanceLineColor);
	return P.X >= 0 && P.X < Canvas.SizeX && P.Y > 0 && P.Y < Canvas.SizeY;
}

/* The players in the game (not spectators), as the scoreboard has them */
function GetTeamPRIs(out array<CD_PlayerReplicationInfo> Out)
{
	local int i;
	local CD_PlayerReplicationInfo P;

	Out.Length = 0;
	for (i = 0; i < CDGRI.PRIArray.Length; i++)
	{
		P = CD_PlayerReplicationInfo(CDGRI.PRIArray[i]);
		if (P != None && !P.bBot && !P.bOnlySpectator)
			Out.AddItem(P);
	}
}

/* #63: during trader time, each player's Dosh against what their auto-trader list still costs (#62):
   weapons not owned yet plus ammo, armor and grenades. Only an estimate; nothing is bought or sent. */
function DrawTeamPlan()
{
	local array<CD_PlayerReplicationInfo> L;
	local string Body;
	local int i, Dosh;
	local bool bAny;

	GetTeamPRIs(L);
	for (i = 0; i < L.Length; i++)
	{
		Dosh = int(L[i].Score);
		Body $= (i > 0 ? "\n" : "") $ L[i].PlayerName $ "  " $ Dosh $ "  ";
		if (L[i].PlanNeed < 0)
		{
			Body $= TeamPlanNoneString;
			continue;
		}
		bAny = true;
		if (Dosh >= L[i].PlanNeed)
			Body $= Repl(TeamPlanSpareString, "%n", string(Dosh - L[i].PlanNeed));
		else
			Body $= Repl(TeamPlanNeedString, "%n", string(L[i].PlanNeed - Dosh));
		if (L[i].PlanMissing > 0)
			Body $= "  " $ Repl(TeamPlanWeaponsString, "%n", string(L[i].PlanMissing));
		if (L[i].bPlanHeavy)
			Body $= "  " $ TeamPlanHeavyString;
	}
	if (!bAny)
		return; // nobody has an auto-trader list: nothing to estimate
	if (L.Length > 1)
		Body $= "\n" $ TeamPlanHint;
	DrawContainer(TeamPlanTitle, Body, Canvas.ClipX * 0.70, Canvas.ClipY * 0.36);
}

/* #64: during waves (when turned on in the client settings), each player's perk, level and health
   from what the game already sends (the scoreboard's data) */
function DrawTeamHUD()
{
	local array<CD_PlayerReplicationInfo> L;
	local string Body, Perk;
	local int i;

	GetTeamPRIs(L);
	if (L.Length < 2)
		return; // alone: your own HUD says it all
	for (i = 0; i < L.Length; i++)
	{
		Perk = (L[i].CurrentPerkClass != None) ? L[i].CurrentPerkClass.default.PerkName : "-";
		Body $= (i > 0 ? "\n" : "") $ L[i].PlayerName $ "  " $ Perk $ " " $ L[i].GetActivePerkLevel() $ "  ";
		if (L[i].PlayerHealth <= 0 || L[i].bIsSpectator)
			Body $= TeamHUDDeadString;
		else
			Body $= (int(L[i].PlayerHealthPercent) * 100 / 255) $ "%";
	}
	DrawContainer(TeamHUDTitle, Body, Canvas.ClipX * 0.70, Canvas.ClipY * 0.56);
}

/* Practice HUD (ROADMAP #2): alive zeds against MaxMonsters, what is left, and the next squads */
function DrawPracticeHUD()
{
	local string Body, Next;
	local int Pct;

	Pct = CDGRI.PracticeInfo.MaxMonsters > 0 ? (100 * CDGRI.PracticeInfo.Alive) / CDGRI.PracticeInfo.MaxMonsters : 0;
	Body = PracticeAliveString @ CDGRI.PracticeInfo.Alive $ " / " $ CDGRI.PracticeInfo.MaxMonsters $ " (" $ Pct $ "%)";
	Body $= "\n" $ PracticeLargeString @ CDGRI.PracticeInfo.AliveLarge;
	Body $= "\n" $ PracticeRemainingString @ CDGRI.AIRemaining;
	Body $= "\n" $ PracticeSpawnedString @ CDGRI.PracticeInfo.Spawned $ " / " $ CDGRI.PracticeInfo.WaveTotal;

	Next = CDGRI.PracticeInfo.NextSquads == "?" ? PracticeRandomString : CDGRI.PracticeInfo.NextSquads;
	Body $= "\n" $ PracticeNextString @ Next;
	if (0 < CDGRI.PracticeInfo.Leftover)
	{
		Body $= "\n" $ PracticeLeftoverString @ CDGRI.PracticeInfo.Leftover;
	}

	DrawContainer(PracticeHUDTitle, Body, Canvas.ClipX * 0.023, Canvas.ClipY * 0.36);
}

/* Dynamic difficulty (#39): the mode and load, the last wave's team margin and why the load changed,
   and the values the load gave this wave */
function DrawDifficultyHUD(bool bBelowPractice)
{
	local string Body;
	local int M;

	M = Min(CDGRI.DiffInfo.Mode, 2);
	Body = DiffModeText[M] $ (CDGRI.DiffInfo.bGenerated ? " + " $ DiffGeneratedString : "");
	if (M != 0)
	{
		Body $= "  " $ DiffLoadString @ "x" $ class'CD_DifficultyController'.static.Fmt(CDGRI.DiffInfo.Load, 2);
	}
	if (CDGRI.DiffInfo.Score >= 0 && M != 0)
	{
		Body $= "\n" $ DiffLastString @ CDGRI.DiffInfo.Score
			$ (CDGRI.DiffInfo.StepPct != 0 ? "  " $ (CDGRI.DiffInfo.StepPct > 0 ? "+" : "") $ CDGRI.DiffInfo.StepPct $ "%" : "")
			$ "  " $ DiffReasonText[Min(CDGRI.DiffInfo.Reason, 10)];
	}
	Body $= "\nMM " $ CDGRI.DiffInfo.MM $ "  CS " $ CDGRI.DiffInfo.CS $ "  SP " $ class'CD_DifficultyController'.static.Fmt(CDGRI.DiffInfo.SP, 2)
		$ "  WSF " $ CDGRI.DiffInfo.WSF;

	// the left column under the wave widget and its cycle line; below the practice box when that is shown
	DrawContainer(DiffHUDTitle, Body, Canvas.ClipX * 0.023, Canvas.ClipY * (bBelowPractice ? 0.53 : 0.36));
}

/* Running retry or profile vote: what, how far, and the key that agrees (F1, the game's own vote key) */
function DrawCDVote()
{
	local string Body, KeyName;
	local KeyBind KB;

	if (CDGRI.VoteInfo.Kind == 1)
		Body = Repl(VoteRetryString, "%s", CDGRI.VoteInfo.Subject);
	else
		Body = Repl(VoteProfileString, "%s", CDGRI.VoteInfo.Subject);

	Body $= "\n" $ Repl(Repl(Repl(VoteCountString, "%y", string(CDGRI.VoteInfo.Yes)), "%n", string(CDGRI.VoteInfo.Needed)), "%t", string(CDGRI.VoteInfo.SecondsLeft));

	if (CDPC.HasCDVoteToAnswer())
	{
		if (KFPlayerInput(CDPC.PlayerInput) != None)
			KFPlayerInput(CDPC.PlayerInput).GetKeyBindFromCommand(KB, "GBA_VoteYes");
		KeyName = (KB.Name != '') ? string(KB.Name) : "F1";
		Body $= "\n" $ Repl(VoteKeyString, "%s", KeyName);
	}
	else
	{
		Body $= "\n" $ VoteDoneString;
	}

	DrawContainer(VoteTitle, Body, Canvas.ClipX * 0.70, Canvas.ClipY * 0.18);
}

function string GetTimeString(int TotalSeconds)
{
	local int Minutes, Seconds;
	
	Minutes = TotalSeconds / 60;
	Seconds = TotalSeconds % 60;
	
	if (Seconds >= 10)
		return (Minutes $ ":" $ Seconds);
	
	return (Minutes $ ":0" $ Seconds);
}

/* ====================================================================
	 Special HUD
	==================================================================== */

function DrawVoteLeftTime()
{
	local float Sc, XL, YL, X, Y;
	local int time;
	local string s;

	if(VoteLeftTime >= 0)
	{
		Canvas.Font = GUIStyle.PickFont(Sc);
		
		if(VoteLeftTime >= 60)
		{
			s = "1:";
			time = VoteLeftTime - 60;
		}
		else
		{
			s = "0:";
			time = VoteLeftTime;
		}

		if(time<10)
			s $= "0";

		s $= string(time);

		Canvas.TextSize(class'KFGame.KFGFxMenu_PostGameReport'.default.NextMapString, XL, YL, Sc, Sc);
		X = Canvas.ClipX * 0.5 - XL;
		Y = Canvas.ClipY * 0.0150;
		GUIStyle.DrawPanel(X - (YL/2), Y - (YL/2), 2*XL, YL*2, class'CDTheme'.default.Backdrop, class'CDTheme'.default.Accent);
		Canvas.DrawColor = class'CDTheme'.default.Accent;
		GUIStyle.DrawTextShadow(class'KFGame.KFGFxMenu_PostGameReport'.default.NextMapString @ s, X, Y, 1, Sc);
	}
}

function DrawCDSettings()
{
	local float Sc, XL, YL, X, Y;
	local string s;

	if(CDGRI == none)
	{
		return;
	}

	Canvas.Font = GUIStyle.PickFont(Sc);
	s = "MaxMonsters=" $ CDGRI.CDInfoParams.MM $
		"\nCohortSize=" $ CDGRI.CDInfoParams.CS $
		"\nWaveSizeFakes=" $ CDGRI.CDInfoParams.WSF $
		"\nSpawnMod=" $ CDGRI.CDInfoParams.SM $
		"\nSpawnPoll=" $ CDGRI.CDInfoParams.SP $
		"\nSpawnCycle=" $ CDGRI.CDInfoParams.SC;
	// the cycle's difficulty: Tier, score and KF2 Hell on Earth times (as the tier list)
	if (CDGRI.CycleTier != "")
		s $= "\nTier=" $ CDGRI.CycleTier $ " (" $ CDGRI.CycleScore $ ", HoE x" $ CDGRI.CycleVsHoE $ ")";
	// dynamic difficulty (#39)
	if (CDGRI.DiffInfo.Mode != 0 || CDGRI.DiffInfo.bGenerated)
		s $= "\nDifficulty=" $ DiffModeText[Min(CDGRI.DiffInfo.Mode, 2)] $ (CDGRI.DiffInfo.bGenerated ? " + " $ DiffGeneratedString : "")
			$ ((CDGRI.DiffInfo.Preset != "custom" && CDGRI.DiffInfo.Preset != "") ? " (" $ CDGRI.DiffInfo.Preset $ ")" : "");
	Canvas.TextSize("SpawnCycle=nam_poundemonium", XL, YL, Sc, Sc); // The longest setting sentense

	X = Canvas.ClipX * 0.34;
	Y = Canvas.ClipY * 0.7605;
	DrawTitledInfoBox(CDSettingsString, s, Sc, XL, YL, X, Y, 6 + (CDGRI.CycleTier != "" ? 1 : 0) + ((CDGRI.DiffInfo.Mode != 0 || CDGRI.DiffInfo.bGenerated) ? 1 : 0));
}

/* Spectator HUD (#15): every player's perk, health, kills, damage and dosh,
   with the player being watched marked.  Only spectators see it. */
function DrawSpectatorOverlay()
{
	local int i;
	local string S, Perk, HP;
	local KFPlayerReplicationInfo KFPRI;
	local CD_PlayerReplicationInfo CDPRI;

	S = Repl(Repl(SpectatorWave, "%n", string(CDGRI.WaveNum)), "%m", string(CDGRI.WaveMax - 1));
	if (CDGRI.LoopCount > 0)
		S $= "  " $ Repl(SpectatorLoop, "%n", string(CDGRI.LoopCount + 1));
	if (CDGRI.bWaveIsActive)
		S $= "  " $ Repl(SpectatorZeds, "%n", string(CDGRI.AIRemaining));
	for (i = 0; i < CDGRI.PRIArray.Length; i++)
	{
		KFPRI = KFPlayerReplicationInfo(CDGRI.PRIArray[i]);
		if (KFPRI == none || KFPRI.bOnlySpectator || KFPRI.bIsInactive)
			continue;
		CDPRI = CD_PlayerReplicationInfo(KFPRI);
		Perk = (KFPRI.CurrentPerkClass != none) ? KFPRI.CurrentPerkClass.default.PerkName : "-";
		HP = (KFPRI.PlayerHealth == 0 || KFPRI.bOutOfLives) ? SpectatorDead : ("HP " $ KFPRI.PlayerHealth);
		S $= "\n" $ ((KFPRI == CDPC.RealViewTarget) ? "> " : "   ") $ KFPRI.PlayerName $ "  " $ Perk $ " " $ KFPRI.GetActivePerkLevel()
			$ "  " $ HP $ "  K " $ KFPRI.Kills $ "  DMG " $ ((CDPRI != none) ? string(CDPRI.DmgD) : "-") $ "  $" $ int(KFPRI.Score);
	}
	DrawContainer(SpectatorTitle, S, Canvas.ClipX * 0.70, Canvas.ClipY * 0.12);
}

function DrawSpectatorsInfo()
{
	local float Sc, XL, YL, X, Y;
	local string s;
	local int i, n;
	local KFPlayerReplicationInfo KFPRI;

	if(CDGRI == none || WorldInfo.NetMode == NM_StandAlone) return;

	Canvas.Font = GUIStyle.PickFont(Sc);
	s = "";

	for(i=CDGRI.PRIArray.length-1; i>=0; --i)
	{
		KFPRI = KFPlayerReplicationInfo(CDGRI.PRIArray[i]);

		if(KFPRI != none && KFPRI.bOnlySpectator)
		{
			s $= KFPRI.PlayerName $ "\n";
			++n;
		}
	}

	Canvas.TextSize("ABC", XL, YL, Sc, Sc);
	X = Canvas.ClipX * 0.555;
	Y = Canvas.ClipY * 0.7605;
	XL = Canvas.ClipX * 0.171;
	DrawTitledInfoBox(SpectatorsString, s, Sc, XL, YL, X, Y, max(6, n));
}

function DrawTips()
{
	local float Sc, XL, YL, X, Y, W;

	Canvas.Font = GUIStyle.PickFont(Sc);

	if(CurTip == "")
	{
		CurTip = CDTips.length > 0 ? CDTips[0] : DefaultCDTips[0];
		LastTipReloadTime = WorldInfo.TimeSeconds;
	}
	if(WorldInfo.TimeSeconds - LastTipReloadTime > TIP_REFRESH_DELAY)
	{
		CurTip = CDTips.length>0 ? CDTips[Rand(CDTips.length)] : DefaultCDTips[Rand(DefaultCDTips.length)];
		LastTipReloadTime = WorldInfo.TimeSeconds;
	}

	Canvas.TextSize(CurTip, XL, YL, Sc, Sc);
	X = Canvas.ClipX * 0.333;
	Y = Canvas.ClipY * 0.92;
	W = Canvas.ClipX * 0.401;
	GUIStyle.DrawPanel(X, Y, W, YL*1.5, class'CDTheme'.default.Backdrop);
	GUIStyle.FillBox(X, Y, GUIStyle.Px(4), YL*1.5, class'CDTheme'.default.Accent);
	Canvas.DrawColor = class'CDTheme'.default.Text;
	DrawTextShadowHVCenter(CurTip, X, Y+YL*0.25, W, Sc);
}

function string TestSize(string S)
{
	local float XL, YL;

	Canvas.TextSize(S, XL, YL);
	return S @ string(XL);
}

function string test()
{
	local float XL, YL, Sc;
	local string s;
	GUIStyle.PickFont(Sc);
	s = "Scalar=" $ string(Sc);
	Canvas.TextSize("ABC", XL, YL, Sc, Sc);
	s $= "\nYL=" $ string(YL);
	s $= "\nCanvas.ClipY=" $ string(Canvas.ClipY);
	s $= "\nHUD.SizeY=" $ string(SizeY);
	s $= "\nDefaultHeight=" $ string(GUIStyle.DefaultHeight);
	return s;
}

defaultproperties
{
	ScoreboardClass=class'KFScoreBoard'
	DeathRecapSeconds=12.0
	ConsoleClass=class'CDEvolved.xUI_Console'
	BackgroundTexture=Texture2D'EngineResources.WhiteSquareTexture'
	WeaponAmmoIcon=Texture2D'UI_FireModes_TEX.UI_FireModeSelect_BulletSingle'
	WeaponWeightIcon=Texture2D'UI_Menus.TraderMenu_SWF_I26'

	MyFontRenderInfo=(bClipText=true)
	MaxWeaponPickupDist=1000
	WeaponPickupScanRadius=500
	ZedScanRadius=200
	WeaponIconSize=16
	WeaponFontScale=1.25
	WeaponIconColor=(R=192, G=192, B=192, A=192)
	WeaponOverweightIconColor=(R=255, G=0, B=0, A=192)

	WaveInfoLoc=(X=1456, Y=704)
	WaveInfoSize=(X=250, Y=48)
	TextScale=1.35

	VoteLeftTime=-1

	// LANE_CORNER: only the straight part before the corner. LANE_MULTI: only the middle lane, 960 wide; its lines are
	// shorter so that the labels are not on the wall. LANE_HEIGHT has none, its floor rises
	DistanceRooms(0)=(Place="CDTC_TAKEDOWN_PLAYER_01",Back=896,Front=4736,SideL=1536,SideR=1536,Last=30,Half=980)
	DistanceRooms(1)=(Place="CDTC_RANGE_PLAYER_01",Back=896,Front=4736,SideL=1536,SideR=1536,Last=30,Half=980)
	DistanceRooms(2)=(Place="CDTC_MELEE_PLAYER_01",Back=1536,Front=2560,SideL=1792,SideR=1792,Last=10,Half=500)
	DistanceRooms(3)=(Place="CDTC_LANE_STRAIGHT_PLAYER_01",Back=768,Front=3328,SideL=768,SideR=768,Last=25,Half=500)
	DistanceRooms(4)=(Place="CDTC_LANE_CORNER_PLAYER_01",Back=768,Front=3328,SideL=768,SideR=640,Last=20,Half=500)
	DistanceRooms(5)=(Place="CDTC_LANE_MULTI_PLAYER_01",Back=768,Front=3328,SideL=480,SideR=480,Last=25,Half=360)
	DistanceLineColor=(R=72, G=240, B=217, A=255)
	DistanceTextColor=(R=255, G=221, B=64, A=255)

	HUDClass=class'CD_GFxMoviePlayer_HUD'

	DefaultCDTips.Add("Type '!cdh' to see help.")
	DefaultCDTips.Add("'!cdpi' displays players' skills and weapons info")
	DefaultCDTips.Add("'!cdinfo' displays CD game settings")
	DefaultCDTips.Add("(e.g)'!cdsca asp_v1 wave10 wsf12' displays spawn cycle analysis")
	DefaultCDTips.Add("'!cdscp' displays the list of spawn cycle presets")
	DefaultCDTips.Add("'!cds' displays players' stats")
	DefaultCDTips.Add("'!rpwinfo' displays restrictions info")
	DefaultCDTips.Add("'!cdal' displays your authority level")
	DefaultCDTips.Add("'!cdpt' pause trader time countdown")
	DefaultCDTips.Add("'!cdupt' unpause trader time countdown")
	DefaultCDTips.Add("Admin can skip trader by '!cdst'")
	DefaultCDTips.Add("Type '!cdr' to ready up.")
	DefaultCDTips.Add("Type '!cdur' to cancell ready")
	DefaultCDTips.Add("'!cdahpf': You can controls all zeds HP Fakes.")
	DefaultCDTips.Add("'!cdsr': You can switch roles between spectator and active player")
	DefaultCDTips.Add("'!cdfs': You can buy ammo for dropped spare weapons")
	DefaultCDTips.Add("'!cdfs fal': Commando can fill everyone's spare Fal")
	DefaultCDTips.Add("'!tdd' toggles if you disable to pickup dual pistols")
	DefaultCDTips.Add("'!cdmuc': Max Upgrade Count")
	DefaultCDTips.Add("'!cdaoc': Anti Over Capacity")
	DefaultCDTips.Add("'!cdat': You can automatically purchase registered loadout")
	DefaultCDTips.Add("Type '!ot' to open the trader menu")
	DefaultCDTips.Add("'!cdm' or console command 'ClientOption' opens the client menu")
	DefaultCDTips.Add("'!cdam' or console command 'AdminMenu' opens the Admin menu")
	DefaultCDTips.Add("'!cdwho' opens the participants menu.")
	DefaultCDTips.Add("'!cdms', '!mv' or '!mr' opens the post game menu.")
	DefaultCDTips.Add("Console Command 'SwitchSkill' literally switch your skills")
	DefaultCDTips.Add("Restriction system disables to choose certain items")
	DefaultCDTips.Add("Perk and skill switches are unlimited during trader time")
	DefaultCDTips.Add("Flash light battery is infinite.")
	DefaultCDTips.Add("You receive 3 times amount of Starting Dosh for late arrival")
	DefaultCDTips.Add("You drop all weapons on death")
	DefaultCDTips.Add("You can move quite fast with equipping a knife during trader time")
	DefaultCDTips.Add("AlbinoAlphas=False: Rioters are replaced with Alpha Clots")
	DefaultCDTips.Add("AlbinoCrawlers=False: Elite Crawlers are replaced with Crawlers")
	DefaultCDTips.Add("AlbinoGorefasts=False: Gorefiends are replaced with Gorefasts")
	DefaultCDTips.Add("Fakes value means players num. HPFakes=6 means 6PHP")
	DefaultCDTips.Add("Boss=CY: You can choose cyst as a boss.")
	DefaultCDTips.Add("CohortSize is the maximum number of zeds to spawn at one time.")
	DefaultCDTips.Add("CountHeadshotsPerPellet defines the way to count headshot")
	DefaultCDTips.Add("FleshpoundRageSpawns=True means vanilla rage spawn chance")
	DefaultCDTips.Add("MaxMonsters is the maximum number of zeds allowed on the map at one time.")
	DefaultCDTips.Add("SpawnMod modifies the spawn interval. 0 does nothing.")
	DefaultCDTips.Add("SpawnPoll is the spawn interval (seconds)")
	DefaultCDTips.Add("ZedsTeleportCloser=False disables zeds teleport.")
	DefaultCDTips.Add("ZTSpawnSlowdown defines zed time spawn interval if ZTSpawnMode=clockwork")
	DefaultCDTips.Add("No Racists Allowed.")
	DefaultCDTips.Add("A god cycle 'nam_pro_v5' suits for solo, duo or beginner's play")
	DefaultCDTips.Add("'bl_light' or 'su_v1' is recommended as light cycle.")
	DefaultCDTips.Add("'bl_v2' and 'ts_mig_v1' are very standard cycles")
	DefaultCDTips.Add("'osffi_v1', 'nt_v2' and 'dtf_pm' are difficult cycles")
	DefaultCDTips.Add("'ts_mig_v2', 'doom_v2_plus_rmk' and 'asp_v2' are quite difficult")
	DefaultCDTips.Add("You should play 'ts_mig_v3' or 'asp_v3' with well trained veteran players")
}
