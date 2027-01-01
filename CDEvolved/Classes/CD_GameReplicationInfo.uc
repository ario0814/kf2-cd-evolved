class CD_GameReplicationInfo extends KFGameReplicationInfo;

`include(CD_Log.uci)

var PlayerReplicationInfo FirstCommando;
var PlayerReplicationInfo FirstMedic;

var bool bEnableSolePerksSystem;
var int MaxUpgrade;


var CDInfoForFrontend CDInfoParams;
var CDInfoForFrontend CDFinalParams;

struct AwardInfo
{
	var string PlayerName;
	var int Value;
};

var AwardInfo DamageDealer, Healer, Precision, Headpopper, ZedSlayer, LargeKiller, HuskKiller, Guardian;

/* Practice HUD (ROADMAP #2): filled by CD_Survival.UpdatePracticeInfo during a wave */
struct PracticeHUDInfo
{
	var bool bActive;      // wave in progress and the server allows the practice HUD
	var int Alive;         // zeds alive now
	var int AliveLarge;    // of which SC / FP / QP
	var int MaxMonsters;   // most zeds alive at once
	var int Spawned;       // zeds spawned (queued) this wave
	var int WaveTotal;     // zeds in this wave
	var int Leftover;      // zeds left from a squad that did not fit
	var string NextSquads; // next squads of the cycle, e.g. "2SC_1FP*, 4CY"; "?" for unmodded (random)
};
var PracticeHUDInfo PracticeInfo;

/* Running vote (wave retry #1, room profile #8): drawn by the HUD, F1 agrees.
   Filled by CD_Survival.UpdateVoteInfo. */
struct CDVoteInfo
{
	var byte Kind;        // 0 none, 1 wave retry, 2 room profile
	var string Subject;   // the wave to retry, or the profile name
	var byte Yes;
	var byte Needed;
	var byte SecondsLeft;
	var int Serial;       // changes with every new vote
};
var CDVoteInfo VoteInfo;

var int FeatureOffMask; // bit i: CD_Survival.FeatureNames[i] is off (#16)
var int LoopCount;      // LoopWaves (#5)
var string WeeklyInfo;  // this week's Weekly CD settings (#12), shown as the recommended cycle
var bool bShareStats; // the room lets players see each other's stats on the result screen
var byte MatchEndResults; // the results open by themselves after: 1 a victory, 2 a defeat, 3 both, 0 neither (CD_BasicSetting_MatchEndResults)
// The current cycle's difficulty (CD_Survival.UpdateCycleRating): Tier and score at the
// baseline, as the tier list shows them, and how many times KF2's Hell on Earth it is.
// Empty when the cycle cannot be scored.
var string CycleTier, CycleScore, CycleVsHoE;

// Dynamic difficulty (#39), filled by CD_DifficultyController.PublishHUD
struct DifficultyHUDInfo
{
	var byte Mode;        // 0 classic, 1 adaptive, 2 progressive
	var bool bGenerated;  // CycleSource=generated
	var bool bHide;       // bHideDifficultyHUD
	var bool bLatched;    // the match has started: these are the values in effect
	var string Preset;    // StartDifficulty
	var float Load;       // load of the current or next wave, 1.0 = the settings as they are
	var int Score;        // the last wave's team margin 0-100, -1 when none
	var int StepPct;      // the change it led to, in percent
	var byte Reason;      // CD_DifficultyController.EReason
	var int MM, CS, WSF;
	var float SP;
	var int Cleared;      // waves cleared in this match (progressive counts across loops)
};
var DifficultyHUDInfo DiffInfo;

// Labs Chaos (#66), filled by CD_Module_Chaos.Publish
struct ChaosHUDInfo
{
	var byte Phase;            // 0 none, 1 announced, 2 running
	var byte Kind;             // 1 invasion, 2 speed, 3 bounty
	var byte Secs;
	var KFPawn_Monster Target; // the bounty (None on a client that is too far to have it)
};
var ChaosHUDInfo ChaosInfo;

// Labs Boss Rush (#67), filled by CD_Module_BossRush.Publish
struct RushHUDInfo
{
	var byte Stages;   // 0: not a Boss Rush
	var byte Stage;    // the stage being played, or the next one while the trader is open
	var int Secs;      // wave time of all stages so far
};
var RushHUDInfo RushInfo;

// Training (#68), filled by CD_Module_Training.Publish
struct TrainHUDInfo
{
	var bool bOn;
	var byte Alive;
	var byte Total;    // the zeds of the running drill, 0: none runs
	var int Secs;
	var string What;   // "SC+FP x4, 15m"
	// a Perk Certification trial (#75)
	var bool bCert;
	var bool bDiff;
	var byte Stage;
	var byte Stages;   // 0: no trial runs
	var int Diff;      // tenths of a second against the own best at the last stage's end
	// the loop (CD_TrainLoop)
	var byte LoopPhase; // ELoopPhase: 0 none, 1 rest, 2 a run, 3 held
	var byte Next;     // seconds until the next run
	var int Rep;       // 0: a single drill
	var int Reps;      // 0: no end
	var int Score;     // during a run: if all died now; after it: the run's. -1 none
	var int Best;      // before this run, -1 none
	var int Last;      // the run before it, -1 none
	var bool bReference;
};
var TrainHUDInfo TrainInfo;

// Labs Hardcore, Casual and Director (#71 to #73), filled by their modules
struct ModeHUDInfo
{
	var byte Kind;     // 0 none, 1 hardcore, 2 extreme hardcore, 3 casual, 4 director
	var byte Left;     // casual: the team's retries left (hardcore: CD_PlayerReplicationInfo.ReturnsLeft); director: the state 1 to 4
	var byte Max;      // director: the spawn interval in percent
	var byte Room;     // director: the team's room 0 to 100, 255 not measured yet
};
var ModeHUDInfo ModeInfo;
var ModeHUDInfo DirInfo;   // the Director's own: it can run beside Hardcore (Custom Labs)

// The match's family and template (#61, CD_Survival.ResolveMatchContext) and why it is off its ranking now
var string MatchFamily;   // classic | labs | training ("" until the server sets it: classic)
var string MatchTemplate; // "" in Classic
var string MatchMix;      // Custom Labs: "chaos+hardcore"
var int MatchRuleset;
var bool bMatchRanked;    // a Labs template with its own ranking
var string RankOff;       // CD_Leaderboard.OffReasons: "" when the match still counts
var int MMNow;            // MaxMonsters as a number (the setting can be a table), CD_Survival.EffectiveMM
var byte MMAuthLevel;     // the authority level !cdmm <number> needs
var bool bStandardWhenEmpty; // what is changed in the game goes back when everyone has left (CD_RoomStandard)

replication
{
	if((Role == ROLE_Authority) && bNetDirty)
		FirstCommando, FirstMedic, bEnableSolePerksSystem, CDInfoParams, CDFinalParams,
		DamageDealer, Healer, Precision, Headpopper, ZedSlayer, LargeKiller, HuskKiller, Guardian,
		MaxUpgrade, PracticeInfo, VoteInfo, bShareStats, MatchEndResults, FeatureOffMask, LoopCount, WeeklyInfo,
		CycleTier, CycleScore, CycleVsHoE, DiffInfo,
		MatchFamily, MatchTemplate, MatchRuleset, bMatchRanked, RankOff, ChaosInfo, RushInfo, TrainInfo, ModeInfo, DirInfo, MatchMix, MMNow, MMAuthLevel, bStandardWhenEmpty;
}

/* The list of perks arrived: the local player's own controller can still be on its way
   (it reads the list itself when the profile is read) */
simulated function UpdatePerksAvailable()
{
	if ( KFPlayerController( GetALocalPlayerController() ) != None )
	{
		super.UpdatePerksAvailable();
	}
}

/* Boss Rush (#67): every stage is a boss wave, the trader time between them is not */
simulated function bool IsBossWave()
{
	if ( RushInfo.Stages != 0 )
	{
		return WaveNum > 0 && !bTraderIsOpen;
	}
	return super.IsBossWave();
}

simulated function bool ShouldSetBossCamOnBossSpawn()
{
	return false;
}

simulated function bool ShouldSetBossCamOnBossDeath()
{
	return false;
}

simulated function LogoutCheck(PlayerController PC)
{
	if(PC.PlayerReplicationInfo == FirstCommando)
		FirstCommando = none;

	if(PC.PlayerReplicationInfo == FirstMedic)
		FirstMedic = none;
}

//	Return if Allowed
function bool ControlSolePerks(KFPlayerController KFPC, class<KFPerk> Perk)
{
	local PlayerReplicationInfo PRI;
	local PlayerReplicationInfo SolePRI;

	PRI = KFPC.PlayerReplicationInfo;

	if(Perk == class'KFPerk_Commando') SolePRI = FirstCommando;
	else if(Perk == class'KFPerk_FieldMedic') SolePRI = FirstMedic;
	else return true;

	if(SolePRI != none && SolePRI != PRI && IsValidPRI(SolePRI, Perk))
		return false;
		
	else
	{
		if(Perk == class'KFPerk_Commando') FirstCommando = PRI;
		else if(Perk == class'KFPerk_FieldMedic') FirstMedic = PRI;
	}

	return true;
}

function bool IsValidPRI(PlayerReplicationInfo SolePRI, class<KFPerk> Perk)
{
	local KFPlayerReplicationinfo KFPRI;
	local int i;

	for(i=0; i<PRIArray.Length; i++)
	{
		KFPRI = KFPlayerReplicationInfo(PRIArray[i]);
		if (KFPRI != none && !KFPRI.bOnlySpectator && KFPRI == SolePRI && KFPRI.CurrentPerkClass == Perk &&
			(bMatchHasBegun || KFPRI.bReadyToPlay))
			return true;
	}
	return false;
}

function bool BossWaveComes()
{
	return (WaveNum == WaveMax) || (WaveNum == WaveMax - 1 && bTraderIsOpen);
}

defaultproperties
{
	TraderDialogManagerClass=class'CD_TraderDialogManager'
	bShareStats=true
	MatchEndResults=1
}