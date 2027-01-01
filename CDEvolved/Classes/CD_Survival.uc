//=============================================================================
// ControlledDifficulty_Survival
//=============================================================================
// The core class of CD game (based on Blackout Edition)
//=============================================================================

class CD_Survival extends KFGameInfo_Survival
	config( CDEvolved )
	DependsOn(CD_Domain, CD_GameReplicationInfo, CD_Templates);

`include(CD_BuildInfo.uci)
`include(CD_Log.uci)
`include(CD_General.uci)

/* ==============================================================================================================================
 *	Original Variables
 * ============================================================================================================================== */

enum ECDZTSpawnMode
{
	ZTSM_UNMODDED,
	ZTSM_CLOCKWORK
};

enum ECDBossChoice
{
	CDBOSS_RANDOM,
	CDBOSS_VOLTER,
	CDBOSS_PATRIARCH,
	CDBOSS_KINGFLESHPOUND,
	CDBOSS_KINGBLOAT,
	CDBOSS_MATRIARCH,
	CDBOSS_ALL,
	CDBOSS_CYST
};

enum ECDAuthLevel
{
	CDAUTH_READ,
	CDAUTH_WRITE
};

struct StructAuthorizedUsers
{
	var string SteamID;
	var string Comment;
};

////////////////////
// Config options //
////////////////////

var config string CohortSize;
var config const array<string> CohortSizeDefs;
var int CohortSizeInt;

var config string MaxMonsters;
var config const array<string> MaxMonstersDefs;
var int MaxMonstersInt;

var config string SpawnMod;
var config const array<string> SpawnModDefs;
var float SpawnModFloat;

var config string SpawnPoll;
var config const array<string> SpawnPollDefs; 
var float SpawnPollFloat;
var float SpawnPace;     // a template's factor on the spawn interval (SetSpawnPace); 1.0 in Classic

var config string ZTSpawnMode;
var ECDZTSpawnMode ZTSpawnModeEnum;

var config string ZTSpawnSlowdown;
var config const array<string> ZTSpawnSlowdownDefs;
var float ZTSpawnSlowdownFloat;


var config string AlbinoCrawlers;
var bool AlbinoCrawlersBool;

var config string AlbinoAlphas;
var bool AlbinoAlphasBool;

var config string AlbinoGorefasts;
var bool AlbinoGorefastsBool;

var config string Boss;
var ECDBossChoice BossEnum;

var config string FleshpoundRageSpawns;
var bool FleshpoundRageSpawnsBool;

var config string SpawnCycle;
var config array<string> SpawnCycleDefs;
var array<CD_AIWaveInfo> SpawnCycleWaveInfos;

var config string WaveSizeFakes; 
var config const array<string> WaveSizeFakesDefs; 
var int WaveSizeFakesInt;

var config string BossHPFakes;
var config const array<string> BossHPFakesDefs;
var int BossHPFakesInt;

var config string FleshpoundHPFakes;
var config const array<string> FleshpoundHPFakesDefs;
var int FleshpoundHPFakesInt;

var config string QuarterPoundHPFakes;
var config const array<string> QuarterPoundHPFakesDefs;
var int QuarterPoundHPFakesInt;

var config string ScrakeHPFakes;
var config const array<string> ScrakeHPFakesDefs;
var int ScrakeHPFakesInt;

var config string TrashHPFakes;
var config const array<string> TrashHPFakesDefs;
var int TrashHPFakesInt;

var config array<StructAuthorizedUsers> AuthorizedUsers;

var config string AutoPause;
var bool bAutoPause;

var config string CountHeadshotsPerPellet;
var bool bCountHeadshotsPerPellet;

var config string EnableReadySystem;
var bool bEnableReadySystem;

// result screen: whether players can see each other's stats (ROADMAP #23)
var config string ShareStats;
var config string MatchEndResults;   // when the result screen opens by itself: victory, defeat, both, off
var bool bShareStats;
// rejoin: a player who drops and comes back gets their loadout back (ROADMAP #40)
var config string StandardWhenEmpty; // dedicated servers: in-game changes are for now, the standard comes back when everyone has left (CD_RoomStandard)
var bool bStandardWhenEmpty;
var config string RejoinRestore;
var bool bRejoinRestore;
var config string RejoinHoldMinutes;   // minutes a dropped player's slot stays theirs
var int RejoinHoldMinutesInt;
var private string LoginId;            // the player Login is letting in (AtCapacity is asked without it)
// dynamic difficulty (ROADMAP #39, CD_DifficultyController); the mode and source in
// effect are fixed when the match starts
var config string DifficultyMode;      // classic | adaptive | progressive
// the family and template of the match (#61, docs/ARCHITECTURE.md 6, CD_Templates). Fixed in InitGame.
var config string ServerFamily;                // classic (or empty) | labs | training
var config array<string> PublishedTemplates;   // the templates players can get (map URL ?Template=, vote entries)
var config array<string> CustomMixes;          // Custom Labs (#74): the mixes players can get, "chaos+hardcore"; the first is the default (map URL ?Mix=)
var config string DefaultTemplate;             // the template when the URL names none
var string MatchFamily;                        // classic | labs | training
var string MatchMix;                           // Custom Labs: the parts, "chaos+hardcore"
var string MatchTemplate;                      // "" in Classic
var int MatchRuleset;                          // the template's rules version, 0 in Classic
var bool bMatchRanked;                         // a Labs template with its own ranking
var string MatchNote;                          // why a requested template was not used ("" if none), as <local>
var CD_Module ActiveModule;                    // the template's code; None in Classic
var string ForcedDifficultyMode;               // a template's own difficulty mode (Roguelite: progressive); "" uses DifficultyMode
var config string CycleSource;         // existing | generated
var config string StartDifficulty;     // custom | easy | normal | hard | extreme
var config string DifficultySeed;      // 0: a new seed each match
var config string ProgressiveEndless;  // true | false
// limits, set in KFCDEvolved.ini only; 0 or empty uses the default
var config float DifficultyMinLoad;    // 0.8
var config float DifficultyMaxLoad;    // 3.0
var config float DifficultyMaxStepUp;  // 0.15 (15%)
var config float DifficultyMaxStepDown;// 0.15
var config string DifficultyAdjust;    // knobs the load changes: "MM,CS,SP,WSF"
var config bool bHideDifficultyHUD;
// feature flags (#16), restriction modes (#4), loop (#5), zed modifiers (#9), spawn volumes (#10)
var config string DisabledFeatures;
var config string AllowedPerks;        // the perks players can choose, from the next map; see CD_BasicSetting_AllowedPerks
var string MatchPerks;                 // AllowedPerks when this map started: what this match offers
var const array<string> PerkIds;       // the names used in AllowedPerks, in the order of CD_PlayerController.PerkList
var config string EnabledFeatures;     // features that are off unless listed: autoupdate (#54); see CD_Features
var config string NoZedTime;
var bool bNoZedTime;
var config string HeadshotOnly;
var bool bHeadshotOnly;
var config string ZedSpeed;
var float ZedSpeedMult;
var config string ZedDamage;
var float ZedDamageMult;
var config string BossCount;
var int BossCountInt;
var config string LoopWaves;
var bool bLoopWaves;
var int LoopCount;
var config string ExcludedVolumes;
var config string ZedReplace;      // #9: FROM:TO,...
var array<int> ZedRepFrom;         // ZedInfoArray index
var array<string> ZedRepTo;        // cycle name
var config string SpecialWave;     // #9: WAVE:ZED,...
var array<int> SpecialWaveNums;
var array<string> SpecialWaveZeds;
var config string FakesMode;       // #9: ignore_humans | add_with_humans
var bool bFakesAddHumans;
var config string VolumeWeights;   // #10: NAME:WEIGHT,...
var const array<string> FeatureNames;
var const array<string> OptInFeatureNames;

var config string TraderTime;
var int TraderTimeInt;

var config string ZedsTeleportCloser;
var bool ZedsTeleportCloserBool;

var config bool bLogControlledDifficulty;

////////////////////////////////////////////////////////////////
// Internal runtime state (no config options below this line) //
////////////////////////////////////////////////////////////////

var CD_DynamicSetting BossHPFakesSetting;
var CD_DynamicSetting CohortSizeSetting;
var CD_DynamicSetting WaveSizeFakesSetting;
var CD_DynamicSetting FleshpoundHPFakesSetting;
var CD_DynamicSetting QuarterPoundHPFakesSetting;
var CD_DynamicSetting MaxMonstersSetting;
var CD_DynamicSetting SpawnPollSetting;
var CD_DynamicSetting ScrakeHPFakesSetting;
var CD_DynamicSetting SpawnModSetting;
var CD_DynamicSetting TrashHPFakesSetting;
var CD_DynamicSetting ZTSpawnSlowdownSetting;

var CD_BasicSetting AlbinoAlphasSetting;
var CD_BasicSetting AlbinoCrawlersSetting;
var CD_BasicSetting AlbinoGorefastsSetting;
var CD_BasicSetting AutoPauseSetting;
var CD_BasicSetting BossSetting;
var CD_BasicSetting CountHeadshotsPerPelletSetting;
var CD_BasicSetting FleshpoundRageSpawnsSetting;
var CD_BasicSetting SpawnCycleSetting;
var CD_BasicSetting TraderTimeSetting;
var CD_BasicSetting EnableReadySystemSetting;
var CD_BasicSetting ShareStatsSetting;
var CD_BasicSetting MatchEndResultsSetting;
var CD_BasicSetting StandardWhenEmptySetting;
var CD_RoomStandard RoomStandard;
var CD_BasicSetting RejoinRestoreSetting, RejoinHoldMinutesSetting;
var CD_BasicSetting DifficultyModeSetting, CycleSourceSetting, StartDifficultySetting, DifficultySeedSetting, ProgressiveEndlessSetting;
var CD_BasicSetting AllowedPerksSetting, DisabledFeaturesSetting, NoZedTimeSetting, HeadshotOnlySetting, ZedSpeedSetting,
	ZedDamageSetting, BossCountSetting, LoopWavesSetting, ExcludedVolumesSetting,
	ZedReplaceSetting, SpecialWaveSetting, FakesModeSetting, VolumeWeightsSetting;
var CD_BasicSetting ZedsTeleportCloserSetting;
var CD_BasicSetting ZTSpawnModeSetting;

var array<CD_DynamicSetting> DynamicSettings;
var array<CD_BasicSetting> BasicSettings;
var array<CD_Setting> AllSettings;
var array<CD_AIWaveInfo> IniWaveInfos;
var array<sGameMode> CDGameModes;

var CD_DifficultyInfo CDDI;
var CD_ConsolePrinter GameInfo_CDCP;
var CD_SpawnCycleCatalog SpawnCycleCatalog;
var CD_ChatCommander ChatCommander;
var CD_StatsSystem StatsSystem;
var CD_DetailStats DetailStats;
var Pawn ContribHitPawn;               // contribution (#23): the zed being hit and its special move before the hit
var ESpecialMove ContribHitMove;

var bool AlreadyLoadedIniWaveInfos;
var int PausedRemainingTime;
var int PausedRemainingMinute;
var bool bEndedInVictory;   // how the match ended; KF2 sets MyKFGRI.bMatchVictory only on the clients
var int DebugExtraProgramPlayers;
var string DynamicSettingsBulletin;

/* ==============================================================================================================================
 *	Additional Settings
 * ============================================================================================================================== */

struct PickupSetting
{
	var bool DisableOthers;
	var bool DropLocked;
	var bool DisableLowAmmo;
	var bool bAntiOvercap;
	var PlayerReplicationinfo PRI;
};

struct WeaponDetail
{
	var string WeapName;
	var int UpgradeCount;
	var int WeapCount;
};

struct PlayerInvInfo
{
	var PlayerReplicationInfo PRI;
	var class<KFPerk> Perk;
	var string Skill;
	var array<WeaponDetail> Inv;
};

struct CDSettings
{
	var bool AlbinoAlphas, AlbinoCrawlers, AlbinoGorefasts, DisableRobots;
	var bool DisableSpawners, FPRageSpawns, ZedsTeleportCloser;
	var bool StartwithFullAmmo, StartwithFullArmor, StartwithFullGrenade;
	var int StartingWeapTier, HPFakes;

	StructDefaultProperties
	{
		AlbinoAlphas = true
		AlbinoCrawlers = true
		AlbinoGorefasts = true
		DisableRobots = true
		DisableSpawners = true
		FPRageSpawns = false
		ZedsTeleportCloser = true
		StartwithFullAmmo = true
		StartwithFullArmor = false
		StartwithFullGrenade = true
		StartingWeapTier = 1
		HPFakes = 6
	}
};

var config string StartwithFullAmmo;
var bool bStartwithFullAmmo;
var config string StartwithFullGrenade;
var bool bStartwithFullGrenade;
var config string StartwithFullArmor;
var bool bStartwithFullArmor;
var config string StartingWeaponTier;
var int StartingWeaponTierInt;
var config string BossDifficulty;
var int BossDifficultyInt;
var config string DisableBossMinions;
var bool bDisableBossMinions;
var config string DisableSpawners;
var bool bDisableSpawners;
var config string DisableRobots;
var bool bDisableRobots;
var config string DisableBoss;
var bool bDisableBoss;

var CD_BasicSetting StartwithFullAmmoSetting;
var CD_BasicSetting StartwithFullGrenadeSetting;
var CD_BasicSetting StartwithFullArmorSetting;
var CD_BasicSetting StartingWeaponTierSetting;
var CD_BasicSetting BossDifficultySetting;
var CD_BasicSetting DisableBossMinionsSetting;
var CD_BasicSetting DisableSpawnersSetting;
var CD_BasicSetting DisableRobotsSetting;
var CD_BasicSetting DisableBossSetting;

var config bool bLargeLess;
var config bool bSolePerksSystem;
var config bool bDisableCDRecordOnline;
var config bool bDisableCustomPostGameMenu;
// Practice HUD (ROADMAP #2): True hides alive zeds / MM / next squads from everyone
var config bool bDisablePracticeHUD;
// true: look-up chat commands answer everyone, as in Combined Edition (the
// player's own menus and reports stay private; CD_ChatCommander.IsPrivateCall)
var config bool bPublicInfoReplies;
// Detailed stats (ROADMAP #23): write each match as JSON to KFGame/Stats
var config bool bWriteMatchStatsJSON;
var config int INIVer;
var bool bFreshIni;           // this game has no part in the ini yet: a first start, or the file was lost
var config int MaxUpgrade;
var config CDSettings DefaultCDSettings;

var CD_AuthorityHandler AuthorityHandler;
var CD_ProfileVote ProfileVote;
var CD_Schedule Schedule;       // weekly rules: a profile or a template by day and time (#76)
var CD_WaveRetry WaveRetry;
var CD_RejoinRestore RejoinRestorer;

// ?CDScoreDump=1: next preset to write to the log
var int ScoreDumpNext;
// ?CDVanillaDump=<samples>: the game's own spawning written to the log (page/tierlist/vanilla.js)
var int VanillaDumpNext, VanillaDumpSamples;
var CD_DroppedPickupTracker PickupTracker;
var CD_GameReplicationInfo CDGRI;
var CD_SpawnCycleAnalyzer SpawnCycleAnalyzer;
var CD_TraderItemsHelper TraderHelper;
var CD_Recorder Recorder;
var CD_RecordStore RecordStore;   // clears, totals and badges, apart from the settings
var CD_MatchLog MatchLog;         // one line for every match
var CD_Leaderboard Leaderboard;
var CD_ChatTranslator ChatTranslator;
var CD_HealthLog HealthLog;
var CD_ChatLog ChatLog;
var CD_Badges Badges;
var CD_CycleStats CycleStats;   // measured cycle scores and recommendations (#25)
var CD_MapStats MapStats;       // how each map went on this server, for the map vote (#43)
var CD_ConfigCheck ConfigCheck;           // settings that conflict or will not work (#47)
var CD_SettingsHistory SettingsHistory;   // every setting change, with restore (#52)
var CD_Features Features;                 // turning features on and off: admin menu, WebAdmin, !cdfeature
var string LastSettingBy;       // who staged the latest setting change (#52)
var string SettingByOverride;   // set while a restore or another server action runs a setting command
var bool bWipeCounted;          // this wave's wipe is in CycleStats and MapStats: a wipe can end the wave twice in one tick
var CD_DifficultyController DifficultyController;  // dynamic difficulty (#39)
const ABANDONED_SECONDS = 60;    // CheckAbandoned: an empty match ends after this long
const NONE_ALIVE_SECONDS = 15;   // CheckAbandoned: a wave with nobody alive ends after this long
var float NobodySince;          // CheckAbandoned: when the last player left (0: someone is here)
var float NoneAliveSince;       // CheckAbandoned: since when a wave runs with nobody alive (0: someone is)
var bool bAbandoned;            // everyone left this wave or trader time: its end is nobody's wipe
var xVotingHandler xMut;

var array<PickupSetting> PickupSettings;
var int DeadBoss;
var array<KFPawn_Monster> CystBosses;   // Boss=cyst: the game's Cysts spawned as the boss (crash fix #24)
var bool bStageClearing;                // Boss Rush: BossDied is killing the zeds left with the boss
var bool bCystBossDying;                // the boss Cyst's Killed is running: BossDied ends the wave
var int PlayerCountToRec;
var bool bMatchWon;                     // WinTheMatch ran: no trader time follows
var bool bUsedEndCurrentWave, bUsedSetWave, bUsedWinMatch, bUsedEnableCheats, bUsedWaveRetry, bUsedPractice;
// ranking rule 2 (#60): a setting that changes the challenge was changed after the first wave started
var bool bCompetitiveChangeMidMatch;
var string CompetitiveChangesMidMatch;
// settings that do not change the challenge (display and comfort): changing them never takes a run off the official ranking
var const array<string> NonCompetitiveSettings;
// competitive settings already in a record: the option string (SearchUniqueSettings), the cycle and the meta
var const array<string> RecordedElsewhere;
var const array<string> StageIgnoredSettings; // ... and what a match of boss stages (#67) does not use
var int PracticeWave;   // practice mode (#29): the wave played again and again, 0 when off
var bool bIsUTM;
var string ServerIP;

/* ==============================================================================================================================
 *	Initialize
 * ============================================================================================================================== */

/* Running vote, for the HUD panel and the Actions page (CD_GameReplicationInfo.VoteInfo) */
function UpdateVoteInfo()
{
	local CD_GameReplicationInfo.CDVoteInfo Info;
	local CD_GameReplicationInfo VoteGRI;
	local string Subject;
	local int Yes, Needed, SecondsLeft, Serial;

	VoteGRI = CD_GameReplicationInfo(MyKFGRI);
	if (VoteGRI == None)
	{
		return;
	}
	if (WaveRetry != None && WaveRetry.GetVoteState(Subject, Yes, Needed, SecondsLeft, Serial))
	{
		Info.Kind = 1;
		Info.Serial = Serial * 2;
	}
	else if (ProfileVote != None && ProfileVote.GetVoteState(Subject, Yes, Needed, SecondsLeft, Serial))
	{
		Info.Kind = 2;
		Info.Serial = Serial * 2 + 1;
	}
	if (Info.Kind != 0)
	{
		Info.Subject = Subject;
		Info.Yes = Yes;
		Info.Needed = Needed;
		Info.SecondsLeft = SecondsLeft;
	}
	if (Info != VoteGRI.VoteInfo)
	{
		VoteGRI.VoteInfo = Info;
	}
}

/* Practice HUD (ROADMAP #2): what the clients draw, refreshed twice a second */
function UpdatePracticeInfo()
{
	local CD_GameReplicationInfo.PracticeHUDInfo Info;
	local KFPawn_Monster P;
	local CD_SpawnManager CDSM;
	local int AliveLarge, MM;

	if ( CDGRI == None )
	{
		return;
	}

	CDSM = CD_SpawnManager( SpawnManager );
	if ( MyKFGRI.bWaveIsActive && !MyKFGRI.bMatchIsOver && CDSM != None )
	{
		foreach WorldInfo.AllPawns( class'KFPawn_Monster', P )
		{
			if ( P.IsAliveAndWell() && ( P.IsA('KFPawn_ZedScrake') || P.IsA('KFPawn_ZedFleshpound') ) )
			{
				AliveLarge++;
			}
		}
		MM = CDSM.GetMaxMonsters();
		// team analysis (#11), whether or not anyone shows the practice HUD
		if ( DetailStats != None )
		{
			DetailStats.TeamSample( AIAliveCount, AliveLarge, MM, CDSM.LeftoverSpawnSquad.Length, CDSM.IsFinishedSpawning() );
		}
	}
	if ( !bDisablePracticeHUD && MyKFGRI.bWaveIsActive && !MyKFGRI.bMatchIsOver && CDSM != None && !MyKFGRI.IsBossWave() )
	{
		Info.bActive = true;
		Info.Alive = AIAliveCount;
		Info.AliveLarge = AliveLarge;
		Info.MaxMonsters = MM;
		Info.Spawned = NumAISpawnsQueued;
		Info.WaveTotal = CDSM.WaveTotalAI;
		Info.NextSquads = CDSM.GetUpcomingSquadsText( 3, Info.Leftover );
	}
	if ( Info != CDGRI.PracticeInfo )
	{
		CDGRI.PracticeInfo = Info;
	}
}

/* A few cycles per tick: the engine stops one script call after 1,000,000 loop iterations. */
function ScoreDumpTick()
{
	local int p;

	if ( ScoreDumpNext == 0 && CDDI != None )
	{
		// The game's own wave size modifiers, to check the scorer's formula
		for ( p = 1; p <= 32; p++ )
		{
			LogInternal("CDSCORE_MOD|" $ p $ "|" $ CDDI.GetRawPlayerNumMaxAIModifier( p ), 'CD');
		}
	}
	ScoreDumpNext = SpawnCycleCatalog.DumpScoresToLog( ScoreDumpNext, 4 );
	if ( ScoreDumpNext == INDEX_NONE )
	{
		ClearTimer( nameof(ScoreDumpTick) );
		// Quit so the log is written out (it is buffered); only with ?CDScoreDump.
		ConsoleCommand( "exit" );
	}
}

/* One sample per tick of the game's own spawning, for each difficulty: 10 Long waves at the tier
   list's baseline size (HoE, WSF 12), in parts of 400 characters (CDVANILLA|diff|sample|wave|text);
   page/tierlist/vanilla.js reads them and scores them as reference marks on the tier list. */
function VanillaDumpTick()
{
	local int d, s, w, i, Size;
	local string Def;

	if ( VanillaDumpNext >= 4 * VanillaDumpSamples )
	{
		ClearTimer( nameof(VanillaDumpTick) );
		LogInternal("CDVANILLA_DONE|" $ VanillaDumpSamples, 'CD');
		ConsoleCommand( "exit" );
		return;
	}
	SpawnCycleAnalyzer.SpawnCycleCatalog = SpawnCycleCatalog;
	d = VanillaDumpNext / VanillaDumpSamples;
	s = VanillaDumpNext % VanillaDumpSamples;
	for ( w = 0; w < 10; w++ )
	{
		Size = class'CD_SpawnCycleAnalyzer'.static.GetWaveSize( w, 12, 2, 3 );
		Def = SpawnCycleAnalyzer.GetVanillaCycleSized( w, 2, d, Size );
		for ( i = 0; i < Len(Def); i += 400 )
		{
			LogInternal("CDVANILLA|" $ d $ "|" $ s $ "|" $ (w + 1) $ "|" $ Mid(Def, i, 400), 'CD');
		}
	}
	VanillaDumpNext++;
}

/* KF2's own welcome popup: with CD's welcome screen the banner stays empty here, so the popup
   does not open by itself; each client fills it in and opens it (CD_Welcome.KFPopup) */
function ReplicateWelcomeScreen()
{
	super.ReplicateWelcomeScreen();
	if ( MyKFGRI != None && class'CD_Welcome'.static.TakesOverKFPopup() )
	{
		MyKFGRI.ServerAdInfo.BannerLink = "";
	}
}

event InitGame( string Options, out string ErrorMessage )
{
 	Super.InitGame( Options, ErrorMessage );
	
	GameModes = CDGameModes;
	bLargeLess = false;

	SpawnCycleCatalog = new class'CD_SpawnCycleCatalog';
	SpawnCycleCatalog.Initialize( AIClassList, GameInfo_CDCP, bLogControlledDifficulty );
	SpawnCycleCatalog.LoadCustomCycles();

	// ?CDScoreDump=1 writes every cycle's difficulty score to the log and
	// quits (tools/Check-CycleScores.ps1 compares it with the web tier list).
	if ( HasOption( Options, "CDScoreDump" ) )
	{
		ScoreDumpNext = 0;
		SetTimer( 0.05, true, nameof(ScoreDumpTick) );
	}
	// ?CDVanillaDump=<samples> writes the game's own spawning to the log and quits
	// (tools/Dump-VanillaCycles.ps1 makes page/tierlist/data/vanilla.json from it).
	if ( HasOption( Options, "CDVanillaDump" ) )
	{
		VanillaDumpSamples = Clamp( int(ParseOption( Options, "CDVanillaDump" )), 1, 100 );
		VanillaDumpNext = 0;
		SetTimer( 0.1, true, nameof(VanillaDumpTick) );
	}

	GameInfo_CDCP.Print( "Version " $ `CD_VERSION $ " (" $ `CD_AUTHOR_TIMESTAMP $ ") loaded" );

	SetTimer( 0.5, true, nameof(UpdatePracticeInfo) );
	SetTimer( 0.25, true, nameof(UpdateVoteInfo) );
	SetTimer( 2.0, true, nameof(UpdateRankInfo) );
	SetTimer( 1.0, true, nameof(CheckAbandoned) );
	SetTimer( 1.0, true, nameof(CheckEmptyRoom) );
	
	InitConfig();
	// a dedicated server without its ini first gets the standard back (CD_RoomStandard), then saves
	if ( !bFreshIni || WorldInfo.NetMode != NM_DedicatedServer )
	{
		SaveConfig();
	}

	SetupBasicSettings();
	SetupDynamicSettings();
	SortAllSettingsByName();
	SetupGRI();

	RoomStandard = new(self) class'CD_RoomStandard';
	RoomStandard.ReadFile( Options );
	ParseCDGameOptions( Options );
	RoomStandard.Begin( Options );
	MatchPerks = AllowedPerks;
	ResolveMatchContext( Options );
	if(ParseOption(Options, "EnableLog") != "1"){
		DisableLogging();
	}

	ChatCommander = new(self) class'CD_ChatCommander';
	ChatCommander.SetupChatCommands();
	StatsSystem = new(self) class'CD_StatsSystem';
	DetailStats = new(self) class'CD_DetailStats';
	DifficultyController = new(self) class'CD_DifficultyController';
	SpawnCycleAnalyzer = new(self) class'CD_SpawnCycleAnalyzer';
	TraderHelper = Spawn(class'CD_TraderItemsHelper');
	PickupTracker = Spawn(class'CD_DroppedPickupTracker', Self);

	if(WorldInfo.NetMode != NM_Client)
	{
		AuthorityHandler = Spawn(class'CD_AuthorityHandler', self);
		ProfileVote = Spawn(class'CD_ProfileVote', self);
		Schedule = Spawn(class'CD_Schedule', self);
		WaveRetry = Spawn(class'CD_WaveRetry', self);
		RejoinRestorer = Spawn(class'CD_RejoinRestore', self);
		// first: the others read it
		RecordStore = Spawn(class'CD_RecordStore', self);
		MatchLog = Spawn(class'CD_MatchLog', self);
		Recorder = Spawn(class'CD_Recorder', self);
		Leaderboard = Spawn(class'CD_Leaderboard', self);
		ChatTranslator = Spawn(class'CD_ChatTranslator', self);
		HealthLog = Spawn(class'CD_HealthLog', self);
		ChatLog = new(self) class'CD_ChatLog';
		ChatLog.MapName = string(WorldInfo.GetPackageName());
		Badges = Spawn(class'CD_Badges', self);
		CycleStats = Spawn(class'CD_CycleStats', self);
		MapStats = Spawn(class'CD_MapStats', self);
		SettingsHistory = Spawn(class'CD_SettingsHistory', self);
		ConfigCheck = new(self) class'CD_ConfigCheck';
		Features = new(self) class'CD_Features';
		// the settings are read by now; problems go to the log (#47)
		ConfigCheck.Report(false);
		if ( SpawnCycleCatalog != None )
		{
			CycleStats.StartScoring( SpawnCycleCatalog );
		}
	}

	foreach DynamicActors(class'xVotingHandler', xMut)
		break;

	if (xMut==None)
	{
		xMut = Spawn(class'xVotingHandler');
		xMut.CD = self;
	}
	else if ( RoomStandard.bCarried )
	{
		// it made its list before the templates published for now were known
		xMut.RefilterGameModes();
	}
	RoomStandard.BeginShared();

	RefleshWebInfo();
	SetTimer(5.0, false, 'CheckMapInfo');
	StartModule();
}

/* ------------------------------------------------------------ the match's family and template (#61) */

/* Fixes MatchFamily / MatchTemplate once, from ServerFamily, the URL (?Template=) and DefaultTemplate.
   A template that is unknown, of another family, unpublished or not built yet is not used:
   the match runs as Classic and MatchNote says why (log, and chat to each player who joins). */
function ResolveMatchContext( string Options )
{
	local CD_Templates.TemplateDef T;
	local string Fam, Req, Mix, MixWhy;
	local bool bPracticeMap;

	MatchMix = "";
	MatchFamily = "classic";
	MatchTemplate = "";
	MatchRuleset = 0;
	bMatchRanked = false;
	MatchNote = "";

	Fam = class'CD_Templates'.static.NormFamily( ServerFamily );
	Req = Locs( ParseOption( Options, "Template" ) );
	// alone on the practice map: Free Practice, without a setting to know. Nothing is written to the ini
	bPracticeMap = Req == "" && WorldInfo.NetMode == NM_Standalone && Left( string( WorldInfo.GetPackageName() ), 19 ) ~= "KF-CDTrainingCenter";
	if ( bPracticeMap )
	{
		Fam = "training";
		Req = "free";
	}
	if ( Req == "" )
	{
		// the schedule's template of now (#76), else the default
		Req = class'CD_Schedule'.static.TemplateNow( WorldInfo );
		Req = ( Req != "" ) ? Req : Locs( DefaultTemplate );
	}
	if ( Fam == "" )
	{
		MatchNote = "<local>CD_Templates.BadFamily|" $ ServerFamily $ "</local>";
	}
	else if ( Fam == "classic" )
	{
		if ( Req != "" && Req != "classic" && Req != "standard" )
		{
			MatchNote = "<local>CD_Templates.ClassicServer|" $ Req $ "</local>";
		}
	}
	else if ( Req == "" )
	{
		MatchNote = "<local>CD_Templates.NoTemplate|@Fam_" $ Fam $ "</local>";
	}
	else if ( !class'CD_Templates'.static.Find( Req, T ) )
	{
		MatchNote = "<local>CD_Templates.Unknown|" $ Req $ "</local>" $ " <local>CD_Templates.RunsClassic</local>";
	}
	else if ( !class'CD_Templates'.static.InFamily( T, Fam ) )
	{
		MatchNote = "<local>CD_Templates.OtherFamily|" $ Req $ "|@Fam_" $ Fam $ "</local>" $ " <local>CD_Templates.RunsClassic</local>";
	}
	else if ( !bPracticeMap && !IsTemplatePublished( T.Id ) )
	{
		MatchNote = "<local>CD_Templates.Unpublished|" $ Req $ "</local>" $ " <local>CD_Templates.RunsClassic</local>";
	}
	else if ( !T.bReady )
	{
		MatchNote = "<local>CD_Templates.NotReady|" $ Req $ "</local>" $ " <local>CD_Templates.RunsClassic</local>";
	}
	else if ( T.Id == "custom" && !PickMix( ParseOption( Options, "Mix" ), Mix, MixWhy ) )
	{
		MatchNote = MixWhy $ " <local>CD_Templates.RunsClassic</local>";
	}
	else
	{
		MatchMix = Mix;
		MatchFamily = Fam;
		MatchTemplate = T.Id;
		MatchRuleset = T.Ruleset;
		bMatchRanked = T.bRanked;
	}
	`cdlog( "Match context: family=" $ MatchFamily $ " template=" $ MatchTemplate $ ( MatchMix != "" ? " mix=" $ MatchMix : "" ) $ " ruleset=" $ MatchRuleset
		$ ( MatchNote != "" ? " (" $ MatchNote $ ")" : "" ) );
	if ( MatchNote != "" )
	{
		LogInternal( "CD Evolved: template not used: " $ MatchNote, 'CD' );
	}
}

/* Custom Labs (#74): the mix a match gets, from ?Mix= or the first of CustomMixes. false and the reason when there is none
   the admin allows, or the code does not approve it (an ini edited by hand is checked too) */
function bool PickMix( string Req, out string Mix, out string Why )
{
	local int i;

	Mix = "";
	if ( CustomMixes.Length == 0 )
	{
		Why = "<local>CD_Templates.MixNone</local>";
		return false;
	}
	Mix = class'CD_Templates'.static.CanonMix( Req != "" ? Req : CustomMixes[0] );
	for ( i = 0; i < CustomMixes.Length; i++ )
	{
		if ( class'CD_Templates'.static.CanonMix( CustomMixes[i] ) == Mix )
		{
			Why = class'CD_Templates'.static.MixProblem( Mix );
			return Why == "";
		}
	}
	Why = "<local>CD_Templates.MixNotListed|" $ Repl( Mix, "|", "" ) $ "</local>";
	return false;
}

/* !cdtemplate mix|unmix <a+b> (admin) */
function string SetMix( bool bAdd, string Mix, string Who, optional bool bInGame )
{
	local string Before, After, Why;
	local int i;

	Mix = class'CD_Templates'.static.CanonMix( Repl( Mix, "|", "" ) );
	if ( bAdd )
	{
		Why = class'CD_Templates'.static.MixProblem( Mix );
		if ( Why != "" )
		{
			return Why $ "\n<local>CD_Templates.MixApproved|" $ class'CD_Templates'.static.ApprovedMixes() $ "</local>";
		}
	}
	JoinArray( CustomMixes, Before, "," );
	for ( i = CustomMixes.Length - 1; i >= 0; i-- )
	{
		if ( class'CD_Templates'.static.CanonMix( CustomMixes[i] ) == Mix )
		{
			if ( bAdd )
			{
				return "<local>CD_Templates.MixAdded|" $ Mix $ "</local>";
			}
			CustomMixes.Remove( i, 1 );
		}
	}
	if ( bAdd )
	{
		CustomMixes.AddItem( Mix );
	}
	JoinArray( CustomMixes, After, "," );
	if ( After == Before )
	{
		return "<local>CD_Templates.MixNotListed|" $ Mix $ "</local>";
	}
	RoomStandard.ExtraChanged( "CustomMixes", bInGame );
	LastSettingBy = Who;
	NoteSettingChange( "CustomMixes", Before == "" ? "none" : Before, After == "" ? "none" : After );
	return "<local>CD_Templates." $ ( bAdd ? "MixAdded" : "MixRemoved" ) $ "|" $ Mix $ "</local>"
		$ ( ( bAdd && !IsTemplatePublished( "custom" ) ) ? "\n<local>CD_Templates.Unpublished|custom</local>" : "" );
}

function bool IsTemplatePublished( string Id )
{
	local int i;

	for ( i = 0; i < PublishedTemplates.Length; i++ )
	{
		if ( PublishedTemplates[i] ~= Id )
		{
			return true;
		}
	}
	return false;
}

/* Would a map-vote entry or URL with these options start its template here (no Template= is always fine) */
function bool AcceptsTemplateOptions( string Options )
{
	local CD_Templates.TemplateDef T;
	local string Req, Fam, Mix, Why;
	local int p;

	p = InStr( Locs( Options ), "template=" );
	if ( p == INDEX_NONE )
	{
		return true;
	}
	Req = Mid( Options, p + 9 );
	p = InStr( Req, "?" );
	if ( p != INDEX_NONE )
	{
		Req = Left( Req, p );
	}
	Fam = class'CD_Templates'.static.NormFamily( ServerFamily );
	return Fam != "" && Fam != "classic" && class'CD_Templates'.static.Find( Req, T )
		&& class'CD_Templates'.static.InFamily( T, Fam ) && IsTemplatePublished( T.Id ) && T.bReady
		&& ( T.Id != "custom" || PickMix( ParseOption( "?" $ Options, "Mix" ), Mix, Why ) );
}

/* The template's module, after everything else is set up. Classic: none. */
function StartModule()
{
	local CD_Templates.TemplateDef T;
	local class<CD_Module> MC;

	if ( WorldInfo.NetMode == NM_Client || MatchTemplate == "" || !class'CD_Templates'.static.Find( MatchTemplate, T ) || T.ModuleClass == "" )
	{
		return;
	}
	MC = class<CD_Module>( DynamicLoadObject( T.ModuleClass, class'Class' ) );
	if ( MC != None )
	{
		ActiveModule = Spawn( MC, self );
	}
	if ( ActiveModule != None )
	{
		ActiveModule.Begin( self, MatchTemplate, MatchRuleset );
	}
	else
	{
		LogInternal( "CD Evolved: the module " $ T.ModuleClass $ " of template " $ MatchTemplate $ " could not start", 'CD' );
	}
}

/* #63: each player's auto-trader plan (CD_PlayerController.UpdatePlanEstimate), every 2 seconds of trader time */
function UpdateTeamPlans()
{
	local CD_PlayerController CDPC;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', CDPC )
	{
		if ( CDPC.PlayerReplicationInfo != None && !CDPC.PlayerReplicationInfo.bOnlySpectator )
		{
			CDPC.UpdatePlanEstimate();
		}
	}
}

/* !cdtemplate (#61): this match, this server's family and its templates */
function string TemplateListText()
{
	local array<CD_Templates.TemplateDef> L;
	local string S, Fam, Line;
	local int i;

	S = "<local>CD_Templates.NowTitle</local> " $ MatchLabel();
	if ( MatchNote != "" )
	{
		S $= "\n" $ MatchNote;
	}
	Fam = class'CD_Templates'.static.NormFamily( ServerFamily );
	if ( Fam == "" || Fam == "classic" )
	{
		return S $ "\n<local>CD_Templates.ClassicOnly</local>";
	}
	S $= "\n<local>CD_Templates.ListTitle|@Fam_" $ Fam $ "</local>";
	class'CD_Templates'.static.FamilyTemplates( Fam, L, IsTemplatePublished( "selftest" ) );
	for ( i = 0; i < L.Length; i++ )
	{
		Line = "\n " $ L[i].Id $ "  " $ ( IsTemplatePublished( L[i].Id ) ? "<local>CD_Templates.StPublished</local>" : "<local>CD_Templates.StHidden</local>" )
			$ ( L[i].bReady ? "" : "  <local>CD_Templates.StPlanned</local>" ) $ ( DefaultTemplate ~= L[i].Id ? "  <local>CD_Templates.StDefault</local>" : "" );
		S $= Line;
	}
	if ( CustomMixes.Length > 0 )
	{
		JoinArray( CustomMixes, Line, ", " );
		S $= "\n<local>CD_Templates.MixTitle</local>" $ Line;
	}
	if ( ActiveModule != None && ActiveModule.StatusText() != "" )
	{
		S $= "\n" $ MatchTemplate $ ": " $ ActiveModule.StatusText();
	}
	return S $ "\n<local>CD_Templates.NextMatchNote</local>";
}

/* "Classic / Standard", "Labs / Roguelite v1", ... (the official names are English in every language) */
function string MatchLabel()
{
	local string Mode;

	if ( MatchTemplate != "" )
	{
		return "<local>CD_Templates.Fam_" $ MatchFamily $ "</local> / " $ class'CD_Templates'.static.MatchName( MatchTemplate, MatchMix, MatchRuleset );
	}
	Mode = Locs( DifficultyMode );
	if ( Mode != "adaptive" && Mode != "progressive" )
	{
		Mode = "standard";
	}
	return "<local>CD_Templates.Fam_classic</local> / <local>CD_Templates.Mode_" $ Mode $ "</local>";
}

/* !cdtemplate publish|unpublish|default <id> (admin): for the next match; into the settings history, and KFCDEvolved.ini unless it is for now only (CD_RoomStandard) */
function string SetTemplateState( string Op, string Id, string Who, optional bool bInGame )
{
	local CD_Templates.TemplateDef T;
	local string Before, After;
	local int i;

	Op = Locs( Op );
	Id = Locs( Id );
	if ( Op == "mix" || Op == "unmix" )
	{
		return SetMix( Op == "mix", Id, Who, bInGame );
	}
	if ( Op == "default" && ( Id == "none" || Id == "-" ) )
	{
		Before = DefaultTemplate;
		DefaultTemplate = "";
		RoomStandard.ExtraChanged( "DefaultTemplate", bInGame );
		LastSettingBy = Who;
		NoteSettingChange( "DefaultTemplate", Before == "" ? "none" : Before, "none" );
		return "<local>CD_Templates.DefaultCleared</local>";
	}
	if ( !class'CD_Templates'.static.Find( Id, T ) )
	{
		return "<local>CD_Templates.Unknown|" $ Id $ "</local>";
	}
	JoinArray( PublishedTemplates, Before, "," );
	switch ( Op )
	{
		case "publish":
			if ( !IsTemplatePublished( T.Id ) )
			{
				PublishedTemplates.AddItem( T.Id );
			}
			break;
		case "unpublish":
			for ( i = PublishedTemplates.Length - 1; i >= 0; i-- )
			{
				if ( PublishedTemplates[i] ~= T.Id )
				{
					PublishedTemplates.Remove( i, 1 );
				}
			}
			break;
		case "default":
			Before = DefaultTemplate;
			DefaultTemplate = T.Id;
			RoomStandard.ExtraChanged( "DefaultTemplate", bInGame );
			LastSettingBy = Who;
			NoteSettingChange( "DefaultTemplate", Before == "" ? "none" : Before, T.Id );
			return "<local>CD_Templates.DefaultSet|" $ T.Id $ "</local>" $ ( IsTemplatePublished( T.Id ) ? "" : "\n<local>CD_Templates.Unpublished|" $ T.Id $ "</local>" );
		default:
			return "<local>CD_Templates.Usage</local>";
	}
	JoinArray( PublishedTemplates, After, "," );
	if ( After != Before )
	{
		RoomStandard.ExtraChanged( "PublishedTemplates", bInGame );
		LastSettingBy = Who;
		NoteSettingChange( "PublishedTemplates", Before == "" ? "none" : Before, After == "" ? "none" : After );
	}
	`cdlog( "Templates: " $ Op $ " " $ T.Id $ " by " $ Who $ " (PublishedTemplates=" $ After $ ")" );
	return "<local>CD_Templates." $ ( Op == "publish" ? "PublishedMsg" : "UnpublishedMsg" ) $ "|" $ T.Id $ "</local>"
		$ ( T.bReady ? "" : "\n<local>CD_Templates.NotReady|" $ T.Id $ "</local>" );
}

/* The WebAdmin's template screen: family, published templates, default and Custom Labs mixes at once, for the next match.
   All of it is checked first; false and Why (a TplWhy_ key) with its argument when something is refused, and nothing is saved then. */
function bool SaveTemplates( string Fam, const out array<string> Published, string Def, const out array<string> Mixes, string Who, out string Why, out string WhyArg )
{
	local CD_Templates.TemplateDef T;
	local array<string> NewPub, NewMix;
	local string Before, After, Mix;
	local int i;

	Fam = Locs( Fam );
	Def = Locs( Def );
	WhyArg = Fam;
	Why = "family";
	if ( Fam == "" || class'CD_Templates'.static.NormFamily( Fam ) == "" )
	{
		return false;
	}
	for ( i = 0; i < Published.Length; i++ )
	{
		WhyArg = Published[i];
		Why = "template";
		if ( !class'CD_Templates'.static.Find( Published[i], T ) )
		{
			return false;
		}
		if ( NewPub.Find( T.Id ) == INDEX_NONE )
		{
			NewPub.AddItem( T.Id );
		}
	}
	if ( Def != "" )
	{
		WhyArg = Def;
		Why = "default";
		if ( Fam == "classic" || !class'CD_Templates'.static.Find( Def, T ) || !class'CD_Templates'.static.InFamily( T, Fam ) || !T.bReady || NewPub.Find( Def ) == INDEX_NONE )
		{
			return false;
		}
	}
	for ( i = 0; i < Mixes.Length; i++ )
	{
		Mix = class'CD_Templates'.static.CanonMix( Repl( Mixes[i], "|", "" ) );
		WhyArg = Mix;
		Why = "mix";
		if ( class'CD_Templates'.static.MixProblem( Mix ) != "" )
		{
			return false;
		}
		if ( NewMix.Find( Mix ) == INDEX_NONE )
		{
			NewMix.AddItem( Mix );
		}
	}
	Why = "";
	WhyArg = "";

	LastSettingBy = Who;
	Before = ( ServerFamily == "" ) ? "classic" : ServerFamily;
	if ( !( Before ~= Fam ) )
	{
		ServerFamily = Fam;
		NoteSettingChange( "ServerFamily", Before, Fam );
	}
	JoinArray( PublishedTemplates, Before, "," );
	JoinArray( NewPub, After, "," );
	if ( !( Before ~= After ) )
	{
		PublishedTemplates = NewPub;
		NoteSettingChange( "PublishedTemplates", Before == "" ? "none" : Before, After == "" ? "none" : After );
	}
	if ( !( DefaultTemplate ~= Def ) )
	{
		Before = DefaultTemplate;
		DefaultTemplate = Def;
		NoteSettingChange( "DefaultTemplate", Before == "" ? "none" : Before, Def == "" ? "none" : Def );
	}
	JoinArray( CustomMixes, Before, "," );
	JoinArray( NewMix, After, "," );
	if ( !( Before ~= After ) )
	{
		CustomMixes = NewMix;
		NoteSettingChange( "CustomMixes", Before == "" ? "none" : Before, After == "" ? "none" : After );
	}
	RoomStandard.ExtraChanged( "ServerFamily", false );
	RoomStandard.ExtraChanged( "PublishedTemplates", false );
	RoomStandard.ExtraChanged( "DefaultTemplate", false );
	RoomStandard.ExtraChanged( "CustomMixes", false );
	return true;
}

/* The family / template / ruleset of the match for the clients */
function PublishMatchContext()
{
	if ( CDGRI != None )
	{
		CDGRI.MatchFamily = MatchFamily;
		CDGRI.MatchTemplate = MatchTemplate;
		CDGRI.MatchMix = MatchMix;
		CDGRI.MatchRuleset = MatchRuleset;
		CDGRI.bMatchRanked = bMatchRanked;
	}
}

/* The perks this match offers, in KF2's own replicated list. Set before anybody joins, so that the
   profile's perk is checked against it from the start. */
function InitGameReplicationInfo()
{
	local KFGameReplicationInfo.PerkAvailableData D;

	super.InitGameReplicationInfo();
	D.bPerksAvailableLimited = !OffersEveryPerk();
	D.bCommandoAvailable = OffersPerk( "commando" );
	D.bSupportAvailable = OffersPerk( "support" );
	D.bFieldMedicAvailable = OffersPerk( "fieldmedic" );
	D.bGunslingerAvailable = OffersPerk( "gunslinger" );
	D.bSharpshooterAvailable = OffersPerk( "sharpshooter" );
	D.bSwatAvailable = OffersPerk( "swat" );
	D.bBerserkerAvailable = OffersPerk( "berserker" );
	D.bDemolitionistAvailable = OffersPerk( "demolitionist" );
	D.bFirebugAvailable = OffersPerk( "firebug" );
	D.bSurvivalistAvailable = OffersPerk( "survivalist" );
	KFGameReplicationInfo( GameReplicationInfo ).PerksAvailableData = D;
	`cdlog( "Perks: " $ ( D.bPerksAvailableLimited ? MatchPerks : "all" ) );
}

/* A practice alone has all ten perks, whatever AllowedPerks says */
function bool OffersEveryPerk()
{
	return WorldInfo.NetMode == NM_Standalone && MatchFamily == "training";
}

function bool OffersPerk( string Id )
{
	return OffersEveryPerk() || InStr( "," $ MatchPerks $ ",", "," $ Id $ "," ) != INDEX_NONE;
}

/* Why the match is off its ranking now (CD_Leaderboard.OffReasons) and the MM, for the clients; every 2 seconds */
function UpdateRankInfo()
{
	local string Off;

	if ( CDGRI == None || Leaderboard == None )
	{
		return;
	}
	Off = Leaderboard.OffReasons( Leaderboard.CountRetries() );
	if ( Off != CDGRI.RankOff )
	{
		CDGRI.RankOff = Off;
	}
	// for the difficulty guide of the welcome screen
	CDGRI.MMNow = EffectiveMM();
	if ( ChatCommander != None )
	{
		CDGRI.MMAuthLevel = ChatCommander.WriteLevel( "!cdmm" );
	}
	CDGRI.bStandardWhenEmpty = RoomStandard.IsOn();
	PublishShownSettings();
}

function InitConfig()
{
	bFreshIni = INIVer == 0;
	if(INIVer < 3)
	{
		MaxUpgrade = 1;
		INIVer = 3;
	}
	if(INIVer < 4)
	{
		bWriteMatchStatsJSON = true;
		INIVer = 4;
	}
	// a dedicated server saves the class defaults (CD_RoomStandard.Save)
	default.MaxUpgrade = MaxUpgrade;
	default.bWriteMatchStatsJSON = bWriteMatchStatsJSON;
	default.INIVer = INIVer;
}

function DisableLogging()
{
	WorldInfo.ConsoleCommand("SUPPRESS Log");
	WorldInfo.ConsoleCommand("SUPPRESS ScriptLog");
    WorldInfo.ConsoleCommand("SUPPRESS DevNet");
    WorldInfo.ConsoleCommand("SUPPRESS DevOnline");
}

private function SortAllSettingsByName(){ AllSettings.sort(SettingNameComparator); }

private function int SettingNameComparator( CD_Setting a, CD_Setting b )
{
	local string an, bn;

	an = a.GetOptionName();
	bn = b.GetOptionName();

	if ( an < bn )
	{
		return 1;
	}
	else if ( an > bn )
	{
		return -1;
	}
	return 0;
}

function SetupBasicSettings()
{
	AlbinoAlphasSetting = new(self) class'CD_BasicSetting_AlbinoAlphas';
	RegisterBasicSetting( AlbinoAlphasSetting );

	AlbinoCrawlersSetting = new(self) class'CD_BasicSetting_AlbinoCrawlers';
	RegisterBasicSetting( AlbinoCrawlersSetting );

	AlbinoGorefastsSetting = new(self) class'CD_BasicSetting_AlbinoGorefasts';
	RegisterBasicSetting( AlbinoGorefastsSetting );

	AutoPauseSetting = new(self) class'CD_BasicSetting_AutoPause';
	RegisterBasicSetting( AutoPauseSetting );
	
	BossSetting = new(self) class'CD_BasicSetting_Boss';
	RegisterBasicSetting( BossSetting );

	BossDifficultySetting = new(self) class'CD_BasicSetting_BossDifficulty';
	RegisterBasicSetting( BossDifficultySetting );

	CountHeadshotsPerPelletSetting = new(self) class'CD_BasicSetting_CountHeadshotsPerPellet';
	RegisterBasicSetting( CountHeadshotsPerPelletSetting );

	DisableBossSetting = new(self) class'CD_BasicSetting_DisableBoss';
	RegisterBasicSetting( DisableBossSetting );

	DisableBossMinionsSetting = new(self) class'CD_BasicSetting_DisableBossMinions';
	RegisterBasicSetting( DisableBossMinionsSetting );

	DisableRobotsSetting = new(self) class'CD_BasicSetting_DisableRobots';
	RegisterBasicSetting( DisableRobotsSetting );

	DisableSpawnersSetting = new(self) class'CD_BasicSetting_DisableSpawners';
	RegisterBasicSetting( DisableSpawnersSetting );

	EnableReadySystemSetting = new(self) class'CD_BasicSetting_EnableReadySystem';
	RegisterBasicSetting( EnableReadySystemSetting );

	FleshpoundRageSpawnsSetting = new(self) class'CD_BasicSetting_FleshpoundRageSpawns';
	RegisterBasicSetting( FleshpoundRageSpawnsSetting );

	StartingWeaponTierSetting = new(self) class'CD_BasicSetting_StartingWeaponTier';
	RegisterBasicSetting( StartingWeaponTierSetting );

	StartwithFullAmmoSetting = new(self) class'CD_BasicSetting_StartwithFullAmmo';
	RegisterBasicSetting( StartwithFullAmmoSetting );

	StartwithFullArmorSetting = new(self) class'CD_BasicSetting_StartwithFullArmor';
	RegisterBasicSetting( StartwithFullArmorSetting );

	StartwithFullGrenadeSetting = new(self) class'CD_BasicSetting_StartwithFullGrenade';
	RegisterBasicSetting( StartwithFullGrenadeSetting );
	
	SpawnCycleSetting = new(self) class'CD_BasicSetting_SpawnCycle';
	RegisterBasicSetting( SpawnCycleSetting );

	TraderTimeSetting = new(self) class'CD_BasicSetting_TraderTime';
	RegisterBasicSetting( TraderTimeSetting );

	ZedsTeleportCloserSetting = new(self) class'CD_BasicSetting_ZedsTeleportCloser';
	RegisterBasicSetting( ZedsTeleportCloserSetting );

	ZTSpawnModeSetting = new(self) class'CD_BasicSetting_ZTSpawnMode';
	RegisterBasicSetting( ZTSpawnModeSetting );

	ShareStatsSetting = new(self) class'CD_BasicSetting_ShareStats';
	RegisterBasicSetting( ShareStatsSetting );

	MatchEndResultsSetting = new(self) class'CD_BasicSetting_MatchEndResults';
	RegisterBasicSetting( MatchEndResultsSetting );

	StandardWhenEmptySetting = new(self) class'CD_BasicSetting_StandardWhenEmpty';
	RegisterBasicSetting( StandardWhenEmptySetting );

	RejoinRestoreSetting = new(self) class'CD_BasicSetting_RejoinRestore';
	RegisterBasicSetting( RejoinRestoreSetting );

	RejoinHoldMinutesSetting = new(self) class'CD_BasicSetting_RejoinHoldMinutes';
	RegisterBasicSetting( RejoinHoldMinutesSetting );

	DisabledFeaturesSetting = new(self) class'CD_BasicSetting_DisabledFeatures';
	RegisterBasicSetting( DisabledFeaturesSetting );

	AllowedPerksSetting = new(self) class'CD_BasicSetting_AllowedPerks';
	RegisterBasicSetting( AllowedPerksSetting );

	NoZedTimeSetting = new(self) class'CD_BasicSetting_NoZedTime';
	RegisterBasicSetting( NoZedTimeSetting );

	HeadshotOnlySetting = new(self) class'CD_BasicSetting_HeadshotOnly';
	RegisterBasicSetting( HeadshotOnlySetting );

	ZedSpeedSetting = new(self) class'CD_BasicSetting_ZedSpeed';
	RegisterBasicSetting( ZedSpeedSetting );

	ZedDamageSetting = new(self) class'CD_BasicSetting_ZedDamage';
	RegisterBasicSetting( ZedDamageSetting );

	BossCountSetting = new(self) class'CD_BasicSetting_BossCount';
	RegisterBasicSetting( BossCountSetting );

	LoopWavesSetting = new(self) class'CD_BasicSetting_LoopWaves';
	RegisterBasicSetting( LoopWavesSetting );

	ExcludedVolumesSetting = new(self) class'CD_BasicSetting_ExcludedVolumes';
	RegisterBasicSetting( ExcludedVolumesSetting );

	VolumeWeightsSetting = new(self) class'CD_BasicSetting_VolumeWeights';
	RegisterBasicSetting( VolumeWeightsSetting );

	ZedReplaceSetting = new(self) class'CD_BasicSetting_ZedReplace';
	RegisterBasicSetting( ZedReplaceSetting );

	SpecialWaveSetting = new(self) class'CD_BasicSetting_SpecialWave';
	RegisterBasicSetting( SpecialWaveSetting );

	FakesModeSetting = new(self) class'CD_BasicSetting_FakesMode';
	RegisterBasicSetting( FakesModeSetting );

	// dynamic difficulty (#39)
	DifficultyModeSetting = new(self) class'CD_BasicSetting_DifficultyMode';
	RegisterBasicSetting( DifficultyModeSetting );
	CycleSourceSetting = new(self) class'CD_BasicSetting_CycleSource';
	RegisterBasicSetting( CycleSourceSetting );
	StartDifficultySetting = new(self) class'CD_BasicSetting_StartDifficulty';
	RegisterBasicSetting( StartDifficultySetting );
	DifficultySeedSetting = new(self) class'CD_BasicSetting_DifficultySeed';
	RegisterBasicSetting( DifficultySeedSetting );
	ProgressiveEndlessSetting = new(self) class'CD_BasicSetting_ProgressiveEndless';
	RegisterBasicSetting( ProgressiveEndlessSetting );
}

function SetupDynamicSettings()
{
	BossHPFakesSetting = new(self) class'CD_DynamicSetting_BossHPFakes';
	BossHPFakesSetting.IniDefsArray = BossHPFakesDefs;
	RegisterDynamicSetting( BossHPFakesSetting );

	CohortSizeSetting = new(self) class'CD_DynamicSetting_CohortSize';
	CohortSizeSetting.IniDefsArray = CohortSizeDefs;
	RegisterDynamicSetting( CohortSizeSetting );

	WaveSizeFakesSetting = new(self) class'CD_DynamicSetting_WaveSizeFakes';
	WaveSizeFakesSetting.IniDefsArray = WaveSizeFakesDefs;
	RegisterDynamicSetting( WaveSizeFakesSetting );

	MaxMonstersSetting = new(self) class'CD_DynamicSetting_MaxMonsters';
	MaxMonstersSetting.IniDefsArray = MaxMonstersDefs;
	RegisterDynamicSetting( MaxMonstersSetting );

	SpawnModSetting = new(self) class'CD_DynamicSetting_SpawnMod';
	SpawnModSetting.IniDefsArray = SpawnModDefs;
	RegisterDynamicSetting( SpawnModSetting );

	SpawnPollSetting = new(self) class'CD_DynamicSetting_SpawnPoll';
	SpawnPollSetting.IniDefsArray = SpawnPollDefs;
	RegisterDynamicSetting( SpawnPollSetting );

	ScrakeHPFakesSetting = new(self) class'CD_DynamicSetting_ScrakeHPFakes';
	ScrakeHPFakesSetting.IniDefsArray = ScrakeHPFakesDefs;
	RegisterDynamicSetting( ScrakeHPFakesSetting );

	FleshpoundHPFakesSetting = new(self) class'CD_DynamicSetting_FleshpoundHPFakes';
	FleshpoundHPFakesSetting.IniDefsArray = FleshpoundHPFakesDefs;
	RegisterDynamicSetting( FleshpoundHPFakesSetting );

	QuarterPoundHPFakesSetting = new(self) class'CD_DynamicSetting_QuarterPoundHPFakes';
	QuarterPoundHPFakesSetting.IniDefsArray = QuarterPoundHPFakesDefs;
	RegisterDynamicSetting( QuarterPoundHPFakesSetting );
	
	TrashHPFakesSetting = new(self) class'CD_DynamicSetting_TrashHPFakes';
	TrashHPFakesSetting.IniDefsArray = TrashHPFakesDefs;
	RegisterDynamicSetting( TrashHPFakesSetting );

	ZTSpawnSlowdownSetting = new(self) class'CD_DynamicSetting_ZTSpawnSlowdown';
	ZTSpawnSlowdownSetting.IniDefsArray = ZTSpawnSlowdownDefs;
	RegisterDynamicSetting( ZTSpawnSlowdownSetting );
}

private function RegisterBasicSetting( const out CD_BasicSetting BasicSetting )
{
	BasicSettings.AddItem( BasicSetting );
	AllSettings.AddItem( BasicSetting );
}

private function RegisterDynamicSetting( const out CD_DynamicSetting DynamicSetting )
{
	DynamicSettings.AddItem( DynamicSetting );
	AllSettings.AddItem( DynamicSetting );
}

private function ParseCDGameOptions( const out string Options )
{
	local int i;

	for ( i = 0; i < AllSettings.Length; i++ )
	{
		AllSettings[i].InitFromOptions( Options );
	}
}

function SetupGRI()
{
	CDGRI = CD_GameReplicationInfo(MyKFGRI);
	if(CDGRI == none)
		SetTimer(1.f, false, 'SetupGRI');

	else
	{
		CDGRI.bShareStats = bShareStats;
		CDGRI.MatchEndResults = class'CD_BasicSetting_MatchEndResults'.static.ModeOf( MatchEndResults );
		CDGRI.FeatureOffMask = FeatureMask();
		CDGRI.MaxUpgrade = MaxUpgrade;
		CDGRI.bEnableSolePerksSystem = bSolePerksSystem;
		PublishMatchContext();
	}
}

/* ==============================================================================================================================
 *	Overridden functions and related ones
 * ============================================================================================================================== */

function bool CheckRelevance(Actor Other)
{
	local KFDroppedPickup Weap;
	local CD_DroppedPickup CDDP;
	local KFAIController KFAIC;
	local KFWeapon KFW;
	local bool SuperRelevant;

	KFW = KFWeapon(Other);

	if(KFW != None && KFW.DroppedPickupClass != class'CD_DroppedPickup')
	{
		KFW.DroppedPickupClass = class'CD_DroppedPickup';
	}

	CDDP = CD_DroppedPickup(Other);
	
	if (CDDP != None)
	{
		CDDP.PickupTracker = PickupTracker;
		CDDP.SetTimer(1.f, false, 'RefreshGlowState');
	}

	SuperRelevant = super.CheckRelevance(Other);

	if ( !SuperRelevant )
	{
		// Early return if this is going to be destroyed anyway
		return SuperRelevant;
	}

	Weap = KFDroppedPickup(Other);

	if ( None != Weap )
	{
		Weap.Lifespan = MaxInt;
		//OverrideWeaponLifespan(Weap);
		// nothing else to do on weapons, can return early
		return SuperRelevant;
	}

	KFAIC = KFAIController(Other);

	if ( None != KFAIC )
	{
		KFAIC.bCanTeleportCloser = ZedsTeleportCloserBool;
		`cdlog("Set bCanTeleportCloser="$ ZedsTeleportCloserBool $" on "$ KFAIC, bLogControlledDifficulty);
	}

	return SuperRelevant;
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function SetGameSpeed( Float T )
{
	GameSpeed = FMax(T, 0.00001);
	WorldInfo.TimeDilation = GameSpeed;
	SetTimer(WorldInfo.TimeDilation, true);
	if ( ZTSpawnModeEnum == ZTSM_CLOCKWORK )
	{
		// Tweak the dilation (but do not reset)
		TuneSpawnManagerTimer();
	}
	else
	{
		// Restart the timer (but do not tweak the dilation)
		SetSpawnManagerTimer();
	}
}

function SetSpawnManagerTimer( const optional bool ForceReset = true )
{
	if ( ForceReset || !IsTimerActive('SpawnManagerWakeup') )
	{
		// Timer does not exist, set it
		`cdlog("Setting independent SpawnManagerWakeup timer (" $ SpawnPollFloat * SpawnPace $")", bLogControlledDifficulty);
		SetTimer(SpawnPollFloat * SpawnPace, true, 'SpawnManagerWakeup');
	}
}

/* A template's factor on the spawn interval (Labs Director). The SpawnPoll and SpawnMod settings stay as they are */
function SetSpawnPace( float NewPace )
{
	NewPace = FClamp( NewPace, 0.8f, 1.3f );
	if ( NewPace == SpawnPace )
	{
		return;
	}
	SpawnPace = NewPace;
	if ( IsTimerActive('SpawnManagerWakeup') )
	{
		SetSpawnManagerTimer();
		if ( ZTSpawnModeEnum == ZTSM_CLOCKWORK )
		{
			TuneSpawnManagerTimer();
		}
	}
}

function TuneSpawnManagerTimer()
{
	local float LocalDilation;
	local float SlowDivisor;

	LocalDilation = 1.f / WorldInfo.TimeDilation;
	if ( ZedTimeRemaining > 0.f && ZTSpawnSlowdownFloat > 1.f )
	{
		if ( ZedTimeRemaining < ZedTimeBlendOutTime )
		{
			// if zed time is running out, interpolate between [1.0, ZTSS] using the same lerp-alpha-factor that TickZedTime uses
			// When zed time first starts to fade, we will use a divisor slightly less than ZTSS
			// When zed time is on the last tick before it is completely over, we will use a divisor slightly more than 1.0
			// IOW, the divisor decreases towards one as zed time fades out
			// See TickZedTime in KFGameInfo for background
			SlowDivisor = Lerp(1.0, ZTSpawnSlowdownFloat, ZedTimeRemaining / ZedTimeBlendOutTime);
		}
		else
		{
			// if zed time is going strong, just use ZTSS
			SlowDivisor = ZTSpawnSlowdownFloat;
		}

		LocalDilation = LocalDilation / SlowDivisor;

		`cdlog("SpawnManagerWakeup's slowed clockwork timedilation: " $ LocalDilation $ " (ZTSS=" $ SlowDivisor $ ")", bLogControlledDifficulty);
	}
	else
	{
		`cdlog("SpawnManagerWakeup's realtime clockwork timedilation: " $ LocalDilation, bLogControlledDifficulty);
	}

	ModifyTimerTimeDilation('SpawnManagerWakeup', LocalDilation);
}

/*
 * We override this function to keep it from calling SpawnManager.Update().  CD
 * does that separately through the SpawnManagerWakeup() function.  This
 * separation supports the SpawnPoll setting.
 */
/* --------------------------------------------------------------------------------------------------------------------------------- */

event Timer()
{
	super(KFGameInfo).Timer();

	if ( GameConductor != none )
	{
		GameConductor.TimerUpdate();
	}
}

private function SpawnManagerWakeup()
{
	if ( SpawnManager != none )
	{
		SpawnManager.Update();
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

event PreLogin(string Options, string Address, const UniqueNetId UniqueId, bool bSupportsAuth, out string ErrorMessage)
{
	local bool bSpectator;
	local bool bPerfTesting;

	// Check for an arbitrated match in progress and kick if needed
	if (WorldInfo.NetMode != NM_Standalone && bUsingArbitration && bHasArbitratedHandshakeBegun)
	{
		ErrorMessage = PathName(WorldInfo.Game.GameMessageClass) $ ".ArbitrationMessage";
		return;
	}

	// If this player is banned, reject him
	if (AccessControl != none && AccessControl.IsIDBanned(UniqueId))
	{
		`log(Address@"is banned, rejecting...");
		ErrorMessage = "<Strings:KFGame.KFLocalMessage.BannedFromServerString>";
		return;
	}
	
	bPerfTesting = ( ParseOption( Options, "AutomatedPerfTesting" ) ~= "1" );
	bSpectator = bPerfTesting || ( ParseOption( Options, "SpectatorOnly" ) ~= "1" ) || ( ParseOption( Options, "CauseEvent" ) ~= "FlyThrough" );

	// Rejoin slot hold and join queue (#40): Login turns a queued player into a spectator.
	if ( !bSpectator && RejoinRestorer != None && WorldInfo.NetMode != NM_Standalone )
	{
		switch ( RejoinRestorer.CheckJoin( class'OnlineSubsystem'.static.UniqueNetIdToString(UniqueId),
			ParseOption( Options, "Name" ), NumSpectators < MaxSpectators ) )
		{
			case 1:
				bSpectator = true;
				break;
			case 2:
				ErrorMessage = RejoinRestorer.RefusalText();
				return;
		}
	}
	
	if (AccessControl != None)
	{
		AccessControl.PreLogin(Options, Address, UniqueId, bSupportsAuth, ErrorMessage, bSpectator);
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function GenericPlayerInitialization(Controller C)
{
	local CD_PlayerController CDPC;

	CDPC = CD_PlayerController(C);
	TraderHelper.CheckTraderList();

	if ( HealthLog != None && C != None && C.PlayerReplicationInfo != None )
	{
		HealthLog.Note( "Login: " $ C.PlayerReplicationInfo.PlayerName );
	}

	super.GenericPlayerInitialization(C);

	if( CDPC != none )
	{
		CDPC.SetTimer(3.f, false, 'DelayedInitialization');

		if(IsStrangeSetting())
			CDPC.SetTimer(4.f, false, 'NotifyUniqueSettings');
	}

	SetTimer(2.f, false, 'RefleshWebInfo');
}

function bool IsStrangeSetting()
{
	return (AlbinoAlphasBool		!= DefaultCDSettings.AlbinoAlphas ||
			AlbinoCrawlersBool		!= DefaultCDSettings.AlbinoCrawlers ||
			AlbinoGorefastsBool		!= DefaultCDSettings.AlbinoGorefasts ||
			bDisableRobots			!= DefaultCDSettings.DisableRobots ||
			bDisableSpawners		!= DefaultCDSettings.DisableSpawners ||
			FleshpoundRageSpawnsBool!= DefaultCDSettings.FPRageSpawns ||
			StartingWeaponTierInt	!= DefaultCDSettings.StartingWeapTier ||
			bStartwithFullAmmo		!= DefaultCDSettings.StartwithFullAmmo ||
			bStartwithFullArmor		!= DefaultCDSettings.StartwithFullArmor ||
			bStartwithFullGrenade	!= DefaultCDSettings.StartwithFullGrenade ||
			FleshpoundHPFakesInt	!= DefaultCDSettings.HPFakes ||
			ScrakeHPFakesInt		!= DefaultCDSettings.HPFakes ||
			QuarterpoundHPFakesInt	!= DefaultCDSettings.HPFakes ||
			TrashHPFakesInt			!= DefaultCDSettings.HPFakes ||
			ZedsTeleportCloserBool	!= DefaultCDSettings.ZedsTeleportCloser);
}

// Perk, skill, weapon, auth level
function SynchSettings(CD_PlayerController CDPC)
{
	local int i, AuthLevel;

	CDPC.ResetSettings();
	AuthLevel = AuthorityHandler.GetAuthorityLevel(CDPC);
	CDPC.ReceiveAuthority(AuthLevel);
	CDPC.GetCDPRI().AuthorityLevel = AuthLevel;
	CDPC.ReceiveLevelRestriction(AuthorityHandler.bRequireLv25);
	CDPC.ReceiveAntiOvercap(AuthorityHandler.bAntiOvercap);

	for(i=0; i<AuthorityHandler.PerkRestrictions.length; i++)
		CDPC.ReceivePerkRestrictions(AuthorityHandler.PerkRestrictions[i]);

	for(i=0; i<AuthorityHandler.SkillRestrictions.length; i++)
		CDPC.ReceiveSkillRestrictions(AuthorityHandler.SkillRestrictions[i]);

	for(i=0; i<AuthorityHandler.WeaponRestrictions.length; i++)
		CDPC.ReceiveWeaponRestrictions(AuthorityHandler.WeaponRestrictions[i]);

	CDPC.SynchFinished();

	//ReceiveCycle(CD_PlayerReplicationInfo(CDPC.PlayerReplicationInfo));
}

/* The address a client reached this server by; the server does not know its own public one. It only goes into
   the match record. Any client can call this, so the first plausible answer stays; a public one replaces a local one. */
function SynchServerIP(string IP){
	if ( IsAddress( IP ) && ( ServerIP == "" || ( IsLocalAddress( ServerIP ) && !IsLocalAddress( IP ) ) ) )
	{
		ServerIP = IP;
	}
}

/* Host or IP and port: letters, digits, dots, hyphens and a colon */
static function bool IsAddress( string S )
{
	local int i;

	if ( S == "" || Len( S ) > 80 )
	{
		return false;
	}
	for ( i = 0; i < Len( S ); i++ )
	{
		if ( InStr( "abcdefghijklmnopqrstuvwxyz0123456789.-:", Locs( Mid( S, i, 1 ) ) ) == INDEX_NONE )
		{
			return false;
		}
	}
	return true;
}

static function bool IsLocalAddress( string S )
{
	local int Second;

	if ( Left( S, 4 ) == "172." )
	{
		Second = int( Mid( S, 4 ) );
		return Second >= 16 && Second <= 31;
	}
	return Left( S, 1 ) == ":" || Left( S, 3 ) == "10." || Left( S, 4 ) == "127." || Left( S, 8 ) == "192.168." || Left( S, 9 ) ~= "localhost";
}

function ResynchSettings()
{
	local CD_PlayerController CDPC;

    foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
    {
    	SynchSettings(CDPC);
    }
}

function SendAuthList(CD_PlayerController CDPC)
{
	local int i;

	for(i=0; i<AuthorityHandler.AuthorityInfo.length; i++)
	{
		CDPC.ReceiveAuthList(AuthorityHandler.AuthorityInfo[i]);
	}
	CDPC.CompleteAuthList();
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

/* Rejoin slot hold (#40, CD_RejoinRestore): a slot kept for a player who
   dropped counts as taken, except for that player, and the join queue goes
   first.  Login asks again without the ID, hence LoginId. */
function bool AtCapacity(bool bSpectator, optional const UniqueNetId PlayerID)
{
	local UniqueNetId NoId;
	local string Id;
	local int Held;

	if ( !bSpectator && RejoinRestorer != None && WorldInfo.NetMode != NM_Standalone && MaxPlayers > 0 )
	{
		Id = ( PlayerID != NoId ) ? class'OnlineSubsystem'.static.UniqueNetIdToString(PlayerID) : LoginId;
		Held = RejoinRestorer.TakenFor( Id );
		if ( Held > 0 && GetNumPlayers() + Held >= MaxPlayers )
		{
			if ( HealthLog != None )
			{
				HealthLog.Note( "At capacity: " $ Held $ " slot(s) held or queued" );
			}
			return true;
		}
	}
	return super.AtCapacity(bSpectator, PlayerID);
}

/* The server browser shows the held slots as taken: the maximum it shows is
   lowered by them (on PC, Steam counts the players itself). */
function UpdateGameSettings()
{
	local KFOnlineGameSettings KFGameSettings;
	local name SessionName;
	local int Held;

	super.UpdateGameSettings();

	if ( RejoinRestorer == None || WorldInfo.NetMode != NM_DedicatedServer || GameInterface == None
		|| (PlayfabInter != None && PlayfabInter.GetGameSettings() != None) )
	{
		return;
	}
	Held = RejoinRestorer.HeldSlots();
	if ( Held <= 0 )
	{
		return;
	}
	SessionName = PlayerReplicationInfoClass.default.SessionName;
	KFGameSettings = KFOnlineGameSettings( GameInterface.GetGameSettings(SessionName) );
	if ( KFGameSettings == None )
	{
		return;
	}
	KFGameSettings.NumPublicConnections = Max( 1, KFGameSettings.NumPublicConnections - Held );
	GameInterface.UpdateOnlineGame( SessionName, KFGameSettings, true );
}

/* A player PreLogin put in the join queue comes in as a spectator. */
event PlayerController Login(string Portal, string Options, const UniqueNetID UniqueID, out string ErrorMessage)
{
	local PlayerController PC;

	LoginId = class'OnlineSubsystem'.static.UniqueNetIdToString(UniqueID);
	if ( RejoinRestorer != None && RejoinRestorer.IsQueued(LoginId) )
	{
		Options = Repl( Options, "?SpectatorOnly=0", "" ) $ "?SpectatorOnly=1";
	}
	PC = super.Login(Portal, Options, UniqueID, ErrorMessage);
	LoginId = "";
	return PC;
}

/* Turns a spectator into a player, as !cdswitchrole does; used by the join queue. */
function bool MakeSpectatorPlayer(CD_PlayerController CDPC)
{
	if ( CDPC == None || CDPC.PlayerReplicationInfo == None || !CDPC.PlayerReplicationInfo.bOnlySpectator )
	{
		return false;
	}
	CDPC.PlayerReplicationInfo.bOnlySpectator = false;
	CDPC.PlayerReplicationInfo.bIsSpectator = false;
	CDPC.PlayerReplicationInfo.bOutOfLives = false;
	CDPC.PlayerReplicationInfo.bReadyToPlay = CDGRI.bMatchHasBegun;
	CDPC.GotoState('PlayerWaiting');
	CDPC.ServerRestartPlayer();
	CDPC.ServerChangeTeam(0);
	++ NumPlayers;
	-- NumSpectators;
	CDPC.UpdateSpectateURL(false);
	return true;
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

event PostLogin( PlayerController NewPlayer )
{
	super.PostLogin(NewPlayer);

	if ( ChatLog != None && NewPlayer != None && NewPlayer.PlayerReplicationInfo != None && !NewPlayer.PlayerReplicationInfo.bBot )
	{
		ChatLog.Add("J", class'CD_ChatLog'.static.IdOf(NewPlayer.PlayerReplicationInfo), NewPlayer.PlayerReplicationInfo.PlayerName, "");
	}
	if ( RejoinRestorer != None )
	{
		RejoinRestorer.PlayerJoined(NewPlayer);
		if ( CD_PlayerController(NewPlayer) != None )
		{
			RejoinRestorer.QueuedLoggedIn( CD_PlayerController(NewPlayer) );
		}
	}
	if ( ChatTranslator != None && ChatTranslator.IsActive() && CD_PlayerController(NewPlayer) != None )
	{
		CD_PlayerController(NewPlayer).ClientReportChatLang(ChatTranslator.ServiceName());
	}
	if ( MatchNote != "" && CD_PlayerController(NewPlayer) != None )
	{
		CD_PlayerController(NewPlayer).LocalizedClientMessage( MatchNote, 'CDEcho' );
	}
	if ( ActiveModule != None )
	{
		ActiveModule.PlayerJoined( NewPlayer );
	}
}

function Logout( Controller Exiting )
{
	if ( ChatLog != None && PlayerController(Exiting) != None && Exiting.PlayerReplicationInfo != None && !Exiting.PlayerReplicationInfo.bBot )
	{
		ChatLog.Add("Q", class'CD_ChatLog'.static.IdOf(Exiting.PlayerReplicationInfo), Exiting.PlayerReplicationInfo.PlayerName, "");
	}
	if ( HealthLog != None && Exiting != None && Exiting.PlayerReplicationInfo != None )
	{
		HealthLog.Note( "Logout: " $ Exiting.PlayerReplicationInfo.PlayerName );
	}
	if ( DetailStats != None )
	{
		DetailStats.PlayerLeft(Exiting);
	}
	if ( RejoinRestorer != None )
	{
		RejoinRestorer.SavePlayer(Exiting);
		RejoinRestorer.PlayerLeft(Exiting);
	}
	if ( ActiveModule != None )
	{
		ActiveModule.PlayerLeft( Exiting );
	}
	if(PlayerController(Exiting) != none)
	{
		CD_GameReplicationInfo(MyKFGRI).LogoutCheck(PlayerController(Exiting));
		PickupTracker.LogoutCheck(PlayerController(Exiting).PlayerReplicationInfo);
	}

	super.Logout(Exiting);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function BroadcastDeathMessage(Controller Killer, Controller Other, class<DamageType> damageType)
{
	local class killerPawnClass;

	if ( (Killer == Other) || (Killer == None) )
	{
		// suicide
		BroadcastLocalized(self, class'KFLocalMessage_Game', KMT_Suicide, None, Other.PlayerReplicationInfo);
	}
	else
	{
		if ( Killer.IsA('KFAIController') )
		{
			if ( Killer.Pawn != none )
			{
				killerPawnClass = class'CD_ZedNameUtils'.static.CheckPawnClassRemap( Killer.Pawn.Class, "CD_Survival.BroadcastDeathMessage", bLogControlledDifficulty );
			}
			else
			{
				killerPawnClass = class'KFPawn_Human';
			}
			BroadcastLocalized(self, class'KFLocalMessage_Game', KMT_Killed, none, Other.PlayerReplicationInfo, killerPawnClass );
		}
		else
		{
			BroadcastLocalized(self, class'KFLocalMessage_PlayerKills', KMT_PlayerKillPlayer, Killer.PlayerReplicationInfo, Other.PlayerReplicationInfo);
		}
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function InitGameConductor()
{
	super.InitGameConductor();

	`cdlog("WaveSizeFakes in InitGameConductor(): "$ WaveSizeFakes, bLogControlledDifficulty);

	if ( GameConductor.isA( 'CD_DummyGameConductor' ) )
	{
		`cdlog("Checked that GameConductor "$GameConductor$" is an instance of CD_DummyGameConductor (OK)", bLogControlledDifficulty);
	}
	else
	{
		GameInfo_CDCP.Print("WARNING: GameConductor "$GameConductor$" appears to be misconfigured! CD might not work correctly.");
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function CreateDifficultyInfo(string Options)
{
	super.CreateDifficultyInfo(Options);

	// the preceding call should have initialized DifficultyInfo
	CDDI = CD_DifficultyInfo(DifficultyInfo);

	// log that we're done with the DI (note that CD_DifficultyInfo logs param values in its setters)
	`cdlog("CD_DifficultyInfo ready: " $ CDDI, bLogControlledDifficulty);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function ModifyAIDoshValueForPlayerCount( out float ModifiedValue )
{
	local float DoshMod;
	local int LocalNumPlayers;
	local float LocalMaxAIMod;

	LocalNumPlayers = GetNumPlayers();
	// Only pass actual players to GetPlayerNumMaxAIModifier -- it adds fakes internally
	LocalMaxAIMod = DifficultyInfo.GetPlayerNumMaxAIModifier(LocalNumPlayers);

	DoshMod = GetEffectivePlayerCount( LocalNumPlayers ) / LocalMaxAIMod;

	ModifiedValue *= DoshMod;
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function InitSpawnManager()
{
	super.InitSpawnManager();

	if ( SpawnManager.IsA( 'CD_SpawnManager' ) )
	{
		`cdlog("Checked that SpawnManager "$SpawnManager$" is an instance of CD_SpawnManager (OK)", bLogControlledDifficulty);
	}
	else
	{
		GameInfo_CDCP.Print("WARNING: SpawnManager "$SpawnManager$" appears to be misconfigured! CD might not work correctly.");
	}
	ApplyStageCount();
}

/* Boss Rush (#67): the stages of the template's module, 0 when the waves are as usual */
function int StageCount()
{
	return ActiveModule != None ? ActiveModule.StageCount() : 0;
}

/* A match of boss stages has as many waves as stages, whatever the game length */
function ApplyStageCount()
{
	if ( StageCount() > 0 )
	{
		WaveMax = StageCount();
		if ( MyKFGRI != None )
		{
			MyKFGRI.WaveMax = WaveMax;
		}
	}
}

/* What a record is filed under: the cycle, or the template when it does not use one */
function string RecordCycle()
{
	return StageCount() > 0 ? MatchTemplate : SpawnCycle;
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function SetMonsterDefaults( KFPawn_Monster P )
{
	local float HealthMod;
	local float HeadHealthMod;
	local float TotalSpeedMod, StartingSpeedMod;
	local float DamageMod;
	local int LivingPlayerCount;
	local int i;

	// crash fix (#24): what CD's own zed classes did, on the game's classes
	if ( CD_SpawnManager(SpawnManager) != None )
	{
		CD_SpawnManager(SpawnManager).ApplyPendingRage( P );
	}
	if ( bDisableBossMinions && KFPawn_ZedBloatKing(P) != None )
	{
		// SpawnPoopMonster waits while this timer runs, so no minion ever comes out
		P.SetTimer( 1000000.f, false, 'AllowNextPoopMonster' );
	}

	LivingPlayerCount = GetLivingPlayerCount();

	DamageMod = 1.0;
	HealthMod = 1.0;
	HeadHealthMod = 1.0;

	// Scale health and damage by game conductor values for versus zeds
	if( P.bVersusZed )
	{
		DifficultyInfo.GetVersusHealthModifier(P, LivingPlayerCount, HealthMod, HeadHealthMod);

		HealthMod *= GameConductor.CurrentVersusZedHealthMod;
		HeadHealthMod *= GameConductor.CurrentVersusZedHealthMod;

		// scale damage
		P.DifficultyDamageMod = DamageMod * GameConductor.CurrentVersusZedDamageMod;

		StartingSpeedMod = 1.f;
		TotalSpeedMod = 1.f;
	}
	else if( P.IsABoss() )
	{
		DifficultyInfo.GetAIHealthModifier(P, BossDifficultyInt, LivingPlayerCount, HealthMod, HeadHealthMod);
		DamageMod = DifficultyInfo.GetAIDamageModifier(P, BossDifficultyInt, bOnePlayerAtStart);

		// scale damage
		P.DifficultyDamageMod = DamageMod;

		StartingSpeedMod = DifficultyInfo.GetAISpeedMod(P, 0);
		TotalSpeedMod = GameConductor.CurrentAIMovementSpeedMod * StartingSpeedMod;
	}
	else
	{
		DifficultyInfo.GetAIHealthModifier(P, GameDifficulty, LivingPlayerCount, HealthMod, HeadHealthMod);
		DamageMod = DifficultyInfo.GetAIDamageModifier(P, GameDifficulty, bOnePlayerAtStart);

		// scale damage
		P.DifficultyDamageMod = DamageMod;

		StartingSpeedMod = DifficultyInfo.GetAISpeedMod(P, GameDifficulty);
		TotalSpeedMod = GameConductor.CurrentAIMovementSpeedMod * StartingSpeedMod;
	}

	//`log("Start P.GroundSpeed = "$P.GroundSpeed$" GroundSpeedMod = "$GroundSpeedMod$" percent of default = "$(P.default.GroundSpeed * GroundSpeedMod)/P.default.GroundSpeed$" RandomSpeedMod= "$RandomSpeedMod);

	// scale movement speed
	P.GroundSpeed = P.default.GroundSpeed * TotalSpeedMod;
	P.SprintSpeed = P.default.SprintSpeed * TotalSpeedMod;

	// Store the difficulty adjusted ground speed to restore if we change it elsewhere
	P.NormalGroundSpeed = P.GroundSpeed;
	P.NormalSprintSpeed = P.SprintSpeed;
	P.InitialGroundSpeedModifier = StartingSpeedMod;

	// ZedSpeed (#9): the game recomputes the speed from InitialGroundSpeedModifier, so scale it too
	if ( ZedSpeedMult > 0 && ZedSpeedMult != 1.f )
	{
		P.GroundSpeed *= ZedSpeedMult;
		P.SprintSpeed *= ZedSpeedMult;
		P.NormalGroundSpeed = P.GroundSpeed;
		P.NormalSprintSpeed = P.SprintSpeed;
		P.InitialGroundSpeedModifier *= ZedSpeedMult;
	}

	//`log(P$" GroundSpeed = "$P.GroundSpeed$" P.NormalGroundSpeed = "$P.NormalGroundSpeed);

	// Scale health by difficulty
	P.Health = P.default.Health * HealthMod;
	if( P.default.HealthMax == 0 )
	{
	   	P.HealthMax = P.default.Health * HealthMod;
	}
	else
	{
	   	P.HealthMax = P.default.HealthMax * HealthMod;
	}

	P.ApplySpecialZoneHealthMod(HeadHealthMod);
	P.GameResistancePct = CDDI.GetDamageResistanceModifierForZedType( P, LivingPlayerCount );

	// look for special monster properties that have been enabled by the kismet node
	for (i = 0; i < ArrayCount(SpawnedMonsterProperties); i++)
	{
		// this property is currently enabled
		if (SpawnedMonsterProperties[i] != 0)
		{
			// do the action associated with that property
			switch (EMonsterProperties(i))
			{
			case EMonsterProperties_Enraged:
				P.SetEnraged(true);
				break;
			case EMonsterProperties_Sprinting:
				P.bSprintOverride=true;
				break;
			}
		}
	}
	
	// debug logging
   	`log("==== SetMonsterDefaults for pawn: " @P @"====",bLogAIDefaults);
	`log("HealthMod: " @HealthMod @ "Original Health: " @P.default.Health @" Final Health = " @P.Health, bLogAIDefaults);
	`log("HeadHealthMod: " @HeadHealthMod @ "Original Head Health: " @P.default.HitZones[HZI_HEAD].GoreHealth @" Final Head Health = " @P.HitZones[HZI_HEAD].GoreHealth, bLogAIDefaults);
	`log("GroundSpeedMod: " @TotalSpeedMod @" Final Ground Speed = " @P.GroundSpeed, bLogAIDefaults);
	//`log("HiddenSpeedMod: " @HiddenSpeedMod @" Final Hidden Speed = " @P.HiddenGroundSpeed, bLogAIDefaults);
	`log("SprintSpeedMod: " @TotalSpeedMod @" Final Sprint Speed = " @P.SprintSpeed, bLogAIDefaults);
	`log("DamageMod: " @DamageMod @" Final Melee Damage = " @P.MeleeAttackHelper.BaseDamage * DamageMod, bLogAIDefaults);
	//`log("bCanSprint: " @P.bCanSprint @ " from SprintChance: " @SprintChance, bLogAIDefaults);

	if ( ActiveModule != None )
	{
		ActiveModule.ZedSpawned( P );
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

event UpdateAIRemaining()
{
	if ( Role == ROLE_AUTHORITY )
	{
		if ( MyKFGRI != None && SpawnManager != none )
		{
			RefreshMonsterAliveCount();
			MyKFGRI.AIRemaining = Max(0.0f, SpawnManager.WaveTotalAI - NumAISpawnsQueued) + AIAliveCount;
		}
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function bool AllowWaveCheats(){ return true; }

/* --------------------------------------------------------------------------------------------------------------------------------- */

function RestartPlayer(Controller P)
{
	local CD_Pawn_Human Player;

	// a template that limits the returns (Hardcore): out of them, the player watches
	if ( ActiveModule != None && !ActiveModule.MayRespawn(P) )
	{
		if ( KFPlayerController(P) != None )
		{
			KFPlayerController(P).StartSpectate();
		}
		return;
	}
	super.RestartPlayer(P);

	Player = CD_Pawn_Human(P.Pawn);
	// RestartPlayer runs without a pawn while KF2 waits for the perk or the
	// player spectates until the wave ends.
	if ( Player == None )
	{
		return;
	}
	Player.ModifyInventory(bStartwithFullAmmo, bStartwithFullGrenade, bStartwithFullArmor, StartingWeaponTierInt);

	// Respawning for a wave retry: back to what the player had when the wave started.
	if (WaveRetry != None)
	{
		WaveRetry.RestoreIfPending(P);
	}
	// Rejoined after a dropped connection: back to what they had when they left.
	if (RejoinRestorer != None)
	{
		RejoinRestorer.RestoreIfPending(P);
	}
	if ( ActiveModule != None )
	{
		ActiveModule.PlayerSpawned(P);
	}
}

// Wave retry (#1, CD_WaveRetry): removes the zeds and the dropped weapons,
// then opens the trader before the same wave again.  The players respawn
// when the trader opens and get their checkpoint back in RestartPlayer.
function BeginWaveRetry(int ReplayWave)
{
	local KFDroppedPickup Pickup;

	if ( ActiveModule != None && !ActiveModule.AllowsRetry() )
	{
		return;
	}

	bUsedWaveRetry = true;
	Ext_KillZeds();
	foreach DynamicActors(class'KFDroppedPickup', Pickup)
	{
		Pickup.Destroy();
	}

	bWaveStarted = false;
	WaveNum = ReplayWave - 1;
	MyKFGRI.WaveNum = WaveNum;
	GotoState('TraderOpen', 'Begin');

	// The same trader handling as after a won wave (see WaveEnded).
	if ( bAutoPause )
	{
		BroadcastLocalizedEcho( PauseTraderTime() );
	}
	if ( bEnableReadySystem )
	{
		ChatCommander.UnreadyAllPlayers();
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

//	DropAllWeapons
function bool PreventDeath(Pawn Killed, Controller Killer, class<DamageType> damageType, vector HitLocation)
{
	local KFWeapon TempWeapon;
	local KFPawn_Human KFP;
	
	KFP = KFPawn_Human(Killed);
	if (Role >= ROLE_Authority && KFP != None && KFP.InvManager != none)
	{
		foreach KFP.InvManager.InventoryActors(class'KFWeapon', TempWeapon)
		{
			if (TempWeapon != none && TempWeapon.bDropOnDeath && TempWeapon.CanThrow())
				KFP.TossInventory(TempWeapon);
		}
	}

	return Super.PreventDeath(Killed, Killer, damageType, HitLocation);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function BossDied(Controller Killer, optional bool bCheckWaveEnded = true)
{
	local KFPawn_Monster AIP;
	local KFGameReplicationInfo KFGRI;
	local KFPlayerController KFPC;

	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if (KFPC != none)
		{
			KFPC.ClientOnBossDied();
		}
	}

	KFGRI = KFGameReplicationInfo(WorldInfo.GRI);
	if( KFGRI != none && !KFGRI.IsBossWave() )
	{
		return;
	}

 	// Extended zed time for an extra dramatic event
 	if(DeadBoss < TotalBosses() && TotalBosses() > 1) DramaticEvent( 1, 3.f );

	// Kill all zeds active zeds when the game ends
	DeadBoss += 1;
	if(DeadBoss >= TotalBosses())
	{
		// Boss Rush (#67): the last of these deaths must not end the stage before CheckWaveEnd below does
		bStageClearing = StageCount() > 0;
		foreach WorldInfo.AllPawns(class'KFPawn_Monster', AIP)
		{
			if( AIP.Health > 0 )
			{
				AIP.Died(none , none, AIP.Location);
				DramaticEvent( 1, 6.f );
			}
		}
		bStageClearing = false;
		if(bCheckWaveEnded)
		{
			CheckWaveEnd( true );
		}
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

/* The player carries weapons that a Training match lent */
function bool IsBorrowing(Controller C)
{
	return ActiveModule != None && ActiveModule.Borrows(C);
}

function bool PickupQuery(Pawn Other, class<Inventory> ItemClass, Actor Pickup)
{
	local CD_PlayerController CDPC;
	local CD_DroppedPickup CDDP;
	local KFWeapon Weap;
	local class<KFWeaponDefinition> WeapDefClass;

	if(Pickup == none) return false;

	// it would be gone when the lent weapons go back (Training)
	if ( DroppedPickup(Pickup) != none && IsBorrowing(Other.Controller) ) return false;

	CDDP = CD_DroppedPickup(Pickup);
	if ( CDDP != none )
	{
		Weap = KFWeapon(CDDP.Inventory);
	}
	CDPC = CD_PlayerController(Other.Controller);

	// only for dropped weapon
	if (CDDP != none && Weap != none && CDPC != none)
	{
		WeapDefClass = class<KFDamageType>(Weap.class.default.InstantHitDamageTypes[3]).default.WeaponDef;

		if( (MyKFGRI.bTraderIsOpen && CDPC.bDisableDual && CD_Pawn_Human(Other).IsGonnaBeDual(Weap)) ||
			(MyKFGRI.bWaveIsActive && IsDisableLowAmmo(Other.PlayerReplicationInfo) && CDDP.IsLowAmmo()) ||
			(CDDP.OriginalOwner != Other.PlayerReplicationInfo && IsUnobtainableOthers(CDDP, Other.PlayerReplicationInfo, WeapDefClass, Other.Controller)) )
			return false;
	}

	//	then check Mutators Query
	return super.PickupQuery(Other, ItemClass, Pickup);
}

function bool PickupSettingsAllowed(Pawn Other, CD_DroppedPickup CDDP)
{
	local KFWeapon Weap;
	local class<KFWeaponDefinition> WeapDefClass;

	Weap = KFWeapon(CDDP.Inventory);

	if(CDDP != none && Weap != none)
	{
		WeapDefClass = class<KFDamageType>(Weap.class.default.InstantHitDamageTypes[3]).default.WeaponDef;

		if( (MyKFGRI.bWaveIsActive && IsDisableLowAmmo(Other.PlayerReplicationInfo) && CDDP.IsLowAmmo()) ||
			(CDDP.OriginalOwner != Other.PlayerReplicationInfo && IsUnobtainableOthers(CDDP, Other.PlayerReplicationInfo, WeapDefClass, Other.Controller)) )
		{
			return false;
		}
	}

	return true;
}

function bool IsDisableLowAmmo(PlayerReplicationInfo PRI)
{
	local int index;

	index = PickupSettings.Find('PRI', PRI);

	if(index != INDEX_NONE)
		return PickupSettings[index].DisableLowAmmo;
	
	return false;
}

function bool IsUnobtainableOthers(CD_DroppedPickup CDDP, PlayerReplicationinfo PRI, class<KFWeaponDefinition> WeapDefClass, Controller PC)
{
	local bool bLocked;
	local bool bDisableOthers;
	local bool bAuthorized;
	local int index;

	index = PickupTracker.WeaponPickupRegistry.Find('KFDP', CDDP);
	bLocked = (index != INDEX_NONE && PickupTracker.WeaponPickupRegistry[index].bLocked);

	index = PickupSettings.Find('PRI', PRI);
	bDisableOthers = (index != INDEX_NONE && PickupSettings[index].DisableOthers);
	
	// a pawn that is dying has no controller: it cannot pick up others' weapons, as before
	bAuthorized = CD_PlayerController(PC) != none && CD_PlayerController(PC).IsAllowedWeapon(WeapDefClass, true, false);

	return (bLocked || bDisableOthers || !bAuthorized);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

/* Contribution (#23): the zed's special move before a hit, to see whether the hit stunned it */
function ReduceDamage(out int Damage, Pawn Injured, Controller InstigatedBy, vector HitLocation, out vector Momentum, class<DamageType> DamageType, Actor DamageCauser, TraceHitInfo HitInfo)
{
	local KFPawn_Monster Zed;

	super.ReduceDamage(Damage, Injured, InstigatedBy, HitLocation, Momentum, DamageType, DamageCauser, HitInfo);
	Zed = KFPawn_Monster(Injured);

	// HeadshotOnly (#4): a player's hit on a zed's body does nothing; hits without a bone (explosions, fire) still count
	if ( bHeadshotOnly && Damage > 0 && Zed != None && InstigatedBy != None && InstigatedBy.bIsPlayer
		&& HitInfo.BoneName != '' && Zed.GetHitZoneIndex(HitInfo.BoneName) != HZI_HEAD )
	{
		Damage = 0;
	}
	// ZedDamage (#9)
	if ( ZedDamageMult > 0 && ZedDamageMult != 1.f && Damage > 0 && KFPawn_Human(Injured) != None
		&& (KFPawn_Monster(DamageCauser) != None || KFAIController(InstigatedBy) != None) )
	{
		Damage = Max( 1, Round(Damage * ZedDamageMult) );
	}
	if ( ActiveModule != None )
	{
		ActiveModule.ModifyDamage( Damage, Injured, InstigatedBy, DamageType, HitInfo );
	}
	if ( Zed != None )
	{
		ContribHitPawn = Injured;
		ContribHitMove = Zed.SpecialMove;
	}
}

/* The difficulty mode of this match: the template's when it fixes one (CD_DifficultyController) */
function string EffectiveDifficultyMode()
{
	return ForcedDifficultyMode != "" ? ForcedDifficultyMode : DifficultyMode;
}

/* Contribution (#23): health a player took off a zed, and stuns and knockdowns the hit caused */
function ScoreDamage( int DamageAmount, int HealthBeforeDamage, Controller InstigatedBy, Pawn DamagedPawn, class<DamageType> DamageType )
{
	local KFPawn_Monster Zed;
	local bool bNewStun;

	super.ScoreDamage(DamageAmount, HealthBeforeDamage, InstigatedBy, DamagedPawn, DamageType);
	Zed = KFPawn_Monster(DamagedPawn);
	if ( Zed == None || DetailStats == None || InstigatedBy == None || !InstigatedBy.bIsPlayer )
	{
		return;
	}
	bNewStun = ( Zed.SpecialMove == SM_Stunned || Zed.SpecialMove == SM_Knockdown )
		&& !( ContribHitPawn == Zed && ContribHitMove == Zed.SpecialMove );
	DetailStats.RecordZedDamage( InstigatedBy, Zed, Min(DamageAmount, HealthBeforeDamage), bNewStun, DamageType );
	ContribHitPawn = None;
}

/* Contribution (#23): who extended ZED time */
function CheckZedTimeOnKill(Controller Killer, Controller KilledPlayer, Pawn KilledPawn, class<DamageType> DamageType)
{
	local int Before;

	Before = ZedTimeExtensionsUsed;
	super.CheckZedTimeOnKill(Killer, KilledPlayer, KilledPawn, DamageType);
	if ( ZedTimeExtensionsUsed > Before && DetailStats != None )
	{
		DetailStats.RecordZTExtension( Killer, GetLivingPlayerCount() );
	}
}

function Killed( Controller Killer, Controller KilledPlayer, Pawn KilledPawn, class<DamageType> damageType )
{
	local CD_PlayerController CDPC;
	local KFPawn_Monster KFPM;

	CDPC = CD_PlayerController(Killer);
	KFPM = KFPawn_Monster(KilledPawn);

	if ( DetailStats != None && KFPM != None && PlayerController(Killer) != None && MyKFGRI.bWaveIsActive )
	{
		DetailStats.RecordKill( Killer, KFPM, damageType );
	}
	if ( DetailStats != None && KFPM != None && MyKFGRI.bWaveIsActive )
	{
		DetailStats.TeamZedKilled( KFPM );
	}
	if ( ActiveModule != None && KFPM != None )
	{
		ActiveModule.ZedKilled( Killer, KFPM );
	}
	if ( DetailStats != None && KFPawn_Human(KilledPawn) != None && PlayerController(KilledPlayer) != None )
	{
		DetailStats.TeamPlayerDied( KilledPlayer, KilledPawn, Killer );
	}
	if ( ActiveModule != None && KFPawn_Human(KilledPawn) != None && PlayerController(KilledPlayer) != None )
	{
		ActiveModule.PlayerDied( KilledPlayer );
	}

//	Large Kill Sound & Ticker
	if (CDPC != None && KFPM != None && KFPM.bLargeZed)
	{
		CDPC.PlayLargeKillSound();

		if(KFAIController(KilledPlayer) != none && WorldInfo.NetMode != NM_Standalone)
		{
			foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
			{
				if(CDPC != Killer)
					CDPC.ReceiveLargeKillTicker(Killer.PlayerReplicationInfo, KFPM);
			}
		}
	}

//	Player Death Sound
	CDPC = CD_PlayerController(KilledPlayer);

	if(CDPC != none && MyKFGRI.bWaveIsActive && !MyKFGRI.bMatchIsOver && !CDPC.PlayerReplicationinfo.bWaitingPlayer)
	{
		foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
			CDPC.PlayPlayerDeathSound();
	}

	if ( KFPM != None && CystBosses.Find(KFPM) != INDEX_NONE )
	{
		// as a boss: the wave ends through BossDied, not through this kill
		CystBosses.RemoveItem( KFPM );
		bCystBossDying = true;
		super.Killed(Killer, KilledPlayer, KilledPawn, damageType);
		bCystBossDying = false;
		BossDied( Killer );
		return;
	}

	super.Killed(Killer, KilledPlayer, KilledPawn, damageType);
}

/* Boss=cyst (crash fix #24): the game's Cyst stands in for CD_Pawn_ZedCystKing */
function MarkCystBoss( KFPawn_Monster P )
{
	CystBosses.AddItem( P );
	ForceKingFPMusicTrack();
}

function CheckWaveEnd( optional bool bForceWaveEnd = false )
{
	if ( ( bCystBossDying || bStageClearing ) && !bForceWaveEnd )
	{
		return;
	}
	super.CheckWaveEnd( bForceWaveEnd );
}

/* The standard settings come back when everyone has left (CD_RoomStandard) */
function CheckEmptyRoom()
{
	RoomStandard.CheckEmpty();
}

/* Settings changed in the game go along to the next map */
function ProcessServerTravel( string URL, optional bool bAbsolute )
{
	if ( RoomStandard != None )
	{
		URL = RoomStandard.Pack( URL );
	}
	super.ProcessServerTravel( URL, bAbsolute );
}

/* The game only looks for the end of a wave when something dies. If everyone leaves in trader
   time, the next wave starts with nobody to spawn zeds for and never ends, and whoever joins
   it can only watch. So a match everyone left ends here (the map vote then starts a new one),
   and so does a wave that runs with players but nobody alive. */
function CheckAbandoned()
{
	local bool bWave;

	bWave = IsWaveActive();
	if ( WorldInfo.NetMode == NM_Standalone || MyKFGRI == None || !MyKFGRI.bMatchHasBegun || !(bWave || MyKFGRI.bTraderIsOpen)
		|| IsInState( 'MatchEnded' ) )
	{
		NobodySince = 0;
		NoneAliveSince = 0;
		return;
	}

	if ( GetLivingPlayerCount() > 0 )
	{
		NobodySince = 0;
		NoneAliveSince = 0;
		bAbandoned = false;
		return;
	}

	if ( NumPlayers + NumTravellingPlayers <= 0 )
	{
		NoneAliveSince = 0;
		bAbandoned = true;
		if ( NobodySince == 0 )
		{
			NobodySince = WorldInfo.TimeSeconds;
		}
		// a player whose slot is held (RejoinHoldMinutes) may still come back to this match
		if ( WorldInfo.TimeSeconds - NobodySince >= ABANDONED_SECONDS && (RejoinRestorer == None || RejoinRestorer.HeldSlots() == 0) )
		{
			LogInternal( "Everyone left: ending the match at wave " $ WaveNum, 'CD' );
			EndAbandonedWave();
		}
		return;
	}
	NobodySince = 0;

	// in trader time a joining player spawns; in a wave they wait for its end
	if ( !bWave || (WaveRetry != None && WaveRetry.IsOffering()) )
	{
		NoneAliveSince = 0;
		return;
	}
	if ( NoneAliveSince == 0 )
	{
		NoneAliveSince = WorldInfo.TimeSeconds;
	}
	if ( WorldInfo.TimeSeconds - NoneAliveSince >= NONE_ALIVE_SECONDS )
	{
		LogInternal( "Nobody is alive in wave " $ WaveNum $ ": ending it", 'CD' );
		EndAbandonedWave();
	}
}

private function EndAbandonedWave()
{
	NobodySince = 0;
	NoneAliveSince = 0;
	if ( bAbandoned )
	{
		bWipeCounted = true; // not a wipe for CycleStats and MapStats
	}
	WaveEnded( WEC_TeamWipedOut );
}

/* ==============================================================================================================================
 *	Match Progress & related
 * ============================================================================================================================== */

State TraderOpen
{
	/* Training (#68): nobody dies while practicing in trader time */
	function bool PreventDeath(Pawn Killed, Controller Killer, class<DamageType> damageType, vector HitLocation)
	{
		if ( ActiveModule != None && ActiveModule.SavesPlayer( Killed, damageType ) )
		{
			return true;
		}
		return super.PreventDeath(Killed, Killer, damageType, HitLocation);
	}

	function BeginState( Name PreviousStateName )
	{
		super.BeginState( PreviousStateName );
		if ( ActiveModule != None )
		{
			ActiveModule.TraderOpened();
		}
		// #63: the team's auto-trader plans, while the trader is open
		UpdateTeamPlans();
		SetTimer(2.0, true, 'UpdateTeamPlans');
		SetTimer(0.25, true, 'DecideDash');
		SetTimer(1.f, false, 'RefreshUnglowPickup');
		if ( WaveNum > 0 ) // not in the trader time before wave 1 (#67)
		{
			SetTimer(2.f, false, 'DisplayBriefWaveStatsInChat');
		}
	}

	function EndState( Name NextStateName )
	{
		Ext_KillZeds();
		super.EndState( NextStateName );
		if ( ActiveModule != None )
		{
			ActiveModule.TraderClosed();
		}
		ClearTimer('DecideDash');
		ClearTimer('UpdateTeamPlans');
		ModTraderDash(false);
		SetTimer(1.f, false, 'RefreshUnglowPickup');
	}

	function CloseTraderTimer()
	{
		local CD_Pawn_DoshDrone DoshDrone;

		if(bDisableBoss && WaveNum == WaveMax-1 && StageCount() == 0) 
		{
			WinTheMatch();
		}
		else
		{
			super.CloseTraderTimer();
			ForEach WorldInfo.AllPawns(class'CD_Pawn_DoshDrone', DoshDrone)
			{
				DoshDrone.SetTurretState(ETS_Detonate);
			}
		}
	}
}

State MatchEnded
{
	function BeginState( Name PreviousStateName )
	{
		super.BeginState(PreviousStateName);
		if(!bDisableCustomPostGameMenu){
			ClearTimer(nameof(ShowPostGameMenu));
			SetTimer(AARDisplayDelay, false, nameof(ShowResultMenu));
		}
	}
}

/* Measured cycle score (#25): how the match went, the rating prompt and the next suggestions */
function RecordCycleStats(bool bVictory)
{
	local CD_PlayerController CDPC;
	local int Players, Deaths;
	local string Rec;

	if ( CycleStats == None || bIsUTM || bAbandoned || StageCount() > 0 ) // Boss Rush does not play the cycle
	{
		return;
	}
	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		if ( CDPC.PlayerReplicationInfo != None && !CDPC.PlayerReplicationInfo.bOnlySpectator )
		{
			Players++;
			Deaths += CDPC.PlayerReplicationInfo.Deaths;
		}
	}
	// a match an admin ended with WinMatch is neither a win nor a defeat of the map and the cycle
	if ( !bUsedWinMatch )
	{
		CycleStats.RecordMatch( SpawnCycle, GameLength, bVictory, Players, Deaths );
		if ( MapStats != None && Players > 0 )
		{
			MapStats.RecordMatch( WorldInfo.GetMapName(true), GameLength, bVictory, WaveNum, Deaths );
		}
	}
	if ( Players > 0 )
	{
		BroadcastLocalizedEcho( "<local>CD_CycleStats.RateHint</local>" );
	}
	Rec = CycleStats.Recommend( SpawnCycleCatalog, GameLength, SpawnCycle );
	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		CDPC.ClientRecommendedCycles( Rec );
	}
}

function EndOfMatch(bool bVictory)
{
	local string BadgeLine, Stamp;

	bEndedInVictory = bVictory;
	super.EndOfMatch(bVictory);

	if ( ActiveModule != None )
	{
		ActiveModule.MatchEnded( bVictory );
		ActiveModule.RestoreAll();
	}
	if ( HealthLog != None )
	{
		HealthLog.Note( "End of match: " $ (bVictory ? "victory" : "defeat") $ " at wave " $ WaveNum );
		HealthLog.Dump( "end of match" );
	}

	// Achievement badges (#14), before the JSON so it can list them
	if ( Badges != None && FeatureOn("badges") )
	{
		Badges.Evaluate( bVictory );
		BadgeLine = Badges.AnnounceText();
		if ( BadgeLine != "" )
		{
			BroadcastLocalizedEcho( BadgeLine );
		}
	}

	// the same time in the match file and in the list of matches: they belong together
	Stamp = TimeStamp();
	if ( DetailStats != None )
	{
		DetailStats.CloseTeamWave();
		if ( bWriteMatchStatsJSON )
		{
			DetailStats.WriteJSON(bVictory, Stamp);
		}
		if ( MatchLog != None )
		{
			MatchLog.Add(bVictory, Stamp);
		}
	}

	RecordCycleStats( bVictory );

	if ( !bVictory && WaveNum < WaveMax )
	{
		SetTimer(2.f, false, 'DisplayBriefWaveStatsInChat');
	}
}

function WaveEnded( EWaveEndCondition WinCondition )
{
	local string CDSettingChangeMessage;
	local bool bPracticeClear, bEndless, bStages;

	// dynamic difficulty (#39): the wave's adjusted MaxMonsters etc. go back to the settings' values
	if ( DifficultyController != None )
	{
		DifficultyController.RestoreBase();
	}
	// the template's module (#61): once per wave, also while a retry vote is open
	if ( ActiveModule != None && !(WinCondition == WEC_TeamWipedOut && WaveRetry != None && WaveRetry.IsOffering()) )
	{
		ActiveModule.WaveEnded( WaveNum, WinCondition == WEC_WaveWon );
		ActiveModule.RestoreWave();
	}

	// While a retry vote is open the base game calls this again every second; note it once.
	if ( HealthLog != None && !(WinCondition == WEC_TeamWipedOut && WaveRetry != None && WaveRetry.IsOffering()) )
	{
		HealthLog.Note( "Wave " $ WaveNum $ " ended (" $ WinCondition $ "), alive players " $ GetLivingPlayerCount() );
	}

	// The team record of this wave (#11); a retry starts a new one.
	if ( DetailStats != None )
	{
		DetailStats.TeamWaveEnd( WinCondition, GetLivingPlayerCount(), NumAISpawnsQueued );
	}

	// dynamic difficulty (#39): evaluate the team and pick the next wave's load
	if ( DifficultyController != None )
	{
		DifficultyController.WaveEnded( WinCondition );
	}

	// Wipes per cycle and wave, for practice mode's weak wave (#29); practice wipes are left out
	if ( WinCondition == WEC_TeamWipedOut && CycleStats != None && StageCount() == 0 && PracticeWave == 0 && !bWipeCounted && !(WaveRetry != None && WaveRetry.IsOffering()) )
	{
		bWipeCounted = true;
		CycleStats.RecordWipe( SpawnCycle, GameLength, WaveNum );
		if ( MapStats != None )
		{
			MapStats.RecordWipe( WorldInfo.GetMapName(true), GameLength, WaveNum );
		}
	}

	// A wipe the players may retry (#1) does not end the match yet; practice mode always retries.
	if ( WinCondition == WEC_TeamWipedOut && WaveRetry != None && WaveRetry.HandleTeamWipe( PracticeWave > 0 ) )
	{
		return;
	}

	if ( DetailStats != None )
	{
		DetailStats.RecordWaveEnd();
	}

	// Practice mode (#29): a cleared wave opens the trader as usual (settings, auto pause, ready),
	// never ends the match, and StartWave goes back to the same wave
	bPracticeClear = PracticeWave > 0 && WinCondition != WEC_TeamWipedOut && WaveNum < WaveMax;

	// LoopWaves (#5): the last wave was cleared; go back to wave 1 instead of ending.
	// An endless progressive match (#39) loops too, and skips the boss.
	bEndless = DifficultyController != None && DifficultyController.IsEndless();
	bStages = StageCount() > 0;
	if ( !bPracticeClear && !bStages && ((bLoopWaves && bDisableBoss) || bEndless) && WaveNum == WaveMax - 1 && WinCondition != WEC_TeamWipedOut )
	{
		if ( LoopCount == 0 )
		{
			MatchEndRecord(true);
			CDRecord();
		}
		LoopCount++;
		super.WaveEnded( WinCondition );
		WaveNum = 0;
		MyKFGRI.WaveNum = 0;
		if ( CDGRI != None )
		{
			CDGRI.LoopCount = LoopCount;
		}
		BroadcastLocalizedEcho( "<local>CD_Survival.LoopMsg</local>" $ (LoopCount + 1) );
		if ( HealthLog != None )
		{
			HealthLog.Note( "Loop " $ (LoopCount + 1) $ " starts" );
		}
		return;
	}

	// a match of boss stages (#67) is cleared with its last boss, any other with the wave before the boss
	if(!bPracticeClear && WaveNum == (bStages ? int(WaveMax) : WaveMax - 1) && WinCondition != WEC_TeamWipedOut)
	{
		if ( DifficultyController != None )
		{
			DifficultyController.MatchEnded( true );
		}
		MatchEndRecord(true);
		// A looped match (#5) was already recorded when the first loop was cleared
		if (LoopCount == 0) CDRecord();
		if (bDisableBoss && !bStages)
		{
			DramaticEvent( 1, 6.f );
			WinTheMatch();
			SetTimer(2.f, false, 'DisplayBriefWaveStatsInChat');
		}
	}
	else if(WinCondition == WEC_TeamWipedOut)
	{
		if ( DifficultyController != None )
		{
			DifficultyController.MatchEnded( false );
		}
		MatchEndRecord(false);
		if(WaveNum == WaveMax)
			xMut.bBossDefeat = true;
	}

	super.WaveEnded( WinCondition );

	if ( ApplyStagedConfig( CDSettingChangeMessage, "<local>CD_Survival.ApplySettingString</local>" ) )
	{
		BroadcastLocalizedEcho( CDSettingChangeMessage );
		if ( DifficultyController != None )
		{
			DifficultyController.SettingsChangedMidMatch();
		}
		RefleshWebInfo();
	}
	
	// AutoPause if it's enabled and game isn't over
	if (bAutoPause && WinCondition != WEC_TeamWipedOut && WinCondition != WEC_GameWon && !bMatchWon
		&& (ActiveModule == None || ActiveModule.AllowsTraderPause()))
	{
		BroadcastLocalizedEcho( PauseTraderTime() );
	}
	// Prep Ready System if it's enabled and game isn't over
	if (bEnableReadySystem && WinCondition != WEC_TeamWipedOut && WinCondition != WEC_GameWon && !bMatchWon)
	{
		ChatCommander.UnreadyAllPlayers();
	}

	if ( bPracticeClear )
	{
		BroadcastLocalizedEcho( "<local>CD_Survival.PracticeAgainMsg</local>" $ PracticeWave );
	}
}

function StartWave()
{
	local string CDSettingChangeMessage;

	bWipeCounted = false;
	RefleshWebInfo();

	// away players (!cdafk) watch this wave
	ChatCommander.MoveAwayPlayers();

	// practice mode (#29): every wave is the practice wave
	if ( PracticeWave > 0 && WaveNum != PracticeWave - 1 )
	{
		WaveNum = PracticeWave - 1;
		MyKFGRI.WaveNum = WaveNum;
	}

	DeadBoss = 0;
	if ( HealthLog != None )
	{
		HealthLog.Note( "Wave " $ (WaveNum + 1) $ " starts: " $ SpawnCycle $ " MM " $ MaxMonstersInt $ " WSF " $ WaveSizeFakesInt $ " CS " $ CohortSizeInt );
	}

	// Save what everyone has, for a retry of this wave (#1).
	if ( WaveRetry != None )
	{
		WaveRetry.TakeCheckpoint( WaveNum + 1 );
	}

	if ( ApplyStagedConfig( CDSettingChangeMessage, "<local>CD_Survival.ApplySettingString</local>" ) )
	{
		BroadcastLocalizedEcho( CDSettingChangeMessage );
		if ( DifficultyController != None && WaveNum > 0 )
		{
			DifficultyController.SettingsChangedMidMatch();
		}
	}	

	ProgramSettingsForNextWave();

	// dynamic difficulty (#39): fix the mode at the first wave, then set this wave's
	// MaxMonsters, CohortSize, SpawnPoll, WaveSizeFakes and generated squads
	if ( DifficultyController != None )
	{
		DifficultyController.BeforeWaveStart();
	}

	// Restart the SpawnManager's wakeup timer.
	// This synchronizing effect is virtually unnoticeable when SpawnPoll is
	// low (say 1s), but very noticable when it is long (say 30s)
	SetSpawnManagerTimer();
	SetGameSpeed( WorldInfo.TimeDilation );
	
	super.StartWave();

	PlayerCountToRec = GetLivingPlayerCount();
	if ( ActiveModule != None )
	{
		ActiveModule.WaveStarted( WaveNum );
	}

	if ( DetailStats != None && CD_SpawnManager( SpawnManager ) != None )
	{
		DetailStats.TeamWaveStart( GetLivingPlayerCount(), CD_SpawnManager( SpawnManager ).GetMaxMonsters(), CD_SpawnManager( SpawnManager ).WaveTotalAI );
	}

	// If this is the first wave, print CD's settings
	if ( 1 == WaveNum )
	{
		SetTimer( 2.0f, false, 'DisplayWaveStartMessageInChat' );
	}
	else // If this is a noninitial wave and there are dynamic settings, then print their values
	{
		//SetTimer( 0.5f, false, 'DisplayDynamicSettingSummaryInChat' );
		DisplayDynamicSettingSummaryInChat();
	}

	if(SpawnCycle != "unmodded" && StageCount() == 0)
	{
		SetTimer(1.f, false, 'BriefCycleAnalisis');
	}

	DeactivateSpawners(bDisableSpawners);

	if(WaveNum > 1)
		CheckOvercaps();

	if(!bIsUTM)
		LogPlayersPerk();
}

function StartMatch()
{
	local KFPlayerController KFPC;

	ApplyStageCount();
	if ( ActiveModule != None && ActiveModule.PrepTraderSeconds() > 0 )
	{
		// KFGameInfo_Survival.StartMatch, with trader time in place of the first wave (#67)
		WaveNum = 0;
		super(KFGameInfo).StartMatch();
		SetupNextTrader();
		TimeBetweenWaves = ActiveModule.PrepTraderSeconds();
		GotoState( 'TraderOpen', 'Begin' );
		foreach WorldInfo.AllControllers( class'KFPlayerController', KFPC )
		{
			KFPC.ClientMatchStarted();
		}
	}
	else
	{
		super.StartMatch();
	}

	SetTimer(150.f, true, 'DisableDispawnMine');
}

state DebugSuspendWave
{
	ignores CheckWaveEnd;

	function BeginState( Name PreviousStateName )
	{
		DebugKillZeds();
	}

	function EndState( Name NextStateName )
	{
		
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

private function MatchEndRecord(bool bVictory){
	local MatchInfo MI;
	local UserStats US;
	local array<UserStats> USArray;
	local CD_PlayerController CDPC;
	local CD_HTTPRequestHandler Request;

	if(bIsUTM){
		return;
	}

	MI = GetMatchInfoForRecord(bVictory);
	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		if(CDPC.PlayerReplicationinfo.bOnlySpectator)
			continue;

		US = GetUserStatsForRecord(CDPC);
		USArray.AddItem(US);

		// Sync some server side only stats for client side post match menu
		CDPC.SyncStats(CDPC.ShotsFired, CDPC.ShotsHit, CDPC.ShotsHitHeadshot);
	}

	SaveFinalSettings(USArray);

	if(!bDisableCDRecordOnline && !bAbandoned){
		Request = new(self) class'CD_HTTPRequestHandler';
		if(Request.HasRecordServer())
			Request.PostRecord(MI, USArray);
	}
}

private function SaveFinalSettings(array<UserStats> USArray)
{
	local int HuskKills;
	local float acc, hsacc;
	local float TempAcc, TempHsacc;
	local ZedKillType Status;
	local UserStats US;

	// save CD info params into CDGRI for record
	CDGRI.CDFinalParams.SC = SpawnCycle;
	CDGRI.CDFinalParams.MM = ShownSetting( "MaxMonsters", MaxMonsters, true );
	CDGRI.CDFinalParams.CS = ShownSetting( "CohortSize", CohortSize, true );
	CDGRI.CDFinalParams.SP = ShownSetting( "SpawnPoll", SpawnPoll, true );
	CDGRI.CDFinalParams.WSF= ShownSetting( "WaveSizeFakes", WaveSizeFakes, true );
	CDGRI.CDFinalParams.CHSPP = bCountHeadshotsPerPellet;

	// check player stats and decide team awards
	foreach USArray(US)
	{
		if(CDGRI.DamageDealer.Value < US.DamageDealt)
		{
			CDGRI.DamageDealer.PlayerName = US.PlayerName;
			CDGRI.DamageDealer.Value = US.DamageDealt;
		}

		if(CDGRI.Healer.Value < US.HealsGiven)
		{
			CDGRI.Healer.PlayerName = US.PlayerName;
			CDGRI.Healer.Value = US.HealsGiven;
		}

		if(US.ShotsFired == 0){
			TempAcc = 0;
		}
		else{
			TempAcc = Float(US.ShotsHit)/Float(US.ShotsFired);
		}
		if(acc < TempAcc)
		{
			acc = TempAcc;
			CDGRI.Precision.PlayerName = US.PlayerName;
			CDGRI.Precision.Value = round(acc*100);
		}

		if(US.ShotsHit == 0){
			TempHsacc = 0;
		}
		else{
			TempHsacc = Float(US.HeadShots)/Float(US.ShotsHit);
		}
		if(hsacc < TempHsacc)
		{
			hsacc = TempHsacc;
			CDGRI.Headpopper.PlayerName = US.PlayerName;
			CDGRI.Headpopper.Value = round(hsacc*100);
		}

		if(CDGRI.ZedSlayer.Value < US.Kills)
		{
			CDGRI.ZedSlayer.PlayerName = US.PlayerName;
			CDGRI.ZedSlayer.Value = US.Kills;
		}

		if(CDGRI.LargeKiller.Value < US.LargeKills)
		{
			CDGRI.LargeKiller.PlayerName = US.PlayerName;
			CDGRI.LargeKiller.Value = US.LargeKills;
		}

		foreach US.ZedKillsArray(Status)
		{
			if( class'CD_ZedNameUtils'.static.GetZedPathCore(Status.MonsterClass) == "ZedHusk" )
				HuskKills = Status.KillCount;
		}
		if(CDGRI.HuskKiller.Value < HuskKills)
		{
			CDGRI.HuskKiller.PlayerName = US.PlayerName;
			CDGRI.HuskKiller.Value = HuskKills;
		}

		if(CDGRI.Guardian.Value < US.DamageTaken)
		{
			CDGRI.Guardian.PlayerName = US.PlayerName;
			CDGRI.Guardian.Value = US.DamageTaken;
		}
	}
}

private function MatchInfo GetMatchInfoForRecord(bool bVictory){
	local CDInfo CI;
	local MatchInfo MI;
	local array<string> CheatMessages, Mutators;
	local Mutator M;

	CI.SC = SpawnCycle;
	CI.MM = MaxMonstersInt;
	CI.CS = CohortSizeInt;
	CI.SP = SpawnPollFloat;
	CI.WSF = WaveSizeFakesInt;
	CI.SM = SpawnModFloat;
	CI.THPF = TrashHPFakesInt;
	CI.QPHPF = QuarterPoundHPFakesInt;
	CI.FPHPF = FleshpoundHPFakesInt;
	CI.SCHPF = ScrakeHPFakesInt;
	CI.ZTSM = ZTSpawnMode;
	CI.ZTSSD = ZTSpawnSlowdownFloat;
	CI.AA = AlbinoAlphasBool;
	CI.AC = AlbinoCrawlersBool;
	CI.AG = AlbinoGorefastsBool;
	CI.DR = bDisableRobots;
	CI.DS = bDisableSpawners;
	CI.FPRS = FleshpoundRageSpawnsBool;
	CI.SWFA = bStartwithFullAmmo;
	CI.SWFAR = bStartwithFullArmor;
	CI.SWFG = bStartwithFullGrenade;
	CI.ZTC = ZedsTeleportCloserBool;

	MI.CI = CI;
	MI.TimeStamp = TimeStamp();
	MI.MapName = WorldInfo.GetMapName( true );
	MI.ServerName = CDGRI.ServerName;
	MI.ServerIP = ServerIP;
	MI.bVictory = bVictory;
	if(!MI.bVictory){
		MI.DefeatWave = WaveNum;
	}

	if(bUsedEndCurrentWave){
		CheatMessages.AddItem("\"EndCurrentWave\"");
	}
	if(bUsedSetWave){
		CheatMessages.AddItem("\"SetWave\"");
	}
	if(bUsedWinMatch){
		CheatMessages.AddItem("\"WinMatch\"");
	}
	if(bUsedEnableCheats){
		CheatMessages.AddItem("\"EnableCheats\"");
	}
	if(bUsedWaveRetry){
		CheatMessages.AddItem("\"WaveRetry\"");
	}
	if(bUsedPractice){
		CheatMessages.AddItem("\"Practice\"");
	}

	MI.CheatMessages = CheatMessages;
	MI.bSolo = WorldInfo.NetMode == NM_Standalone;

	foreach WorldInfo.DynamicActors( class'Mutator', M ){
		Mutators.AddItem("\"" $ PathName( M.class ) $ "\"");
	}
	MI.Mutators = Mutators;

	return MI;
}

private function UserStats GetUserStatsForRecord(CD_PlayerController CDPC){
	local UserStats US;

	US.PlayerName = CDPC.PlayerReplicationInfo.PlayerName;
	US.ID = string(class'CD_Object'.static.GetSteam64ID(CDPC.PlayerReplicationinfo.UniqueId));
	US.PlayTime = CDPC.WorldInfo.TimeSeconds;
	US.Perk = PathName(CDPC.GetPerk().GetPerkClass());
	US.DamageDealt = CDPC.MatchStats.TotalDamageDealt + CDPC.MatchStats.GetDamageDealtInWave();
	US.DamageTaken = CDPC.MatchStats.TotalDamageTaken + CDPC.MatchStats.GetDamageTakenInWave();
	US.HealsGiven = CDPC.MatchStats.TotalAmountHealGiven + CDPC.MatchStats.GetHealGivenInWave();
	US.HealsReceived = CDPC.MatchStats.TotalAmountHealReceived + CDPC.MatchStats.GetHealReceivedInWave();
	US.DoshEarned = CDPC.MatchStats.TotalDoshEarned + CDPC.MatchStats.GetDoshEarnedInWave();
	US.ShotsFired = CDPC.ShotsFired;
	US.ShotsHit = CDPC.ShotsHit;
	US.HeadShots = (bCountHeadshotsPerPellet) ? CDPC.ShotsHitHeadshot : (CDPC.MatchStats.TotalHeadShots+CDPC.MatchStats.GetHeadShotsInWave());
	US.Deaths = CDPC.PlayerReplicationInfo.Deaths;
	US.Kills = CDPC.PlayerReplicationInfo.Kills;
	US.LargeKills = CDPC.MatchStats.TotalLargeZedKills;

	US.WeaponDamageList = CDPC.MatchStats.WeaponDamageList; // TODO: Zedkill is saved only on client side.
	US.ZedKillsArray = CDPC.MatchStats.ZedKillsArray;

	return US;
}

function RecordEnableCheats(){
	bUsedEnableCheats = true;
}

function LogPlayersPerk()
{
	local CD_PlayerController CDPC;
	local class<KFPerk> Perk;

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		if(CDPC.PlayerReplicationinfo.bOnlySpectator)
			continue;

		Perk = CDPC.GetPerk().GetPerkClass();
		CDPC.SavePerkUseNum(Perk);
	}
}

private function DisplayBriefWaveStatsInChat()
{
	local string s;
	local CD_PlayerController CDPC;
	local string ContribLine, TeamLine;

	s = CD_SpawnManager( SpawnManager ).GetWaveAverageSpawnrate();
	// how soon the zeds reached MaxMonsters (#11), in chat: the summary box holds two lines
	if ( DetailStats != None )
	{
		TeamLine = DetailStats.LastTeamWaveSummary();
	}
	if ( TeamLine != "" )
	{
		BroadcastLocalizedEcho( TeamLine );
	}
	// contribution (#23): the best of each axis, or alone, your own indices;
	// when the room does not share stats, each player gets only their own
	if ( DetailStats != None )
	{
		if ( bShareStats )
		{
			ContribLine = DetailStats.LastContribSummary();
			if ( ContribLine != "" )
			{
				BroadcastLocalizedEcho( ContribLine );
			}
		}
		else
		{
			foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
			{
				ContribLine = DetailStats.LastContribSummary( CDPC );
				if ( ContribLine != "" )
				{
					CDPC.LocalizedClientMessage( ContribLine, 'CDEcho' );
				}
			}
		}
	}

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		CDPC.RenderWaveEndSummary(s);
		CDPC.ReceiveWaveEndStats(StatsSystem.GetIndividualPlayerStats(CDPC));
	}
}

function DisplayCycleAnalisisInHUD(string title, string body)
{
	local CD_PlayerController CDPC;

	SpawnCycleCatalog.ConvertShorterName(title);
	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		CDPC.RenderObjectiveContainer(title, body);
	}
}

function string PauseTraderTime()
{
	local name GameStateName;

	// Only process these commands in trader time
	GameStateName = GetStateName();
	if ( GameStateName != 'TraderOpen' )
	{
		return "<local>CD_Survival.TraderNotOpenString</local>";
	}
	if ( ActiveModule != None && !ActiveModule.AllowsTraderPause() )
	{
		return "<local>CD_Survival.NoPauseHereString</local>";
	}

	if ( MyKFGRI.bStopCountDown )
	{
		return "<local>CD_Survival.AlreadyPausedString</local>";
	}

	if ( WorldInfo.NetMode != NM_StandAlone && MyKFGRI.RemainingTime <= 5 )
	{
		return "<local>CD_Survival.LeftTimeErrorString</local>";
	}

	MyKFGRI.bStopCountDown = !MyKFGRI.bStopCountDown;

	if (bAutoPause && MyKFGRI.RemainingTime >= 60)
	{
		PausedRemainingTime = 60;
		PausedRemainingMinute = 0;
	}
	else
	{
		PausedRemainingTime = MyKFGRI.RemainingTime;
		PausedRemainingMinute = MyKFGRI.RemainingMinute;
	}
	
	ClearTimer( 'CloseTraderTimer' );
	`cdlog("Killed CloseTraderTimer", bLogControlledDifficulty);

	`cdlog("MyKFGRI.RemainingTime: "$ MyKFGRI.RemainingTime, bLogControlledDifficulty);
	`cdlog("MyKFGRI.RemainingMinute: "$ MyKFGRI.RemainingMinute, bLogControlledDifficulty);
	`cdlog("MyKFGRI.bStopCountDown: "$ MyKFGRI.bStopCountDown, bLogControlledDifficulty);

	return "<local>CD_Survival.PauseTraderString</local>";
}

function string UnpauseTraderTime()
{
	local name GameStateName;

	// Only process these commands in trader time
	GameStateName = GetStateName();
	if ( GameStateName != 'TraderOpen' )
	{
		return "<local>CD_Survival.TraderNotOpenString</local>";
	}

	if ( !MyKFGRI.bStopCountDown )
	{
		return "<local>CD_Survival.TraderNotPausedString</local>";
	}

	MyKFGRI.bStopCountDown = !MyKFGRI.bStopCountDown;

	MyKFGRI.RemainingTime = PausedRemainingTime;
	MyKFGRI.RemainingMinute = PausedRemainingMinute;
	SetTimer( MyKFGRI.RemainingTime, False, 'CloseTraderTimer' );
	`cdlog("Installed CloseTraderTimer at "$ MyKFGRI.RemainingTime $" (non-recurring)", bLogControlledDifficulty);

	`cdlog("MyKFGRI.RemainingTime: "$ MyKFGRI.RemainingTime, bLogControlledDifficulty);
	`cdlog("MyKFGRI.RemainingMinute: "$ MyKFGRI.RemainingMinute, bLogControlledDifficulty);
	`cdlog("MyKFGRI.bStopCountDown: "$ MyKFGRI.bStopCountDown, bLogControlledDifficulty);

	return "<local>CD_Survival.UnpauseTraderString</local>";
}

private function DisplayWaveStartMessageInChat()
{
	BroadcastCDEcho( "[Controlled Difficulty - " $ `CD_BUILD_TYPE $ "]");
	BroadcastCDEcho( ChatCommander.GetCDInfoChatString( "brief" ) );
}

private function DisplayDynamicSettingSummaryInChat()
{
	if ( DynamicSettingsBulletin != "" )
	{
		BroadcastCDEcho( "[CD - Dynamic Settings]\n" $ DynamicSettingsBulletin );
	}
}

/* a setting changed: into the history (#52), and the settings are checked again a moment later (#47) */
function NoteSettingChange( string Setting, string Before, string After )
{
	// ranking rule 2 (#60): a change of the challenge during the match
	// (AllowedPerks waits for the next map: this match keeps its perks)
	if ( WaveNum > 0 && !IsInState('MatchEnded') && IsCompetitiveSetting( Setting ) && !( Setting ~= "AllowedPerks" ) )
	{
		bCompetitiveChangeMidMatch = true;
		if ( InStr( "," $ CompetitiveChangesMidMatch $ ",", "," $ Setting $ "," ) == INDEX_NONE )
		{
			CompetitiveChangesMidMatch $= ( CompetitiveChangesMidMatch != "" ? "," : "" ) $ Setting;
		}
		`cdlog("Ranking: " $ Setting $ " changed during the match, the run is off the official ranking", true);
	}
	if ( SettingsHistory != None )
	{
		SettingsHistory.Add( LastSettingBy != "" ? LastSettingBy : "WebAdmin", Setting, Before, After );
	}
	if ( ConfigCheck != None )
	{
		SetTimer( 0.5, false, nameof(CheckSettingsAfterChange) );
	}
}

/* Does this setting change the challenge (spawns, zeds, economy, rules)? Unknown and new settings count as yes. */
function bool IsCompetitiveSetting( string Setting )
{
	return NonCompetitiveSettings.Find( Setting ) == INDEX_NONE;
}

/* The settings that change the challenge and are not at their default, other than those in the record's
   option string (SearchUniqueSettings) and its meta (cycle, MM, difficulty): "Name:Value;Name:Value" (#60) */
function string CompetitiveExtras()
{
	local int i;
	local CD_BasicSetting BS;
	local CD_DynamicSetting DS;
	local string OptName, Val, Def, S;

	for ( i = 0; i < AllSettings.Length; i++ )
	{
		OptName = AllSettings[i].GetOptionName();
		if ( !IsCompetitiveSetting( OptName ) || RecordedElsewhere.Find( OptName ) != INDEX_NONE )
		{
			continue;
		}
		if ( StageCount() > 0 && StageIgnoredSettings.Find( OptName ) != INDEX_NONE )
		{
			continue; // Boss Rush sets these itself: they do not make two runs different
		}
		if ( OptName ~= "TraderTime" && ActiveModule != None && ActiveModule.SetsTraderTime() )
		{
			continue;
		}
		Val = ( OptName ~= "AllowedPerks" ) ? MatchPerks : AllSettings[i].GetCurrentIndicator();
		BS = CD_BasicSetting( AllSettings[i] );
		DS = CD_DynamicSetting( AllSettings[i] );
		if ( BS != None )
		{
			Def = BS.DefaultSettingIndicator;
		}
		else if ( DS != None )
		{
			Def = string( DS.DefaultSettingValue );
		}
		else
		{
			continue;
		}
		if ( Val ~= Def || ( LooksNumeric( Val ) && LooksNumeric( Def ) && float( Val ) == float( Def ) ) )
		{
			continue;
		}
		// the record splits on "|" and the meta on spaces
		Val = Repl( Repl( Repl( Repl( Val, "|", "/" ), " ", "_" ), ";", "," ), "?", "" );
		S $= ( S != "" ? ";" : "" ) $ OptName $ ":" $ Val;
	}
	return S;
}

static function bool LooksNumeric( string S )
{
	return Len( S ) > 0 && InStr( "0123456789.-", Left( S, 1 ) ) != INDEX_NONE && InStr( S, "," ) == INDEX_NONE;
}

function CheckSettingsAfterChange()
{
	if ( ConfigCheck != None )
	{
		ConfigCheck.Report(true);
	}
}

/* !cdrestore n, and the WebAdmin restore button: the value from before change n goes back (#52) */
function string RestoreSetting( int n, string Who, optional bool bInGame )
{
	local string When, By, Setting, Before, After, Command;

	if ( SettingsHistory == None || !SettingsHistory.Get( n, When, By, Setting, Before, After ) )
	{
		return "<local>xVoteWebApp.HistoryNoEntry|" $ n $ "</local>";
	}
	Command = class'CD_SettingsCode'.static.WriteCommandForOption( AllSettings, Setting );
	if ( Command == "" )
	{
		return "<local>xVoteWebApp.HistoryNoEntry|" $ n $ "</local>";
	}
	SettingByOverride = Who $ " (#" $ n $ ")";
	ChatCommander.RunAsWebAdmin( Command @ Before, bInGame );
	SettingByOverride = "";
	return "<local>xVoteWebApp.HistoryRestored|" $ Setting $ "|" $ Before $ "</local>";
}

protected function bool ApplyStagedConfig( out string MessageToClients, const string BannerLine )
{
	local array<string> SettingChangeNotifications;
	local string TempString, HistBefore;
	local int i, PendingWaveNum;

	PendingWaveNum = WaveNum + 1;

	for ( i = 0; i < AllSettings.Length; i++ )
	{
		HistBefore = AllSettings[i].GetCurrentIndicator();
		TempString = AllSettings[i].CommitStagedChanges( PendingWaveNum );

		if ( TempString != "" )
		{
			SettingChangeNotifications.AddItem( TempString );
			RoomStandard.SettingCommitted( AllSettings[i] );
			NoteSettingChange( AllSettings[i].GetOptionName(), HistBefore, AllSettings[i].GetCurrentIndicator() );
			if ( HealthLog != None )
			{
				HealthLog.Note( "Setting: " $ AllSettings[i].GetOptionName() $ "=" $ AllSettings[i].GetCurrentIndicator() );
			}
		}
	}

	if ( 0 < SettingChangeNotifications.Length )
	{
		if ( "" != BannerLine )
		{
			SettingChangeNotifications.InsertItem( 0, BannerLine );
		}

		JoinArray(SettingChangeNotifications, MessageToClients, "\n");

		RoomStandard.Flush();

		return true;
	}

	return false;
}



/* ==============================================================================================================================
 *	Something Others
 * ============================================================================================================================== */

final function int GetEffectivePlayerCount( int HumanPlayers )
{
	// FakesMode (#9): add_with_humans counts the human players on top of the fakes
	return Max( 1, (0 < WaveSizeFakesInt ? WaveSizeFakesInt : 1) + (bFakesAddHumans ? HumanPlayers : 0) );
}

/* ZedReplace (#9) into ZedRepFrom / ZedRepTo */
function ParseZedReplace()
{
	local array<string> Pairs, AB;
	local int i, From;

	ZedRepFrom.Length = 0;
	ZedRepTo.Length = 0;
	if ( ZedReplace == "" || ZedReplace ~= "none" )
	{
		return;
	}
	ParseStringIntoArray( ZedReplace, Pairs, ",", true );
	for ( i = 0; i < Pairs.Length; i++ )
	{
		ParseStringIntoArray( Pairs[i], AB, ":", true );
		if ( AB.Length != 2 )
		{
			continue;
		}
		From = class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[0] );
		if ( From != INDEX_NONE && class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[1] ) != INDEX_NONE )
		{
			ZedRepFrom.AddItem( From );
			ZedRepTo.AddItem( AB[1] );
		}
	}
}

/* SpecialWave (#9) into SpecialWaveNums / SpecialWaveZeds */
function ParseSpecialWave()
{
	local array<string> Pairs, AB;
	local int i;

	SpecialWaveNums.Length = 0;
	SpecialWaveZeds.Length = 0;
	if ( SpecialWave == "" || SpecialWave ~= "none" )
	{
		return;
	}
	ParseStringIntoArray( SpecialWave, Pairs, ",", true );
	for ( i = 0; i < Pairs.Length; i++ )
	{
		ParseStringIntoArray( Pairs[i], AB, ":", true );
		if ( AB.Length == 2 && int(AB[0]) > 0 && class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[1] ) != INDEX_NONE )
		{
			SpecialWaveNums.AddItem( int(AB[0]) );
			SpecialWaveZeds.AddItem( AB[1] );
		}
	}
}

/* The zed a whole wave is made of (SpecialWave, #9), "" for a normal wave */
function string SpecialWaveZed( int Wave )
{
	local int k;

	k = SpecialWaveNums.Find( Wave );
	return ( k == INDEX_NONE ) ? "" : SpecialWaveZeds[k];
}

final function int GetEffectivePlayerCountForZedType( KFPawn_Monster P, int HumanPlayers )
{
	local int FakeValue;

	if ( P != none )
	{
		switch (P.LocalizationKey)
		{	
			case 'KFPawn_ZedFleshpoundKing':
			case 'KFPawn_ZedBloatKing':
			case 'KFPawn_ZedPatriarch':
			case 'KFPawn_ZedHans':				
			case 'KFPawn_ZedMatriarch':
				FakeValue = BossHPFakesInt;
				break;

			case 'KFPawn_ZedFleshpound':
				FakeValue = FleshpoundHPFakesInt;
				break;

			case 'KFPawn_ZedScrake':
				FakeValue = ScrakeHPFakesInt;
				break;

			case 'KFPawn_ZedFleshpoundMini':
				FakeValue = QuarterPoundHPFakesInt;
				break;

			default:
				FakeValue = TrashHPFakesInt;
		}
		if ( bFakesAddHumans )
		{
			FakeValue += HumanPlayers; // FakesMode (#9)
		}
	}
	else
	{
		`cdlog ("Warning - GetEffectivePlayerCountForZedType() was called for none.");
	}

	return max(1, FakeValue);
}

protected function LoadSpawnCycle( const out string OverrideSpawnCycle, out array<CD_AIWaveInfo> OutWaveInfos )
{
	// Assign a spawn definition array to CycleDefs (unless SpawnCycle=unmodded)
	if ( OverrideSpawnCycle == "ini" )
	{
		MaybeLoadIniWaveInfos();

		OutWaveInfos = IniWaveInfos;
	}
	else if ( OverrideSpawnCycle == "unmodded" )
	{
		`cdlog("LoadSpawnCycle: found "$OverrideSpawnCycle$", treating as noop", bLogControlledDifficulty);

		OutWaveInfos.Length = 0;
	}
	else
	{
		SpawnCycleCatalog.ParseSquadCyclePreset( OverrideSpawnCycle, GameLength, OutWaveInfos );
	}
}

private function ProgramSettingsForNextWave()
{
	local int i, NWN;
	local string s;
	local bool DynamicSettingsBulletinStarted;

	NWN = WaveNum + 1;
	DynamicSettingsBulletinStarted = false;
	DynamicSettingsBulletin = "";

	for ( i = 0; i < DynamicSettings.Length; i++ )
	{
		s = DynamicSettings[i].RegulateValue( NWN );
		if ( s != "" )
		{
			if ( DynamicSettingsBulletinStarted )
			{
				DynamicSettingsBulletin $= "\n";
			}
			DynamicSettingsBulletin $= s;
			DynamicSettingsBulletinStarted = true;
		}
	}
}

private function MaybeLoadIniWaveInfos()
{
	if ( !AlreadyLoadedIniWaveInfos )
	{
		AlreadyLoadedIniWaveInfos = true;

		if ( !SpawnCycleCatalog.ParseIniSquadCycle( SpawnCycleDefs, GameLength, IniWaveInfos ) )
		{
			IniWaveInfos.length = 0;
		}
	}
}

function CheckMapInfo()
{
	local KFMapInfo KFMI;
	
	KFMI = KFMapInfo(WorldInfo.GetMapInfo());
	
	if (KFMI == None)
	{
		SetTimer(1.0, false, nameof(CheckMapInfo));
		return;
	}
	
	KFMI.bUseRandomObjectives = false;
}

/* ==============================================================================================================================
 *	Chat Command & Broadcast System
 * ============================================================================================================================== */

function BroadcastTeam( Controller Sender, coerce string Msg, optional name Type ){	Broadcast(Sender, Msg, 'Say'); }

event Broadcast(Actor Sender, coerce string Msg, optional name Type)
{
	local PlayerReplicationInfo PRI;
	local string Line, Cmd;
	local int Route;

	if ( Type != 'Say' )
	{
		super.Broadcast(Sender, Msg, Type);
		return;
	}

	PRI = (Controller(Sender) != None) ? Controller(Sender).PlayerReplicationInfo : PlayerReplicationInfo(Sender);
	// Full-width "!cdinfo" (typed with the IME on) works like the half-width one.
	Line = class'CD_ChatText'.static.NormalizeChat(Msg);
	Cmd = Locs(Line);
	Route = ChatCommander.ChatRoute(Sender, Cmd);

	// A look-up, the player's own menu, a typo or a report: the line and the
	// answer go to the sender only (CD_ChatCommander.ViewKind).
	if ( Route == 2 )
	{
		if ( PlayerController(Sender) != None )
		{
			BroadcastHandler.BroadcastText(PRI, PlayerController(Sender), Msg, Type);
		}
		// the line as typed (case kept), for the reason of !cdreport
		ChatCommander.RawCommand = Line;
		ChatCommander.RunCDChatCommandIfAuthorized( Sender, Cmd );
		ChatCommander.RawCommand = "";
		return;
	}

	if ( ChatLog != None && PRI != None && !ChatLog.OnChat(PRI, Msg) )
	{
		// Muted (CD_ChatLog): only the sender sees the line.
		if ( PlayerController(Sender) != None )
		{
			BroadcastHandler.BroadcastText(PRI, PlayerController(Sender), Msg, Type);
		}
		if ( Route == 1 )
		{
			ChatCommander.RunCDChatCommandIfAuthorized( Sender, Cmd );
		}
		return;
	}

	super.Broadcast(Sender, Msg, Type);

	if ( Route == 0 && ChatTranslator != None && PRI != None )
	{
		ChatTranslator.OnChat(PRI, Msg);
	}
	if ( Route == 1 )
	{
		ChatCommander.RunCDChatCommandIfAuthorized( Sender, Cmd );
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

function BroadcastLocalizedEcho( coerce string MsgStr, optional name EchoType='CDEcho' )
{
	local CD_PlayerController CDPC;

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		CDPC.LocalizedClientMessage(MsgStr, EchoType);
	}
}

function BroadcastEcho( coerce string MsgStr, name Type)
{
	local PlayerController PC;

	foreach WorldInfo.AllControllers(class'PlayerController', PC)
	{
		BroadcastHandler.BroadcastText( None, PC, MsgStr, Type );
	}
}

function BroadcastCDEcho( coerce string MsgStr ){ BroadcastEcho(MsgStr, 'CDEcho'); }
function BroadcastRPWEcho( coerce string MsgStr ){ BroadcastEcho(MsgStr, 'RPWEcho'); }
function BroadcastSystem( coerce string MsgStr ){ BroadcastEcho(MsgStr, 'System'); }

function BroadcastPersonalEcho( coerce string MsgStr, name Type , KFPlayerController KFPC)
{
	local CD_PlayerController CDPC;
	CDPC = CD_PlayerController(KFPC);
	CDPC.TeamMessage(None , MsgStr, Type);
}

function BriefCycleAnalisis()
{
	local SpawnCycleAnalysis Analysis;

	Analysis = SpawnCycleAnalyzer.Analyze(SpawnCycle, WaveNum, WaveSizeFakesInt, GameLength, GameDifficulty, true);
	
	if( Analysis.bFailed )
	{
		BroadcastLocalizedEcho(Analysis.ErrorMessage, 'Console');
		return;
	}

	DisplayCycleAnalisisInHUD(SpawnCycle, Analysis.ShortMessage);
}

/* !cddiff: dynamic difficulty (#39) */
private function string GetDifficultyChatString()
{
	return DifficultyController != None ? DifficultyController.StatusText() : "";
}

private function string GetLeaderboardChatString()
{
	if ( !FeatureOn("leaderboard") )
	{
		return "<local>CD_Survival.FeatureOffMsg</local>leaderboard";
	}
	return (Leaderboard != None) ? Leaderboard.ChatText() : "";
}

private function string GetCDVersionChatString()
{
	// The credits of Blackout Edition and Combined Edition are in NOTICE.md.
	return "CD Evolved v" $ `CD_VERSION $ " by " $ `CD_AUTHOR;
}

/* ==============================================================================================================================
 *	Exec functions & related
 * ============================================================================================================================== */

exec function logControlledDifficulty( bool enabled )
{
	bLogControlledDifficulty = enabled;
	if ( SpawnCycleCatalog != None )
	{
		SpawnCycleCatalog.SetLogging( enabled );
	}
	`cdlog("Set bLogControlledDifficulty = "$bLogControlledDifficulty, true);
	default.bLogControlledDifficulty = bLogControlledDifficulty;
	RoomStandard.Save();
}

exec function AnalyzeVanillaCycle(int WaveIdx, int PlayerCount, optional int TryNum=1)
{
	local SpawnCycleAnalysis Analysis;
	Analysis = SpawnCycleAnalyzer.VanillaAnalyze(WaveIdx, PlayerCount, GameLength, GameDifficulty, TryNum);
	ChatCommander.BroadcastAnalysis(Analysis);
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

exec function EndCurrentWave()
{
	Ext_KillZeds();
	WaveEnded(WEC_WaveWon);
	bUsedEndCurrentWave = true;
}

/*
 * Practice mode (#29): Wave is played again and again; a wipe retries it at once (with the
 * checkpoint of #1) and a cleared wave comes back after the trader. 0 turns it off.
 * Returns the message for the chat.
 */
function string SetPracticeWave(int Wave)
{
	if ( Wave <= 0 )
	{
		if ( PracticeWave == 0 )
		{
			return "<local>CD_Survival.PracticeOffAlreadyMsg</local>";
		}
		PracticeWave = 0;
		return "<local>CD_Survival.PracticeOffMsg</local>";
	}
	if ( Wave >= WaveMax )
	{
		return "<local>CD_Survival.PracticeRangeMsg</local>" $ (WaveMax - 1);
	}
	if ( MyKFGRI != None && MyKFGRI.bWaveIsActive )
	{
		return "<local>CD_Survival.PracticeWaitMsg</local>";
	}
	PracticeWave = Wave;
	bUsedPractice = true;
	if ( MyKFGRI != None && MyKFGRI.bMatchHasBegun )
	{
		// in the trader: the next wave is the practice wave
		WaveNum = Wave - 1;
		MyKFGRI.WaveNum = WaveNum;
	}
	if ( HealthLog != None )
	{
		HealthLog.Note( "Practice mode: wave " $ Wave );
	}
	return "<local>CD_Survival.PracticeOnMsg</local>" $ Wave;
}

exec function SetWave(byte NewWaveNum)
{
	if(NewWaveNum > 0)
	{
		super.SetWave(NewWaveNum);
		Ext_KillZeds();
		bUsedSetWave = true;
	}
}

/* The admin's command: the match counts as won with a cheat */
exec function WinMatch()
{
	bUsedWinMatch = true;
	WinTheMatch();
}

/* Ends the match as a victory. The game does it itself when there is no boss (DisableBoss) */
function WinTheMatch()
{
	local CD_PlayerController CDPC;

	bMatchWon = true;
	Ext_KillZeds();

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
		CDPC.PlayLargeKillSound();
	
	super.WinMatch();
}

//	Toggle SolePerksSystem
exec function SolePerksSystem(bool bEnable)
{
	if(CDGRI != none)
	{
		bSolePerksSystem = bEnable;
		CDGRI.bEnableSolePerksSystem = bEnable;
		CDGRI.SaveConfig();
		BroadcastCDEcho("[Admin] SolePerksSystem:" @ string(CDGRI.bEnableSolePerksSystem));
	}
}

/* --------------------------------------------------------------------------------------------------------------------------------- */

/* ==============================================================================================================================
 *	Additional Contents
 * ============================================================================================================================== */

function DecideDash(){ ModTraderDash(GetStateName() == 'TraderOpen'); }

function ModTraderDash(bool bDash)
{
	local KFPlayerController KFPC;
	local KFPawn Player;

	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		Player = KFPawn(KFPC.Pawn);
		if(Player!=None)
		{
			if ( bDash && KFWeap_Edged_Knife(Player.Weapon)!=None ) Player.GroundSpeed = 364364.0f;
			else Player.UpdateGroundSpeed();
		}
	}
}

function KFPawn LocatedSpawn(string ZedName, class<KFPawn> SpawnClass, vector SpawnLoc, rotator SpawnRot, optional KFPlayerController KFPC, optional bool AvoidOverride)
{
	local KFPawn KFP;
	local class<KFMonsterDifficultyInfo> RegularDS;
	local byte RageMode;

	// crash fix (#24): spawn the game's own class (a direct Spawn makes no elite roll)
	if ( class<KFPawn_Monster>(SpawnClass) != None )
	{
		SpawnClass = class'CD_SpawnManager'.static.VanillaZedClass( class<KFPawn_Monster>(SpawnClass), RegularDS, RageMode );
	}

	KFP = Spawn(SpawnClass, , , SpawnLoc, SpawnRot,,);

	if ( KFP != None && RageMode != 0 )
	{
		KFP.ControllerClass = ( RageMode == 1 ) ? class'CD_AIController_FP_RS' : class<AIController>(class'CD_AIController_FP_NRS');
	}

	if ( KFP != None )
	{
		if(KFPC.PlayerReplicationinfo.bOnlySpectator)
		{
			if( KFPC.Pawn != none )
           		KFPC.Pawn.Destroy();

            if( KFP.Controller != none )
				KFP.Controller.Destroy();
            
            SetTeam( KFPC, Teams[1] );
            KFPC.Possess( KFP, false );
            KFPC.ServerCamera( 'ThirdPerson' );

            KFP.SetPhysics(PHYS_Falling);

            return KFP;
		}

		else if (KFPawn_Monster(KFP) != none)
		{
			KFPawn_Monster(KFP).bDebug_SpawnedThroughCheat = true;
		}
		KFP.SetPhysics(PHYS_Falling);
		SetMonsterDefaults( KFPawn_Monster(KFP));
        if( KFP.Controller != none && KFAIController(KFP.Controller) != none )
        {
            GetAIDirector().AIList.AddItem( KFAIController(KFP.Controller) );
        }
	}
	else
	{
		GameInfo_CDCP.Print("Failed to spawn! Log: Params readeing:: ZedName = " $ ZedName $ ", SpawnClass = " $ string(SpawnClass) $ ", KFPawn = " $ string(KFP));
	}

	return KFP;
}

function KFPawn CD_SpawnZed(string ZedName, KFPlayerController KFPC, optional float Distance = 200.f)
{
	local class<KFPawn> SpawnClass;
	local vector SpawnLoc;
	local rotator SpawnRot;
	local bool albino, rage, versus;

	albino = SpawnCycleAnalyzer.HandleZedMod(ZedName, "*");
	rage = (!albino && SpawnCycleAnalyzer.HandleZedMod(ZedName, "!"));
	versus = SpawnCycleAnalyzer.HandleZedMod(ZedName, "vs");
	SpawnClass = class'CD_ZedNameUtils'.static.GetZedClassFromName(ZedName, albino, rage, versus);

	if ( KFPC.Pawn != None )
	{
		SpawnLoc = KFPC.Pawn.Location;
		SpawnLoc += Distance * Vector(KFPC.Pawn.Rotation) + vect(0,0,1) * 15;
		SpawnRot.Yaw = KFPC.Pawn.Rotation.Yaw + 32768;
	}
	else 
	{
		SpawnLoc = FindPlayerStart(KFPC).Location;
	}

	return LocatedSpawn(ZedName, SpawnClass, SpawnLoc, SpawnRot, KFPC);
}

function CD_SpawnAI(string ZedName, KFPlayerController KFPC, optional float Distance = 500.f)
{
	local KFPawn Zed;

	Zed = CD_SpawnZed( ZedName, KFPC, Distance);

	if ( Zed != None )
	{
		Zed.SpawnDefaultController();
		if( KFAIController(Zed.Controller) != none )
		{
			KFAIController( Zed.Controller ).SetTeam(1);
		}
	}
}

function Ext_KillZeds()
{
	local KFPawn_Monster AIP;
	ForEach WorldInfo.AllPawns(class'KFPawn_Monster', AIP)
	{
		if ( AIP.Health > 0 && PlayerController(AIP.Controller) == none)
			AIP.Died(none , none, AIP.Location);
	}
}

function DeactivateSpawners(bool bDeactivate)
{
	local KFSpawner Spawner;

	foreach WorldInfo.AllActors( class'KFSpawner', Spawner )
	{
		Spawner.CoolDownTime = bDeactivate ? 2147484000.f : Spawner.default.CoolDownTime;
		Spawner.MaxStayActiveTime = bDeactivate ? 1.f : Spawner.default.MaxStayActiveTime;
		if(bDeactivate) Spawner.DeactivateSpawner();
		else Spawner.ActivateSpawner();
	}
}

/* A cleared run. Every one is kept; those outside the record conditions are a reference, off the rankings (CD_Leaderboard.OffReasons) */
function CDRecord()
{
	local string Result;
	local KFPlayerController KFPC;
	local KFPlayerReplicationInfo KFPRI;

	if ( bIsUTM || RecordStore == None )
	{
		return;
	}
	Result = TimeStamp() $ "|" $
			 WorldInfo.GetMapName( true ) $ "|" $
			 RecordCycle() $ "|" $
			 MaxMonsters$ "|" $
			 SearchUniqueSettings() $ "|";

	foreach WorldInfo.AllControllers(Class'KFPlayerController', KFPC)
	{
		if(KFPC.PlayerReplicationInfo.bOnlySpectator || KFPC.PlayerReplicationInfo.bWaitingPlayer) continue;

		KFPRI = KFPlayerReplicationInfo(KFPC.PlayerReplicationInfo);
		if(KFPRI == None) continue;

		Result $= ConvertID(KFPRI.UniqueId) @ ":" @ GetPerkStr(KFPC.GetPerk().GetPerkClass()) @ ":" @ Repl(KFPRI.PlayerName, "|", "/") $ "|";
	}

	// difficulty, wave time, challenge score ... for the leaderboard (#13)
	if (Leaderboard != None)
	{
		Result $= Leaderboard.BuildMeta() $ "|";
	}

	Recorder.RegisterRecord(Result);

	if (Leaderboard != None)
	{
		if ( FeatureOn("leaderboard") )
		{
			Leaderboard.NewRecord(RecordStore.Clears.Length - 1);
		}
	}
}

static function string ConvertID(UniqueNetId ID)
{
	local string IDHexStr;

	IDHexStr = class'OnlineSubsystem'.static.UniqueNetIdToString(ID);
	IDHexStr = Right(IDHexStr, 8);

	return string(class'CD_Object'.static.HexToInt(IDHexStr));
}

/* The value of a setting in the wave that makes a clear, as a record of this match would have it: settings
   from a table or a formula change with the wave and the players. Now is the value of the current wave. */
function float ClearValue( string OptionName, float Now )
{
	local CD_DynamicSetting DS;
	local int i, Last;

	Last = StageCount() > 0 ? int( WaveMax ) : WaveMax - 1;
	if ( WaveNum >= Last )
	{
		return Now;
	}
	for ( i = 0; i < AllSettings.Length; i++ )
	{
		DS = CD_DynamicSetting( AllSettings[i] );
		if ( DS != None && DS.GetOptionName() ~= OptionName )
		{
			return DS.ValueFor( Last, NumPlayers + DebugExtraProgramPlayers );
		}
	}
	return Now;
}

/* The settings that are not at their default, as a record has them. The numbers decide which ones are named;
   bAhead: with the numbers of the wave that makes a clear, to look for records before it is reached */
function string SearchUniqueSettings( optional bool bAhead )
{
	local string Result;

	Result = "?";

	if(GameLength != GL_Long) Result $= "GameLength=" $ string(GameLength) $ "?";
	if(!AlbinoAlphasBool) Result $= "AlbinoAlphas=False?";
	if(!AlbinoCrawlersBool) Result $= "AlbinoCrawlers=False?";
	if(!AlbinoGorefastsBool) Result $= "AlbinoGorefasts=False?";
	if(!bDisableRobots) Result $= "DisableRobots=False?";
	if(FleshpoundRageSpawnsBool) Result $= "FleshpoundRageSpawns=True?";
	if(StartingWeaponTierInt != 1) Result $= "StartingWeaponTier=" $ StartingWeaponTier $"?";
	if(!bStartwithFullAmmo) Result $= "StartwithFullAmmo=False?";
	if(bStartwithFullArmor) Result $= "StartwithFullArmor=True?";
	if(!bStartwithFullGrenade) Result $= "StartwithFullGrenade=False?";
	if(Round(bAhead ? ClearValue("CohortSize", CohortSizeInt) : float(CohortSizeInt)) != 0) Result $= "CohortSize=" $ CohortSize $ "?";
	if(Round(bAhead ? ClearValue("WaveSizeFakes", WaveSizeFakesInt) : float(WaveSizeFakesInt)) != 12) Result $= "WaveSizeFakes=" $ WaveSizeFakes $ "?";
	if((bAhead ? ClearValue("SpawnMod", SpawnModFloat) : SpawnModFloat) != 0.f) Result $= "SpawnMod=" $ SpawnMod $ "?";
	if((bAhead ? ClearValue("SpawnPoll", SpawnPollFloat) : SpawnPollFloat) != 1.f) Result $= "SpawnPoll=" $ SpawnPoll $ "?";
	if(Round(bAhead ? ClearValue("ScrakeHPFakes", ScrakeHPFakesInt) : float(ScrakeHPFakesInt)) != 6) Result $= "ScrakeHPFakes=" $ ScrakeHPFakes $ "?";
	if(Round(bAhead ? ClearValue("FleshpoundHPFakes", FleshpoundHPFakesInt) : float(FleshpoundHPFakesInt)) != 6) Result $= "FleshpoundHPFakes=" $ FleshpoundHPFakes $ "?";
	if(Round(bAhead ? ClearValue("QuarterPoundHPFakes", QuarterpoundHPFakesInt) : float(QuarterpoundHPFakesInt)) != 6) Result $= "QuarterpoundHPFakes=" $ QuarterpoundHPFakes $ "?";
	if(Round(bAhead ? ClearValue("TrashHPFakes", TrashHPFakesInt) : float(TrashHPFakesInt)) != 6) Result $= "TrashHPFakes=" $ TrashHPFakes $ "?";
	if(!ZedsTeleportCloserBool) Result $= "ZedTeleportCloser=" $ ZedsTeleportCloserBool $ "?";

	return Result;
}

static function string GetPerkStr(class<KFPerk> Perk)
{
	switch(Perk)
	{
		case class'KFPerk_Berserker':		return "Zerk";
		case class'KFPerk_Commando':		return "Com";
		case class'KFPerk_Support':			return "Sup";
		case class'KFPerk_FieldMedic':		return "Med";
		case class'KFPerk_Firebug':			return "Bug";
		case class'KFPerk_Demolitionist':	return "Demo";
		case class'KFPerk_Gunslinger':		return "GS";
		case class'KFPerk_Sharpshooter':	return "SS";
		case class'KFPerk_Swat':			return "Swat";
		case class'KFPerk_Survivalist':		return "Surv";
		default: return "unknown";
	}
}

/* The lowest HP fakes of the large zeds now, -1 when all are the usual 6 or more (CD_Leaderboard.LowHPFakes) */
function int LowHPFakes()
{
	local int Low;

	Low = Min( ScrakeHPFakesInt, Min( FleshpoundHPFakesInt, QuarterPoundHPFakesInt ) );
	return Low < class'CD_Leaderboard'.const.USUAL_HPF ? Low : -1;
}

/* MaxMonsters as the next wave (or this one) has it with the players here, for the welcome screen */
function int EffectiveMM()
{
	local int i, V, n;
	local CD_DynamicSetting_MaxMonsters DS;

	V = MaxMonstersInt;
	n = Max( 1, NumPlayers );
	for ( i = 0; i < AllSettings.Length; i++ )
	{
		DS = CD_DynamicSetting_MaxMonsters( AllSettings[i] );
		if ( DS != None )
		{
			V = Round( DS.ValueFor( Clamp( IsWaveActive() ? WaveNum : WaveNum + 1, 1, WaveMax ), n ) );
			break;
		}
	}
	return NumberOfMM( V, n );
}

/* MaxMonsters=0 leaves it to KF2: the number KF2 takes then */
function int NumberOfMM( int V, int Players )
{
	return V > 0 ? V : class'KFAISpawnManager'.default.PerDifficultyMaxMonsters[Clamp( int( GameDifficulty ), 0, 3 )].MaxMonsters[Clamp( Players, 1, 6 ) - 1];
}

function bool IsAdmin(PlayerController PC)
{
	local CD_PlayerController CDPC;

	CDPC = CD_PlayerController(PC);
	return CDPC.GetCDPRI().AuthorityLevel > 3;
}

function CD_BuyAmmo(string Value, KFPlayerController KFPC)
{
	local CD_DroppedPickup Pickup;
	local int i, failed, payment, idx;

	if(!MyKFGRI.bTraderIsOpen)
	{
		BroadcastLocalizedEcho("<local>CD_Survival.TraderNotOpenString</local>");
		return;
	}

	if(PickupTracker != none)
	{
		//	for commando to fill fal
		if(Value == "fal")
		{
			if(AuthorityHandler.bAntiOvercap)
			{
				BroadcastLocalizedEcho("<local>CD_Survival.ErrorPrefix</local>AntiOvercap=true", 'UMEcho');
			}

			//	only for commando
			else if(KFPC.GetPerk().GetPerkClass() != class'KFPerk_Commando')
			{
				BroadcastLocalizedEcho("<local>CD_Survival.ErrorPrefix</local><local>CD_Survival.NotCommandoErrorMsg</local>", 'UMEcho');
				return;
			}

			//	Dropped Weapons
			for(i=0; i<PickupTracker.WeaponPickupRegistry.length; i++)
			{
				//	choose FAL
				if(PickupTracker.WeaponPickupRegistry[i].KFWClass == class'KFWeap_AssaultRifle_FNFal')
				{
					Pickup = PickupTracker.WeaponPickupRegistry[i].KFDP;

					//	skip client anti overcap
					idx = PickupSettings.Find('PRI', Pickup.Instigator.Controller.PlayerReplicationInfo);
					if(idx == INDEX_NONE || PickupSettings[idx].bAntiOvercap)
					{
						continue;
					}

					//	purchase and fill
					CD_BuyAmmo_Core(KFWeapon(Pickup.Inventory), KFPC, failed, payment);
					Pickup.UpdateInformation();
				}
			}
		}

		//	general: buy ammo for own weapons
		else
		{
			//	Dropped Weapons
			for(i=0; i<PickupTracker.WeaponPickupRegistry.length; i++)
			{
				//	choose OWN weapons
				if(PickupTracker.WeaponPickupRegistry[i].OrigOwnerPRI == KFPC.PlayerReplicationInfo)
				{
					Pickup = PickupTracker.WeaponPickupRegistry[i].KFDP;
					CD_BuyAmmo_Core(KFWeapon(Pickup.Inventory), KFPC, failed, payment);
					Pickup.UpdateInformation();
				}
			}
		}

		if ( failed > 0 ) CD_PlayerController(KFPC).LocalizedClientMessage("<local>CD_Survival.DoshShortageString</local>\n<local>CD_Survival.FailCountString</local>" @ string(failed), 'UMEcho');
		else if ( payment == 0 ) CD_PlayerController(KFPC).ShowMessageBar('Game', "<local>CD_Survival.FillNothingMsg</local>", , true);
		else if ( Value == "fal" ) BroadcastLocalizedEcho("<local>CD_Survival.FillFalMsg</local>");
		else CD_PlayerController(KFPC).ShowMessageBar('Game', "<local>CD_Survival.FillSuccessMsg</local>", , true);
	}
}

function CD_BuyAmmo_Core(KFWeapon Weap, KFPlayerController KFPC, out int failed, out int payment)
{
	if(Weap != none)
	{
		if( KFPlayerReplicationInfo(KFPC.PlayerReplicationInfo).Score >= AmmoPrice(Weap) )
		{
		// pay
			KFPlayerReplicationInfo(KFPC.PlayerReplicationInfo).Score -= AmmoPrice(Weap);

		// total payment
	        payment += AmmoPrice(Weap);

		// Modify Magazine Size
			Weap.InitializeAmmoCapacity(/*optional*/, KFPC.GetPerk());

		// fill ammo
			Weap.AmmoCount[0] = Weap.MagazineCapacity[0];
			Weap.AmmoCount[1] = Weap.MagazineCapacity[1];
	        Weap.AddAmmo(Weap.GetMaxAmmoAmount(0));
	        Weap.AddSecondaryAmmo(Weap.GetMaxAmmoAmount(1));        
	    }
	    else failed += 1;
	}
}

/* GetPrice at this match's ammo price (Hardcore raises it) */
function int AmmoPrice(KFWeapon W)
{
	return FCeil(GetPrice(W) * MyKFGRI.GameAmmoCostScale);
}

static function int GetPrice(KFWeapon W)
{
	local int i, price, ammo, MagPrice;
	local class<KFWeaponDefinition> WeapDef;

	price = 0;
	for(i=0; i<2; i++)
	{
		if(W.class.default.MagazineCapacity[i] <= 0) // Avoid dividing by zero
			continue;

		WeapDef = class<KFDamageType>(W.class.default.InstantHitDamageTypes[3]).default.WeaponDef;
		ammo = W.MagazineCapacity[i] - W.AmmoCount[i] + W.SpareAmmoCapacity[i] - W.SpareAmmoCount[i]; // to buy
		MagPrice = (i==0 ? WeapDef.default.AmmoPricePerMag : WeapDef.default.SecondaryAmmoMagPrice); // Default mag price
		price += ammo * MagPrice / W.class.default.MagazineCapacity[i]; // price to consume
	}

	return Max(price, 0); // Don't return a negative value.
}

private final function CheckOvercaps()
{
	local Inventory Inv;
	local KFPlayerController KFPC;
	local KFDroppedPickup KFDP;
	local KFWeapon KFW;
	local KFPawn Player;
	local int idx;

	//	For Pickup
	foreach DynamicActors(class'KFDroppedPickup', KFDP)
	{
		KFPC = KFPlayerController(KFDP.Instigator.Controller);

		if(!AuthorityHandler.bAntiOvercap)
		{
			idx = PickupSettings.Find('PRI', KFPC.PlayerReplicationInfo);
			if( idx == INDEX_NONE || !PickupSettings[idx].bAntiOvercap )
				continue;
		}

		KFW = KFWeapon(KFDP.Inventory);

		if(KFPC != none && KFW != none)
			CheckOvercap_Core(KFW, KFPC.GetPerk());
	}

	//	For Inventory
	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if(!AuthorityHandler.bAntiOvercap)
		{
			idx = PickupSettings.Find('PRI', KFPC.PlayerReplicationInfo);
			if( idx == INDEX_NONE || !PickupSettings[idx].bAntiOvercap )
				continue;
		}

		Player = KFPawn(KFPC.Pawn);

		if(Player != none)
		{
			for(Inv=Player.InvManager.InventoryChain; Inv!=None; Inv=Inv.Inventory)
			{
				KFW = KFWeapon(Inv);

				if(KFW != none)
					CheckOvercap_Core(KFW, KFPC.GetPerk());
			}
		}	
	}
}

private final function CheckOvercap_Core(KFWeapon KFW, KFPerk Perk)
{
	local int OrigMagAmmo, OrigSpareAmmo, MagCapacity, SpareCapacity;

	OrigMagAmmo = KFW.AmmoCount[0];
	OrigSpareAmmo = KFW.SpareAmmoCount[0];
	MagCapacity = KFW.default.MagazineCapacity[0];
	SpareCapacity = KFW.default.SpareAmmoCapacity[0];

	Perk.ModifyMagSizeAndNumber(KFW, MagCapacity);
	Perk.ModifyMaxSpareAmmoAmount(KFW, SpareCapacity);

	KFW.AmmoCount[0] = Min(OrigMagAmmo, MagCapacity);
	KFW.SpareAmmoCount[0] = Min(OrigSpareAmmo, SpareCapacity);
}

function DisableDispawnMine()
{
	local KFProj_Mine_Reconstructor Mine;

	foreach TouchingActors( class'KFProj_Mine_Reconstructor', Mine )
	{
		if(Mine.Lifespan != MaxInt)
			Mine.Lifespan = MaxInt;
	}
}

/* The settings as the lobby, the welcome screen, the scoreboard and the result screen print them. Tables and
   formulas change with the players and the wave, so this runs with UpdateRankInfo too */
function PublishShownSettings()
{
	local CDInfoForFrontend P;
	local bool bNow;

	bNow = IsWaveActive() || CDGRI.bMatchIsOver;
	P = CDGRI.CDInfoParams;
	P.MM = ShownSetting( "MaxMonsters", MaxMonsters, bNow );
	P.CS = ShownSetting( "CohortSize", CohortSize, bNow );
	P.SP = ShownSetting( "SpawnPoll", SpawnPoll, bNow );
	P.WSF = ShownSetting( "WaveSizeFakes", WaveSizeFakes, bNow );
	P.SM = ShownSetting( "SpawnMod", SpawnMod, bNow );
	P.THPF = ShownSetting( "TrashHPFakes", TrashHPFakes, bNow );
	P.QPHPF = ShownSetting( "QuarterPoundHPFakes", QuarterPoundHPFakes, bNow );
	P.FPHPF = ShownSetting( "FleshpoundHPFakes", FleshpoundHPFakes, bNow );
	P.SCHPF = ShownSetting( "ScrakeHPFakes", ScrakeHPFakes, bNow );
	if ( P != CDGRI.CDInfoParams )
	{
		CDGRI.CDInfoParams = P;
	}
}

/* CD_DynamicSetting.ShownValue of a setting; Ind, its text, when it is none of those */
function string ShownSetting( string OptionName, string Ind, bool bInEffect )
{
	local int i;

	for ( i = 0; i < DynamicSettings.Length; i++ )
	{
		if ( DynamicSettings[i].GetOptionName() ~= OptionName )
		{
			return DynamicSettings[i].ShownValue( bInEffect );
		}
	}
	return Ind;
}

//	Reflesh → Refresh... :o
function RefleshWebInfo()
{
	if(CDGRI != none)
	{
		CDGRI.CDInfoParams.SC = SpawnCycle;
		PublishShownSettings();
		CDGRI.CDInfoParams.CHSPP = bCountHeadshotsPerPellet;
		UpdateCycleRating();
		if ( DifficultyController != None )
		{
			DifficultyController.PublishHUD();
		}
	}
}

/* The current cycle's difficulty for the lobby, the welcome screen and the result screen:
   Tier and score at the baseline (the same as the tier list and !cdscore) and how many
   times KF2's own Hell on Earth it is.  unmodded is KF2's own spawning at this difficulty. */
function UpdateCycleRating()
{
	local CD_CycleScorer Scorer;
	local CD_CycleScorer.CycleScore S;
	local array<string> Defs;
	local int Index;

	if ( CDGRI == None || SpawnCycleCatalog == None )
	{
		return;
	}
	Scorer = SpawnCycleCatalog.GetScorer();
	if ( SpawnCycle ~= "unmodded" )
	{
		S.bValid = true;
		S.Score = Scorer.KF2Ref[Clamp(Round(GameDifficulty), 0, 3)];
		S.Tier = Scorer.TierFor(S.Score);
	}
	else if ( SpawnCycle ~= "ini" )
	{
		Defs = SpawnCycleDefs;
		S = Scorer.ScoreDefs(Defs, Scorer.GetBaseline());
	}
	else
	{
		Index = SpawnCycleCatalog.FindPresetIndex(SpawnCycle);
		if ( Index != INDEX_NONE )
		{
			SpawnCycleCatalog.GetPresetScore(Index, S);
		}
	}
	if ( !S.bValid )
	{
		CDGRI.CycleTier = "";
		CDGRI.CycleScore = "";
		CDGRI.CycleVsHoE = "";
		return;
	}
	CDGRI.CycleTier = S.Tier;
	CDGRI.CycleScore = class'CD_CycleScorer'.static.FormatScore(S.Score);
	CDGRI.CycleVsHoE = Scorer.VsHoE(S.Score);
}

function SpawnDoshDrone(CD_PlayerController CDPC)
{
	local vector StartTrace, EndTrace, RealStartLoc, AimDir;
	local ImpactInfo TestImpact;
	local vector DirA, DirB;
	local Quat Q;
    local CD_Pawn_DoshDrone SpawnedActor;
    local KFWeapon KFW;
    local int SpawnCost;

    if(MyKFGRI.bWaveIsActive)
    {
    	BroadcastLocalizedEcho("<local>CD_Survival.CurrentlyUnavailableMsg</local>");
    	return;
    }

    SpawnCost = class'KFGameContent.KFWeap_AssaultRifle_Doshinegun'.default.DoshCost * (class'CustomWeap_DoshDrone'.default.MagazineCapacity[0] + class'CD_Pawn_DoshDrone'.default.DetonateNumberOfProjectiles);
    if(SpawnCost > CDPC.GetCDPRI().Score)
    {
    	CDPC.ShowDoshShortage(SpawnCost);
    	return;
    }

	KFW = KFWeapon(CDPC.Pawn.Weapon);
	if(KFW == none)
	{
		return;
	}

	StartTrace = KFW.Location; //KFW.GetSafeStartTraceLocation();
	AimDir = Vector(KFW.GetAdjustedAim( StartTrace ));
	RealStartLoc = KFW.GetPhysicalFireStartLoc(AimDir);

	if( StartTrace != RealStartLoc )
	{
		EndTrace = StartTrace + AimDir * KFW.GetTraceRange();
		TestImpact = KFW.CalcWeaponFire( StartTrace, EndTrace );
		DirB = AimDir;
		AimDir = Normal(TestImpact.HitLocation - RealStartLoc);
		DirA = AimDir;
		if ( (DirA dot DirB) < KFW.MaxAimAdjust_Cos )
		{
			Q = QuatFromAxisAndAngle(Normal(DirB cross DirA), KFW.MaxAimAdjust_Angle);
			AimDir = QuatRotateVector(Q,DirB);
		}
	}

	SpawnedActor = Spawn(class'CD_Pawn_DoshDrone', self,, RealStartLoc + (class'KFGameContent.KFWeap_HRG_Warthog'.default.TurretSpawnOffset >> KFW.Rotation), KFW.Rotation,,true);
	
	if( SpawnedActor != none )
	{
		SpawnedActor.OwnerPawn = CDPC.Pawn;
		SpawnedActor.SetPhysics(PHYS_Falling);
		SpawnedActor.Velocity = AimDir * class'KFGameContent.KFWeap_HRG_Warthog'.default.ThrowStrength;
		SpawnedActor.UpdateInstigator(KFW.Instigator);
		SpawnedActor.SetTurretState(ETS_Throw);

		CDPC.GetCDPRI().Score -= SpawnCost;
	}
}

function GetDoshinegun(KFPlayerController KFPC)
{
	local Inventory Inv;
	local KFPlayerReplicationInfo KFPRI;

	KFPRI = KFPlayerReplicationInfo(KFPC.PlayerReplicationInfo);
	if(KFPC == none || KFPC.Pawn == none || KFPRI == none)
		return;

	for(Inv=KFPC.Pawn.InvManager.InventoryChain; Inv!=None; Inv=Inv.Inventory)
	{
		if(Inv.ItemName == class'CustomWeap_AssaultRifle_Doshinegun'.default.ItemName)
		{
			KFPRI.Score += KFWeapon(Inv).Ammocount[0]*class'CustomWeap_AssaultRifle_Doshinegun'.default.DoshCost;
			KFPC.Pawn.InvManager.RemoveFromInventory(Inv);
			return;
		}
	}

	if(GetStateName() == 'TraderOpen' || GetStateName() == 'MatchEnded')
	{
		if(KFPRI.Score>=400)
		{
			KFPRI.Score -= 400;

			if(GetStateName() == 'MatchEnded' && CD_PlayerReplicationInfo(KFPRI).AuthorityLevel > 1)
			{
				KFPC.Pawn.CreateInventory(class'CustomWeap_AssaultRifle_Doshinegun_Kriss');
				for(Inv=KFPC.Pawn.InvManager.InventoryChain; Inv!=None; Inv=Inv.Inventory)
				{
					if(Inv.ItemName == class'KFGameContent.KFWeap_AssaultRifle_Doshinegun'.default.ItemName)
						KFWeapon(Inv).Ammocount[0] = 20;
				}
			}

			else
				KFPC.Pawn.CreateInventory(class'CustomWeap_AssaultRifle_Doshinegun');
		}
		else
		{
			CD_PlayerController(KFPC).ShowLocalizedPopup("<local>CD_Survival.DoshShortageTitle</local>", "<local>CD_Survival.DoshinegunPriceMsg</local>");
		}
	}
	else
	{
		BroadcastLocalizedEcho("<local>CD_Survival.CurrentlyUnavailableMsg</local>");
	}
}

/* The match is over: the results or the map vote, as the server and each player chose (CD_BasicSetting_MatchEndResults) */
function ShowResultMenu()
{
	local CD_PlayerController CDPC;

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		xMut.ShowMapVote(bEndedInVictory ? 'MatchWon' : 'MatchLost', CDPC);
	}
}

function string SetMaxUpgrade(int Count)
{
	CDGRI.MaxUpgrade = Max(0, Count);
	MaxUpgrade = CDGRI.MaxUpgrade;
	RoomStandard.ExtraChanged( "MaxUpgrade", true );
	RefleshWebInfo();
	return "MaxUpgradeCount=" $ string(CDGRI.MaxUpgrade);
}

function SetAntiOvercap(bool bAnti)
{
	AuthorityHandler.bAntiOvercap = bAnti;
	RoomStandard.ExtraChanged( "AntiOvercap", true );
	ResynchSettings();
	RefleshWebInfo();
}

function ServerAssignAdmin(CD_PlayerController CDPC)
{
	local bool bCurrentAdmin;
	local string ID;

	bCurrentAdmin = CDPC.PlayerReplicationinfo.bAdmin;

	if(bCurrentAdmin)
	{
		ID = class'CD_Object'.static.GetSteamID(CDPC.GetCDPRI().UniqueId);
		AuthorityHandler.AuthorizeUser(ID, 4);
		SynchSettings(CDPC);
		CDPC.LocalizedClientMessage("<local>CD_Survival.SavedString</local>\n" $ ID, 'UMEcho');
	}

	else if(IsAdmin(CDPC))
	{
		CDPC.PlayerReplicationinfo.bAdmin = true;
		CDPC.LocalizedClientMessage("<local>CD_Survival.AdminAcceptMsg</local>", 'UMEcho');
	}

	else
		CDPC.LocalizedClientMessage("<local>CD_Survival.AdminDenyMsg</local>", 'UMEcho');
}

function ReceivePickupInfo(CD_PlayerController CDPC, bool bDisableOthers, bool bDropLocked, bool bDisableLow, bool bAntiOvercap)
{
	local PlayerReplicationinfo PRI;
	local int index;
	local PickupSetting PS;

	PRI = CDPC.PlayerReplicationinfo;
	index = PickupSettings.Find('PRI', PRI);

	if(index == INDEX_NONE)
	{
		PS.DisableOthers = bDisableOthers;
		PS.DropLocked = bDropLocked;
		PS.DisableLowAmmo = bDisableLow;
		PS.bAntiOvercap = bAntiOvercap;
		PS.PRI = PRI;
		PickupSettings.AddItem(PS);
	}
	else
	{
		PickupSettings[index].DisableOthers = bDisableOthers;
		PickupSettings[index].DropLocked = bDropLocked;
		PickupSettings[index].DisableLowAmmo = bDisableLow;
		PickupSettings[index].bAntiOvercap = bAntiOvercap;
	}

	SetTimer(1.f, false, 'RefreshUnglowPickup');
}

function RefreshUnglowPickup()
{
	local CD_DroppedPickup CDDP;

	foreach DynamicActors(class'CD_DroppedPickup', CDDP)
	{
		CheckUnglowPickup(CDDP);
	}
}

function CheckUnglowPickup(CD_DroppedPickup CDDP)
{
	local CD_Pawn_Human Player;

	foreach WorldInfo.AllPawns(class'CD_Pawn_Human', Player)
	{
		Player.SwitchMaterialGlow(PickupSettingsAllowed(Player, CDDP), CDDP);
	}
}

exec function ShowCycleOrder(string CycleName)
{
	GameInfo_CDCP.Print( SpawnCycleAnalyzer.SpawnOrderOverview(CycleName, GameLength, GameDifficulty) );
}

exec function TestConnection(){
	local CD_HTTPRequestHandler RequestHandler;

	RequestHandler = new(self) class'CD_HTTPRequestHandler';
	RequestHandler.CheckStatus();
}

function SetExtraCommand(string Key, string Response, CD_PlayerController CDPC)
{
	local int i;
	ChatCommander.ExtraCommands.add(1);
	i = ChatCommander.ExtraCommands.length;
	ChatCommander.ExtraCommands[i-1].Key = Key;
	ChatCommander.ExtraCommands[i-1].Res = Response;
	ChatCommander.SaveConfig();
	BroadcastPersonalEcho("!cd" $ Locs(Key) $ "=" $ Response, 'CDEcho', CDPC);
}

function ShowMapVote(name StateName, CD_PlayerController CDPC)
{
	xMut.ShowMapVote(StateName, CDPC);
	SyncStats(CDPC);
}

function SyncStats(CD_PlayerController CDPC)
{
	SynchWeapDmgList(CDPC);
	CDPC.SyncStats(CDPC.ShotsFired, CDPC.ShotsHit, CDPC.ShotsHitHeadshot);
}

function SynchWeapDmgList(CD_PlayerController CDPC)
{
	local int i;

	for(i=0; i<CDPC.MatchStats.WeaponDamageList.length; i++)
	{
		CDPC.SynchWeapDmgList(CDPC.MatchStats.WeaponDamageList[i]);
	}
}

/* Feature flags (#16) */
function bool FeatureOn( string Feature )
{
	// features that are off unless listed in EnabledFeatures (CD_Features kind 1)
	if ( OptInFeatureNames.Find(Feature) != INDEX_NONE )
	{
		return InStr( "," $ EnabledFeatures $ ",", "," $ Feature $ "," ) != INDEX_NONE;
	}
	return InStr( "," $ DisabledFeatures $ ",", "," $ Feature $ "," ) == INDEX_NONE;
}

/** Bit i set: FeatureNames[i] is off.  Sent to clients in CDGRI.FeatureOffMask. */
function int FeatureMask()
{
	local int i, M;

	for ( i = 0; i < FeatureNames.Length; i++ )
	{
		if ( !FeatureOn(FeatureNames[i]) )
		{
			M = M | (1 << i);
		}
	}
	return M;
}

/* BossCount (#9): how many bosses must die to end the boss wave */
function int TotalBosses()
{
	if ( StageCount() > 0 )
	{
		return 1;
	}
	return (BossEnum == CDBOSS_ALL) ? 5 : Max( 1, BossCountInt );
}

/* NoZedTime (#4): no ZED time, except the celebration when the match is won */
function DramaticEvent(float ZedTimeChance, optional float Duration=3.f)
{
	local bool bWasOn;

	if ( bNoZedTime && !(MyKFGRI != None && MyKFGRI.bMatchIsOver) )
	{
		return;
	}
	bWasOn = ZedTimeRemaining > 0.f;
	super.DramaticEvent( ZedTimeChance, Duration );
	// perk detail (#37): a new ZED time, not an extension
	if ( !bWasOn && ZedTimeRemaining > 0.f && DetailStats != None )
	{
		DetailStats.ZTStart();
	}
}

/* Perk detail (#37): the end of a ZED time */
function TickZedTime( float DeltaTime )
{
	super.TickZedTime( DeltaTime );
	if ( ZedTimeRemaining <= 0.f && DetailStats != None && DetailStats.bZTOn )
	{
		DetailStats.ZTEnd();
	}
}

defaultproperties
{
	SpawnPace=1.0
	PerkIds=("commando","support","fieldmedic","gunslinger","sharpshooter","swat","berserker","demolitionist","firebug","survivalist")
	FeatureNames=("scoreboard","deathrecap","leaderboard","badges","profilevote","replay")
	NonCompetitiveSettings=("AutoPause","EnableReadySystem","ShareStats","MatchEndResults","StandardWhenEmpty","RejoinRestore","RejoinHoldMinutes","DisabledFeatures","EnabledFeatures","ChatTranslation","CountHeadshotsPerPellet","ServerFamily","PublishedTemplates","DefaultTemplate","CustomMixes")
	RecordedElsewhere=("SpawnCycle","MaxMonsters","CohortSize","WaveSizeFakes","SpawnMod","SpawnPoll","ScrakeHPFakes","FleshpoundHPFakes","QuarterPoundHPFakes","TrashHPFakes","AlbinoAlphas","AlbinoCrawlers","AlbinoGorefasts","DisableRobots","FleshpoundRageSpawns","StartingWeaponTier","StartwithFullAmmo","StartwithFullArmor","StartwithFullGrenade","ZedsTeleportCloser","DifficultyMode","CycleSource","StartDifficulty","DifficultySeed","ProgressiveEndless")
	StageIgnoredSettings=("Boss","BossCount","DisableBoss","TraderTime","LoopWaves")
	OptInFeatureNames=("autoupdate")	

// 3 times amount of LateArrivalDosh
	// Short Wave
	LateArrivalStarts(0)={(
		StartingDosh[0]=2100,	//550
		StartingDosh[1]=2550,	//650
		StartingDosh[2]=4950,	//1200
		StartingDosh[3]=6600	//1500
	)}

	// Normal Wave
	LateArrivalStarts(1)={(
		StartingDosh[0]=1800,	//450
		StartingDosh[1]=2400,	//600
		StartingDosh[2]=3000,	//750
		StartingDosh[3]=3300,	//800
		StartingDosh[4]=4500,	//1100
		StartingDosh[5]=6000,	//1400
		StartingDosh[6]=6600,	//1500
		StartingDosh[7]=7200	//1600
	)}

	// Long Wave
	LateArrivalStarts(2)={(
		StartingDosh[0]=1800,	//450
		StartingDosh[1]=2100,	//550
		StartingDosh[2]=3000,	//750
		StartingDosh[3]=3900,	//1000
		StartingDosh[4]=4950,	//1200
		StartingDosh[5]=5400,	//1300
		StartingDosh[6]=6000,	//1400
		StartingDosh[7]=6600,	//1500
		StartingDosh[8]=7200,	//1600
		StartingDosh[9]=7200	//1600
	)}

	MaxRespawnDosh(0)=3500.f // Normal
	MaxRespawnDosh(1)=3100.f // Hard
	MaxRespawnDosh(2)=3400.f // Suicidal  //1550
	MaxRespawnDosh(3)=3100.f // Hell On Earth //1000.0
	

	DefaultPawnClass=Class'CDEvolved.CD_Pawn_Human'
	GameConductorClass=class'CDEvolved.CD_DummyGameConductor'
	GameReplicationInfoClass=class'CDEvolved.CD_GameReplicationInfo'
	DifficultyInfoClass=class'CDEvolved.CD_DifficultyInfo'
	KFGFxManagerClass=class'CDEvolved.CD_GFxManager'
	PlayerControllerClass=class'CDEvolved.CD_PlayerController'
	PlayerReplicationInfoClass=class'CDEvolved.CD_PlayerReplicationInfo'
	HUDType=class'CD_GFxHudWrapper'

	SpawnManagerClasses(0)=class'CDEvolved.CD_SpawnManager_Short'
	SpawnManagerClasses(1)=class'CDEvolved.CD_SpawnManager_Normal'
	SpawnManagerClasses(2)=class'CDEvolved.CD_SpawnManager_Long'

	Begin Object Class=CD_ConsolePrinter Name=Default_CDCP
	End Object

	GameInfo_CDCP=Default_CDCP

	CDGameModes.Add((FriendlyName="CD_Survival",ClassNameAndPath="CDEvolved.CD_Survival",bSoloPlaySupported=True,DifficultyLevels=4,Lengths=4,LocalizeID=0))

    	GameInfoClassAliases.Add((ShortName="CD_Survival", GameClassName="CDEvolved.CD_Survival"))
}
