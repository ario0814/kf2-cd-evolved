/**
 * @file CD_RPCHandler.uc
 * @brief Handles remote procedure call functionality for CD_PlayerController.
 */
class CD_RPCHandler extends ReplicationInfo
	DependsOn(CD_Domain, CD_ChatCommander, CD_Leaderboard);

`include(CD_Log.uci)

const RECORD_ROWS = 12;   // xUI_RecordsMenu.PAGE_ROWS

var private CD_PlayerController CDPC;
var private float RecordsAskedAt;

var transient array<CDPickupInfo> SparePickups;
var transient DownloadStage SpareWeaponsDownloadStage;

public function PostBeginPlay()
{
	CDPC = CD_PlayerController(Owner);
}

public function Tick(float Delta)
{
	if(CDPC == None || CDPC.Player == None)
	{
		`cdlog("CD_RPCHandler.Tick: CDPC or Player is None, destroying CD_RPCHandler.");
		Destroy();
		return;
	}
}

private simulated function CD_PlayerController GetCDPC()
{
	if( CDPC == None )
	{
		CDPC = CD_PlayerController(GetALocalPlayerController());
	}
	
	return CDPC;
}

private reliable server simulated function CD_Survival GetCD()
{
	local CD_Survival CD;
	
	CD = CD_Survival(GetCDPC().WorldInfo.Game);
	
	if (CD == None)
	{
		`cdlog("CD_RPCHandler.GetCD: CD_Survival is None, returning None.");
		return None;
	}

	return CD;
}

public reliable server simulated function CheckPlayerStartForCurMap()
{
	local string JoinedPathNodesIndexString;
	
	JoinedPathNodesIndexString = GetCD().xMut.GetPlayerStartForCurMap();
	ReceivePathNodesIndex(JoinedPathNodesIndexString);
}

private reliable client simulated function ReceivePathNodesIndex(string JoinedPathNodesIndexString)
{
	local array<string> PathNodesIndexString;
	local KF2GUIController GUIController;
	local KFGUI_Page FoundMenu;
	local xUI_AdminMenu AdminMenu;

	PathNodesIndexString = SplitString(JoinedPathNodesIndexString);
	GUIController = GetCDPC().GetGUIController();
	FoundMenu = GUIController.FindActiveMenu('AdminMenu');
	AdminMenu = xUI_AdminMenu(FoundMenu);

	if ( AdminMenu != None )
	{
		AdminMenu.UpdatePlayerStartList(PathNodesIndexString);
		return;
	}

	`cdlog("Admin Menu is not active");
}

public reliable server simulated function GotoPathNode(int NodeIndex)
{
	local KFPathnode PathNode;

	if ( !GetCDPC().AdminCall() )
	{
		return;
	}
	PathNode = FindPathNodeByIndex(NodeIndex);

	if (PathNode != None)
	{
		GetCDPC().Pawn.SetLocation(PathNode.Location);
	}
}

public reliable server simulated function RequestEveryoneGotoPathNode(int NodeIndex)
{
	local KFPathnode PathNode;
	local CD_PlayerController Player;

	if ( !GetCDPC().AdminCall() )
	{
		return;
	}
	PathNode = FindPathNodeByIndex(NodeIndex);

	if (PathNode == None)
	{
		return;
	}

	forEach GetCDPC().WorldInfo.AllControllers(class'CD_PlayerController', Player)
	{
		Player.Pawn.SetLocation(PathNode.Location);
	}
}

private reliable server simulated function KFPathnode FindPathNodeByIndex(int NodeIndex)
{
	local KFPathnode PathNode;
	local array<string> splitNodeName;

	forEach AllActors(class'KFPathnode', PathNode)
	{
		ParseStringIntoArray(string(PathNode), splitNodeName, "_", true);

		if (splitNodeName.length > 1 &&  splitNodeName[1] == string(NodeIndex))
		{
			return PathNode;
		}
	}

	`cdlog("CD_RPCHandler.FindPathNodeByIndex: No PathNode found with index " $ NodeIndex);
	return None;
}

public reliable server simulated function GetDisableCustomStarts()
{
	local bool bDisableCustomStarts;

	bDisableCustomStarts = GetCD().xMut.DisableCustomStarts;

	ReceiveDisableCustomStarts(bDisableCustomStarts);
}

private reliable client simulated function ReceiveDisableCustomStarts(bool bDisable)
{
	local KFGUI_Page FoundMenu;
	local xUI_AdminMenu AdminMenu;

	FoundMenu = GetCDPC().GetGUIController().FindActiveMenu('AdminMenu');
	AdminMenu = xUI_AdminMenu(FoundMenu);

	if ( AdminMenu != None )
	{
		AdminMenu.ReceiveDisableCustomStarts(bDisable);
		return;
	}

	`cdlog("Admin Menu is not active");
}

public reliable server simulated function SetDisableCustomStarts(bool bDisable)
{
	if ( !GetCDPC().AdminCall() )
	{
		return;
	}
	GetCD().xMut.DisableCustomStarts = bDisable;
	GetCD().RoomStandard.ExtraChanged("DisableCustomStarts", true);
}

public reliable server simulated function RequestPickupInfo()
{
	local WeaponPickupRegistryInfo Registry;

	ClearSpareWeapons();

	foreach GetCD().PickupTracker.WeaponPickupRegistry(Registry)
	{
		if (Registry.OrigOwnerPRI != GetCDPC().PlayerReplicationInfo)
		{
			continue;
		}

		ReceiveInfoFromPickup(Registry.KFDP);
	}

	FlagAllPickupsReceived();
}

public reliable server simulated function ReceiveInfoFromPickup(CD_DroppedPickup Pickup, optional bool bFinishDownload = false)
{
	local CDPickupInfo Info;
	
	Info.ID = class'CD_ClassNameUtils'.static.ExtractIndexFromInstance(Pickup, "CD_DroppedPickup");
	Info.IconPath = Pickup.IconPath;
	Info.KFWClass = class<KFWeapon>(Pickup.InventoryClass);
	Info.MagazineAmmoText = Pickup.GetMagazineAmmoText();
	Info.SpareAmmoText = Pickup.GetSpareAmmoText();
	ReceivePickupInfo(Info);

	if (bFinishDownload)
	{
		FlagAllPickupsReceived();
	}
}

private reliable client simulated function ClearSpareWeapons()
{
	SparePickups.Length = 0;
	SpareWeaponsDownloadStage = DS_Starting;
}

private reliable client simulated function ReceivePickupInfo(CDPickupInfo Info)
{
	SpareWeaponsDownloadStage = DS_Downloading;
	SparePickups.AddItem(Info);
}

private reliable client simulated function FlagAllPickupsReceived()
{
	SpareWeaponsDownloadStage = DS_Downloaded;
}

public reliable client simulated function RemoveSparePickup(int PickupIndex)
{
	local int ArrayIndex;

	ArrayIndex = SparePickups.Find('ID', PickupIndex);
	
	if (ArrayIndex != INDEX_NONE)
	{
		SparePickups.Remove(ArrayIndex, 1);
	}

	FlagAllPickupsReceived();
}

// A weapon of this player on the ground, of the kind picked in the menu.  By class: the item name is in the
// language of each computer, so a name from a Japanese client matches nothing on an English server.
private function bool IsSpareOfKind(WeaponPickupRegistryInfo Registry, class<KFWeapon> WeaponClass)
{
	return WeaponClass != None && Registry.KFDP != None && Registry.OrigOwnerPRI == GetCDPC().PlayerReplicationInfo
		&& SingleOf(Registry.KFWClass) == SingleOf(WeaponClass);
}

// The registry keeps a dropped pair as its single pistol, the client may still have the pair's class
private function class<KFWeapon> SingleOf(class<KFWeapon> WeaponClass)
{
	if (class<KFWeap_DualBase>(WeaponClass) != None && class<KFWeap_DualBase>(WeaponClass).default.SingleClass != None)
	{
		return class<KFWeap_DualBase>(WeaponClass).default.SingleClass;
	}
	return WeaponClass;
}

public reliable server simulated function RequestSellSpareWeapon(int PickupIndex)
{
	local WeaponPickupRegistryInfo Registry;
	local CD_DroppedPickup Pickup;

	foreach GetCD().PickupTracker.WeaponPickupRegistry(Registry)
	{
		// only the player's own weapons, like the list in the menu
		if (Registry.OrigOwnerPRI == GetCDPC().PlayerReplicationInfo &&
			class'CD_ClassNameUtils'.static.ExtractIndexFromInstance(Registry.KFDP, "CD_DroppedPickup") == PickupIndex)
		{
			Pickup = Registry.KFDP;
			break;
		}

		Pickup = None;
	}

	if (Pickup == None)
	{
		`cdlog("CD_RPCHandler.RequestSellSpareWeapon: No pickup of this player for index " $ PickupIndex);
		return;
	}

	SellSpareWeapon(Pickup);
}

public reliable server simulated function RequestSellAllSpareWeapons(class<KFWeapon> WeaponClass)
{
	local array<WeaponPickupRegistryInfo> Registries;
	local int i;

	Registries = GetCD().PickupTracker.WeaponPickupRegistry;

	for(i = Registries.length - 1; i >= 0; i--)
	{
		if( IsSpareOfKind(Registries[i], WeaponClass) )
		{
			SellSpareWeapon(Registries[i].KFDP);
		}
	}
}

// Not a server function: a client must not name a pickup here (it may be another player's).
protected function SellSpareWeapon(CD_DroppedPickup Pickup)
{
	local STraderItem SaleItem;

	foreach GetCDPC().GetCDGRI().TraderItems.SaleItems(SaleItem)
	{
		if (SaleItem.ClassName == Pickup.InventoryClass.name)
		{
			GetCDPC().SellWeapFor(SaleItem, Weapon(Pickup.Inventory));
			Pickup.Destroy();
			return;
		}
	}

	`cdlog("CD_RPCHandler.SellSpareWeapon: Item not found in owned items list for " $ Pickup.InventoryClass.name);
}

public reliable server simulated function RequestTeleportSpareWeapon(int PickupIndex)
{
	local WeaponPickupRegistryInfo Registry;
	local CD_DroppedPickup Pickup;

	foreach GetCD().PickupTracker.WeaponPickupRegistry(Registry)
	{
		// only the player's own weapons, like the list in the menu
		if (Registry.OrigOwnerPRI == GetCDPC().PlayerReplicationInfo &&
			class'CD_ClassNameUtils'.static.ExtractIndexFromInstance(Registry.KFDP, "CD_DroppedPickup") == PickupIndex)
		{
			Pickup = Registry.KFDP;
			break;
		}

		Pickup = None;
	}

	if (Pickup == None)
	{
		`cdlog("CD_RPCHandler.RequestSellSpareWeapon: No pickup of this player for index " $ PickupIndex);
		return;
	}

	if (GetCDPC().Pawn != None)
	{
		MoveToFeet(Pickup, GetCDPC().Pawn);
	}
}

/* A dropped weapon is a rigid body: SetLocation alone lasts until the physics put it back, so the body moves too.
   It is asleep and would hang in the air, so it keeps the height it lies at above its floor. */
private function MoveToFeet(KFDroppedPickup Pickup, Pawn P)
{
	local vector Destination, Hit, HitNormal;
	local float Lift;

	if (Pickup.Trace(Hit, HitNormal, Pickup.Location - vect(0,0,100), Pickup.Location + vect(0,0,20), false) != None)
	{
		Lift = FMax(Pickup.Location.Z - Hit.Z, 0.f);
	}
	Destination = P.Location - P.GetCollisionHeight() * vect(0,0,1);
	if (P.Trace(Hit, HitNormal, Destination - vect(0,0,100), P.Location, false) != None)
	{
		Destination = Hit;
	}
	Destination.Z += Lift;

	Pickup.SetLocation(Destination);
	if (Pickup.CollisionComponent != None)
	{
		Pickup.CollisionComponent.SetRBPosition(Destination);
	}
	Pickup.bNetDirty = true;
	Pickup.bForceNetUpdate = true;
}

public reliable server simulated function RequestTeleportAllSpareWeapons(class<KFWeapon> WeaponClass)
{
	local array<WeaponPickupRegistryInfo> Registries;
	local int i;
	local Pawn P;

	Registries = GetCD().PickupTracker.WeaponPickupRegistry;
	P = GetCDPC().Pawn;
	if (P == None)
	{
		return;
	}

	for(i = Registries.length - 1; i >= 0; i--)
	{
		if( IsSpareOfKind(Registries[i], WeaponClass) )
		{
			MoveToFeet(Registries[i].KFDP, P);
		}
	}
}

/* ==============================================================================================================================
 *	Records (xUI_RecordsMenu): a page of matches or clears, and the players of one match
 * ============================================================================================================================== */

/* Kind is one of xUI_RecordsMenu's VIEW_ constants */
public reliable server simulated function RequestRecords( byte Kind, int From )
{
	local CD_Survival CD;
	local array<int> Rows;
	local array<CD_Leaderboard.LBEntry> All, L;
	local bool bOff;
	local int i, Total;
	local string ID;

	CD = GetCD();
	// one page looks through the whole list: not as often as a program could ask
	if ( CD == None || CD.MatchLog == None || CD.RecordStore == None || From < 0 || !RecordsAllowed() )
	{
		return;
	}
	if ( Kind <= class'xUI_RecordsMenu'.const.VIEW_MINE )
	{
		if ( Kind == class'xUI_RecordsMenu'.const.VIEW_MINE )
		{
			ID = OwnID();
		}
		if ( Kind == class'xUI_RecordsMenu'.const.VIEW_MATCHES || ID != "" )
		{
			Total = CD.MatchLog.Count( ID );
			CD.MatchLog.Page( From, RECORD_ROWS, ID, Rows );
		}
		ReceiveRecordsPage( Kind, From, Total, false, CD.bShareStats );
		for ( i = 0; i < Rows.Length; i++ )
		{
			ReceiveRecordsRow( Kind, From, CD.MatchLog.RowText( Rows[i] ) );
		}
		return;
	}

	bOff = CD.Leaderboard == None || !CD.FeatureOn( "leaderboard" );
	if ( !bOff )
	{
		CD.Leaderboard.GetEntries( All );
		if ( Kind == class'xUI_RecordsMenu'.const.VIEW_FAST )
		{
			CD.Leaderboard.FastList( All, CD.RecordCycle(), CD.Leaderboard.CurrentMM(), CD.Leaderboard.CurrentWSF(), int( CD.GameDifficulty ), CD.GameLength, L,
				CD.Leaderboard.CurrentKey() );
		}
		else if ( Kind == class'xUI_RecordsMenu'.const.VIEW_HARD )
		{
			CD.Leaderboard.HardList( All, L, CD.Leaderboard.CurrentBoard() );
		}
		else
		{
			CD.Leaderboard.OffList( All, L );
		}
	}
	ReceiveRecordsPage( Kind, From, L.Length, bOff, CD.bShareStats );
	for ( i = From; i < L.Length && i < From + RECORD_ROWS; i++ )
	{
		ReceiveRecordsRow( Kind, From, CD.Leaderboard.RowText( L[i], i + 1, CD.bShareStats ? "" : OwnName( CD, L[i].Rec ) ) );
	}
}

private function bool RecordsAllowed()
{
	if ( GetCDPC().WorldInfo.RealTimeSeconds - RecordsAskedAt < 0.2 )
	{
		return false;
	}
	RecordsAskedAt = GetCDPC().WorldInfo.RealTimeSeconds;
	return true;
}

/* As CD_DetailStats writes it */
private function string OwnID()
{
	return GetCDPC().PlayerReplicationInfo != None
		? class'OnlineSubsystem'.static.UniqueNetIdToString( GetCDPC().PlayerReplicationInfo.UniqueId, false ) : "";
}

/* Without ShareStats: the asking player's name when they were in this run, "-" otherwise */
private function string OwnName( CD_Survival CD, int Rec )
{
	if ( GetCDPC().PlayerReplicationInfo != None && Rec >= 0 && Rec < CD.RecordStore.Clears.Length
		&& InStr( CD.RecordStore.Clears[Rec], "|" $ class'CD_Survival'.static.ConvertID( GetCDPC().PlayerReplicationInfo.UniqueId ) $ " : " ) != INDEX_NONE )
	{
		return GetCDPC().PlayerReplicationInfo.PlayerName;
	}
	return "-";
}

/* Match: the number a row of RequestRecords came with */
public reliable server simulated function RequestRecordPlayers( int Match )
{
	local CD_Survival CD;

	CD = GetCD();
	if ( CD != None && CD.MatchLog != None )
	{
		ReceiveRecordPlayers( Match, CD.MatchLog.PlayersText( Match, CD.bShareStats ? "" : OwnID() ) );
	}
}

protected reliable client simulated function ReceiveRecordsPage( byte Kind, int From, int Total, bool bFeatureOff, bool bShareStats )
{
	if ( RecordsMenu() != None )
	{
		RecordsMenu().ReceivePage( Kind, From, Total, bFeatureOff, bShareStats );
	}
}

protected reliable client simulated function ReceiveRecordsRow( byte Kind, int From, string Row )
{
	if ( RecordsMenu() != None )
	{
		RecordsMenu().ReceiveRow( Kind, From, Row );
	}
}

protected reliable client simulated function ReceiveRecordPlayers( int Match, string Lines )
{
	if ( RecordsMenu() != None )
	{
		RecordsMenu().ReceivePlayers( Match, Lines );
	}
}

private simulated function xUI_RecordsMenu RecordsMenu()
{
	return xUI_RecordsMenu( GetCDPC().GetGUIController().FindActiveMenu('RecordsMenu') );
}

/* The admin menu's Features page (CD_Features) */
public reliable server simulated function GetFeatures()
{
	if ( GetCD() != None && GetCD().Features != None )
	{
		ReceiveFeatures( GetCD().Features.StateString() );
	}
}

protected reliable client simulated function ReceiveFeatures( string State )
{
	local xUI_AdminMenu AdminMenu;

	AdminMenu = xUI_AdminMenu( GetCDPC().GetGUIController().FindActiveMenu('AdminMenu') );
	if ( AdminMenu != None )
	{
		AdminMenu.ReceiveFeatures( State );
	}
}

public reliable server simulated function SetFeature( string Feature, bool bOn )
{
	local string Msg;

	if ( GetCD() == None || GetCD().Features == None )
	{
		return;
	}
	// only admins: the menu is not the only way to call this
	if ( !GetCDPC().hasAdminLevel() )
	{
		GetCDPC().LocalizedClientMessage( "<local>CD_Features.AdminOnlyMsg</local>", 'CDEcho' );
		return;
	}
	Msg = GetCD().Features.Set( Feature, bOn, GetCDPC().PlayerReplicationInfo != None ? GetCDPC().PlayerReplicationInfo.PlayerName : "?", true );
	GetCDPC().LocalizedClientMessage( Msg, 'CDEcho' );
	ReceiveFeatures( GetCD().Features.StateString() );
}

public reliable server simulated function GetDisableCDRecordOnline()
{
	ReceiveDisableCDRecordOnline(GetCD().bDisableCDRecordOnline);
}

protected reliable client simulated function ReceiveDisableCDRecordOnline(bool bDisable)
{
	local KFGUI_Page FoundMenu;
	local xUI_AdminMenu AdminMenu;

	FoundMenu = GetCDPC().GetGUIController().FindActiveMenu('AdminMenu');
	AdminMenu = xUI_AdminMenu(FoundMenu);

	if ( AdminMenu != None )
	{
		AdminMenu.ReceiveDisableCDRecordOnline(bDisable);
		return;
	}

	`cdlog("Admin Menu Others is not active");
}

public reliable server simulated function SetDisableCDRecordOnline(bool bDisable)
{
	if ( !GetCDPC().AdminCall() )
	{
		return;
	}
	GetCD().bDisableCDRecordOnline = bDisable;
	GetCD().RoomStandard.ExtraChanged("DisableCDRecordOnline", true);
}

public reliable server simulated function GetDisableCustomPostGameMenu()
{
	ReceiveDisableCustomPostGameMenu(GetCD().bDisableCustomPostGameMenu);
}

protected reliable client simulated function ReceiveDisableCustomPostGameMenu(bool bDisable)
{
	local KFGUI_Page FoundMenu;
	local xUI_AdminMenu AdminMenu;

	FoundMenu = GetCDPC().GetGUIController().FindActiveMenu('AdminMenu');
	AdminMenu = xUI_AdminMenu(FoundMenu);

	if ( AdminMenu != None )
	{
		AdminMenu.ReceiveDisableCustomPostGameMenu(bDisable);
		return;
	}

	`cdlog("Admin Menu Others is not active");
}

public reliable server simulated function SetDisableCustomPostGameMenu(bool bDisable)
{
	if ( !GetCDPC().AdminCall() )
	{
		return;
	}
	GetCD().bDisableCustomPostGameMenu = bDisable;
	GetCD().RoomStandard.ExtraChanged("DisableCustomPostGameMenu", true);
}

/* ==============================================================================================================================
 *	Match settings menu (#22)
 * ============================================================================================================================== */

// Sends every CD setting to the owner's match settings menu, one row per call.
public reliable server simulated function RequestMatchSettings()
{
	local CD_Survival CD;
	local StructChatCommand scc;
	local string Command, Hint;
	local int i;

	CD = GetCD();
	if (CD == None)
	{
		return;
	}

	if (CD.ProfileVote != None)
	{
		ReceiveProfileNames(CD.ProfileVote.GetProfileNames());
	}
	if (CD.CycleStats != None)
	{
		GetCDPC().ClientRecommendedCycles(CD.CycleStats.Recommend(CD.SpawnCycleCatalog, CD.GameLength, CD.SpawnCycle));
	}

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		Command = "";
		Hint = "";
		if (CD.AllSettings[i].GetChatWriteCommand(scc))
		{
			// The shortest name doubles as the setting's key in settings codes
			// (!cdmm -> mm).
			Command = class'CD_SettingsCode'.static.ShortestCommand(scc.Names);
			if (scc.ParamHints.Length > 0) Hint = scc.ParamHints[0];
		}

		ReceiveMatchSetting(i, CD.AllSettings.Length, CD.AllSettings[i].GetOptionName(), Command,
			class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetCurrentIndicator()),
			class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetStagedIndicator()), Hint,
			(CD_BasicSetting(CD.AllSettings[i]) == None) ? "" : class'CD_SettingsCode'.static.NormalizeValue(CD_BasicSetting(CD.AllSettings[i]).DefaultSettingIndicator));
	}
}

protected reliable client simulated function ReceiveMatchSetting(int Index, int Total, string OptionName, string Command,
	string Current, string Staged, string Hint, string DefaultValue)
{
	local xUI_MatchSettingsMenu Menu;

	// the command bar shows a setting's value under it
	GetCDPC().NoteSettingValue(OptionName, Current, Staged);

	Menu = xUI_MatchSettingsMenu(GetCDPC().GetGUIController().FindActiveMenu('MatchSettingsMenu'));
	if (Menu != None)
	{
		Menu.ReceiveSetting(Index, Total, OptionName, Command, Current, Staged, Hint, DefaultValue);
	}
}

// Applies the changes made in the match settings menu.  Each line is the chat
// write command of one setting and its new value.  The lines go through the
// same handler as chat commands, so permissions, staging and the moment the
// change takes effect are exactly the same as typing them in chat.
public reliable server simulated function ApplyMatchSettings(string Lines)
{
	local CD_Survival CD;
	local array<string> Commands, Tokens;
	local int i;

	CD = GetCD();
	if (CD == None)
	{
		return;
	}

	ParseStringIntoArray(Lines, Commands, Chr(10), true);
	for (i = 0; i < Commands.Length && i < CD.AllSettings.Length; i++)
	{
		ParseStringIntoArray(Commands[i], Tokens, " ", true);
		if (Tokens.Length != 2 || !IsSettingWriteCommand(CD, Tokens[0]))
		{
			`cdlog("ApplyMatchSettings: ignored line: " $ Commands[i]);
			continue;
		}
		// Chat lower-cases the whole message; keep the registered command name as
		// is (names are compared case-sensitively) and lower-case only the value.
		CD.ChatCommander.RunCDChatCommandIfAuthorized(GetCDPC(), Tokens[0] @ Locs(Tokens[1]));
	}

	RequestMatchSettings();
}

protected reliable client simulated function ReceiveProfileNames(string Names)
{
	local xUI_MatchSettingsMenu Menu;

	Menu = xUI_MatchSettingsMenu(GetCDPC().GetGUIController().FindActiveMenu('MatchSettingsMenu'));
	if (Menu != None)
	{
		Menu.ReceiveProfileNames(Names);
	}
}

// The menu's profile vote button: the same as typing "!cdvote <name>".
public reliable server simulated function VoteForProfile(string ProfileName)
{
	local CD_Survival CD;

	CD = GetCD();
	if (CD != None && ProfileName != "" && InStr(ProfileName, " ") == INDEX_NONE)
	{
		CD.ChatCommander.RunCDChatCommandIfAuthorized(GetCDPC(), "!cdvote" @ ProfileName);
		// A vote that passed has changed the settings: refresh the menu.
		RequestMatchSettings();
	}
}

// Settings code (#6) of the current settings, for the menu's Copy button.
public reliable server simulated function RequestSettingsCode()
{
	local CD_Survival CD;

	CD = GetCD();
	if (CD != None)
	{
		ReceiveSettingsCode(class'CD_SettingsCode'.static.Build(CD.AllSettings));
	}
}

protected reliable client simulated function ReceiveSettingsCode(string Code)
{
	local xUI_MatchSettingsMenu Menu;

	Menu = xUI_MatchSettingsMenu(GetCDPC().GetGUIController().FindActiveMenu('MatchSettingsMenu'));
	if (Menu != None)
	{
		Menu.ReceiveSettingsCode(Code);
	}
}

private function bool IsSettingWriteCommand(CD_Survival CD, string CommandName)
{
	local StructChatCommand scc;
	local int i, j;

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		if (!CD.AllSettings[i].GetChatWriteCommand(scc))
		{
			continue;
		}
		for (j = 0; j < scc.Names.Length; j++)
		{
			if (scc.Names[j] ~= CommandName)
			{
				return true;
			}
		}
	}
	return false;
}

/* ------------------------------------------------------------------------------------------------
 *	Actions page (xUI_ActionsMenu): buttons for what used to need a chat command.
 *	Each button is turned into the chat command it stands for and goes through
 *	the same handler, so permissions and messages are those of the command.
 *	Only the commands listed here can be run this way.
 * ------------------------------------------------------------------------------------------------ */

public reliable server simulated function RunAction(name Action, string Arg)
{
	local CD_Survival CD;
	local CD_GameReplicationInfo CDGRI;
	local string Cmd;

	CD = GetCD();
	if (CD == None)
	{
		return;
	}
	switch (Action)
	{
		case 'VoteYes':
			CDGRI = CD_GameReplicationInfo(CD.MyKFGRI);
			if (CDGRI != None && CDGRI.VoteInfo.Kind == 1)
				Cmd = "!cdretry";
			else
				Cmd = "!cdyes";
			break;
		case 'Retry':         Cmd = "!cdretry"; break;
		case 'PauseTrader':   Cmd = "!cdpt";    break;
		case 'UnpauseTrader': Cmd = "!cdupt";   break;
		case 'SkipTrader':    Cmd = "!cdst";    break;
		case 'Ready':         Cmd = "!cdr";     break;
		case 'Unready':       Cmd = "!cdur";    break;
		case 'SwitchRole':    Cmd = "!cdsr";    break;
		case 'FillSpares':    Cmd = "!cdfs";    break;
		case 'ToggleDual':    Cmd = "!tdd";     break;
		case 'ResetSettings': Cmd = "!cdrs";    break;
		case 'TierCycle':
			if (Len(Arg) == 1 && InStr("sabcd", Locs(Arg)) != INDEX_NONE)
				Cmd = "!cdsc tier:" $ Locs(Arg);
			break;
	}
	if (Cmd != "")
	{
		CD.ChatCommander.RunCDChatCommandIfAuthorized(GetCDPC(), Cmd);
	}
}

// Information commands: the text comes back to this player only, for the page
public reliable server simulated function RequestInfo(name Info, string Arg)
{
	local CD_Survival CD;
	local string Cmd, Reply;

	CD = GetCD();
	if (CD == None)
	{
		return;
	}
	switch (Info)
	{
		case 'Settings':
			Cmd = "!cdinfo";
			if (InStr("|full|basic|dynamic|albino|start|boss|", "|" $ Arg $ "|") != INDEX_NONE)
				Cmd @= Arg;
			break;
		case 'Players': Cmd = "!cdpi";      break;
		case 'RPW':     Cmd = "!rpwinfo";   break;
		case 'Version': Cmd = "!cdversion"; break;
		case 'Leaderboard': Cmd = "!cdlb"; break;
		case 'Stats':
			if (InStr("|acc|dmgd|dmgt|dosh|hs|hsacc|healsg|healsr|larg|hu|shotsf|shotsh|", "|" $ Arg $ "|") != INDEX_NONE)
				Cmd = "!cds" @ Arg;
			break;
	}
	if (Cmd != "")
	{
		Reply = CD.ChatCommander.RunForReply(GetCDPC(), Cmd);
		ReceiveInfo(Reply);
	}
}

// The Commands page (xUI_CommandsMenu): runs a command line as if this
// player typed it.  A look-up's answer (and a problem: unknown command,
// usage, no authority) comes back to the page; other answers go to the chat.
public reliable server simulated function RunCommandFromMenu(string Line)
{
	local CD_Survival CD;
	local CD_ChatCommander.ChatCall Call;
	local string Cmd;

	CD = GetCD();
	if (CD == None || CD.ChatCommander == None)
	{
		return;
	}
	Line = class'CD_ChatText'.static.NormalizeChat(Left(Line, 255));
	Cmd = Locs(Line);
	CD.ChatCommander.ResolveChat(GetCDPC(), Cmd, false, Call);
	CD.ChatCommander.RawCommand = Line;
	if (Call.bPrivate || (Call.Problem != class'CD_ChatCommander'.const.CHAT_OK && Call.Problem != class'CD_ChatCommander'.const.CHAT_EXTRA))
	{
		ReceiveCommandReply(CD.ChatCommander.RunForReply(GetCDPC(), Cmd));
	}
	else
	{
		CD.ChatCommander.RunCDChatCommandIfAuthorized(GetCDPC(), Cmd);
		ReceiveCommandReply("");
	}
	CD.ChatCommander.RawCommand = "";
}

protected reliable client simulated function ReceiveCommandReply(string Text)
{
	local xUI_CommandsMenu Menu;

	Menu = xUI_CommandsMenu(GetCDPC().GetGUIController().FindActiveMenu('CommandsMenu'));
	if (Menu != None)
	{
		Menu.ReceiveReply(GetCDPC().LocalizeSentence(Text));
	}
}

protected reliable client simulated function ReceiveInfo(string Text)
{
	local xUI_ActionsMenu Menu;

	Menu = xUI_ActionsMenu(GetCDPC().GetGUIController().FindActiveMenu('ActionsMenu'));
	if (Menu != None)
	{
		Menu.ReceiveInfo(GetCDPC().LocalizeSentence(Text));
	}
}

defaultproperties
{
	bAlwaysRelevant=false
	bOnlyRelevantToOwner = true
	// ReplicationInfo skips Actor properties after the first update.  Owner
	// must reach the client: without it the client has no connection for
	// this actor and its calls to the server never leave the client.  The
	// first update can come before the controller is known there.
	bSkipActorPropertyReplication=false
}
