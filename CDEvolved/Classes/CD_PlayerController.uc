class CD_PlayerController extends KFPlayerController
	DependsOn(CD_Domain)
	config( CDEvolved_LocalData );

`include(CD_Log.uci)

struct InvSetCombo
{
	var Inventory Inv;
	var bool bSet;
};

struct WeaponUIState
{
	var class<KFPerk> Perk;
	var class<KFWeaponDefinition> WeapDef;
	var int PageNum;
};

struct PerkBoolCombo
{
	var KFPerk Perk;
	var bool bEnd;
};

var config array<LoadoutInfo> LoadoutList;

/* The player's own past matches, for comparison on the result screen (ROADMAP #23) */
struct MatchHistoryEntry
{
	var string Map;
	var string Cycle;
	var float Accuracy;    // percent, -1 when no shots
	var float HSAccuracy;  // percent, -1 when no shots
	var int Dealt;
	var int Taken;
	var int HealGiven;
	var int Kills;
	var int Deaths;
	var name Perk;          // perk detail (#37): the perk played longest
	var float PerkStat1, PerkStat2, PerkStat3; // its first three numbers, -1 when none
};
var config array<MatchHistoryEntry> MatchHistory;
var name PendingPerk;                 // perk detail (#37) seen this match, for the history
var array<float> PendingPerkStats;
var bool bMatchHistorySaved;   // this match is in MatchHistory (a new controller every map)
const MATCH_HISTORY_MAX = 20;
const PROFILE_PERK = 105;       // KFID_SavedPerkIndex (KFProfileSettings.uci)
const BASE_PERKS = 6;           // PerkList: the usual six are first
var config name LastExtraPerk;  // one of the other four, when the player chose it last; the profile keeps one of the six

var config int IniVer;
var config string AlphaGlitter;
var config int ChatCharThreshold;
var config int ChatLineThreshold;
var config bool ClientLogging;

var config bool PlayerDeathSound;
var config bool LargeKillSound;
var config bool LargeKillTicker;

var config float PlayerDeathSoundVolumeMultiplier;
var config float LargeKillSoundVolumeMultiplier;

var config bool HideDualPistol;
var config bool DropItem;

var config bool DisablePickUpOthers;
var config bool DropLocked;
var config bool DisablePickUpLowAmmo;
var config bool ClientAntiOvercap;

var config bool WaveEndStats;
var config bool AlertUnusualSettings;
var config bool DisplayCDTips;
var config bool ShowPickupInfo;

var config bool UseVanillaScoreboard;
var config byte ZedHatType;
var config byte MatchEndResultsMode;   // the result screen at the end of a match: 0 as the server says, 1 after a victory, 2 after a defeat, 3 both, 4 never

// Practice HUD (ROADMAP #2) and death recap (ROADMAP #3)
var config bool ShowPracticeHUD;
var config bool ShowDeathRecap;
var string DeathRecapText;
var string RecommendedCycles;  // from the server (CD_CycleStats.Recommend, #25)
// Welcome screen (xUI_Welcome, sent by CD_Welcome)
var config string WelcomeLang;              // its language: en ja zh-CN zh-TW ko ru pt-BR th ("" = en)
var config bool bHideChatTranslation;       // CD_ChatTranslator: do not show me translations
var string ChatLang;                        // server: the player's game language (GetLanguage)
var bool bChatTranslate;                    // server: the player wants translations
var config array<string> WelcomeHiddenOn;   // servers where "don't show again" is ticked
var config int WelcomeImageNext;            // the picture of the list shown the next time this player joins
// Command bar (xUI_CommandBar)
var config name CommandBarKey;              // the key that opens it (None: no key)
var config array<string> RecentCommands;    // the commands sent from it or the chat, newest first
// #68 Training: what xUI_TrainingMenu shows (TrainLast on the server too)
var config name TrainMenuKey;               // the key that opens it during a Training match (None: no key)
var config string TrainSetup;               // the loop started last (CD_TrainLoop.StartText)
var name TrainKeyShown;                     // the key as it works now: '' when the player has bound it to something else
var string TrainProgress;                   // CD_TrainLoop.ProgressOf
var string TrainShown;                      // on the server: TrainSetup, for the numbers in the window
var bool bTrainChosen;                      // on the server: TrainShown is the drill in the window's boxes, shown during a loop too
var bool bTrainGod, bTrainAmmo;
var int TrainWaves;
var string TrainLast;
var array<string> CertRows;      // #75: per trial "best time;grade;tries", for xUI_CertMenu
var bool bTrainFirst;            // no practice record yet: the window opens on the courses
var string TrainPasses;          // CD_TrainRecord.PassText
var array<string> TrainAreas;    // CD_TrainArea.ListText, empty but on the practice map
var array<string> TrainScenes;   // #70: the wipes that can be played again, "id map: zeds"

// #65 Roguelite: the cards offered this trader time (client)
var int RogueWave;
var array<int> RogueOffer;
var array<int> RogueTotals;   // percent of each kind now
var float RogueEnds;
var config bool bHideTeamPlan;              // #63: no team Dosh panel during trader time
var config bool bShowTeamHUD;               // #64: the team panel during waves (off by default)
var CD_AutoPurchaseHelper PlanHelper;      // #62: server only, estimates the auto-trader plan without touching the real helper
var config bool bNoChatHistory;             // #59: no ↑/↓ history in the chat box
var transient int ChatHistoryPos;           // #59: the line of RecentCommands in the chat box (-1: what was typed)
var transient string ChatHistoryDraft;      // #59: what was typed before ↑
var transient CD_CommandIndex CommandIndex;
var transient PlayerInput CommandKeyInput;  // the input the key is hooked on
// the settings' values the server sent (RequestMatchSettings), for the bar
var transient array<string> SettingNames, SettingCurrent, SettingStaged;
var class<KFGUI_Page> CommandBarMenuClass;
var class<xUI_MenuBase> CommandsMenuClass;
var string WelcomeGuide, WelcomeImage, WelcomeTitle, WelcomeText, WelcomeLinkName, WelcomeLinkURL;
// what CD_Welcome.SendItems sent: 0 a title and message for one language, 1 a section, 2 a link
struct WelcomeItem
{
	var byte Kind;
	var string Lang, A, B;
};
var array<WelcomeItem> WelcomeItems;
var string WelcomeHidden;   // ",difficulty,overview,newcomer,quick,": blocks the screen leaves out
var bool bWelcomeImageRandom;               // a random picture each join instead of the next one
var string WelcomePicture;                  // this join's picture ("banner" = the drawn waveform)
var string WelcomePopupPicture;             // the picture for KF2's own popup (never "banner")
var int WelcomeKFPopup;                     // KF2's popup: -1 left to KF2, 0 not shown, 1 filled in by CD
var string WelcomeKFBanner;                 // the server's KF2 BannerLink (when there is no picture)
var int WelcomePopupTries;
var float DeathRecapTime;
// Detailed stats (ROADMAP #23): rows sent by CD_DetailStats.SendTo
var array<string> DetailRows; // 0 damage taken, 1 large zeds, 2 waves, 3 deaths, 4-5 contribution, 6-9 another player's Player Stats, 10 perk detail

/* Trends (#28): one wave attempt of the viewed player's damage and health, as sent by CD_DetailStats.SendSeriesTo */
struct SeriesView
{
	var int Wave, Loop, Attempt;
	var bool bBoss, bRunning;
	var array<int> Dmg, HP;
	var int Score;        // contribution in this attempt (#45), 100 = expected; -1 none
};
var array<SeriesView> SeriesViews;
var int SeriesStep;
var int SeriesExpected;   // attempts announced by ClientBeginSeries, -1 before any answer
var bool bDetailDirty;
// Running vote (CD_GameReplicationInfo.VoteInfo) this player has agreed with
var int VotedSerial;
var localized string PracticeHUDOnString, PracticeHUDOffString;

var string CDEchoMessageColor;
var string RPWEchoMessageColor;
var string UMEchoMessageColor;
var string SystemMessageColor;
var string MapVoteMessageColor;

var CD_ConsolePrinter Client_CDCP;
var CD_WeaponSkinList Client_CDWSL;
var CD_SpawnCycleCatalog SpawnCycleCatalog;
var private CD_RPCHandler RPCHandler;
var protected CD_CosmeticHandler CosmeticHandler;

var class<xUI_MenuBase>
	CycleMenuClass,
	MatchSettingsMenuClass,
	ActionsMenuClass,
	AdminMenuClass,
	ClientMenuClass,
	PlayersMenuClass,
	RecordsMenuClass,
	AutoTraderMenuClass,
	MapVoteMenuClass,
	ConsoleMenuClass;

var WeaponUIState WeapUIInfo;
var bool AlphaGlitterBool;
var bool bDisableDual;
var bool bTestRestriction;
var bool bRestrict;
var bool bTestPickupMsg;
var bool bShowVolumes;
var bool bShowPathNodes;
var bool bSwitchedRole;
var float JudgeDelay;
var array<int> AnalysisCounts;
var array<UserInfo> AuthorityList;
var array<PerkBoolCombo> LoadoutNotes;
var array<CD_PerkInfo> PerkRestrictions;
var array<CD_SkillInfo> SkillRestrictions;
var array<CD_WeaponInfo> WeaponRestrictions;
var array<PlayerReplicationInfo> MuteChatTargets;
var bool bRequireLv25;
var bool bReadingProfile;
var bool bAntiOvercap;
var bool bAuthReceived;
var byte DownloadStage;
var int DownloadIndex;
var float TestScale;
var float SubTestScale;
var string PendingTitle, PendingBody;

var localized string HelpHintMsg;
var localized string WelcomeHintMsg;
var localized string UniqueSettingsNotify;
var localized string SeeConsoleString;
var localized string LevelRestrictionMsg;
var localized string LevelRequirementMsg;
var localized string PerkRestrictionMsg;
var localized string AuthorityErrorMsg;
var localized string PerkNotOfferedMsg;
var localized string SkillRestrictionMsg;
var localized string BannedString;
var localized string WeaponRestrictionMsg;
var localized string AutoSaleMsg;
var localized string SecondString;
var localized string NotAllowedString;
var localized string CapacityErrorMsg;
var localized string BeSpectatorString;
var localized string BePlayerString;
var localized string AdminMenuAccessErrorString;
var localized string SwitchSkillString;

replication
{
    if ( bNetOwner && Role == ROLE_Authority )
        RPCHandler;
}

/* ==============================================================================================================================
 *	Main functions
 * ============================================================================================================================== */

function CD_PlayerReplicationInfo GetCDPRI()
{
	return CD_PlayerReplicationInfo(PlayerReplicationInfo);
}

function CD_GameReplicationInfo GetCDGRI()
{
	return CD_GameReplicationInfo(WorldInfo.GRI);
}

function CD_Pawn_Human GetCDPawn()
{
	return CD_Pawn_Human(Pawn);
}

public function CD_RPCHandler GetRPCHandler()
{
	if (RPCHandler == None && Role < ROLE_Authority)
    {
        foreach DynamicActors(class'CD_RPCHandler', RPCHandler)
        {
            if (RPCHandler.Owner == self)
			{
				`cdlog("CD_RPCHandler.GetRPCHandler: Found existing RPCHandler for " $ self.name);
                break;
			}
        }
    }
	// The handler can arrive without its owner (CD_RPCHandler
	// bSkipActorPropertyReplication); calls to the server need it.
	if (RPCHandler != None && Role < ROLE_Authority && RPCHandler.Owner != self)
	{
		RPCHandler.SetOwner(self);
	}

	return RPCHandler;
}

public function KF2GUIController GetGUIController()
{
	return class'KF2GUIController'.static.GetGUIController(self);
}

public function bool hasAdminLevel()
{
	return WorldInfo.NetMode == NM_StandAlone || GetCDPRI().AuthorityLevel >= class'CD_AuthorityHandler'.const.ADMIN_LEVEL;
}

/* Server functions can be called by a changed client without the menu or console
   command that checks the level there, so each admin one asks here first. */
function bool AdminCall()
{
	if ( hasAdminLevel() )
	{
		return true;
	}
	LocalizedClientMessage( "<local>CD_Features.AdminOnlyMsg</local>", 'CDEcho' );
	return false;
}

simulated event PostBeginPlay()
{
	SetTimer(JudgeDelay, false, 'StartJudge');
	SetTimer(JudgeDelay, false, 'StartRegister');

	super.PostBeginPlay();

	OnlineSub = class'GameEngine'.static.GetOnlineSubsystem();
	CosmeticHandler = new class'CD_CosmeticHandler';
	Client_CDCP = new class'CD_ConsolePrinter';
	Client_CDWSL = Spawn(class'CD_WeaponSkinList', self);

	if ( 0 >= ChatLineThreshold )
	{
		ChatLineThreshold = 7;
	}

	if ( 0 >= ChatCharThreshold )
	{
		ChatCharThreshold = 340;
	}

	if ( "" == AlphaGlitter )
	{
		AlphaGlitter = "true";
	}

	AlphaGlitterBool = bool( AlphaGlitter );

	if (WorldInfo.NetMode != NM_DedicatedServer)
	{
		class'CD_TraderItemsHelper'.static.CopyWeaponSkins();
	}

	if (WorldInfo.NetMode == NM_Client || WorldInfo.NetMode == NM_StandAlone)
	{
		SetTimer(0.5f, false, 'SetupConfig');
		SetTimer(1.0f, false, 'SendPickupInfo');
		SetTimer(2.f, true, 'ModifyAI');
		SetTimer(0.5f, true, 'PatchAlphaRally');
		SetTimer(1.f, true, 'HookCommandBarKey');
	}

	if (ROLE == ROLE_AUTHORITY)
	{
		RPCHandler = Spawn(class'CD_RPCHandler', self);
	}
}

reliable client simulated function SetupConfig()
{
	local bool bChanged;

	if(IniVer < 4)
	{
		LargeKillSound = false;
		LargeKillTicker = false;
		HideDualPistol = false;
		DisablePickUpOthers = false;
		DropLocked = false;
		DisablePickUpLowAmmo = false;
	}
	if(IniVer < 5)
	{
		DropItem = false;
	}
	if(IniVer < 6)
	{
		WaveEndStats = false;
	}
	if(IniVer < 9)
	{
		AlertUnusualSettings = true;
		DisplayCDTips = true;
		ShowPickupInfo = true;
		bChanged = true;
	}
	if(IniVer < 10)
	{
		ShowPracticeHUD = false;
		ShowDeathRecap = true;
		bChanged = true;
	}
	if(IniVer < 11)
	{
		CommandBarKey = 'Slash';
		bChanged = true;
	}
	if(IniVer < 12)
	{
		TrainMenuKey = 'L';
		bChanged = true;
	}
	if(bChanged)
	{
		IniVer = 12;
		SaveConfig();
//		SetTimer(1.f, false, 'ShowUpdateOverview');
	}
}

function DelayedInitialization()
{
	ShowHelpHint();
	class'CD_Welcome'.static.Send(self);
	SynchSettings();
	SetupAuthList();
	ClientSendLoadoutList();
	SetupCycleList();
	SendCustomCycles();
	SynchServerIP();
}

reliable client function SynchServerIP(){
	ServerSynchServerIP(Worldinfo.GetAddressURL());
}

reliable server function ServerSynchServerIP(string ServerIP){
	CD_Survival(WorldInfo.Game).SynchServerIP(ServerIP);
}

/* ------------------------------------------------------------------ the perks (0.11.0)
   PerkList always holds all ten, the usual six first, so a perk has the same number in every match and
   on every server; what this match offers is in KFGRI.PerksAvailableData (CD_Survival.AllowedPerks), and
   the screens show only that. The number in the Steam profile is only ever one of the six: KF2 itself, and
   CD without the others, would read a higher one as another perk. One of the other four is remembered
   by its name instead (LastExtraPerk). */

/* The perk to start with. The profile's number can be KF2's own (6 to 9: map it by class) or CD's. */
simulated function byte CheckCurrentPerkAllowed()
{
	local int i;

	i = SavedPerkIndex;
	if ( bReadingProfile && i >= BASE_PERKS && i < class'KFPlayerController'.default.PerkList.Length )
	{
		i = PerkList.Find( 'PerkClass', class'KFPlayerController'.default.PerkList[i].PerkClass );
	}
	// (a host's own choice is not that of the others)
	if ( LastExtraPerk != '' && LocalPlayer( Player ) != None )
	{
		for ( SavedPerkIndex = BASE_PERKS; SavedPerkIndex < PerkList.Length; SavedPerkIndex++ )
		{
			if ( PerkList[SavedPerkIndex].PerkClass.Name == LastExtraPerk && IsPerkOffered( PerkList[SavedPerkIndex].PerkClass ) )
			{
				return SavedPerkIndex;
			}
		}
	}
	if ( i < 0 || i >= PerkList.Length || !IsPerkOffered( PerkList[i].PerkClass ) )
	{
		i = 0;
		while ( i < PerkList.Length - 1 && !IsPerkOffered( PerkList[i].PerkClass ) )
		{
			i++;
		}
	}
	SavedPerkIndex = byte( i );
	return SavedPerkIndex;
}

/* Reading the profile leaves its perk as it is: a perk that this match does not offer is back in the next one */
function OnReadProfileSettingsComplete( byte LocalUserNum, bool bWasSuccessful )
{
	local int Kept;

	StoredLocalUserNum = LocalUserNum;
	Kept = GetProfilePerk();
	bReadingProfile = true;
	super.OnReadProfileSettingsComplete( LocalUserNum, bWasSuccessful );
	bReadingProfile = false;
	SetProfilePerk( Kept );
}

/* A client gets the match's list of perks after it may have read the profile: choose again */
function UpdatePerkOnInit()
{
	local int Kept;

	Kept = GetProfilePerk();
	if ( Kept != INDEX_NONE )
	{
		SavedPerkIndex = byte( Kept );
		bReadingProfile = true;
	}
	super.UpdatePerkOnInit();
	bReadingProfile = false;
	SetProfilePerk( Kept );
	SettlePerk();
}

/* The server was already told another perk (before the list arrived): tell it the right one */
function SettlePerk()
{
	if ( IsLocalController() && Pawn == None && CurrentPerk != None && CurrentPerk.Class != PerkList[SavedPerkIndex].PerkClass )
	{
		RequestPerkChange( SavedPerkIndex );
	}
}

/* Can this perk be chosen in this match? Before the match's list is known: the usual six */
function bool IsPerkOffered( class<KFPerk> Perk )
{
	local KFGameReplicationInfo KFGRI;

	KFGRI = KFGameReplicationInfo( WorldInfo.GRI );
	return ( KFGRI != None ) ? KFGRI.IsPerkAllowed( Perk ) : !IsExtraPerk( Perk );
}

/* One of the four that are off unless the server offers them */
function bool IsExtraPerk( class<KFPerk> Perk )
{
	return PerkList.Find( 'PerkClass', Perk ) >= BASE_PERKS;
}

/* One of the four in a practice alone: the rules for a server's players do not stop it there */
function bool IsPracticeOnlyPerk( class<KFPerk> Perk )
{
	return WorldInfo.NetMode == NM_Standalone && CD_Survival( WorldInfo.Game ) != None && CD_Survival( WorldInfo.Game ).MatchFamily == "training"
		&& IsExtraPerk( Perk );
}

/* The perk number in the Steam profile; INDEX_NONE without a profile */
function int GetProfilePerk()
{
	local KFProfileSettings Profile;

	if ( OnlineSub == None || OnlineSub.PlayerInterface == None )
	{
		return INDEX_NONE;
	}
	Profile = KFProfileSettings( OnlineSub.PlayerInterface.GetProfileSettings( StoredLocalUserNum ) );
	return ( Profile != None ) ? Profile.GetProfileInt( PROFILE_PERK ) : INDEX_NONE;
}

function SetProfilePerk( int Number )
{
	if ( Number != INDEX_NONE && GetProfilePerk() != Number )
	{
		KFProfileSettings( OnlineSub.PlayerInterface.GetProfileSettings( StoredLocalUserNum ) ).SetProfileSettingValueInt( PROFILE_PERK, Number );
	}
}

/* The player chose this perk in a menu. Kept: the profile's number from before. One of the four is
   remembered by name and leaves the profile alone. */
function NotePerkChoice( int PerkIndex, int Kept )
{
	local name Extra;

	if ( PerkIndex >= BASE_PERKS )
	{
		Extra = PerkList[PerkIndex].PerkClass.Name;
		SetProfilePerk( Kept );
	}
	if ( Extra != LastExtraPerk )
	{
		LastExtraPerk = Extra;
		SaveConfig();
	}
}

/* The windows that work per perk (auto trader, restrictions) have a button for each of the ten: show
   those of this match in one row from X, W wide. Last: one more button at the end of the row.
   True if the window showed a perk that this match does not offer: it is on the first one now. */
function bool LayoutPerkButtons( KFGUI_MultiComponent Window, float X, float W, optional name Last )
{
	local KFGUI_Button Btn;
	local class<KFPerk> Perk;
	local int i, n, Slots;
	local float Size;
	local bool bMoved;

	Slots = ( Last != '' ) ? 1 : 0;
	bMoved = WeapUIInfo.Perk != None && !IsPerkOffered( WeapUIInfo.Perk );
	for ( i = 0; i < PerkList.Length; i++ )
	{
		Slots += IsPerkOffered( PerkList[i].PerkClass ) ? 1 : 0;
	}
	n = 0;
	Size = ( W - 0.01 * ( Slots - 1 ) ) / Slots;
	for ( i = 0; i < PerkList.Length; i++ )
	{
		Perk = PerkList[i].PerkClass;
		Btn = KFGUI_Button( Window.FindComponentID( PerkButtonID( Perk ) ) );
		if ( Btn == None )
		{
			continue;
		}
		Btn.bVisible = IsPerkOffered( Perk );
		if ( !Btn.bVisible )
		{
			continue;
		}
		if ( bMoved && n == 0 )
		{
			WeapUIInfo.Perk = Perk;
		}
		Btn.XPosition = X + n * ( Size + 0.01 );
		Btn.XSize = Size;
		Btn.bDisabled = WeapUIInfo.Perk == Perk;
		Btn.bSelected = Btn.bDisabled;
		Btn.OverlayTexture.Texture = Perk.default.PerkIcon;
		Btn.OverlayTexture.UL = 256;
		Btn.OverlayTexture.VL = 256;
		n++;
	}
	if ( Last != '' )
	{
		Btn = KFGUI_Button( Window.FindComponentID( Last ) );
		Btn.XPosition = X + n * ( Size + 0.01 );
		Btn.XSize = Size;
	}
	return bMoved;
}

static function name PerkButtonID( class<KFPerk> Perk )
{
	return name( Mid( string( Perk.Name ), 7 ) );
}

/* The perk of one of those buttons; None for any other button */
function class<KFPerk> PerkOfButton( name ButtonID )
{
	local int i;

	for ( i = 0; i < PerkList.Length; i++ )
	{
		if ( PerkButtonID( PerkList[i].PerkClass ) == ButtonID )
		{
			return PerkList[i].PerkClass;
		}
	}
	return None;
}

reliable client function SetupCycleList()
{
	SpawnCycleCatalog = new class'CD_SpawnCycleCatalog';
	SpawnCycleCatalog.ClientSetup();
}

reliable client function ClientRecommendedCycles(string S)
{
	RecommendedCycles = S;
}

/* The server's custom cycles (#17), one wave per call */
function SendCustomCycles()
{
	local array<CD_CustomCyclePreset> List;
	local int i, k;

	if ( CD_Survival(WorldInfo.Game) == None || CD_Survival(WorldInfo.Game).SpawnCycleCatalog == None )
	{
		return;
	}
	CD_Survival(WorldInfo.Game).SpawnCycleCatalog.GetCustomCycles( List );
	for ( i = 0; i < List.Length; i++ )
	{
		for ( k = 0; k < List[i].ShortDefs.Length; k++ )  ClientCustomCycleWave( List[i].CycleName, List[i].Author, List[i].PubDate, 0, k + 1, List[i].ShortDefs[k] );
		for ( k = 0; k < List[i].NormalDefs.Length; k++ ) ClientCustomCycleWave( List[i].CycleName, List[i].Author, List[i].PubDate, 1, k + 1, List[i].NormalDefs[k] );
		for ( k = 0; k < List[i].LongDefs.Length; k++ )   ClientCustomCycleWave( List[i].CycleName, List[i].Author, List[i].PubDate, 2, k + 1, List[i].LongDefs[k] );
	}
}

reliable client function ClientCustomCycleWave( string Cycle, string Author, string PubDate, byte Length, byte Wave, string Def )
{
	if ( SpawnCycleCatalog == None )
	{
		SetupCycleList();
	}
	SpawnCycleCatalog.AddCustomWave( Cycle, Author, PubDate, Length, Wave, Def );
}

reliable client function ShowHelpHint()
{
	ClientMessage(HelpHintMsg, 'CDEcho');
	ClientMessage(WelcomeHintMsg, 'CDEcho');
}

reliable server function SynchSettings()
{
	CD_Survival(WorldInfo.Game).SynchSettings(self);
}

reliable client function SynchWeapDmgList(WeaponDamage WeapDmg)
{
	local int i;

	i = MatchStats.WeaponDamageList.Find('WeaponDef', WeapDmg.WeaponDef);
	if(i == INDEX_NONE)
	{
		`Log("SYNCH WEAP DMG LIST: SOMTHING WRONG");
		i = MatchStats.WeaponDamageList.length;
		MatchStats.WeaponDamageList.Add(1);
	}

	MatchStats.WeaponDamageList[i].DamageAmount = WeapDmg.DamageAmount;
	MatchStats.WeaponDamageList[i].HeadShots = WeapDmg.HeadShots;
	MatchStats.WeaponDamageList[i].LargeZedKills = WeapDmg.LargeZedKills;
}

reliable client function ResetSettings()
{
	PerkRestrictions.Remove(0, PerkRestrictions.length);
	SkillRestrictions.Remove(0, SkillRestrictions.length);
	WeaponRestrictions.Remove(0, WeaponRestrictions.length);
}

reliable client function ReceiveAuthority(int AuthLv)
{
	GetCDPRI().AuthorityLevel = AuthLv;
}

reliable client function ReceiveLevelRestriction(bool bLv)
{
	bRequireLv25 = bLv;
}

reliable client function ReceiveAntiOvercap(bool bEnable)
{
	bAntiOvercap = bEnable;
}

reliable client function ReceivePerkRestrictions(CD_PerkInfo PR)
{
	PerkRestrictions.AddItem(PR);
}

reliable client function ReceiveSkillRestrictions(CD_SkillInfo SR)
{
	SkillRestrictions.AddItem(SR);
}

reliable client function ReceiveWeaponRestrictions(CD_WeaponInfo WR)
{
	WeaponRestrictions.AddItem(WR);
}

reliable client function SynchFinished()
{
	if(!IsAllowedWeapon(class'KFGame.KFWeapDef_HRG_93R', GetCDGRI().BossWaveComes(), false))
	{
		SurvivalPerkSecondaryWeapIndex = 0;
		CurrentPerk.SetSecondaryWeaponSelectedIndex(SurvivalPerkSecondaryWeapIndex);
	}
}

function NotifyUniqueSettings()
{
	ClientNotifyUniqueSettings();
}

reliable client function ClientNotifyUniqueSettings()
{
	if(AlertUnusualSettings)
		ClientMessage(UniqueSettingsNotify, 'UMEcho');
}

reliable client function ClientSendLoadoutList()
{
	local int i, j;

	for(i=0; i<LoadoutList.length; i++)
	{
		for(j=0; j<LoadoutList[i].WeapDef.length; j++)
		{
			SendLoadoutList(LoadoutList[i].Perk, LoadoutList[i].WeapDef[j], i==0 && j==0, j, LoadoutList[i].WeapDef.length);
		}
	}
}

function SendLoadoutList(class<KFPerk> Perk, class<KFWeaponDefinition> WeapDef, bool bInit, int Priority, int DefLen)
{
	ServerReceiveLoadoutList(Perk, WeapDef, bInit, Priority, DefLen);
}

reliable server function ServerReceiveLoadoutList(class<KFPerk> Perk, class<KFWeaponDefinition> WeapDef, bool bInit, int Priority, int DefLen)
{
	local CD_AutoPurchaseHelper CDAPH;

	CDAPH = CD_AutoPurchaseHelper(GetPurchaseHelper());
	if(CDAPH == none)
	{
		`cdlog("CD_AutoPurchaseHelper is none!");
		return;
	}

	CDAPH.ServerReceiveLoadoutList(Perk, WeapDef, bInit, Priority, DefLen);
}

reliable server function ServerRemoveLoadoutList(int idx, class<KFPerk> Perk)
{
	local CD_AutoPurchaseHelper CDAPH;

	CDAPH = CD_AutoPurchaseHelper(GetPurchaseHelper());
	if(CDAPH == none)
	{
		`cdlog("CD_AutoPurchaseHelper is none!");
		return;
	}

	CDAPH.RemoveLoadoutList(idx, Perk);
}

reliable server function ServerSwitchLoadoutList(int i, int j, class<KFPerk> Perk)
{
	local CD_AutoPurchaseHelper CDAPH;

	CDAPH = CD_AutoPurchaseHelper(GetPurchaseHelper());
	if(CDAPH == none)
	{
		`cdlog("CD_AutoPurchaseHelper is none!");
		return;
	}

	CDAPH.SwitchLoadoutList(i, j, Perk);
}

//function ShowUpdateOverview(){ ShowConnectionProgressPopup(PMT_AdminMessage,"Update Overview", UpdateOverview); }

reliable client event TeamMessage( PlayerReplicationInfo PRI, coerce string S, name Type, optional float MsgLifeTime  )
{
	local bool b;
	local int MessageChars, MessageLines;
	local array<string> Tokens;

	// Messages from CD bypass the usual chat display code
	if ( S != "" && GetColorbyType(Type) != "" )
	{
		MessageChars = Len(s);

		ParseStringIntoArray( S, Tokens, "\n", false );
		MessageLines = Tokens.Length;

		if ( MessageLines > ChatLineThreshold || MessageChars > ChatCharThreshold || Type == 'Console')
		{
			LocalPlayer(Player).ViewportClient.ViewportConsole.OutputText("#{00ff00}[ControlledDifficulty]#{NOPARSE}\n  " $ Repl(S, "\n", "\n  "));
			S = SeeConsoleString;
		}

		// Attempt to append it to the PartyWidget or PostGameMenu (if active)
		if (MyGFxManager != none)
		{
			`cdlog( "chatdebug: PartyWidget instance is " $ MyGFxManager.PartyWidget, ClientLogging );

			if ( None != MyGFxManager.PartyWidget )
			{
				b = MyGFxManager.PartyWidget.ReceiveMessage( S, GetColorbyType(Type) );
				`cdlog( "chatdebug: PartyWidget.ReceiveMessage returned " $ b, ClientLogging );
			}

			`cdlog( "chatdebug: PostGameMenu is " $ MyGFxManager.PostGameMenu, ClientLogging );

			if( None != MyGFxManager.PostGameMenu )
			{
				MyGFxManager.PostGameMenu.ReceiveMessage( S, GetColorbyType(Type) );
			}
		}

		// Attempt to append it to GFxHUD.HudChatBox (this is at the lower-left 
		// of the player's screen after the game starts)
		if( None != MyGFxHUD && None != MyGFxHUD.HudChatBox )
		{
			MyGFxHUD.HudChatBox.AddChatMessage(S, GetColorbyType(Type));
		}
	}

	else if(HideMessage(S, PRI))
		return;

	else
	{
		// Everything else is processed as usual
		super.TeamMessage( PRI, S, Type, MsgLifeTime );
	}
}

function string GetColorbyType(name Type)
{
	if(Type == 'CDEcho' || Type == 'Console') return CDEchoMessageColor;
	else if(Type == 'RPWEcho') return RPWEchoMessageColor;
	else if(Type == 'UMEcho') return UMEchoMessageColor;
	else if(Type == 'System') return SystemMessageColor;
	else if(Type == 'MapVote') return MapVoteMessageColor;
	else return "";
}

// If hide message
function bool HideMessage(string S, PlayerReplicationinfo PRI)
{
	switch(S)
	{
		case "!ot":
		case "!cdot":
		case "!cdat":
		case "!cdautotrader":
		case "!cdwho":
		case "!cdr":
		case "!cdready":
		case "!cdur":
		case "!cdunready":
		case "!cdmystats":
		case "!cdms":
		case "!cdinfo":
		case "!tdd":
		case "!cdfs":
			return true;
	}

	return (PRI != PlayerReplicationInfo && S ~= "!cdal") ||
		   (MuteChatTargets.Find(PRI) != INDEX_NONE);
}

/* ==============================================================================================================================
 *	RPW
 * ============================================================================================================================== */

function StartJudge()
{
	SettlePerk();
	SetTimer(0.1f, true, 'JudgePlayers');
}

function JudgePlayers()
{
	local Weapon CurWeapon;

	if( PlayerReplicationInfo != none &&
		(!PlayerReplicationInfo.bWaitingPlayer || PlayerReplicationInfo.bReadyToPlay) )
		RestrictPlayer();

	if(pawn != none)
	{
		CurWeapon = pawn.Weapon;
		
		if(CurWeapon != none)
			RestrictWeapon(CurWeapon);
	}
}

function StartRegister(){ SetTimer(2.f, true, 'RegisterStats'); }

function RegisterStats()
{
	if(KFGameReplicationInfo(WorldInfo.GRI).bTraderIsOpen)
	{
		GetCDPRI().DmgD = MatchStats.TotalDamageDealt;
	}
	else
	{
		GetCDPRI().DmgD = Max(MatchStats.TotalDamageDealt + PWRI.VectData1.Z, GetCDPRI().DmgD);
	}
}

function RestrictPlayer()
{
	local class<KFPerk> Perk;
	local int SkillIdx;
	local string RestrictMessage;

	Perk = GetPerk().GetPerkClass();

	//	LevelRestriction
	if(IsRestrictedLevel(GetPerk().GetLevel(), Perk))
	{
		if(!bRestrict)
			ShowConnectionProgressPopup(PMT_ConnectionFailure, LevelRestrictionMsg, LevelRequirementMsg);

		if(!TrySwitchPerk())
			TryExterminate();

		bRestrict = true;
	}

	//	A perk that this match does not offer (only the player's own game knows and changes the choice)
	else if(IsLocalController() && !IsPerkOffered(Perk))
	{
		if(!bRestrict)
			ShowConnectionProgressPopup(PMT_ConnectionFailure, PerkRestrictionMsg, PerkNotOfferedMsg $ Perk.default.PerkName);

		TrySwitchPerk();
		bRestrict = true;
	}

	//	PerkRestriction
	else if(IsRestrictedPerk(Perk))
	{
		if(!bRestrict)
			ShowConnectionProgressPopup(PMT_ConnectionFailure, PerkRestrictionMsg, AuthorityErrorMsg $ Mid(string(Perk), 7));
		
		if(!TrySwitchPerk())
			TryExterminate();

		bRestrict = true;
	}

	else bRestrict = false;

	//	SkillRestriction
	if(RestrictedSkillIsActive(Perk, SkillIdx))
	{	
		TrySwitchSkill(SkillIdx, Perk);
		RestrictMessage = SkillBanMessage(Perk, SkillIdx);
		RestrictMessage @= BannedString;
		ShowConnectionProgressPopup(PMT_AdminMessage, SkillRestrictionMsg, RestrictMessage);	
	}
}

function TryExterminate()
{
	if(Pawn == none || PlayerReplicationInfo.bWaitingPlayer)
		return;

	if(KFGameReplicationInfo(WorldInfo.GRI).bTraderIsOpen)
		Pawn.Health = max(Pawn.Health-10,1);
	
	else if (Pawn.Health>=0)
		Pawn.FellOutOfWorld(none);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function bool TrySwitchPerk(optional out byte PerkIndex)
{
	for(PerkIndex=0; PerkIndex<PerkList.length; PerkIndex++)
	{
		if(IsPerkOffered(PerkList[PerkIndex].PerkClass) && !IsRestrictedLevel(PerkList[PerkIndex].PerkLevel, PerkList[PerkIndex].PerkClass) && !IsRestrictedPerk(PerkList[PerkIndex].PerkClass))
		{
			RequestPerkChange(PerkIndex);
			return true;
		}
	}

	return false;
}

/* The rules for a server's players do not stop the four other perks in a solo practice */
function bool IsRestrictedLevel(byte PerkLevel, optional class<KFPerk> Perk)
{
	return bRequireLv25 && 25 > PerkLevel && !IsPracticeOnlyPerk(Perk);
}

function bool IsRestrictedPerk(class<KFPerk> Perk)
{
	local int i;

	if(IsPracticeOnlyPerk(Perk))
		return false;

	for(i=0; i<PerkRestrictions.length; i++)
	{
		if( Perk == PerkRestrictions[i].Perk &&
			( PerkRestrictions[i].RequiredLevel > GetCDPRI().AuthorityLevel) )
		{
			return true;
		}
	}

	return false;
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function bool RestrictedSkillIsActive(class<KFPerk> Perk, out int SkillIdx)
{
	local int i;

	for(i=0; i<SkillRestrictions.length; i++)
	{
		if(Perk == SkillRestrictions[i].Perk && GetSkillActivity(SkillRestrictions[i].Skill))
		{
			SkillIdx = SkillRestrictions[i].Skill;
			return true;
		}
	}
	
	return false;
}

function bool IsRestrictedSkill(class<KFPerk> Perk, int SkillIdx)
{
	local int i;

	for(i=0; i<SkillRestrictions.length; i++)
	{
		if(Perk == SkillRestrictions[i].Perk && SkillIdx == SkillRestrictions[i].Skill)
		{
			return true;
		}
	}
	
	return false;
}

function bool GetSkillActivity(int i){	return GetPerk().PerkSkills[i].bActive; }

static function string SkillBanMessage(class<KFPerk> Perk, int SkillIdx)
{
	local string s;

	s = GetLocalizedSkillName(Perk, SkillIdx);
	s @= "(Lv"$(5*((SkillIdx/2)+1));
	s $= ( SkillIdx%2 == 0 ) ? "L" : "R";
	s $= ")";
	return s;
}

static function string GetLocalizedSkillName(class<KFPerk> Perk, int SkillIdx)
{
	local array<string> splitbuf;

	if(Perk == none) return "";

	splitbuf.length=2;
	ParseStringIntoArray(PathName(Perk), splitbuf, ".", true);

	return Localize(splitbuf[1], Perk.default.PerkSkills[SkillIdx].Name, splitbuf[0]);
}

function TrySwitchSkill(int Idx, class<KFPerk> PerkClass)
{
	local int PerkBuild, Tier, Option, CurOption;
	local byte SelectedSkillsHolder[`MAX_PERK_SKILLS];

	PerkBuild = GetPerkBuildByPerkClass( PerkClass );

	//	Which is the targeted skill?
	Tier = Idx/2;
	Option = (Idx%2 == 0) ? 2 : 1;
	CurOption = PerkBuild/(4**Tier) % 4;
	PerkBuild += (Option - CurOption)*(4**Tier);

	GetPerk().GetUnpackedSkillsArray( PerkClass, PerkBuild,  SelectedSkillsHolder);
	CurrentPerk.UpdatePerkBuild(SelectedSkillsHolder, PerkClass);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */
function RestrictWeapon(Weapon Weap)
{
	if( IsRestrictedWeapon(Weap) )
	{
		ForceToSellWeap(Weap);
		ShowMessageBar('Priority', WeaponRestrictionMsg, Weap.ItemName $ AutoSaleMsg);
	}
}

function bool IsRestrictedWeapon(Weapon Weap)
{
	local class<KFWeaponDefinition> WeapDefClass;
	local bool bBossWave, bIsDoshinegun;

	WeapDefClass = class'CD_Object'.static.GetWeapDef(KFWeapon(Weap));
	bBossWave = GetCDGRI().BossWaveComes();
	bIsDoshinegun = CustomWeap_AssaultRifle_Doshinegun(Weap) != none;

	if( IsAllowedWeapon(WeapDefClass, bBossWave, bIsDoshinegun) &&
		(bIsDoshinegun || IsAllowedByServer(WeapDefClass, bBossWave)) )
	{
		return false;
	}

	return bIsDoshinegun || MakeSureWeapDef(Weap, WeapDefClass);
}

/* On the server WeaponRestrictions is empty for a remote player (the list is
   only sent to the client), so the server reads its own list here.  A client
   has no list to read and answers true. */
function bool IsAllowedByServer(class<KFWeaponDefinition> WeapDef, bool bBossWave)
{
	local CD_Survival CD;
	local int i;

	CD = CD_Survival(WorldInfo.Game);
	if( CD == none || CD.AuthorityHandler == none )
		return true;

	i = CD.AuthorityHandler.WeaponRestrictions.Find('WeapDef', WeapDef);

	return i == INDEX_NONE ||
		( (!CD.AuthorityHandler.WeaponRestrictions[i].bOnlyForBoss || bBossWave) &&
		  CD.AuthorityHandler.WeaponRestrictions[i].RequiredLevel <= GetCDPRI().AuthorityLevel );
}

function bool MakeSureWeapDef(Weapon Weap, class<KFWeaponDefinition> WeapDef)
{
	local KFGFxObject_TraderItems TraderItems;
	local int i;

	TraderItems = KFGameReplicationInfo(WorldInfo.GRI).TraderItems;
	i = TraderItems.SaleItems.Find('WeaponDef', WeapDef);

	if(i == INDEX_NONE)
		return true; // Unknown Weapon

	return TraderItems.SaleItems[i].WeaponDef.default.WeaponClassPath ~= PathName(Weap.Class);
}

function bool IsAllowedWeapon(class<KFWeaponDefinition> WeapDef, bool bBossWave, bool bIsDoshinegun)
{
	local int i;
	local KFGameReplicationInfo KFGRI;

	KFGRI = KFGameReplicationInfo(WorldInfo.GRI);

	if(bIsDoshinegun)
		return KFGRI.bTraderIsOpen || KFGRI.bMatchIsOver;

	if(!IsListedPerkWeap(WeapDef))
		return false;
	
	i = WeaponRestrictions.Find('WeapDef', WeapDef);

	if(i == INDEX_NONE)
		return true;
	
	if( (!WeaponRestrictions[i].bOnlyForBoss || bBossWave) &&
		WeaponRestrictions[i].RequiredLevel <= GetCDPRI().AuthorityLevel )
	{
		return true;
	}

	return false;
}

function bool IsListedPerkWeap(class<KFWeaponDefinition> WeapDef)
{
	local KFGFxObject_TraderItems TraderItems;
	local int i, j, k;

	TraderItems = KFGameReplicationInfo(WorldInfo.GRI).TraderItems;
	i = TraderItems.SaleItems.Find('WeaponDef', WeapDef);
	
	if(i == INDEX_NONE || TraderItems.SaleItems[i].AssociatedPerkClasses.length == 0 || TraderItems.SaleItems[i].AssociatedPerkClasses[0] == none)
		return true; // Unknown Weapon

	else
	{
		for(j=0; j<TraderItems.SaleItems[i].AssociatedPerkClasses.length; j++)
		{
			for(k=0; k<PerkList.length; k++)
			{
				if(PerkList[k].PerkClass == TraderItems.SaleItems[i].AssociatedPerkClasses[j] && IsPerkOffered(PerkList[k].PerkClass))
					return true;
			}
		}
	}
	
	return false;
}

/* The client asks for this when it holds a restricted weapon, but only names
   the weapon: the server checks that the player carries it and that it is
   restricted, and finds the price itself. */
reliable server function ForceToSellWeap(Weapon Weap)
{
	local KFInventoryManager KFIM;
	local KFGFxObject_TraderItems TraderItems;
	local STraderItem SoldItem;
	local int i;

	if(Pawn == none || Weap == none)
		return;

	KFIM = KFInventoryManager(Pawn.InvManager);
	if(KFIM == none || !KFIM.ItemIsInInventory(Weap) || !IsRestrictedWeapon(Weap))
		return;

	TraderItems = KFGameReplicationInfo(WorldInfo.GRI).TraderItems;
	i = TraderItems.SaleItems.Find('ClassName', Weap.Class.name);
	if(i != INDEX_NONE)
		SoldItem = TraderItems.SaleItems[i];

	SellWeapFor(SoldItem, Weap);
}

/* Server: the weapons are lent for a practice (Training) */
function bool IsBorrowing()
{
	return CD_Survival(WorldInfo.Game) != None && CD_Survival(WorldInfo.Game).IsBorrowing(self);
}

/* No trader with lent weapons: they would be sold, and what is bought would be gone when they go back */
function OpenTraderMenu(optional bool bForce=false)
{
	if(Role == ROLE_Authority && IsBorrowing())
	{
		LocalizedClientMessage("<local>CD_TrainCourse.LentMsg</local>");
		return;
	}
	super.OpenTraderMenu(bForce);
}

reliable server function ServerSetEnablePurchases(bool bEnalbe)
{
	super.ServerSetEnablePurchases(bEnalbe && !IsBorrowing());
}

/* Server only.  Not a server function on purpose: a client must not choose the
   item that sets the price. */
function SellWeapFor(STraderItem SoldItem, Weapon Weap)
{
	local KFInventoryManager KFIM;

	if(Role < ROLE_Authority || Pawn == none || IsBorrowing())
		return;

	KFIM = KFInventoryManager(Pawn.InvManager);

	if(KFIM != none)
	{
		if(SoldItem.WeaponDef != none)
			GetCDPRI().AddDosh(KFIM.GetAdjustedSellPriceFor(SoldItem));
		KFIM.ServerRemoveFromInventory(Weap);
		Weap.Destroy();
	}
}

/* ==============================================================================================================================
 *	Authority Handler
 * ============================================================================================================================== */

/*
 *	1. Initialization
 *		Setup > CleanUp > Request > CD.Send > Receive
 *	2. Register by Console Command
 *		exec > CD.Authorize + Client.Authorize
 *	3. Change by Admin Menu
 *		Clicled > CD.Authorize + Client.Authorize
 */

//	Initialize
function SetupAuthList()
{
	CleanUpAuthList();
	SetTimer(1.f, false, 'RequestAuthList');
}

unreliable client simulated function CleanUpAuthList()
{
	bAuthReceived = false;
	AuthorityList.Remove(0, AuthorityList.length);
	DownloadIndex = 0;
}

//	Receive
reliable server function RequestAuthList()
{
	local CD_Survival CD;

	// names and Steam IDs: only for those who can use the admin menu's list. Without a message,
	// every client asks when it joins; one who becomes an admin later asks from the menu
	if ( !hasAdminLevel() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.SendAuthList(self);
}

reliable client function ReceiveAuthList(UserInfo NewInfo)
{
	local int index;

	index = AuthorityList.Find('SteamID', NewInfo.SteamID);
	
	if(index == INDEX_NONE)
		AuthorityList.AddItem(NewInfo);
	
	else
		AuthorityList[index] = NewInfo;

}

reliable client function CompleteAuthList()
{
	bAuthReceived = true;
}

//	Register
reliable server function ServerAddAuthorityInfo(string SteamID, int AuthorityLevel, optional string UserName)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.AuthorityHandler.AuthorizeUser(SteamID, AuthorityLevel, UserName);
	ClientAuthorizeUser(SteamID, AuthorityLevel, UserName);
}

reliable client function ClientAuthorizeUser(string SteamID, int AuthorityLevel, optional string UserName)
{
	local UserInfo UInfo;

	if(UserName != "")
		UInfo.UserName = UserName;

	UInfo.SteamID = SteamID;
	UInfo.AuthorityLevel = AuthorityLevel;
	ReceiveAuthList(UInfo);
}


reliable server function ChangeUserAuthority(UserInfo ChangedUser)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.AuthorityHandler.ChangeUserAuthority(ChangedUser);
	ReceiveAuthList(ChangedUser);
}

reliable server function RemoveAuthorityInfo(UserInfo RemovedUser)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.AuthorityHandler.RemoveAuthorityInfo(RemovedUser);
	ClientRemoveAuthorityInfo(RemovedUser);
}

unreliable client function ClientRemoveAuthorityInfo(UserInfo User)
{
	AuthorityList.RemoveItem(User);
}

reliable server function ServerSetExtraCommand(string Key, string Response, CD_PlayerController CDPC)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.SetExtraCommand(Key, Response, CDPC);
}

/* ==============================================================================================================================
 *	Overridden functions
 * ============================================================================================================================== */

function AddZedKill( class<KFPawn_Monster> MonsterClass, byte Difficulty, class<DamageType> DT, bool bKiller )
{
	MonsterClass = class'CD_ZedNameUtils'.static.CheckMonsterClassRemap( MonsterClass, "CD_PlayerController.AddZedKill", ClientLogging );

	super.AddZedKill( MonsterClass, Difficulty, DT, bKiller );
}

//	Unlimited Perk Switch
event SetHaveUpdatePerk(bool bUsedUpdate){ bPlayerUsedUpdatePerk = false; }

//	Chat Box Modification
function string GetChatChannel(name Type, PlayerReplicationInfo PRI)
{
	if(PRI.bOnlySpectator)
		return "<"$class'KFCommon_LocalizedStrings'.default.SpectatorString$">";

	else
		return "";
}

function RecieveChatMessage(PlayerReplicationInfo PRI, string ChatMessage, name Type, optional float MsgLifeTime)
{
	if( MyGFxHUD.HudChatBox != none )
	{
		MyGFxHUD.HudChatBox.AddChatMessage(ChatMessage, class 'KFLocalMessage'.default.SayColor);
	}
}

exec function RequestSkipTrader()
{
	if(CD_PlayerReplicationInfo(PlayerReplicationInfo).bIsReadyForNextWave)
		Say("!cdur");

	else
		Say("!cdr");
}

function DoAutoTrader()
{
	ServerSetEnablePurchases(true);
	GetPurchaseHelper().DoAutoPurchase();
	ServerSetEnablePurchases(false);
}

/* In a wave, and in a Training drill (#68) */
function bool CountsShots()
{
	return GetCDGRI().bWaveIsActive || GetCDGRI().TrainInfo.Total != 0;
}

function AddShotsFired( int AddedShots )
{
	if(CountsShots())
	{
		super.AddShotsFired(AddedShots);
	}
}

function AddShotsHit( int AddedHits )
{
	if(CountsShots())
	{
		super.AddShotsHit(AddedHits);
	}
}

function AddHeadHit( int AddedHits )
{
	if(CountsShots())
	{
		super.AddHeadHit(AddedHits);
	}
}

/* ==============================================================================================================================
 *	Server functions
 * ============================================================================================================================== */

reliable server simulated function CheckPlayerStartForCurMap()
{
	GetRPCHandler().CheckPlayerStartForCurMap();
}

reliable server simulated function GotoPathNode(int NodeIndex)
{
	GetRPCHandler().GotoPathNode(NodeIndex);
}

reliable server simulated function RequestEveryoneGotoPathNode(int NodeIndex)
{
	GetRPCHandler().RequestEveryoneGotoPathNode(NodeIndex);
}

reliable server simulated function GetDisableCustomStarts()
{
	GetRPCHandler().GetDisableCustomStarts();
}

reliable server simulated function SetDisableCustomStarts(bool bDisable)
{
	GetRPCHandler().SetDisableCustomStarts(bDisable);
}

reliable server function OpenMapVote()
{
	CD_Survival(WorldInfo.Game).xMut.ShowMapVote('MapVote', Self);
}

reliable server simulated function RequestPickupInfo()
{
	GetRPCHandler().RequestPickupInfo();
}

reliable server function ReceivePickup(CD_DroppedPickup Pickup, optional bool bFinishDownload = false)
{
	GetRPCHandler().ReceiveInfoFromPickup(Pickup, bFinishDownload);
}

reliable server simulated function SellSpareWeapon(int PickupIndex)
{
	GetRPCHandler().RequestSellSpareWeapon(PickupIndex);
}

reliable server simulated function SellAllSpareWeapons(class<KFWeapon> WeaponClass)
{
	GetRPCHandler().RequestSellAllSpareWeapons(WeaponClass);
}

reliable server simulated function RequestTeleportSpareWeapon(int PickupIndex)
{
	GetRPCHandler().RequestTeleportSpareWeapon(PickupIndex);
}

reliable server simulated function RequestTeleportAllSpareWeapons(class<KFWeapon> WeaponClass)
{
	GetRPCHandler().RequestTeleportAllSpareWeapons(WeaponClass);
}

unreliable server simulated function AssignAdmin()
{
	CD_Survival(WorldInfo.Game).ServerAssignAdmin(self);
}

reliable server simulated function ServerSendPickupInfo(bool bDisableOthers, bool bDropLocked, bool bDisableLow, bool bAOC)
{
	CD_Survival(WorldInfo.Game).ReceivePickupInfo(self, bDisableOthers, bDropLocked, bDisableLow, bAOC);
}

reliable server function SetSpawnCycle(string Cycle)
{
    local CD_Survival CD;
    local CD_ChatCommander.ChatCall Call;

    CD = CD_Survival(WorldInfo.Game);
    CD.ChatCommander.ResolveChat(self, "!cdsc" @ Cycle, false, Call);
    CD.ChatCommander.RunCDChatCommandIfAuthorized(self, "!cdsc" @ Cycle);
    // the name everyone sees changes only when this player may change the cycle
    if ( Call.Problem == class'CD_ChatCommander'.const.CHAT_OK )
    {
        CD.CDGRI.CDInfoParams.SC = Cycle;
    }
}

reliable server function RunCDChatCommand(string Command)
{
	local CD_Survival CD;

    CD = CD_Survival(WorldInfo.Game);
    CD.ChatCommander.RunCDChatCommandIfAuthorized(self, Command);
}

reliable server function ChangeLevelRestriction(bool bRequire)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
    CD = CD_Survival(WorldInfo.Game);
    CD.AuthorityHandler.bRequireLv25 = bRequire;
    CD.RoomStandard.ExtraChanged("RequireLv25", true);
    CD.ResynchSettings();
}

reliable server function SaveSkillRestriction(class<KFPerk> Perk, int SkillIndex, bool bBan)
{
	local CD_Survival CD;
	local CD_SkillInfo TargetSkill, RefSkill;
	local int i;

	if ( !AdminCall() )
	{
		return;
	}
	if(Perk == none)
		return;

	CD = CD_Survival(WorldInfo.Game);
	TargetSkill.Perk = Perk;
	TargetSkill.Skill = SkillIndex;

	for(i=0; i<CD.AuthorityHandler.SkillRestrictions.length; i++)
	{
		RefSkill = CD.AuthorityHandler.SkillRestrictions[i];

		if(RefSkill.Perk != Perk)
			continue;

		if( (bBan && RefSkill.Skill/2 == SkillIndex/2) ||
			(!bBan && RefSkill.Skill == SkillIndex) )
		{
			CD.AuthorityHandler.SkillRestrictions.Remove(i, 1);			
		}
	}

	if(bBan)
		CD.AuthorityHandler.SkillRestrictions.AddItem(TargetSkill);

	CD.RoomStandard.ExtraChanged("SkillRestrictions", true);
	CD.ResynchSettings();
}

reliable server function ChangeWeaponRestriction(CD_WeaponInfo CDWI)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.AuthorityHandler.ChangeWeaponRestriction(CDWI);
	CD.ResynchSettings();
}

reliable server function ChangePerkRestriction(class<KFPerk> Perk, int Increament)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.AuthorityHandler.ChangePerkRestriction(Perk, Increament);
	CD.ResynchSettings();
}

reliable server function ChangeMaxUpgradeCount(int change)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.CDGRI.MaxUpgrade += change;
	CD.MaxUpgrade += change;
	CD.RoomStandard.ExtraChanged("MaxUpgrade", true);
}

reliable server function ServerSetAntiOvercap(bool bEnable)
{
	local CD_Survival CD;

	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.SetAntiOvercap(bEnable);
}

reliable server function AddPlayerStart(int index)
{
	local CD_Survival CD;
	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.xMut.AddPlayerStart(index, self);
}

reliable server function RemovePlayerStart(int index)
{
	local CD_Survival CD;
	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.xMut.RemovePlayerStart(index, self);
}

reliable server function ClearPlayerStart()
{
	local CD_Survival CD;
	if ( !AdminCall() )
	{
		return;
	}
	CD = CD_Survival(WorldInfo.Game);
	CD.xMut.ClearPlayerStart(self);
}

reliable server function CheckPlayerStart()
{
	local CD_Survival CD;
	CD = CD_Survival(WorldInfo.Game);
	CD.xMut.CheckPlayerStart(self);
}

reliable server simulated function GetFeatures()
{
	GetRPCHandler().GetFeatures();
}

reliable server simulated function SetFeature(string Feature, bool bOn)
{
	GetRPCHandler().SetFeature(Feature, bOn);
}

reliable server simulated function GetDisableCDRecordOnline()
{
	GetRPCHandler().GetDisableCDRecordOnline();
}

reliable server simulated function SetDisableCDRecordOnline(bool bDisable)
{
	GetRPCHandler().SetDisableCDRecordOnline(bDisable);
}

reliable server simulated function GetDisableCustomPostGameMenu()
{
	GetRPCHandler().GetDisableCustomPostGameMenu();
}

reliable server simulated function SetDisableCustomPostGameMenu(bool bDisable)
{
	GetRPCHandler().SetDisableCustomPostGameMenu(bDisable);
}

/* ==============================================================================================================================
 *	Client functions
 * ============================================================================================================================== */

unreliable client final simulated function ClientOpenURL(string URL){ OnlineSub.OpenURL(URL); }

/* Welcome screen (CD_Welcome / xUI_Welcome) */
reliable client function ClientWelcome(string Guide, string Img, string T, string M, string LName, string LURL, bool bForce,
	bool bImgRandom, int KFPopupMode, string KFBanner)
{
	WelcomeGuide = Guide;
	WelcomeImage = Img;
	bWelcomeImageRandom = bImgRandom;
	WelcomeKFPopup = KFPopupMode;
	WelcomeKFBanner = KFBanner;
	WelcomeTitle = T;
	WelcomeText = M;
	WelcomeLinkName = LName;
	WelcomeLinkURL = LURL;
	// one picture per join, for both screens (!cdw keeps it)
	if (!bForce || WelcomePicture == "")
	{
		PickWelcomePicture();
	}
	if (!bForce && WelcomeKFPopup == 1)
	{
		WelcomePopupTries = 0;
		ShowKFWelcomePopup();
	}
	if (bForce || WelcomeHiddenOn.Find(WelcomeServerKey()) == INDEX_NONE)
	{
		SetTimer(bForce ? 0.1f : 1.5f, false, 'ShowWelcome');
	}
}

reliable client function ClientWelcomeClear(string Hidden)
{
	WelcomeItems.Length = 0;
	WelcomeHidden = Hidden;
}

/* bAppend: more of the text of the last item (long texts come in pieces) */
reliable client function ClientWelcomeItem(byte Kind, string Lang, string A, string B, bool bAppend)
{
	local int n;

	n = WelcomeItems.Length;
	if (bAppend && n > 0)
	{
		WelcomeItems[n - 1].B $= B;
		return;
	}
	WelcomeItems.Length = n + 1;
	WelcomeItems[n].Kind = Kind;
	WelcomeItems[n].Lang = Lang;
	WelcomeItems[n].A = A;
	WelcomeItems[n].B = B;
}

simulated function bool WelcomeShows(string Block)
{
	return InStr(WelcomeHidden, "," $ Block $ ",") == INDEX_NONE;
}

/* The title (bText false) or message for a language of the screen; the server's own when not set for it */
simulated function string WelcomeTextFor(string Lang, bool bText)
{
	local int i;

	for (i = 0; i < WelcomeItems.Length; i++)
	{
		if (WelcomeItems[i].Kind == 0 && WelcomeItems[i].Lang ~= Lang)
		{
			if (bText && WelcomeItems[i].B != "")
				return WelcomeItems[i].B;
			if (!bText && WelcomeItems[i].A != "")
				return WelcomeItems[i].A;
		}
	}
	return bText ? WelcomeText : WelcomeTitle;
}

simulated function ShowWelcome()
{
	GetGUIController().OpenMenu(class'xUI_Welcome');
}

/* The pictures of the welcome screen ("|" between them) */
simulated function array<string> WelcomeImages()
{
	local array<string> L;

	ParseStringIntoArray(WelcomeImage, L, "|", true);
	return L;
}

/* This join's picture: the next one of the list (or a random one) */
simulated function PickWelcomePicture()
{
	local array<string> L;
	local int i, j;

	L = WelcomeImages();
	WelcomePicture = "";
	WelcomePopupPicture = WelcomeKFBanner;
	if (L.Length == 0)
	{
		return;
	}
	i = TakeWelcomeImageStart(L.Length);
	WelcomePicture = L[i];
	// KF2's popup needs a picture: this one, or the next real one after the waveform
	for (j = 0; j < L.Length; j++)
	{
		if (!(L[(i + j) % L.Length] ~= "banner"))
		{
			WelcomePopupPicture = L[(i + j) % L.Length];
			break;
		}
	}
}

/* KF2's own welcome popup in the lobby, with this join's picture and the server's message;
   the server sent its banner empty so that it does not open by itself (CD_Welcome.KFPopup) */
simulated function ShowKFWelcomePopup()
{
	local KFGameReplicationInfo KFGRI;
	local string M, Line;

	KFGRI = KFGameReplicationInfo(WorldInfo.GRI);
	if (KFGRI == None || MyGFxManager == None)
	{
		if (++WelcomePopupTries < 10)
		{
			SetTimer(1.f, false, 'ShowKFWelcomePopup');
		}
		return;
	}
	if (WelcomePopupPicture == "")
	{
		return;
	}
	if (WorldInfo.NetMode == NM_Standalone)
	{
		M = WelcomeText;   // not KF2's stock "Welcome to our server"
		Line = class'xUI_Welcome'.static.TextFor(WelcomeLang, "SoloKFPopup");
	}
	else
	{
		M = WelcomeText != "" ? WelcomeText : KFGRI.ServerAdInfo.ServerMOTD;
		Line = class'xUI_Welcome'.static.TextFor(WelcomeLang, "KFPopup");
	}
	KFGRI.ServerAdInfo.BannerLink = ResolveServerURL(WelcomePopupPicture);
	KFGRI.ServerAdInfo.ServerMOTD = M $ ((M != "" && Line != "") ? Chr(10) $ Chr(10) : "") $ Line;
	MyGFxManager.ShowWelcomeScreen();
}

/* The picture to start with this time (of N), and the next one remembered for next time */
simulated function int TakeWelcomeImageStart(int N)
{
	local int i;

	if (N <= 1)
	{
		return 0;
	}
	i = bWelcomeImageRandom ? Rand(N) : (WelcomeImageNext % N + N) % N;
	WelcomeImageNext = (i + 1) % N;
	SaveConfig();
	return i;
}

/* The server this screen belongs to, for "don't show again" */
simulated function string WelcomeServerKey()
{
	return (WorldInfo.NetMode == NM_Client) ? GetServerNetworkAddress() : "local";
}

simulated function bool IsWelcomeHidden()
{
	return WelcomeHiddenOn.Find(WelcomeServerKey()) != INDEX_NONE;
}

simulated function SetWelcomeHidden(bool bHide)
{
	local string K;

	K = WelcomeServerKey();
	WelcomeHiddenOn.RemoveItem(K);
	if (bHide)
	{
		WelcomeHiddenOn.AddItem(K);
		if (WelcomeHiddenOn.Length > 50)
		{
			WelcomeHiddenOn.Remove(0, WelcomeHiddenOn.Length - 50);
		}
	}
	SaveConfig();
}

/* "port:8080/images/x.png" (this server's web server) to a full address */
simulated function string ResolveServerURL(string S)
{
	local string Host;
	local int i;

	if (!(Left(S, 5) ~= "port:"))
	{
		return S;
	}
	Host = GetServerNetworkAddress();
	i = InStr(Host, ":");
	if (i != INDEX_NONE)
	{
		Host = Left(Host, i);
	}
	if (Host == "")
	{
		Host = "127.0.0.1";
	}
	return "http://" $ Host $ ":" $ Mid(S, 5);
}

simulated function bool HasWelcomeGuide()
{
	return WelcomeGuide != "";
}

/* !cdh (#57): the guide where the server says it is ("" = no guide: the game's own Commands page) */
reliable client simulated function ClientOpenGuide(string GuideAt)
{
	// the guide inside the game; where its web version is (for its button)
	if (GuideAt != "")
	{
		WelcomeGuide = GuideAt;
	}
	OpenGuideMenu();
}

/* The beginner's guide inside the game (xUI_GuideMenu) */
simulated function OpenGuideMenu()
{
	GetGUIController().OpenMenu(class'xUI_GuideMenu');
}

/* Page: "" for the guide, "commands.html" for the command list */
simulated function OpenWelcomeGuide(string Page)
{
	if (WelcomeGuide != "")
	{
		OnlineSub.OpenURL(WelcomeGuideURL(Page));
	}
}

/* The address of a guide page in the player's language ("" without a guide) */
simulated function string WelcomeGuideURL(string Page)
{
	local string U;

	if (WelcomeGuide == "")
	{
		return "";
	}
	if (Left(WelcomeGuide, 6) ~= "pages:")
	{
		// the page/ files published on the web (a solo game): the guide is guide.html
		U = Mid(WelcomeGuide, 6);
		if (Right(U, 1) != "/")
			U $= "/";
		return U $ (Page != "" ? Page : "guide.html") $ "?lang=" $ (WelcomeLang != "" ? WelcomeLang : "en");
	}
	U = ResolveServerURL(WelcomeGuide);
	if (Left(WelcomeGuide, 5) ~= "port:")
	{
		U $= "/cdguide/";
	}
	else if (Right(U, 1) != "/")
	{
		U $= "/";
	}
	return U $ Page $ "?lang=" $ (WelcomeLang != "" ? WelcomeLang : "en");
}

reliable client simulated function OpenCustomMenu(class<KFGUI_Page> MenuClass)
{
	local KF2GUIController GUIController;

	GUIController = GetGUIController();
	GUIController.OpenMenu(MenuClass);

	if ( MenuClass == ConsoleMenuClass &&  GUIController.FindActiveMenu(ConsoleMenuClass.default.ID) != none)
	{
		GUIController.CloseMenu(ConsoleMenuClass);
	}
}

reliable client function RemoveSparePickup(int index)
{
	GetRPCHandler().RemoveSparePickup(index);
}

reliable client simulated function ShowReadyButton()
{
	MyGFxManager.PartyWidget.SetReadyButtonVisibility(true);
}

reliable client simulated function PrintConsole(string Msg)
{
	Client_CDCP.Print(Msg);
}

unreliable client simulated function PlayLargeKillSound()
{
	if(LargeKillSound)
		DynamicClientPlaySound( "CombinedSound.LargeKillSoundCue", LargeKillSoundVolumeMultiplier );
}

unreliable client simulated function PlayPlayerDeathSound()
{
	if(PlayerDeathSound)
		DynamicClientPlaySound( "CombinedSound.DeathSound", PlayerDeathSoundVolumeMultiplier );
}

public unreliable client simulated function DynamicClientPlaySound(string SoundCuePath, optional float VolumeMultiplier)
{
	local SoundCue PlaySound;

	PlaySound = SoundCue( class'CD_Object'.static.SafeLoadObject(SoundCuePath, class'SoundCue') );
	
	if (PlaySound == none)
	{
		`cdlog("CD_PlayerController.DynamicClientPlaySound: Failed to load sound " $ SoundCuePath);
		return;
	}

	PlaySound.VolumeMultiplier = VolumeMultiplier > 0.f ? VolumeMultiplier : class'SoundCue'.default.VolumeMultiplier;
	ClientPlaySound(PlaySound);
}

unreliable client simulated function ReceiveLargeKillTicker(PlayerReplicationinfo Killer, KFPawn_Monster KFPM)
{
	if(LargeKillTicker)
		ReceiveLocalizedMessage(class'CD_LocalMessage', CDLMT_LargeKill, Killer, , KFPM.class);
}

unreliable client simulated function SyncStats(int Fired, int Hit, int HS)
{
	ShotsFired = Fired;
	ShotsHit = Hit;
	ShotsHitHeadshot = HS;
}

unreliable client simulated function ReceiveStats(string Msg)
{
    if(CD_GFxHudWrapper(myHUD) != none)
    {
    	CD_GFxHudWrapper(myHUD).MyStats = LocalizeSentence(Msg);
//    	CD_GFxHudWrapper(myHUD).ReceivedTime = WorldInfo.TimeSeconds;
    }
}

unreliable client simulated function RenderWaveEndSummary(string summary)
{
	local string title, body;

	title = Localize("CD_Survival", "WaveEndSummaryTitle", "CDEvolved");
	body = LocalizeSentence(summary);

	RenderObjectiveContainer(title, body);
}

unreliable client simulated function RenderObjectiveContainer(string title, string body)
{
	local CD_GFxMoviePlayer_HUD GMPH;

	if(KFGFxHudWrapper(myHUD) != none)
	{
		GMPH = CD_GFxMoviePlayer_HUD(KFGFxHudWrapper(myHUD).HudMovie);
		if(GMPH != none)
		{
			if( GMPH.ShowObjectiveContainer(title, body) )
			{
				return;
			}
		}
	}

	PendingTitle = title;
	PendingBody = body;
	SetTimer(1.f, false, 'RetryRenderObjectiveContainer');
}

function RetryRenderObjectiveContainer()
{
	RenderObjectiveContainer(PendingTitle, PendingBody);
}

unreliable client simulated function ReceiveWaveEndStats(string Msg)
{
	if(WaveEndStats)
	{
		Msg = LocalizeSentence(Msg);
		ReceiveStats(Msg);
		Client_CDCP.Print("\n"$Msg);
	}
}

unreliable client simulated function ReceiveVoteLeftTime(int t)
{
	if(CD_GFxHudWrapper(myHUD) != none)
    {
    	CD_GFxHudWrapper(myHUD).VoteLeftTime = t;
    }
}

unreliable client simulated function NotifyClientReadyState(bool bReady)
{
	if(MyGFxManager.PartyWidget != none)
		MyGFxManager.PartyWidget.ReadyButton.SetBool("selected", bReady);
}

unreliable client simulated function RegisterLoadout(class<KFWeaponDefinition> WeapDef)
{
	local int idx;

	idx = LoadoutList.Find('Perk', WeapUIInfo.Perk);
	if(idx == INDEX_NONE)
	{
		LoadoutList.Add(1);
		idx = LoadoutList.length-1;
		LoadoutList[idx].Perk = WeapUIInfo.Perk;
	}
	if(LoadoutList[idx].WeapDef.Find(WeapDef) == INDEX_NONE)
	{
		LoadoutList[idx].WeapDef.AddItem(WeapDef);
		SaveConfig();
		SendLoadoutList(WeapUIInfo.Perk, WeapDef, false, LoadoutList[idx].WeapDef.length-1, LoadoutList[idx].WeapDef.length);
	}
	else
	{
		`cdlog(string(WeapDef) $ ": Already Registered!");
	}
}

unreliable client simulated function ModifyLoadout(int mod, int idx)
{
	switch(mod)
	{
		case 0:
			SwitchLoadoutOrder(idx-1, idx, WeapUIInfo.Perk);
			break;
		case 1:
			SwitchLoadoutOrder(idx, idx+1, WeapUIInfo.Perk);
			break;
		case 2:
			RemoveLoadout(idx, WeapUIInfo.Perk);
			break;
		default:
			`cdlog("ERROR: Failed to modify loadout.");
	}
}

function RemoveLoadout(int idx, class<KFPerk> Perk)
{
	local int i;

	i = LoadoutList.Find('Perk', Perk);
	if(i != INDEX_NONE && LoadoutList[i].WeapDef.length > idx)
	{
		LoadoutList[i].WeapDef.Remove(idx, 1);
		SaveConfig();
		ServerRemoveLoadoutList(idx, Perk);
	}
	else
	{
		`cdlog("ERROR: Failed to remove loadout");
	}
}

function SwitchLoadoutOrder(int i, int j, class<KFPerk> Perk)
{
	local int INDEX;
	local class<KFWeaponDefinition> TempWeapDef;

	INDEX = LoadoutList.Find('Perk', Perk);
	if(INDEX == INDEX_NONE || LoadoutList[INDEX].WeapDef.length <= max(i,j) || min(i,j) < 0)
	{
		`cdlog("ERROR: Failed to switch loadout order");
		return;
	}

	TempWeapDef = LoadoutList[INDEX].WeapDef[i];
	LoadoutList[INDEX].WeapDef[i] = LoadoutList[INDEX].WeapDef[j];
	LoadoutList[INDEX].WeapDef[j] = TempWeapDef;
	SaveConfig();

	ServerSwitchLoadoutList(i, j, Perk);
}

unreliable client simulated function ShowAuthorityLevel()
{
	TeamMessage(GetCDPRI(), "AuthorityLevel=" $ string(GetCDPRI().AuthorityLevel), 'CDEcho');
}

unreliable client simulated function ToggleMuteChat(PlayerReplicationinfo PRI)
{
	local int i;

	for(i=0; i<MuteChatTargets.length; i++)
	{
		if(MuteChatTargets[i] == PRI)
		{
			MuteChatTargets.RemoveItem(PRI);
			return;
		}
	}
	MuteChatTargets.AddItem(PRI);
}

unreliable client simulated function LocalizedClientMessage(string Msg, optional name Type='CDEcho')
{
	Msg = LocalizeSentence(Msg);
	ClientMessage(Msg, Type);
}

function string LocalizeSentence(string sentence)
{
	local array<string> splitbuf, p1, p2, args;
	local int i, k;

	ParseStringIntoArray(sentence, splitbuf, "<local>", false);

	for(i=splitbuf.length-1; i>=0; i--)
	{
		if(InStr(splitbuf[i], "</local>") > 0)
		{
			ParseStringIntoArray(splitbuf[i], p1, "</local>", false);
			// "Section.Key|arg1|arg2": the args fill %1, %2...; an arg starting with @ is a key of the same section
			ParseStringIntoArray(p1[0], args, "|", false);
			ParseStringIntoArray(args[0], p2, ".", false);
			splitbuf[i] = Localize(p2[0], p2[1], "CDEvolved");
			for(k=1; k<args.Length; k++)
			{
				if(Left(args[k], 1) == "@")
					args[k] = Localize(p2[0], Mid(args[k], 1), "CDEvolved");
				splitbuf[i] = Repl(splitbuf[i], "%" $ k, args[k]);
			}
			splitbuf.InsertItem(i+1, p1.Length > 1 ? p1[1] : "");
		}
	}
	JoinArray(splitbuf, sentence, "");
	return sentence;
}

/* CD_ChatTranslator: the server asks for the game language when a player joins
   (or when chat translation is turned on), and the player is told that chat
   lines are sent to Service, and how to turn it off */
reliable client function ClientReportChatLang(string Service)
{
	ServerSetChatLang(GetLanguage(), !bHideChatTranslation);
	ClientMessage(Repl(Localize("CD_ChatTranslator", bHideChatTranslation ? "NoticeOff" : "Notice", "CDEvolved"), "%s", Service), 'CDEcho');
}

reliable server function ServerSetChatLang(string Lang, bool bWant)
{
	ChatLang = Left(Lang, 8);
	bChatTranslate = bWant;
}

/* A translation of another player's line, shown as their chat line with a mark */
reliable client function ClientChatTranslation(PlayerReplicationInfo FromPRI, string Text)
{
	if (bHideChatTranslation || FromPRI == None)
		return;
	TeamMessage(FromPRI, Localize("CD_ChatTranslator", "Prefix", "CDEvolved") @ Text, 'Say');
}

/* Console: ChatTranslation on|off (no word: switch) */
exec function ChatTranslation(optional string OnOff)
{
	if (OnOff ~= "on")
		bHideChatTranslation = false;
	else if (OnOff ~= "off")
		bHideChatTranslation = true;
	else
		bHideChatTranslation = !bHideChatTranslation;
	SaveConfig();
	ServerSetChatLang(GetLanguage(), !bHideChatTranslation);
	ClientMessage(Localize("CD_ChatTranslator", bHideChatTranslation ? "OffMsg" : "OnMsg", "CDEvolved"), 'CDEcho');
}

reliable client simulated function UpdateSpectateURL(bool bSpectator)
{
	UpdateURL("SpectatorOnly", ((bSpectator) ? "1" : "0"), false);
}

reliable client simulated function SyncAnalysis(int index, int count)
{
	if(index == 0)
		AnalysisCounts.length = 0;

	AnalysisCounts.AddItem(count);
}

/* ==============================================================================================================================
 *	Other functions
 * ============================================================================================================================== */

unreliable client function ShowMessageBar(name Type, string Text1, optional string Text2, optional bool bLocalize)
{
	local KFGFxMoviePlayer_HUD GMPH;

	if(bLocalize)
	{
		Text1 = LocalizeSentence(Text1);
		Text2 = LocalizeSentence(Text2);
	}

	//	Under bar (usually seen when you pick up weapons)
	if (Type == 'Game'&& MyGFxHUD != none && Text1 != "")
		MyGFxHUD.ShowNonCriticalMessage(Text1);

	//	Upper bar (usually seen when waves start)
	else if (Type == 'Priority' && KFGFxHudWrapper(myHUD) != none && Text1 != "" && Text2 != "")
	{
		GMPH = KFGFxHudWrapper(myHUD).HudMovie;

		if(GMPH != none)
			GMPH.DisplayPriorityMessage(Text1, Text2, 6, GMT_Null);

		else if(MyGFxManager != none)
			MyGFxManager.QueueDelayedPriorityMessage(Text1, Text2, 6, GMT_Null);
	}
}

reliable client function ShowLevelUpNotify(string Title, string Main, string Secondary, string ImagePath, bool bShowSecondary, optional int NumericValue = -1)
{
	MyGFxHUD.LevelUpNotificationWidget.ShowAchievementNotification(Title, Main, Secondary, ImagePath, bShowSecondary, NumericValue);
}

reliable client function ShowLocalizedPopup(string title, string Msg, optional EProgressMessageType ProgressType=PMT_AdminMessage)
{
	ShowConnectionProgressPopup(ProgressType, LocalizeSentence(title), LocalizeSentence(Msg));
}

/* Not enough Dosh for something that costs Cost: the amount goes in the player's own wording */
reliable client function ShowDoshShortage(int Cost)
{
	ShowConnectionProgressPopup(PMT_AdminMessage, Localize("CD_Survival", "DoshShortageTitle", "CDEvolved"), Repl(Localize("CD_Survival", "RequiredMsg", "CDEvolved"), "%d", Cost));
}

function SendPickupInfo()
{
	ServerSendPickupInfo(DisablePickUpOthers, DropLocked, DisablePickUpLowAmmo, ClientAntiOvercap);
}

function SavePerkUseNum(class<KFPerk> Perk)
{
	local int i;

	i = PerkList.Find('PerkClass', Perk);
	if(i == INDEX_NONE)
	{
		`cdlog("Not found the perk!");
		return;
	}

	// TODO: HTTP Post
}

/*
 * AlphaGlitter=false: rallies without the glitter. Alphas spawn as the game's own class
 * now (crash fix, #24), so this is set on each one here instead of in a CD alpha class.
 */
function PatchAlphaRally()
{
	local KFPawn_ZedClot_Alpha A;

	if ( AlphaGlitterBool )
	{
		return;
	}
	foreach WorldInfo.AllPawns( class'KFPawn_ZedClot_Alpha', A )
	{
		if ( A.SpecialMoveHandler != None && A.SpecialMoveHandler.SpecialMoveClasses[SM_Rally] != class'CD_AlphaRally_NoGlitter' )
		{
			A.SpecialMoveHandler.SpecialMoveClasses[SM_Rally] = class'CD_AlphaRally_NoGlitter';
		}
	}
}

function ModifyAI()
{
	local KFPawn_Monster KFPM;
	local bool bIsStalker;

	if(!GetCDGRI().bMatchHasBegun || GetCDGRI().bMatchIsOver || ZedHatType == ZHT_None)
		return;

	foreach WorldInfo.AllPawns(class'KFPawn_Monster', KFPM)
	{
		bIsStalker = KFPawn_ZedStalker(KFPM) != none;

		if(KFPM == none || bIsStalker || !KFPM.IsAliveAndWell() || KFPM.bIsHeadless)
			continue;

		CosmeticHandler.AddHatToZed(KFPM, ZedHatType);
	}
}


/* ==============================================================================================================================
 *	Exec functions
 * ============================================================================================================================== */

exec function EnableCheats()
{
	super.EnableCheats();

	if( PlayerReplicationInfo.bAdmin || WorldInfo.NetMode == NM_Standalone )
	{
		RecordEnableCheats();
	}
}

reliable server private function RecordEnableCheats(){
	// the same check as in EnableCheats: this mark keeps the match out of the records
	if( !PlayerReplicationInfo.bAdmin && WorldInfo.NetMode != NM_Standalone )
	{
		return;
	}
	CD_Survival(WorldInfo.Game).RecordEnableCheats();
}

/* Death recap (ROADMAP #3): sent by CD_Pawn_Human when a hit kills this player */
/* #65 Roguelite: this trader time's 3 cards (kinds as "0,2,3"), what each kind gives now, and the seconds to pick */
reliable client function ClientRogueOffer(int Wave, string Ids, string Totals, int Seconds)
{
	local array<string> Parts;
	local int i;

	RogueWave = Wave;
	RogueOffer.Length = 0;
	RogueTotals.Length = 0;
	ParseStringIntoArray(Ids, Parts, ",", true);
	for (i = 0; i < Parts.Length; i++)
		RogueOffer.AddItem(int(Parts[i]));
	ParseStringIntoArray(Totals, Parts, ",", true);
	for (i = 0; i < Parts.Length; i++)
		RogueTotals.AddItem(int(Parts[i]));
	RogueEnds = WorldInfo.TimeSeconds + Seconds;
	if (RogueOffer.Length > 0)
		GetGUIController().OpenMenu(class'xUI_RogueliteMenu');
}

reliable client function ClientRogueClose()
{
	RogueOffer.Length = 0;
	GetGUIController().CloseMenu(class'xUI_RogueliteMenu');
}

/* From xUI_RogueliteMenu: the card picked (0-2) */
reliable server function ServerRogueChoose(int Wave, int Idx)
{
	local CD_Survival CD;
	local CD_Module_Roguelite M;

	CD = CD_Survival(WorldInfo.Game);
	M = (CD != None && CD.ActiveModule != None) ? CD_Module_Roguelite(CD.ActiveModule.Part(class'CD_Module_Roguelite')) : None;
	if (M != None)
		LocalizedClientMessage(M.Choose(self, Wave, Idx));
}

/* Training (#68): this player's aids, the waves that can be practiced and the last result, for xUI_TrainingMenu */
reliable client function ClientTrainState(bool bOpen, bool bGod, bool bAmmo, int Waves, string Last)
{
	bTrainGod = bGod;
	bTrainAmmo = bAmmo;
	TrainWaves = Waves;
	TrainLast = Last;
	if (bOpen)
		GetGUIController().OpenMenu(class'xUI_TrainingMenu');
}

/* Perk Certification (#75): the bests and the last result, for xUI_CertMenu */
reliable client function ClientCertState(bool bOpen, string Rows, string Last)
{
	CertRows.Length = 0;
	ParseStringIntoArray(Rows, CertRows, "|", true);
	TrainLast = Last;
	if (bOpen)
		GetGUIController().OpenMenu(class'xUI_CertMenu');
}

reliable client function ClientTrainScenes(string S)
{
	ParseStringIntoArray(S, TrainScenes, "|", true);
}

reliable client function ClientTrainProgress(string S)
{
	TrainProgress = S;
}

/* The server closed the trader (weapons are being lent): the window too, it would stay open and do nothing */
reliable client function ClientCloseTrader()
{
	CloseTraderMenu();
}

reliable client function ClientTrainCourses(bool bFirst, string Passes)
{
	bTrainFirst = bFirst;
	TrainPasses = Passes;
}

reliable client function ClientTrainAreas(string S)
{
	TrainAreas.Length = 0;
	ParseStringIntoArray(S, TrainAreas, "|", true);
}

/* Training alone: the window as soon as no other one (the welcome screen, the trader) is open */
function OpenTrainingWhenFree()
{
	SetTimer(0.5f, true, 'TryOpenTraining');
}

function TryOpenTraining()
{
	local KF2GUIController GUI;

	GUI = GetGUIController();
	if (GUI == None || GUI.bIsInMenuState || (MyGFxManager != None && MyGFxManager.bMenusActive))
	{
		return;
	}
	ClearTimer('TryOpenTraining');
	if (GetCDGRI() != None && GetCDGRI().TrainInfo.bOn && GetCDGRI().TrainInfo.LoopPhase == 0)
	{
		ServerTrain("");
	}
}

/* From xUI_TrainingMenu: starts a loop and keeps it for the next time */
function StartTrainLoop(string Setup)
{
	TrainSetup = Setup;
	SaveConfig();
	ServerTrainLoop(Setup);
}

reliable server function ServerTrainLoop(string Setup)
{
	local CD_Survival CD;
	local CD_Module_Training M;
	local string S;

	CD = CD_Survival(WorldInfo.Game);
	M = (CD != None && CD.ActiveModule != None) ? CD_Module_Training(CD.ActiveModule.Part(class'CD_Module_Training')) : None;
	if (M == None)
		return;
	TrainShown = Left(Setup, 200);
	bTrainChosen = false;
	S = M.StartLoop(self, TrainShown);
	if (S != "")
		LocalizedClientMessage(S);
}

/* From xUI_TrainingMenu when it opens: the numbers of the loop that its first button starts;
   bChosen: another drill was picked in its boxes */
reliable server function ServerTrainShown(string Setup, optional bool bChosen)
{
	local CD_Survival CD;
	local CD_Module_Training M;

	CD = CD_Survival(WorldInfo.Game);
	M = (CD != None && CD.ActiveModule != None) ? CD_Module_Training(CD.ActiveModule.Part(class'CD_Module_Training')) : None;
	if (M == None || M.Loop == None)
		return;
	TrainShown = Left(Setup, 200);
	bTrainChosen = bChosen;
	ClientTrainProgress(M.Loop.ProgressOf(self));
}

/* From xUI_TrainingMenu: the words of !cdtrain */
reliable server function ServerTrain(string Line)
{
	local CD_Survival CD;
	local CD_Module_Training M;
	local string S;

	CD = CD_Survival(WorldInfo.Game);
	M = (CD != None && CD.ActiveModule != None) ? CD_Module_Training(CD.ActiveModule.Part(class'CD_Module_Training')) : None;
	if (M == None)
		return;
	S = M.Command(self, Left(Line, 60));
	if (S != "")
		LocalizedClientMessage(S);
}

reliable client function ClientShowDeathRecap(string Body, string ChatLine)
{
	if ( !ShowDeathRecap )
	{
		return;
	}
	DeathRecapText = LocalizeSentence(Body);
	DeathRecapTime = WorldInfo.TimeSeconds;
	ClientMessage(LocalizeSentence(ChatLine), 'CDEcho');
}

/* Detailed stats (ROADMAP #23): the result screen asks for one player's numbers,
   its own or, when the room shares stats (ShareStats), another player's */
simulated function RequestDetailStats(optional PlayerReplicationInfo Target)
{
	DetailRows.Length = 0;
	bDetailDirty = false;
	SeriesViews.Length = 0;
	SeriesExpected = -1;
	ServerRequestDetailStats(Target);
}

reliable server function ServerRequestDetailStats(optional PlayerReplicationInfo Target)
{
	local CD_Survival CD;
	local Controller TC;

	CD = CD_Survival(WorldInfo.Game);
	if ( CD == None || CD.DetailStats == None )
	{
		return;
	}
	TC = self;
	if ( Target != None && CD.bShareStats && Controller(Target.Owner) != None )
	{
		TC = Controller(Target.Owner);
	}
	CD.DetailStats.SendTo(self, TC);
}

reliable client function ClientBeginSeries(int Count, int Step)
{
	SeriesViews.Length = 0;
	SeriesExpected = Count;
	SeriesStep = Max(Step, 1);
}

reliable client function ClientReceiveSeries(byte Index, int Wave, int Loop, int Attempt, bool bBoss, bool bRunning, string Dmg, string HP, int Score)
{
	local array<string> Parts;
	local int k;

	if ( Index >= SeriesViews.Length )
	{
		SeriesViews.Length = Index + 1;
	}
	SeriesViews[Index].Wave = Wave;
	SeriesViews[Index].Loop = Loop;
	SeriesViews[Index].Attempt = Attempt;
	SeriesViews[Index].bBoss = bBoss;
	SeriesViews[Index].bRunning = bRunning;
	SeriesViews[Index].Score = Score;
	SeriesViews[Index].Dmg.Length = 0;
	SeriesViews[Index].HP.Length = 0;
	ParseStringIntoArray(Dmg, Parts, ",", false);
	for ( k = 0; k < Parts.Length; k++ )
	{
		SeriesViews[Index].Dmg.AddItem(int(Parts[k]));
	}
	ParseStringIntoArray(HP, Parts, ",", false);
	for ( k = 0; k < Parts.Length; k++ )
	{
		SeriesViews[Index].HP.AddItem(int(Parts[k]));
	}
}

reliable client function ClientReceiveDetailStats(byte Section, string Rows)
{
	if ( DetailRows.Length < 16 )
	{
		DetailRows.Length = 16;
	}
	DetailRows[Section] = LocalizeSentence(Rows);
	bDetailDirty = true;
}

/* Contribution (#23): a teammate's supply (ammo, armor, grenades) taken with the use key counts for the supplier */
function bool PerformedUseAction()
{
	local KFUsablePerkTrigger T;
	local array<KFUsablePerkTrigger> Ready;
	local bool bResult;
	local int i;
	local KFPawn_Human Supplier;

	if ( Role == ROLE_Authority && Pawn != None && CD_Survival(WorldInfo.Game) != None && CD_Survival(WorldInfo.Game).DetailStats != None )
	{
		foreach Pawn.TouchingActors(class'KFUsablePerkTrigger', T)
		{
			if ( T.GetCanInteract(Pawn) )
			{
				Ready.AddItem(T);
			}
		}
	}
	bResult = super.PerformedUseAction();
	for ( i = 0; i < Ready.Length; i++ )
	{
		Supplier = KFPawn_Human(Ready[i].Owner);
		if ( Ready[i] != None && Pawn != None && !Ready[i].GetCanInteract(Pawn) && Supplier != None && Supplier.Controller != None )
		{
			CD_Survival(WorldInfo.Game).DetailStats.RecordSupply( Supplier.Controller );
		}
	}
	return bResult;
}

/* #62/#63 (server): what this player's auto-trader list still costs, for the team panel. A helper of its own,
   so the one the trader menu and the auto-trader use is left as it is. */
function UpdatePlanEstimate()
{
	local CD_PlayerReplicationInfo CDPRI;
	local CD_AutoPurchaseHelper Real;
	local int WeaponCost, Missing, FillCost, Heavy;

	CDPRI = CD_PlayerReplicationInfo(PlayerReplicationInfo);
	if ( CDPRI == None )
	{
		return;
	}
	Real = CD_AutoPurchaseHelper(GetPurchaseHelper());
	if ( Pawn == None || !Pawn.IsAliveAndWell() || Real == None )
	{
		CDPRI.PlanNeed = -1;
		return;
	}
	if ( PlanHelper == None )
	{
		PlanHelper = new(self) class'CD_AutoPurchaseHelper';
	}
	PlanHelper.LoadoutList = Real.LoadoutList;
	PlanHelper.Initialize(true);
	if ( !PlanHelper.EstimatePlan(WeaponCost, Missing, FillCost, Heavy) )
	{
		CDPRI.PlanNeed = -1;
		CDPRI.PlanMissing = 0;
		CDPRI.bPlanHeavy = false;
		return;
	}
	CDPRI.PlanNeed = WeaponCost + FillCost;
	CDPRI.PlanMissing = Min(Missing, 255);
	CDPRI.bPlanHeavy = Heavy != 0;
}

/* Practice HUD (ROADMAP #2): console command to turn it on / off */
exec function PracticeHUD()
{
	ShowPracticeHUD = !ShowPracticeHUD;
	SaveConfig();
	ClientMessage(ShowPracticeHUD ? PracticeHUDOnString : PracticeHUDOffString, 'CDEcho');
}

exec function ClientOption()
{
	SetTimer(0.25f, false, 'DelayedOpenClientMenu');
}

private function DelayedOpenClientMenu()
{
	OpenCustomMenu(ClientMenuClass);
}

exec function CycleOption()
{
	SetTimer(0.25f, false, 'DelayedOpenCycleMenu');
}

private function DelayedOpenCycleMenu()
{
	OpenCustomMenu(CycleMenuClass);
}

exec function MatchSettings()
{
	SetTimer(0.25f, false, 'DelayedOpenMatchSettingsMenu');
}

// The page is called "Game Settings" in the menus.
exec function GameSettings()
{
	MatchSettings();
}

/* Actions page: buttons for what used to need a chat command */
exec function Actions()
{
	SetTimer(0.25f, false, 'DelayedOpenActionsMenu');
}

private function DelayedOpenActionsMenu()
{
	OpenCustomMenu(ActionsMenuClass);
}

/* A retry or profile vote is running and this player has not agreed yet */
simulated function bool HasCDVoteToAnswer()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo(WorldInfo.GRI);
	return CDGRI != None && CDGRI.VoteInfo.Kind != 0 && VotedSerial != CDGRI.VoteInfo.Serial;
}

/* F1 (the game's vote key, CD_GFxWidget_KickVote) or the Actions page's Agree button */
simulated function CDVoteYes()
{
	local CD_GameReplicationInfo CDGRI;

	CDGRI = CD_GameReplicationInfo(WorldInfo.GRI);
	if (CDGRI == None || CDGRI.VoteInfo.Kind == 0)
	{
		return;
	}
	VotedSerial = CDGRI.VoteInfo.Serial;
	GetRPCHandler().RunAction('VoteYes', "");
}

private function DelayedOpenMatchSettingsMenu()
{
	OpenCustomMenu(MatchSettingsMenuClass);
}

exec function OpenPlayersMenu()
{
	SetTimer(0.25f, false, 'DelayedOpenPlayersMenu');
}

private function DelayedOpenPlayersMenu()
{
	OpenCustomMenu(PlayersMenuClass);
}

exec function OpenRecordsMenu()
{
	SetTimer(0.25f, false, 'DelayedOpenRecordsMenu');
}

private function DelayedOpenRecordsMenu()
{
	OpenCustomMenu(RecordsMenuClass);
}

/* Does the result screen open by itself after this outcome? Otherwise the map vote does */
simulated function bool ResultsOpenAfter(bool bVictory)
{
	local byte Mode;

	Mode = MatchEndResultsMode;
	if (Mode == 0 || Mode > 4)
	{
		Mode = CD_GameReplicationInfo(WorldInfo.GRI) != None ? CD_GameReplicationInfo(WorldInfo.GRI).MatchEndResults : byte(1);
	}
	else if (Mode == 4)
	{
		Mode = 0;
	}
	return (Mode & (bVictory ? 1 : 2)) != 0;
}

exec function AdminMenu()
{ 
	if(hasAdminLevel())
	{
		SetTimer(0.25f, false, 'DelayedOpenAdminMenu');
	}
	else
	{
		ClientMessage(AdminMenuAccessErrorString, 'UMEcho');
	}
}

private function DelayedOpenAdminMenu()
{
	OpenCustomMenu(AdminMenuClass);
}

/* ---- Command bar (xUI_CommandBar) ---- */

simulated function CD_CommandIndex GetCommandIndex()
{
	if (CommandIndex == None)
	{
		CommandIndex = new class'CD_CommandIndex';
		CommandIndex.Load();
	}
	return CommandIndex;
}

exec function CDCommandBar()
{
	OpenCommandBar("");
}

// CDCommandBarKey Slash, CDCommandBarKey None (no key)
exec function CDCommandBarKey(name Key)
{
	CommandBarKey = Key;
	SaveConfig();
	ClientMessage("CommandBarKey=" $ Key, 'CDEcho');
}

// CDTrainMenuKey K, CDTrainMenuKey None (no key)
exec function CDTrainMenuKey(name Key)
{
	TrainMenuKey = Key;
	SaveConfig();
	ClientMessage("TrainMenuKey=" $ Key, 'CDEcho');
}

/* The player's own use of the key comes first: no window key then */
simulated function CheckTrainKey()
{
	local name Key;

	Key = TrainMenuKey;
	if (Key == 'None' || Key == CommandBarKey || PlayerInput.GetBind(Key) != "")
	{
		Key = '';
	}
	TrainKeyShown = Key;
}

reliable client simulated function ClientOpenCommandBar(string Text)
{
	OpenCommandBar(Text);
}

simulated function OpenCommandBar(string Text)
{
	local xUI_CommandBar Bar;

	Bar = xUI_CommandBar(GetGUIController().OpenMenu(CommandBarMenuClass));
	if (Bar != None && Text != "")
	{
		Bar.SetInput(Text);
	}
}

// The key works through the player input's key delegate; the GUI takes the
// same delegate over while one of its menus is open and gives it back after.
simulated function HookCommandBarKey()
{
	local KF2GUIController GUI;

	if (PlayerInput == None || KF2GUIInput(PlayerInput) != None)
	{
		return;
	}
	CheckTrainKey();
	if (PlayerInput == CommandKeyInput)
	{
		return;
	}
	GUI = GetGUIController();
	if (GUI == None || GUI.bIsInMenuState)
	{
		return;
	}
	CommandKeyInput = PlayerInput;
	PlayerInput.OnReceivedNativeInputKey = CommandBarKeyPressed;
}

simulated function bool CommandBarKeyPressed(int ControllerId, name Key, EInputEvent Event, optional float AmountDepressed = 1.f, optional bool bGamepad)
{
	local KF2GUIController GUI;
	local bool bTrain;

	// the practice window (#68): only in a Training match, and not while a chat line is typed
	bTrain = TrainKeyShown != '' && Key == TrainKeyShown && GetCDGRI() != None && GetCDGRI().TrainInfo.bOn
		&& (CD_GFxMoviePlayer_HUD(MyGFxHUD) == None || !CD_GFxMoviePlayer_HUD(MyGFxHUD).bChatOpen);
	if (Event != IE_Pressed || Key == 'None' || Key == '' || (Key != CommandBarKey && !bTrain))
	{
		return false;
	}
	GUI = GetGUIController();
	if (GUI == None || GUI.bIsInMenuState || (MyGFxManager != None && MyGFxManager.bMenusActive))
	{
		return false;
	}
	if (bTrain)
	{
		ServerTrain("");
		return true;
	}
	OpenCommandBar("");
	return true;
}

// "!" alone (or "!cd") sent in chat opens the command bar instead.
exec function Say(string Msg)
{
	if (IsCommandBarShortcut(Msg))
	{
		OpenCommandBar("");
		return;
	}
	NoteChatLine(Msg);
	super.Say(Msg);
}

exec function TeamSay(string Msg)
{
	if (IsCommandBarShortcut(Msg))
	{
		OpenCommandBar("");
		return;
	}
	NoteChatLine(Msg);
	super.TeamSay(Msg);
}

/* #59: a command sent in chat goes to the history (the command bar's recent lines too) */
simulated function NoteChatLine(string Msg)
{
	Msg = class'CD_ChatText'.static.NormalizeChat(Msg);
	ChatHistoryPos = -1;
	if (Left(Msg, 1) == "!" && Len(Msg) > 1)
	{
		RememberCommand(Msg);
	}
}

/* #59: ↑/↓ while KF2's chat box takes the keys: the commands sent before, newest first;
   ↓ past the newest gives back what was typed.  False: the key is not ours */
simulated function bool ChatHistoryKey(bool bUp)
{
	local GFxObject Input;

	if (bNoChatHistory || RecentCommands.Length == 0)
	{
		return false;
	}
	Input = OpenChatInput();
	if (Input == None)
	{
		return false;
	}
	if (ChatHistoryPos < 0)
	{
		if (!bUp)
		{
			return false;
		}
		ChatHistoryDraft = Input.GetString("text");
	}
	ChatHistoryPos = Clamp(ChatHistoryPos + (bUp ? 1 : -1), -1, RecentCommands.Length - 1);
	class'CD_GFxHUD_ChatBoxWidget'.static.SetInputText(Input, ChatHistoryPos < 0 ? ChatHistoryDraft : RecentCommands[ChatHistoryPos]);
	return true;
}

/* #59: the text input of the chat box that has the keyboard: the HUD's while it is open,
   else the lobby's (the party widget) while its input is focused */
simulated function GFxObject OpenChatInput()
{
	local CD_GFxMoviePlayer_HUD HUD;
	local KFGFxHUD_ChatBoxWidget ChatBox;
	local GFxObject Input;

	HUD = CD_GFxMoviePlayer_HUD(MyGFxHUD);
	if (HUD != None && HUD.bChatOpen && HUD.HudChatBox != None)
	{
		return HUD.HudChatBox.GetObject("ChatInputField");
	}
	if (MyGFxManager != None && MyGFxManager.bMenusOpen && MyGFxManager.PartyWidget != None)
	{
		ChatBox = MyGFxManager.PartyWidget.PartyChatWidget;
		if (ChatBox != None)
		{
			Input = ChatBox.GetObject("ChatInputField");
			if (Input != None && Input.GetFloat("focused") > 0)
			{
				return Input;
			}
		}
	}
	return None;
}

simulated function bool IsCommandBarShortcut(string Msg)
{
	Msg = Locs(class'CD_ChatText'.static.NormalizeChat(Msg));
	while (Right(Msg, 1) == " ")
	{
		Msg = Left(Msg, Len(Msg) - 1);
	}
	return Msg == "!" || Msg == "!cd" || Msg == "/";
}

simulated function RememberCommand(string Line)
{
	RecentCommands.RemoveItem(Line);
	RecentCommands.InsertItem(0, Line);
	if (RecentCommands.Length > 20)
	{
		RecentCommands.Length = 20;
	}
	SaveConfig();
}

simulated function NoteSettingValue(string Option, string Current, string Staged)
{
	local int i;

	i = SettingNames.Find(Option);
	if (i == INDEX_NONE)
	{
		i = SettingNames.Length;
		SettingNames.AddItem(Option);
		SettingCurrent.AddItem(Current);
		SettingStaged.AddItem(Staged);
		return;
	}
	SettingCurrent[i] = Current;
	SettingStaged[i] = Staged;
}

simulated function bool SettingValue(string Option, out string Current, out string Staged)
{
	local int i;

	i = SettingNames.Find(Option);
	if (i == INDEX_NONE)
	{
		return false;
	}
	Current = SettingCurrent[i];
	Staged = SettingStaged[i];
	return true;
}

exec function ImAdmin(){ AssignAdmin(); }

exec function ForceSpawnAI(string ZedName)
{
	if(hasAdminLevel())
		CD_Survival(WorldInfo.Game).CD_SpawnZed(ZedName, self);
}

exec function AddAuthorityInfo(string SteamID, int AuthorityLevel, optional string UserName)
{
	if(hasAdminLevel())
	{
		ServerAddAuthorityInfo(SteamID, AuthorityLevel, UserName);
	}
}

exec function AddCustomStart(int index)
{
	if(hasAdminLevel())
		AddPlayerStart(index);
}

exec function RemoveCustomStart(int index)
{
	if(hasAdminLevel())
		RemovePlayerStart(index);
}

exec function ClearCustomStart()
{
	if(hasAdminLevel())
		ClearPlayerStart();
}

exec function CheckCustomStart()
{
	CheckPlayerStart();
}

exec function CheckAuthList()
{
	local string s;
	local int i;

	if(hasAdminLevel())
	{
		s = "\n";

		for(i=0; i<AuthorityList.length; i++)
			s $= AuthorityList[i].UserName $ "\n";

		PrintConsole(s);
	}
}

exec function ShowPathNodesNum()
{
	if(hasAdminLevel())
		bShowPathNodes = !bShowPathNodes;
}

exec function SetTestScale(float f, optional bool bSub)
{
	if(bSub)
	{
		SubTestScale = f;
	}
	else
	{
		TestScale = f;
	}	
}

exec function SwitchSkill(int i)
{
	local class<KFPerk> Perk;
	local string Msg;

	if(i < 0 || 4 < i)
	{
		PrintConsole("Index should be set between 0 and 4");
		return;
	}
	
	Perk = GetPerk().GetPerkClass();
	Msg = SwitchSkillString;
	if(GetSkillActivity(i*2))
	{
		TrySwitchSkill(i*2, Perk);
		ShowMessageBar('Game', Msg $ SkillBanMessage(Perk, i*2+1));
	}

	else
	{
		TrySwitchSkill(i*2+1, Perk);
		ShowMessageBar('Game', Msg $ SkillBanMessage(Perk, i*2));
	}
}

exec function SetExtraCommand(string Key, string Response)
{
	if(WorldInfo.NetMode == NM_StandAlone || GetCDPRI().AuthorityLevel > 3)
		ServerSetExtraCommand(Key, Response, self);
}

exec function testNotify()
{
	ShowLevelUpNotify("Title", "Main", "Secondary", "ImagePath", true, 10);
}

/**
 * Debug GUI function to set position and size of a GUI component.
 * This function is intended for debugging purposes and allows you to modify the position and size of a GUI component
 * The change does not persist and is only applied during the current session.
 * @param MenuID The ID of the menu containing the component.
 * @param ComponentID The ID of the component to modify.
 */
exec function DebugGUI(
	name MenuID,
	name ComponentID,
	float XPos,
	float YPos,
	float Width,
	float Height
){
	local KF2GUIController GUIController;
	local KFGUI_Page Page;
	local KFGUI_Base PageComponent;

	GUIController = class'KF2GUIController'.static.GetGUIController(self);
	Page = GUIController.FindActiveMenu(MenuID);

	if (Page == none)
	{
		`cdlog("DebugGUI: Page not found: " $ string(MenuID));
		return;
	}

	PageComponent = Page.FindComponentID(ComponentID);

	if (PageComponent != None)
	{
		PageComponent.SetPosition(XPos, YPos, Width, Height);
		return;
	}

	`cdlog("DebugGUI: Component not found: " $ string(ComponentID) $ " in " $ string(MenuID));
}

/* Rejoin restore (#40): KF2 removes the pawn before GameInfo.Logout, so the
   loadout is saved here, while the pawn and its weapons still exist. */
event Destroyed()
{
	local CD_Survival CD;

	CD = CD_Survival(WorldInfo.Game);
	if ( Role == ROLE_Authority && CD != None && CD.RejoinRestorer != None )
	{
		CD.RejoinRestorer.SavePlayer(self);
	}
	super.Destroyed();
}

defaultproperties
{
	SeriesExpected=-1
	MatchStatsClass=class'CDEvolved.CD_EphemeralMatchStats'
	PurchaseHelperClass=class'CD_AutoPurchaseHelper'

	ConsoleMenuClass=class'xUI_ConsoleMenu'
	CycleMenuClass=class'xUI_CycleMenu'
	MatchSettingsMenuClass=class'xUI_MatchSettingsMenu'
	ActionsMenuClass=class'xUI_ActionsMenu'
	AdminMenuClass=class'xUI_AdminMenu'
	ClientMenuClass=class'xUI_ClientMenu'
	PlayersMenuClass=class'xUI_PlayersMenu'
	RecordsMenuClass=class'xUI_RecordsMenu'
	AutoTraderMenuClass=class'xUI_AutoTrader'
	MapVoteMenuClass=class'xUI_MapVote'
	CommandBarMenuClass=class'xUI_CommandBar'
	CommandsMenuClass=class'xUI_CommandsMenu'

	CDEchoMessageColor="00FF0A"
	RPWEchoMessageColor="FF20B7"
	UMEchoMessageColor="F8FF00"
	SystemMessageColor="0099FF"
	MapVoteMessageColor="00DCCE"
	JudgeDelay=5.f
	DownloadStage=255
	WeapUIInfo=(Perk=class'KFPerk_Commando', WeapDef=class'KFWeapDef_AR15', PageNum=0)
	TestScale=0.33

	PerkList.Remove((PerkClass=class'KFPerk_Berserker'))
	PerkList.Remove((PerkClass=class'KFPerk_Demolitionist'))
	PerkList.Remove((PerkClass=class'KFPerk_Firebug'))
	PerkList.Remove((PerkClass=class'KFPerk_Survivalist'))
	PerkList.Add((PerkClass=class'KFPerk_Berserker'))
	PerkList.Add((PerkClass=class'KFPerk_Demolitionist'))
	PerkList.Add((PerkClass=class'KFPerk_Firebug'))
	PerkList.Add((PerkClass=class'KFPerk_Survivalist'))
}
