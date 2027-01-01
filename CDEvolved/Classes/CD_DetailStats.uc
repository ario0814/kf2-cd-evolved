//=============================================================================
// CD_DetailStats
//=============================================================================
// Detailed personal stats (ROADMAP #23), kept on the server for each player:
// damage taken by source and kind, deaths and their cause, large zed kills
// (killed before they were enraged, time to kill) and a per-wave record.
// The game already tracks damage, headshots and kills per weapon and kills
// per zed (EphemeralMatchStats); this adds what it does not.
//
// Players read their own numbers on the result screen (Details tab, sent by
// SendTo); at the end of the match everything is written as JSON to
// KFGame/Stats (WriteJSON).
//
// Team analysis (ROADMAP #11): one record per wave attempt, sampled every
// half second while the wave runs (TeamSample): how soon the zeds alive first
// reached MaxMonsters and how long they stayed there, peak and average zeds
// alive, the spawn backlog, the team's totals, the wave's length and result.
// A retried wave (#1) gets a new record with the next attempt number.
//
// Contribution (#23 scoring, see CD_Contribution): for each wave attempt and
// player, the time alive, zed points (normal and large), stuns, heals given,
// ZED time extensions, supplies, damage taken, grabs and deaths; turned into
// four indices against what each player's perk is expected to do.
//=============================================================================

class CD_DetailStats extends Object
	within CD_Survival
	DependsOn(CD_DeathRecap);

`include(CD_BuildInfo.uci)

struct DamageTakenRec
{
	var string Source;
	var string Kind;
	var int Hits;
	var int HealthLost;
	var int ArmorLost;
};

struct LargeKillRec
{
	var string ZedName;
	var int Kills;
	var int KilledUnraged;
	var float TTKSum;      // seconds from spawn to death, summed
	var int Raged;         // times this player enraged one (the last hit before it raged)
};

/* A large zed being watched for the hit that enrages it */
struct RageWatch
{
	var KFPawn_Monster Zed;
	var Controller LastHitter;
	var float LastHitTime;
	var bool bRaged;
};

/* One player's damage and health over one wave attempt, in SERIES_STEP buckets */
struct SeriesRec
{
	var int Attempt;
	var array<int> Dmg;
	var array<int> HP;    // health at the end of each bucket, 0 when dead
};

struct WaveRec
{
	var int Wave;
	var int DamageDealt;
	var int DamageTaken;
	var int Kills;
	var int LargeKills;
	var int HealsGiven;
	var int Deaths;
};

/* One player's part in one wave attempt (contribution) */
struct ContribWave
{
	var int Attempt;      // index in TeamWaves
	var name Perk;        // the perk while alive (last seen)
	var float Alive;      // seconds alive during the wave
	var float ZedPts;     // normal zeds: share of each zed's health x its worth
	var float LargePts;   // large zeds and bosses, plus stuns of them
	var int Stuns;        // stuns and knockdowns, any zed
	var int LargeStuns;
	var int Heal;         // HP healed on others (after the cap)
	var int ZTExt;        // ZED time extensions
	var float ZTPts;
	var int Supplies;     // ammo, armor or grenades handed out
	var int Taken;        // HP and armor lost
	var int Grabs;
	var int Deaths;
	// perk detail (#37)
	var int ZTSeen;       // ZED times while alive
	var int ZTExtended;   // ZED times this player extended at least once
	var int ZTMaxed;      // ZED times whose chain reached this player's perk limit (perks that extend more than once)
	var int ZTShort;      // ... that ended before it
	var float ZTTime;     // seconds of the ZED times seen, summed
	var float ZTLongest;  // the longest ZED time seen
	var int ZTDmg;        // own damage to zeds during ZED time
	var int ZTTeamDmg;    // the team's damage during the ZED times seen
	var int HealEvents;   // heals given to teammates
	var int HealWasted;   // ... to a teammate already at full health
	var int RespCount;    // teammates under half health healed by this player
	var float RespSum;    // seconds from under half health to this player's heal, summed
	var int BuffSamples;  // samples of living teammates while this player was a medic with a buff skill
	var int BuffOn;       // ... with a medic buff on
	var float WaveTime;   // seconds of the wave attempts taken part in
};

/* A player's contribution over some wave attempts */
struct ContribResult
{
	var int P;            // index in Players
	var name Perk;        // the perk played longest
	var float PerkAlive;
	var float Act[4];     // clear, large, support points; survival: damage-taken equivalent
	var float Expect[4];
	var float Idx[4];     // -1: nothing to compare with
	var float Total;      // -1: nothing to compare with
	var bool bSolo;       // compared with base rates, not with a team
	var ContribWave Sum;
};

struct WeapUseRec     // one weapon of one player (#46), keyed by the weapon's class path in lower case
{
	var string Path;
	var float Held;       // seconds it was the weapon in hand during waves
	var int AmmoUsed;     // primary rounds gone (magazine + spare going down)
	var int LastAmmo;     // -1: not seen in hand yet
	var int Hits;         // hits on zeds that took health off
	var float LargeTime;  // seconds from a large zed's first hit to the kill, summed over its large kills
	var int LargeN;
};

struct LargeHitRec    // when a large zed took its first hit (#46)
{
	var Pawn Zed;
	var float T;
};

struct DoshRec        // Dosh of one player (#51): 0 earned, 1 spent, 2 tossed, 3 picked up, 4 sold, 5 lost on death
{
	var int Wave;         // the wave this period began with (it runs to the next wave's start, trader time included)
	var int N[6];
	var int Carried;      // Dosh left when the next wave began, -1 while it runs
};

struct WaveContribSet // everyone's indices in one wave attempt (#45)
{
	var array<ContribResult> R;
};

struct ZedKillRec     // kills of one zed class, kept on the server: the game counts them only on the player's own machine
{
	var class<KFPawn_Monster> Cls;
	var int Kills;
};

struct WeapKillRec
{
	var class<KFWeaponDefinition> Def;
	var int Kills;
	var int LargeKills;
};

struct DeathRec
{
	var int Wave;
	var string Killer; // "<Source> (<local>...Kind_X</local>)"
};

/* Health this player healed on one teammate (#37) */
struct HealToRec
{
	var int P;            // index in Players
	var int HP;
};

/* One line of the perk detail (#37) */
struct PerkStat
{
	var string Key;       // JSON key
	var string Label;     // shown text, may hold <local> keys
	var float Num;        // -1: no data
	var string Unit;      // "", "s", "%", "/min"
	var int Decimals;
};

/* A player's totals of the match. A player who leaves and comes back has an entry of Players for each stay. */
struct PlayerTotals
{
	var int Kills, Deaths, Dealt, Taken, Healed, Large, Shots, Hits, Heads;
	var bool bHere;       // in the server and not a spectator: counts as there when the match ends
	var bool bKnown;      // read from the player, now or on leaving; else added up from the closed waves
};

struct PlayerDetail
{
	var Controller C;
	var string PlayerName;
	var string SteamID;
	var array<DamageTakenRec> Taken;
	var array<LargeKillRec> Larges;
	var array<WaveRec> Waves;
	var array<DeathRec> Deaths;
	// totals at the end of the last recorded wave, to get per-wave kills and deaths
	var int LastKills, LastDeaths, LastLargeKills;
	var array<ContribWave> Contrib;
	var ContribWave Cur;  // the wave attempt running now
	var array<ZedKillRec> ZedKills;
	var array<WeapKillRec> WeapKills;
	var array<WeapUseRec> WeapUse;   // #46
	var array<DoshRec> Dosh;         // #51, one per wave period
	var int DoshTotal[6];
	var array<SeriesRec> Series;
	var SeriesRec CurSeries;
	var array<vector> HitPos;    // where the player took damage, at most one every HIT_POS_GAP seconds
	var array<vector> DeathPos;
	var float LastHitPosTime;
	// perk detail (#37)
	var array<HealToRec> HealTo;
	var float NeedSince;  // real time the player fell under half health, 0 when not
	var bool bInZT;       // alive when the running ZED time began
	var int ZTMine;       // extensions in the running ZED time
	var int ZTMax;        // extensions the player's perk allows in one ZED time
	var bool bLeft;       // left the server: Gone holds the totals at that moment
	var PlayerTotals Gone;
};

const SERIES_STEP = 10.0;      // seconds per bucket of the timelines
const HIT_POS_GAP = 2.0;
const HIT_POS_MAX = 300;
const RAGE_CREDIT_WINDOW = 2.0; // a rage seen later than this after the last hit is not blamed on anyone

var array<RageWatch> Rages;

var array<PlayerDetail> Players;
var ContribWave EmptyContrib; // never set: to clear a record
var SeriesRec EmptySeries;

struct TeamWaveRec
{
	var int Wave;
	var int Attempt;          // 2 and up for a retried wave (counted within a loop)
	var int Loop;             // 1, and 2 and up once LoopWaves went back to wave 1
	var bool bBoss;
	var string Result;        // cleared, wiped, won, unfinished
	var int Players;          // living players at the start
	var int PlayersAlive;     // at the end
	var int MaxMonsters;
	var int WaveTotal;
	var int Spawned;
	var float TraderBefore;   // seconds of trader time before this wave (0 for the first)
	var float Duration;       // seconds
	var float MMReachedAt;    // seconds until the zeds alive first reached MaxMonsters, -1 if never
	var float TimeAtMM;       // seconds with the zeds alive at MaxMonsters
	var float AllSpawnedAt;   // seconds until the whole wave had spawned, -1 if not
	var int PeakAlive;
	var float AliveSum;       // over the samples, for the average
	var int Samples;
	var int PeakLargeAlive;
	var int PeakWaiting;      // zeds that could not spawn yet (MaxMonsters, no spawn point)
	var int ZedKills;
	var int LargeKills;
	var int Deaths;
	var int DamageDealt;
	var int DamageTaken;
	var int HealsGiven;
	var int LargeUnraged;     // large zeds killed before they raged (#39)
	var float LargeTTKSum;    // seconds from spawn to death of the large zeds killed, summed (#39)
	var int ZTCount;          // ZED times (#37)
	var float ZTTime;         // seconds of ZED time
	var float ZTLongest;
	var int ZTExt;            // extensions
	var int ZTDmg;            // damage to zeds during ZED time
	var string WipeJSON;      // why the team wiped (#36, CD_WipeAnalysis), a JSON object
	var string LaneJSON;      // each side of the team (#44, CD_WipeAnalysis.Lanes), a JSON array
};

var array<TeamWaveRec> TeamWaves;
var TeamWaveRec CurTeam;
var bool bTeamWaveActive;
var float TeamWaveStartTime, LastTeamSampleTime, LastTeamWaveEndTime;
var bool bLastSampleAtMM;
// ZED time being recorded (#37)
var bool bZTOn;
var float ZTStartReal;
var int ZTChain, ZTTeamDmgAtStart;
// wipe analysis (#36): the record of the running wave, and the latest analysis for the results screen
var CD_WipeAnalysis Wipe;
var CD_Replay Replay;   // the 2D replay (#38)
var string LastWipeRows;
var string LastLaneRow;     // lanes of the latest wave (#44)
var array<LargeHitRec> LargeHits;   // large zeds alive that were hit (#46)

// Row separator in the strings sent to clients; columns are separated by "\n" (KFGUI_ColumnList.AddLine)
const ROWSEP = "|";

/* ---------------------------------------------------------------- lookup */

function int FindPlayer(Controller C, optional bool bCreate = true)
{
	local int i;
	local PlayerDetail P;

	if ( C == None || PlayerController(C) == None )
	{
		return INDEX_NONE;
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		if ( Players[i].C == C )
		{
			return i;
		}
	}
	if ( !bCreate )
	{
		return INDEX_NONE;
	}
	P.C = C;
	if ( C.PlayerReplicationInfo != None )
	{
		P.PlayerName = C.PlayerReplicationInfo.PlayerName;
		P.SteamID = class'OnlineSubsystem'.static.UniqueNetIdToString( C.PlayerReplicationInfo.UniqueId, false );
	}
	Players.AddItem(P);
	return Players.Length - 1;
}

/* The player is leaving (CD_Survival.Logout): keep the totals, which are read from the controller */
function PlayerLeft(Controller C)
{
	local int i;

	i = FindPlayer(C, false);
	if ( i != INDEX_NONE && !Players[i].bLeft )
	{
		Players[i].Gone = TotalsOf(i);
		Players[i].Gone.bHere = false;
		Players[i].bLeft = Players[i].Gone.bKnown;
	}
}

/* The totals of entry i: of a player in the server as they are now, of one who left as they were then */
function PlayerTotals TotalsOf(int i)
{
	local KFPlayerController KFPC;
	local PlayerTotals T;
	local int k;

	if ( Players[i].bLeft )
	{
		return Players[i].Gone;
	}
	KFPC = KFPlayerController(Players[i].C);
	if ( KFPC != None && KFPC.MatchStats != None && KFPC.PlayerReplicationInfo != None )
	{
		T.Kills = KFPC.PlayerReplicationInfo.Kills;
		T.Deaths = KFPC.PlayerReplicationInfo.Deaths;
		T.Dealt = KFPC.MatchStats.TotalDamageDealt + KFPC.MatchStats.GetDamageDealtInWave();
		T.Taken = KFPC.MatchStats.TotalDamageTaken + KFPC.MatchStats.GetDamageTakenInWave();
		T.Healed = KFPC.MatchStats.TotalAmountHealGiven + KFPC.MatchStats.GetHealGivenInWave();
		T.Large = KFPC.MatchStats.TotalLargeZedKills;
		T.Shots = KFPC.ShotsFired;
		T.Hits = KFPC.ShotsHit;
		T.Heads = KFPC.ShotsHitHeadshot;
		T.bHere = !KFPC.PlayerReplicationInfo.bOnlySpectator;
		T.bKnown = true;
		return T;
	}
	// gone without a word (no Logout): what the waves closed while the player was there add up to
	for ( k = 0; k < Players[i].Waves.Length; k++ )
	{
		T.Kills += Players[i].Waves[k].Kills;
		T.Deaths += Players[i].Waves[k].Deaths;
		T.Dealt += Players[i].Waves[k].DamageDealt;
		T.Taken += Players[i].Waves[k].DamageTaken;
		T.Healed += Players[i].Waves[k].HealsGiven;
		T.Large += Players[i].Waves[k].LargeKills;
	}
	return T;
}

/* ------------------------------------------------------------- recording */

/* Each hit a player takes (CD_Pawn_Human.TakeDamage) */
function RecordHit(Controller C, const out RecapHit Hit)
{
	local int i, k;
	local DamageTakenRec R;

	i = FindPlayer(C);
	if ( i == INDEX_NONE )
	{
		return;
	}
	for ( k = 0; k < Players[i].Taken.Length; k++ )
	{
		if ( Players[i].Taken[k].Source == Hit.Source && Players[i].Taken[k].Kind == Hit.Kind )
		{
			break;
		}
	}
	if ( k == Players[i].Taken.Length )
	{
		R.Source = Hit.Source;
		R.Kind = Hit.Kind;
		Players[i].Taken.AddItem(R);
	}
	if ( C.Pawn != None && WorldInfo.TimeSeconds - Players[i].LastHitPosTime >= HIT_POS_GAP && Players[i].HitPos.Length < HIT_POS_MAX )
	{
		Players[i].HitPos.AddItem(C.Pawn.Location);
		Players[i].LastHitPosTime = WorldInfo.TimeSeconds;
	}
	if ( C.Pawn != None && C.Pawn.Health > 0 && C.Pawn.Health * 2 < C.Pawn.HealthMax && Players[i].NeedSince <= 0.f )
	{
		Players[i].NeedSince = WorldInfo.RealTimeSeconds;
	}
	Players[i].Taken[k].Hits += 1;
	Players[i].Taken[k].HealthLost += Hit.HealthLost;
	Players[i].Taken[k].ArmorLost += Hit.ArmorLost;
	if ( bTeamWaveActive )
	{
		Players[i].Cur.Taken += Hit.HealthLost + Hit.ArmorLost;
		if ( Wipe != None )
		{
			Wipe.NoteTaken(Hit.HealthLost + Hit.ArmorLost);
		}
	}
	// the hit that wiped the team ended the wave before it got here: it belongs to that wave
	else if ( TeamWaves.Length > 0 && WorldInfo.RealTimeSeconds - LastTeamWaveEndTime < 0.5f
		&& Players[i].Contrib.Length > 0 && Players[i].Contrib[Players[i].Contrib.Length - 1].Attempt == TeamWaves.Length - 1 )
	{
		Players[i].Contrib[Players[i].Contrib.Length - 1].Taken += Hit.HealthLost + Hit.ArmorLost;
	}
}

function RecordDeath(Controller C, string Killer)
{
	local int i;
	local DeathRec D;

	i = FindPlayer(C);
	if ( i == INDEX_NONE )
	{
		return;
	}
	D.Wave = MyKFGRI.WaveNum;
	D.Killer = Killer;
	Players[i].NeedSince = 0.f;
	Players[i].Deaths.AddItem(D);
	if ( C.Pawn != None )
	{
		Players[i].DeathPos.AddItem(C.Pawn.Location);
	}
}

/* ---------------------------------------------------------- contribution */

/* Health a player took off a zed (CD_Survival.ScoreDamage), past-health overkill left out */
function RecordZedDamage(Controller C, KFPawn_Monster Zed, int Amount, bool bNewStun, optional class<DamageType> DT)
{
	local int i, k;
	local float Pts;
	local bool bLarge;

	if ( !bTeamWaveActive || Zed == None )
	{
		return;
	}
	i = FindPlayer(C);
	if ( i == INDEX_NONE )
	{
		return;
	}
	bLarge = Zed.bLargeZed || Zed.IsABoss();
	// weapons (#46): a hit for the weapon, and the first hit on a large zed
	if ( Amount > 0 )
	{
		NoteWeaponHit(i, DT);
		if ( Zed.bLargeZed && LargeHits.Find('Zed', Zed) == INDEX_NONE )
		{
			NoteLargeHit(Zed);
		}
	}
	if ( Zed.bLargeZed && !Zed.IsABoss() )
	{
		WatchRage(Zed, C);
	}
	if ( Amount > 0 )
	{
		k = SeriesBucket();
		if ( Players[i].CurSeries.Dmg.Length <= k )
		{
			Players[i].CurSeries.Dmg.Length = k + 1;
		}
		Players[i].CurSeries.Dmg[k] += Amount;
		if ( bZTOn )
		{
			Players[i].Cur.ZTDmg += Amount;
			CurTeam.ZTDmg += Amount;
		}
	}
	if ( Amount > 0 && Zed.HealthMax > 0 )
	{
		Pts = FMin(float(Amount) / float(Zed.HealthMax), 1.f) * class'CD_Contribution'.static.ZedWorth(Zed);
		if ( bLarge )
		{
			Players[i].Cur.LargePts += Pts;
		}
		else
		{
			Players[i].Cur.ZedPts += Pts;
		}
	}
	if ( bNewStun )
	{
		Players[i].Cur.Stuns += 1;
		if ( bLarge )
		{
			Players[i].Cur.LargeStuns += 1;
			Players[i].Cur.LargePts += class'CD_Contribution'.default.LargeStunPoints;
		}
	}
}

/* A kill that extended ZED time (CD_Survival.CheckZedTimeOnKill): the extension is time every living player gets */
function RecordZTExtension(Controller C, int LivingPlayers)
{
	local int i;

	i = FindPlayer(C);
	if ( !bTeamWaveActive || i == INDEX_NONE )
	{
		return;
	}
	Players[i].Cur.ZTExt += 1;
	Players[i].Cur.ZTPts += class'CD_Contribution'.default.ZTPointsPerPlayer * Max(LivingPlayers, 1);
	Players[i].ZTMine += 1;
	ZTChain += 1;
	CurTeam.ZTExt += 1;
}

/* ------------------------------------------------- perk detail (#37) */

/* A ZED time began (CD_Survival.DramaticEvent): who is in it and how far each can extend it */
function ZTStart()
{
	local KFPlayerController KFPC;
	local int i;

	bZTOn = true;
	ZTStartReal = WorldInfo.RealTimeSeconds;
	ZTChain = 0;
	ZTTeamDmgAtStart = CurTeam.ZTDmg;
	for ( i = 0; i < Players.Length; i++ )
	{
		Players[i].bInZT = false;
	}
	if ( !bTeamWaveActive )
	{
		return;
	}
	if ( Wipe != None )
	{
		Wipe.NoteZedTime();
	}
	if ( Replay != None )
	{
		Replay.NoteZedTime(true);
	}
	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.Pawn == None || !KFPC.Pawn.IsAliveAndWell() )
		{
			continue;
		}
		i = FindPlayer(KFPC);
		if ( i == INDEX_NONE )
		{
			continue;
		}
		Players[i].bInZT = true;
		Players[i].ZTMine = 0;
		Players[i].ZTMax = KFPC.GetPerk() != None ? Round(KFPC.GetPerk().GetZedTimeExtension(KFPC.GetLevel())) : 0;
	}
}

/* The ZED time ended (CD_Survival.TickZedTime), or the wave did */
function ZTEnd()
{
	local float Dur;
	local int i, TeamDmg;

	if ( !bZTOn )
	{
		return;
	}
	bZTOn = false;
	if ( !bTeamWaveActive )
	{
		return;
	}
	if ( Replay != None )
	{
		Replay.NoteZedTime(false);
	}
	Dur = WorldInfo.RealTimeSeconds - ZTStartReal;
	TeamDmg = CurTeam.ZTDmg - ZTTeamDmgAtStart;
	CurTeam.ZTCount += 1;
	CurTeam.ZTTime += Dur;
	CurTeam.ZTLongest = FMax(CurTeam.ZTLongest, Dur);
	for ( i = 0; i < Players.Length; i++ )
	{
		if ( !Players[i].bInZT )
		{
			continue;
		}
		Players[i].bInZT = false;
		Players[i].Cur.ZTSeen += 1;
		Players[i].Cur.ZTTime += Dur;
		Players[i].Cur.ZTLongest = FMax(Players[i].Cur.ZTLongest, Dur);
		Players[i].Cur.ZTTeamDmg += TeamDmg;
		if ( Players[i].ZTMine > 0 )
		{
			Players[i].Cur.ZTExtended += 1;
		}
		if ( Players[i].ZTMax >= 2 )
		{
			if ( ZTChain >= Players[i].ZTMax )
			{
				Players[i].Cur.ZTMaxed += 1;
			}
			else
			{
				Players[i].Cur.ZTShort += 1;
			}
		}
	}
}

/* A heal on a teammate (CD_Pawn_Human.HealDamage); Gained is the health it will give back, 0 when the teammate was full */
function RecordHeal(Controller Healer, Controller Target, int Gained)
{
	local int i, t, k;
	local HealToRec H;

	if ( Healer == None || Target == None || Healer == Target )
	{
		return;
	}
	i = FindPlayer(Healer);
	t = FindPlayer(Target);
	if ( i == INDEX_NONE || t == INDEX_NONE )
	{
		return;
	}
	if ( Gained > 0 )
	{
		for ( k = 0; k < Players[i].HealTo.Length; k++ )
		{
			if ( Players[i].HealTo[k].P == t )
			{
				break;
			}
		}
		if ( k == Players[i].HealTo.Length )
		{
			H.P = t;
			Players[i].HealTo.AddItem(H);
		}
		Players[i].HealTo[k].HP += Gained;
	}
	if ( !bTeamWaveActive )
	{
		return;
	}
	Players[i].Cur.HealEvents += 1;
	if ( Gained <= 0 )
	{
		Players[i].Cur.HealWasted += 1;
	}
	else if ( Players[t].NeedSince > 0.f )
	{
		Players[i].Cur.RespCount += 1;
		Players[i].Cur.RespSum += WorldInfo.RealTimeSeconds - Players[t].NeedSince;
		Players[t].NeedSince = 0.f;
	}
}

/* Every half second in a wave (TeamSample): who still needs a heal, and the medic buffs kept on teammates */
/* ---------------------------------------------------------- weapons (#46) */

static function string WeaponPathOfDT(class<DamageType> DT)
{
	local class<KFDamageType> KFDT;

	KFDT = class<KFDamageType>(DT);
	if ( KFDT == None || KFDT.default.WeaponDef == None )
	{
		return "";
	}
	return Locs(KFDT.default.WeaponDef.default.WeaponClassPath);
}

function int WeapUseIndex(int i, string Path)
{
	local int k;
	local WeapUseRec U;

	if ( Path == "" )
	{
		return INDEX_NONE;
	}
	k = Players[i].WeapUse.Find('Path', Path);
	if ( k == INDEX_NONE )
	{
		U.Path = Path;
		U.LastAmmo = -1;
		k = Players[i].WeapUse.Length;
		Players[i].WeapUse.AddItem(U);
	}
	return k;
}

/* every half second: the weapon in hand, and its primary rounds going down */
function SampleWeapon(int i, Pawn P, float DT)
{
	local KFWeapon W;
	local int k, Ammo;

	W = KFWeapon(P.Weapon);
	if ( W == None )
	{
		return;
	}
	k = WeapUseIndex(i, Locs(PathName(W.Class)));
	if ( k == INDEX_NONE )
	{
		return;
	}
	Players[i].WeapUse[k].Held += DT;
	if ( W.MagazineCapacity[0] > 0 )
	{
		Ammo = W.AmmoCount[0] + W.SpareAmmoCount[0];
		if ( Players[i].WeapUse[k].LastAmmo > Ammo )
		{
			Players[i].WeapUse[k].AmmoUsed += Players[i].WeapUse[k].LastAmmo - Ammo;
		}
		Players[i].WeapUse[k].LastAmmo = Ammo;
	}
}

function NoteWeaponHit(int i, class<DamageType> DT)
{
	local int k;

	k = WeapUseIndex(i, WeaponPathOfDT(DT));
	if ( k != INDEX_NONE )
	{
		Players[i].WeapUse[k].Hits += 1;
	}
}

function NoteLargeHit(Pawn Zed)
{
	local LargeHitRec R;
	local int k;

	// zeds already gone are dropped here, so the list stays short
	for ( k = LargeHits.Length - 1; k >= 0; k-- )
	{
		if ( LargeHits[k].Zed == None || LargeHits[k].Zed.Health <= 0 )
		{
			LargeHits.Remove(k, 1);
		}
	}
	R.Zed = Zed;
	R.T = WorldInfo.RealTimeSeconds;
	LargeHits.AddItem(R);
}

function NoteWeaponKill(int i, KFPawn_Monster Zed, class<DamageType> DT)
{
	local int k, h;

	if ( Zed == None || !Zed.bLargeZed )
	{
		return;
	}
	h = LargeHits.Find('Zed', Zed);
	if ( h == INDEX_NONE )
	{
		return;
	}
	k = WeapUseIndex(i, WeaponPathOfDT(DT));
	if ( k != INDEX_NONE )
	{
		Players[i].WeapUse[k].LargeTime += WorldInfo.RealTimeSeconds - LargeHits[h].T;
		Players[i].WeapUse[k].LargeN += 1;
	}
	LargeHits.Remove(h, 1);
}

/* 13: the weapons of the viewed player: class path, seconds in hand, rounds used, hits, large-kill seconds, large kills */
function string WeaponUseRows(int i)
{
	local array<string> Rows;
	local string s;
	local int k;
	local WeapUseRec U;

	for ( k = 0; k < Players[i].WeapUse.Length; k++ )
	{
		U = Players[i].WeapUse[k];
		Rows.AddItem(U.Path $ "\n" $ Round(U.Held) $ "\n" $ U.AmmoUsed $ "\n" $ U.Hits $ "\n" $ Round(U.LargeTime * 10.f) $ "\n" $ U.LargeN);
	}
	JoinArray(Rows, s, ROWSEP);
	return s;
}

/* the extra numbers of one weapon in the match file (#46) */
function string WeaponUseJSON(int i, class<KFWeaponDefinition> Def, int Damage)
{
	local int k;
	local WeapUseRec U;

	if ( Def == None )
	{
		return "";
	}
	k = Players[i].WeapUse.Find('Path', Locs(Def.default.WeaponClassPath));
	if ( k == INDEX_NONE )
	{
		return "";
	}
	U = Players[i].WeapUse[k];
	return ", \"heldSeconds\": " $ Round(U.Held) $ ", \"ammoUsed\": " $ U.AmmoUsed $ ", \"hits\": " $ U.Hits
		$ ", \"dps\": " $ (U.Held >= 1.f ? string(Round(Damage / U.Held)) : "null")
		$ ", \"damagePerAmmo\": " $ (U.AmmoUsed > 0 ? class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(float(Damage) / U.AmmoUsed) : "null")
		$ ", \"largeKillSeconds\": " $ (U.LargeN > 0 ? class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(U.LargeTime / U.LargeN) : "null");
}

/* ------------------------------------------------------------- Dosh (#51) */

function NoteDosh(Controller C, byte Kind, int Amount)
{
	local int i, k;
	local DoshRec R;

	i = FindPlayer(C);
	if ( i == INDEX_NONE || Kind > 5 )
	{
		return;
	}
	k = Players[i].Dosh.Length - 1;
	if ( k < 0 || Players[i].Dosh[k].Carried >= 0 )
	{
		R.Wave = (MyKFGRI != None) ? int(MyKFGRI.WaveNum) : 0;
		R.Carried = -1;
		Players[i].Dosh.AddItem(R);
		k = Players[i].Dosh.Length - 1;
	}
	Players[i].Dosh[k].N[Kind] += Abs(Amount);
	Players[i].DoshTotal[Kind] += Abs(Amount);
}

/* a wave begins: everyone's last period ends with the Dosh they did not spend */
function DoshWaveStart()
{
	local int i, k;
	local DoshRec R;

	for ( i = 0; i < Players.Length; i++ )
	{
		k = Players[i].Dosh.Length - 1;
		if ( k >= 0 && Players[i].Dosh[k].Carried < 0 )
		{
			Players[i].Dosh[k].Carried = (Players[i].C != None && Players[i].C.PlayerReplicationInfo != None)
				? int(Players[i].C.PlayerReplicationInfo.Score) : 0;
		}
		R.Wave = MyKFGRI.WaveNum;
		R.Carried = -1;
		Players[i].Dosh.AddItem(R);
	}
}

/* 14: earned, spent, tossed, picked up, sold, lost, then the average Dosh left when a wave began (-1: none yet) */
function string DoshRow(int i)
{
	local int k, n, Sum;
	local string s;

	for ( k = 0; k < 6; k++ )
	{
		s $= Players[i].DoshTotal[k] $ "\n";
	}
	for ( k = 0; k < Players[i].Dosh.Length; k++ )
	{
		if ( Players[i].Dosh[k].Carried >= 0 && Players[i].Dosh[k].Wave > 0 )
		{
			Sum += Players[i].Dosh[k].Carried;
			n++;
		}
	}
	return s $ (n > 0 ? Round(float(Sum) / n) : -1);
}

function string DoshJSON(int i)
{
	local array<string> Items;
	local string s, w;
	local int k, q;
	local DoshRec R;
	local array<string> Keys;

	Keys[0] = "earned"; Keys[1] = "spent"; Keys[2] = "tossed"; Keys[3] = "pickedUp"; Keys[4] = "sold"; Keys[5] = "lostOnDeath";
	for ( q = 0; q < 6; q++ )
	{
		s $= (q == 0 ? "" : ", ") $ "\"" $ Keys[q] $ "\": " $ Players[i].DoshTotal[q];
	}
	for ( k = 0; k < Players[i].Dosh.Length; k++ )
	{
		R = Players[i].Dosh[k];
		w = "{\"wave\": " $ R.Wave;
		for ( q = 0; q < 6; q++ )
		{
			w $= ", \"" $ Keys[q] $ "\": " $ R.N[q];
		}
		Items.AddItem(w $ ", \"carried\": " $ (R.Carried >= 0 ? string(R.Carried) : "null") $ "}");
	}
	JoinArray(Items, w, ", ");
	return "{" $ s $ ", \"periods\": [" $ w $ "]}";
}

function SamplePerks()
{
	local KFPlayerController M, T;
	local KFPerk Perk;
	local KFPawn_Human HP;
	local int i;

	foreach WorldInfo.AllControllers(class'KFPlayerController', T)
	{
		i = FindPlayer(T, false);
		if ( i != INDEX_NONE && Players[i].NeedSince > 0.f
			&& ( T.Pawn == None || T.Pawn.Health <= 0 || T.Pawn.Health * 2 >= T.Pawn.HealthMax ) )
		{
			Players[i].NeedSince = 0.f;
		}
	}
	foreach WorldInfo.AllControllers(class'KFPlayerController', M)
	{
		Perk = M.GetPerk();
		if ( KFPerk_FieldMedic(Perk) == None || M.Pawn == None || !M.Pawn.IsAliveAndWell()
			|| !( Perk.GetHealingDamageBoostActive() || Perk.GetHealingShieldActive() ) )
		{
			continue;
		}
		i = FindPlayer(M, false);
		if ( i == INDEX_NONE )
		{
			continue;
		}
		foreach WorldInfo.AllControllers(class'KFPlayerController', T)
		{
			HP = KFPawn_Human(T.Pawn);
			if ( T == M || HP == None || !HP.IsAliveAndWell() )
			{
				continue;
			}
			Players[i].Cur.BuffSamples += 1;
			if ( HP.GetHealingDamageBoostModifier() > 1.f || HP.GetHealingShieldModifier() < 1.f )
			{
				Players[i].Cur.BuffOn += 1;
			}
		}
	}
}

/* A teammate took ammo, armor or grenades from this player (CD_PlayerController.PerformedUseAction) */
function RecordSupply(Controller Supplier)
{
	local int i;

	i = FindPlayer(Supplier);
	if ( bTeamWaveActive && i != INDEX_NONE )
	{
		Players[i].Cur.Supplies += 1;
	}
}

/* A zed grabbed this player (CD_Pawn_Human.DoSpecialMove) */
function RecordGrab(Controller C)
{
	local int i;

	i = FindPlayer(C);
	if ( bTeamWaveActive && i != INDEX_NONE )
	{
		Players[i].Cur.Grabs += 1;
	}
}

/* Points of one wave attempt on each axis; survival is the damage-taken equivalent (less is better) */
static function AxisPoints(const out ContribWave W, out array<float> Pts)
{
	Pts.Length = 4;
	Pts[0] = W.ZedPts;
	Pts[1] = W.LargePts;
	Pts[2] = float(W.Heal) / class'CD_Contribution'.default.HealHPPerPoint + W.ZTPts
		+ W.Supplies * class'CD_Contribution'.default.SupplyPoints;
	Pts[3] = W.Taken + W.Deaths * class'CD_Contribution'.default.DeathBurden + W.Grabs * class'CD_Contribution'.default.GrabBurden;
}

static function AddWave(out ContribWave Sum, const out ContribWave W)
{
	Sum.Alive += W.Alive;
	Sum.ZedPts += W.ZedPts;
	Sum.LargePts += W.LargePts;
	Sum.Stuns += W.Stuns;
	Sum.LargeStuns += W.LargeStuns;
	Sum.Heal += W.Heal;
	Sum.ZTExt += W.ZTExt;
	Sum.ZTPts += W.ZTPts;
	Sum.Supplies += W.Supplies;
	Sum.Taken += W.Taken;
	Sum.Grabs += W.Grabs;
	Sum.Deaths += W.Deaths;
	Sum.ZTSeen += W.ZTSeen;
	Sum.ZTExtended += W.ZTExtended;
	Sum.ZTMaxed += W.ZTMaxed;
	Sum.ZTShort += W.ZTShort;
	Sum.ZTTime += W.ZTTime;
	Sum.ZTLongest = FMax(Sum.ZTLongest, W.ZTLongest);
	Sum.ZTDmg += W.ZTDmg;
	Sum.ZTTeamDmg += W.ZTTeamDmg;
	Sum.HealEvents += W.HealEvents;
	Sum.HealWasted += W.HealWasted;
	Sum.RespCount += W.RespCount;
	Sum.RespSum += W.RespSum;
	Sum.BuffSamples += W.BuffSamples;
	Sum.BuffOn += W.BuffOn;
	Sum.WaveTime += W.WaveTime;
}

/* Every player's indices over one wave attempt (Only >= 0) or all of them; players never alive in a wave are left out */
function ComputeContribution(int Only, out array<ContribResult> Res)
{
	local int a, First, Last, i, k, j, ax, n;
	local array<int> Who, Rec;
	local array<float> W, Pts, Team, Den;
	local ContribResult R;
	local ContribWave CW;
	local float Ex, WSum, BaseRate;
	local bool bSolo;

	Res.Length = 0;
	for ( i = 0; i < Players.Length; i++ )
	{
		R.P = i;
		Res.AddItem(R);
	}
	First = Only >= 0 ? Only : 0;
	Last = Only >= 0 ? Only : TeamWaves.Length - 1;
	Team.Length = 4;
	Den.Length = 4;

	for ( a = First; a <= Last; a++ )
	{
		Who.Length = 0;
		Rec.Length = 0;
		for ( i = 0; i < Players.Length; i++ )
		{
			for ( k = 0; k < Players[i].Contrib.Length; k++ )
			{
				if ( Players[i].Contrib[k].Attempt == a && Players[i].Contrib[k].Alive >= 1.f )
				{
					Who.AddItem(i);
					Rec.AddItem(k);
					break;
				}
			}
		}
		n = Who.Length;
		if ( n == 0 )
		{
			continue;
		}
		bSolo = n == 1;
		for ( ax = 0; ax < 4; ax++ )
		{
			Team[ax] = 0.f;
			Den[ax] = 0.f;
		}
		for ( j = 0; j < n; j++ )
		{
			CW = Players[Who[j]].Contrib[Rec[j]];
			AxisPoints(CW, Pts);
			class'CD_Contribution'.static.PerkWeights(CW.Perk, W);
			for ( ax = 0; ax < 4; ax++ )
			{
				Team[ax] += Pts[ax];
				Den[ax] += W[ax] * CW.Alive;
			}
		}
		for ( j = 0; j < n; j++ )
		{
			i = Who[j];
			CW = Players[i].Contrib[Rec[j]];
			AxisPoints(CW, Pts);
			class'CD_Contribution'.static.PerkWeights(CW.Perk, W);
			R = Res[i];
			AddWave(R.Sum, CW);
			if ( CW.Alive > R.PerkAlive )
			{
				R.PerkAlive = CW.Alive;
				R.Perk = CW.Perk;
			}
			R.bSolo = R.bSolo || bSolo;
			for ( ax = 0; ax < 4; ax++ )
			{
				if ( bSolo )
				{
					// alone: points per minute against a base rate; nobody to support
					if ( ax == 2 || ( ax == 1 && Team[1] <= 0.f && TeamWaves[a].LargeKills == 0 ) )
					{
						continue;
					}
					BaseRate = ax == 0 ? class'CD_Contribution'.default.SoloClearRate
						: ( ax == 1 ? class'CD_Contribution'.default.SoloLargeRate : class'CD_Contribution'.default.SoloBurdenRate );
					Ex = BaseRate * CW.Alive / 60.f * W[ax];
				}
				else
				{
					// with a team: the team's total, shared by perk weight and time alive
					if ( Team[ax] <= 0.f || Den[ax] <= 0.f )
					{
						continue;
					}
					Ex = Team[ax] * W[ax] * CW.Alive / Den[ax];
				}
				R.Act[ax] += Pts[ax];
				R.Expect[ax] += Ex;
			}
			Res[i] = R;
		}
	}

	for ( i = Res.Length - 1; i >= 0; i-- )
	{
		if ( Res[i].Sum.Alive <= 0.f )
		{
			Res.Remove(i, 1);
			continue;
		}
		for ( ax = 0; ax < 3; ax++ )
		{
			Res[i].Idx[ax] = Res[i].Expect[ax] > 0.f ? FMin(Res[i].Act[ax] / Res[i].Expect[ax], class'CD_Contribution'.default.IndexCap) : -1.f;
		}
		// survival: less taken than expected is better
		Res[i].Idx[3] = Res[i].Expect[3] > 0.f
			? FMin(Res[i].Expect[3] / FMax(Res[i].Act[3], Res[i].Expect[3] / class'CD_Contribution'.default.IndexCap), class'CD_Contribution'.default.IndexCap)
			: -1.f;
		// total: the perk's own weights for clear, large and support, plus survival
		class'CD_Contribution'.static.PerkWeights(Res[i].Perk, W);
		Ex = 0.f;
		WSum = 0.f;
		for ( ax = 0; ax < 3; ax++ )
		{
			if ( Res[i].Idx[ax] >= 0.f )
			{
				Ex += W[ax] * Res[i].Idx[ax];
				WSum += W[ax];
			}
		}
		if ( WSum > 0.f && Res[i].Idx[3] >= 0.f )
		{
			Res[i].Total = (1.f - class'CD_Contribution'.default.SurvivalShare) * Ex / WSum + class'CD_Contribution'.default.SurvivalShare * Res[i].Idx[3];
		}
		else if ( WSum > 0.f )
		{
			Res[i].Total = Ex / WSum;
		}
		else
		{
			Res[i].Total = Res[i].Idx[3];
		}
	}
}

private function int ByTotal(ContribResult A, ContribResult B)
{
	return A.Total < B.Total ? -1 : 0;
}

/* One chat line at the end of a wave: the best of each axis, or alone, your own indices */
function string LastContribSummary(optional Controller Only)
{
	local array<ContribResult> R;
	local ContribResult One;
	local int a, ax, i, Best;
	local array<string> Parts;
	local string s;

	a = TeamWaves.Length - 1;
	if ( a < 0 || TeamWaves[a].bBoss )
	{
		return "";
	}
	ComputeContribution(a, R);
	if ( R.Length == 0 )
	{
		return "";
	}
	// alone, or one player's own line when the room does not share stats
	if ( R.Length == 1 || Only != None )
	{
		Best = 0;
		if ( Only != None )
		{
			Best = INDEX_NONE;
			for ( i = 0; i < R.Length; i++ )
			{
				if ( Players[R[i].P].C == Only )
				{
					Best = i;
				}
			}
			if ( Best == INDEX_NONE )
			{
				return "";
			}
		}
		One = R[Best];
		for ( ax = 0; ax < 4; ax++ )
		{
			if ( One.Idx[ax] >= 0.f )
			{
				Parts.AddItem( class'CD_Contribution'.static.AxisKey(ax) $ " " $ class'CD_Contribution'.static.IndexText(One.Idx[ax]) );
			}
		}
		JoinArray(Parts, s, ", ");
		if ( Parts.Length == 0 )
		{
			return "";
		}
		return "<local>CD_DetailStats.ContribSoloString</local>" $ s $ (One.bSolo ? " <local>CD_DetailStats.ContribEstimateString</local>" : "");
	}
	for ( ax = 0; ax < 4; ax++ )
	{
		Best = INDEX_NONE;
		for ( i = 0; i < R.Length; i++ )
		{
			if ( R[i].Idx[ax] >= 0.f && ( Best == INDEX_NONE || R[i].Idx[ax] > R[Best].Idx[ax] ) )
			{
				Best = i;
			}
		}
		if ( Best != INDEX_NONE )
		{
			Parts.AddItem( class'CD_Contribution'.static.AxisKey(ax) $ " " $ Players[R[Best].P].PlayerName
				$ " (" $ class'CD_Contribution'.static.IndexText(R[Best].Idx[ax]) $ ")" );
		}
	}
	JoinArray(Parts, s, ", ");
	return Parts.Length == 0 ? "" : "<local>CD_DetailStats.ContribMVPString</local>" $ s;
}

/* ------------------------------------------------- rage and timelines (#23) */

function int SeriesBucket()
{
	return Max(0, int((WorldInfo.RealTimeSeconds - TeamWaveStartTime) / SERIES_STEP));
}

/* A player hit a large zed: blame a rage that shows now on the hit before it */
function WatchRage(KFPawn_Monster Zed, Controller C)
{
	local int k;
	local RageWatch W;

	k = Rages.Find('Zed', Zed);
	if ( k == INDEX_NONE )
	{
		W.Zed = Zed;
		W.bRaged = Zed.bIsEnraged; // already raging when first hit: nobody's doing here
		k = Rages.Length;
		Rages.AddItem(W);
	}
	CheckRage(k);
	Rages[k].LastHitter = C;
	Rages[k].LastHitTime = WorldInfo.TimeSeconds;
}

/* The game enrages a Scrake right after scoring the hit that did it, so a rage is
   noticed at the next hit or the next sample and blamed on the last hitter */
function CheckRage(int k)
{
	local int i, z;
	local string ZedName;
	local LargeKillRec R;

	if ( Rages[k].bRaged || Rages[k].Zed == None || !Rages[k].Zed.bIsEnraged )
	{
		return;
	}
	Rages[k].bRaged = true;
	if ( Rages[k].LastHitter == None || WorldInfo.TimeSeconds - Rages[k].LastHitTime > RAGE_CREDIT_WINDOW )
	{
		return;
	}
	i = FindPlayer(Rages[k].LastHitter, false);
	if ( i == INDEX_NONE )
	{
		return;
	}
	ZedName = class'CD_ZedNameUtils'.static.GetZedNameFromClass( Rages[k].Zed.Class );
	if ( ZedName == "" )
	{
		ZedName = string( Rages[k].Zed.Class.Name );
	}
	z = Players[i].Larges.Find('ZedName', ZedName);
	if ( z == INDEX_NONE )
	{
		R.ZedName = ZedName;
		z = Players[i].Larges.Length;
		Players[i].Larges.AddItem(R);
	}
	Players[i].Larges[z].Raged += 1;
}

function CheckRages()
{
	local int k;

	for ( k = Rages.Length - 1; k >= 0; k-- )
	{
		if ( Rages[k].Zed == None || !Rages[k].Zed.IsAliveAndWell() )
		{
			Rages.Remove(k, 1);
			continue;
		}
		CheckRage(k);
	}
}

function RecordKill(Controller Killer, KFPawn_Monster Zed, optional class<DamageType> DT)
{
	local int i, k;
	local string ZedName;
	local LargeKillRec R;
	local class<KFPawn_Monster> Cls;
	local class<KFDamageType> KFDT;
	local ZedKillRec ZK;
	local WeapKillRec WK;

	if ( Zed == None )
	{
		return;
	}
	i = FindPlayer(Killer);
	if ( i == INDEX_NONE )
	{
		return;
	}

	Cls = class<KFPawn_Monster>( class'CD_ZedNameUtils'.static.CheckPawnClassRemap( Zed.Class, "CD_DetailStats.RecordKill", false ) );
	if ( Cls == None )
	{
		Cls = Zed.Class;
	}
	k = Players[i].ZedKills.Find('Cls', Cls);
	if ( k == INDEX_NONE )
	{
		ZK.Cls = Cls;
		k = Players[i].ZedKills.Length;
		Players[i].ZedKills.AddItem(ZK);
	}
	Players[i].ZedKills[k].Kills += 1;
	NoteWeaponKill(i, Zed, DT);

	KFDT = class<KFDamageType>(DT);
	if ( KFDT != None && KFDT.default.WeaponDef != None )
	{
		k = Players[i].WeapKills.Find('Def', KFDT.default.WeaponDef);
		if ( k == INDEX_NONE )
		{
			WK.Def = KFDT.default.WeaponDef;
			k = Players[i].WeapKills.Length;
			Players[i].WeapKills.AddItem(WK);
		}
		Players[i].WeapKills[k].Kills += 1;
		if ( Cls.static.IsLargeZed() )
		{
			Players[i].WeapKills[k].LargeKills += 1;
		}
	}

	if ( !Zed.bLargeZed )
	{
		return;
	}
	ZedName = class'CD_ZedNameUtils'.static.GetZedNameFromClass( Zed.Class );
	if ( ZedName == "" )
	{
		ZedName = string( Zed.Class.Name );
	}
	k = Players[i].Larges.Find('ZedName', ZedName);
	if ( k == INDEX_NONE )
	{
		R.ZedName = ZedName;
		k = Players[i].Larges.Length;
		Players[i].Larges.AddItem(R);
	}
	Players[i].Larges[k].Kills += 1;
	if ( !Zed.bIsEnraged )
	{
		Players[i].Larges[k].KilledUnraged += 1;
	}
	Players[i].Larges[k].TTKSum += WorldInfo.TimeSeconds - Zed.CreationTime;
}

/* At the end of each wave, before the game folds the wave's numbers into its totals */
function RecordWaveEnd()
{
	local KFPlayerController KFPC;
	local int i;
	local WaveRec W;

	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator || KFPC.MatchStats == None )
		{
			continue;
		}
		i = FindPlayer(KFPC);
		if ( i == INDEX_NONE )
		{
			continue;
		}
		W.Wave = MyKFGRI.WaveNum;
		W.DamageDealt = KFPC.MatchStats.GetDamageDealtInWave();
		W.DamageTaken = KFPC.MatchStats.GetDamageTakenInWave();
		W.HealsGiven = KFPC.MatchStats.GetHealGivenInWave();
		W.Kills = KFPC.PlayerReplicationInfo.Kills - Players[i].LastKills;
		W.Deaths = KFPC.PlayerReplicationInfo.Deaths - Players[i].LastDeaths;
		W.LargeKills = KFPC.MatchStats.TotalLargeZedKills - Players[i].LastLargeKills;
		Players[i].LastKills = KFPC.PlayerReplicationInfo.Kills;
		Players[i].LastDeaths = KFPC.PlayerReplicationInfo.Deaths;
		Players[i].LastLargeKills = KFPC.MatchStats.TotalLargeZedKills;
		Players[i].Waves.AddItem(W);
	}
}

/* ------------------------------------------------------------ team waves */

/* CD_Survival.StartWave, after the spawn manager has set up the wave */
function TeamWaveStart(int LivingPlayers, int MM, int WaveTotal)
{
	local TeamWaveRec R;
	local int k;

	if ( bTeamWaveActive )
	{
		TeamWaveEnd(WEC_TeamWipedOut, 0, 0, "unfinished");
	}
	LargeHits.Length = 0;
	DoshWaveStart();
	R.Wave = MyKFGRI.WaveNum;
	R.Loop = 1 + LoopCount;
	R.Attempt = 1;
	for ( k = 0; k < TeamWaves.Length; k++ )
	{
		if ( TeamWaves[k].Wave == R.Wave && TeamWaves[k].Loop == R.Loop )
		{
			R.Attempt = TeamWaves[k].Attempt + 1;
		}
	}
	R.bBoss = MyKFGRI.IsBossWave();
	R.Players = LivingPlayers;
	R.MaxMonsters = MM;
	R.WaveTotal = WaveTotal;
	R.MMReachedAt = -1.f;
	R.AllSpawnedAt = -1.f;
	R.TraderBefore = LastTeamWaveEndTime > 0.f ? WorldInfo.RealTimeSeconds - LastTeamWaveEndTime : 0.f;
	CurTeam = R;
	for ( k = 0; k < Players.Length; k++ )
	{
		Players[k].Cur = EmptyContrib;
		Players[k].CurSeries = EmptySeries;
		Players[k].NeedSince = 0.f;
		Players[k].bInZT = false;
	}
	bZTOn = false;
	Rages.Length = 0;
	TeamWaveStartTime = WorldInfo.RealTimeSeconds;
	LastTeamSampleTime = TeamWaveStartTime;
	bLastSampleAtMM = false;
	bTeamWaveActive = true;
	if ( Wipe == None )
	{
		Wipe = new(Outer) class'CD_WipeAnalysis';
	}
	Wipe.Begin(LivingPlayers);
	if ( FeatureOn("replay") )
	{
		if ( Replay == None )
		{
			Replay = new(Outer) class'CD_Replay';
		}
		Replay.Begin(TeamWaves.Length);
	}
}

/* Every half second during a wave (CD_Survival.UpdatePracticeInfo) */
function TeamSample(int Alive, int LargeAlive, int MM, int Waiting, bool bAllSpawned)
{
	local float Now, Elapsed;
	local KFPlayerController KFPC;
	local KFPerk Perk;
	local int i, k;

	if ( !bTeamWaveActive )
	{
		return;
	}
	Now = WorldInfo.RealTimeSeconds;
	Elapsed = Now - TeamWaveStartTime;
	// contribution: time alive and the perk played
	k = SeriesBucket();   // the same for every player
	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.Pawn == None || !KFPC.Pawn.IsAliveAndWell() || KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			continue;
		}
		i = FindPlayer(KFPC);
		if ( i == INDEX_NONE )
		{
			continue;
		}
		Players[i].Cur.Alive += Now - LastTeamSampleTime;
		SampleWeapon(i, KFPC.Pawn, Now - LastTeamSampleTime);
		if ( Players[i].CurSeries.HP.Length <= k )
		{
			Players[i].CurSeries.HP.Length = k + 1;
		}
		Players[i].CurSeries.HP[k] = KFPC.Pawn.Health;
		Perk = KFPC.GetPerk();
		if ( Perk != None )
		{
			Players[i].Cur.Perk = Perk.Class.Name;
		}
	}
	CheckRages();
	SamplePerks();
	if ( Wipe != None )
	{
		Wipe.Sample(Alive, MM);
	}
	if ( Replay != None )
	{
		Replay.Sample();
	}
	if ( bLastSampleAtMM )
	{
		CurTeam.TimeAtMM += Now - LastTeamSampleTime;
	}
	LastTeamSampleTime = Now;
	bLastSampleAtMM = MM > 0 && Alive >= MM;
	if ( bLastSampleAtMM && CurTeam.MMReachedAt < 0.f )
	{
		CurTeam.MMReachedAt = Elapsed;
	}
	if ( bAllSpawned && CurTeam.AllSpawnedAt < 0.f )
	{
		CurTeam.AllSpawnedAt = Elapsed;
	}
	CurTeam.MaxMonsters = Max(CurTeam.MaxMonsters, MM);
	CurTeam.PeakAlive = Max(CurTeam.PeakAlive, Alive);
	CurTeam.PeakLargeAlive = Max(CurTeam.PeakLargeAlive, LargeAlive);
	CurTeam.PeakWaiting = Max(CurTeam.PeakWaiting, Waiting);
	CurTeam.AliveSum += Alive;
	CurTeam.Samples += 1;
}

/* A player died (CD_Survival.Killed, before the game checks for the wave end) */
function TeamPlayerDied(Controller C, optional Pawn Victim, optional Controller Killer)
{
	local int i;

	if ( bTeamWaveActive )
	{
		CurTeam.Deaths += 1;
		if ( Wipe != None )
		{
			Wipe.NoteDeath(C, Victim, Killer);
		}
		if ( Replay != None )
		{
			Replay.NoteDeath(C, Killer, Victim);
		}
		i = FindPlayer(C);
		if ( i != INDEX_NONE )
		{
			Players[i].Cur.Deaths += 1;
		}
	}
}

/* Any zed killed during a wave (CD_Survival.Killed) */
function TeamZedKilled(KFPawn_Monster Zed)
{
	if ( !bTeamWaveActive || Zed == None )
	{
		return;
	}
	CurTeam.ZedKills += 1;
	if ( Wipe != None )
	{
		Wipe.NoteKill(Zed);
	}
	if ( Replay != None )
	{
		Replay.NoteZedKilled(Zed);
	}
	if ( Zed.bLargeZed )
	{
		CurTeam.LargeKills += 1;
		CurTeam.LargeTTKSum += WorldInfo.TimeSeconds - Zed.CreationTime;
		if ( !Zed.bIsEnraged )
		{
			CurTeam.LargeUnraged += 1;
		}
	}
}

/* CD_Survival.WaveEnded (before a retry is offered), or the end of the match */
function TeamWaveEnd(EWaveEndCondition WinCondition, int LivingPlayers, int Spawned, optional string Result)
{
	local KFPlayerController KFPC;
	local string SceneJSON;
	local float Now;
	local int i;

	if ( !bTeamWaveActive )
	{
		return;
	}
	ZTEnd();
	Now = WorldInfo.RealTimeSeconds;
	if ( bLastSampleAtMM )
	{
		CurTeam.TimeAtMM += Now - LastTeamSampleTime;
	}
	CurTeam.Duration = Now - TeamWaveStartTime;
	CurTeam.PlayersAlive = LivingPlayers;
	CurTeam.Spawned = Spawned;
	if ( Result == "" )
	{
		switch ( WinCondition )
		{
			case WEC_WaveWon:      Result = "cleared"; break;
			case WEC_TeamWipedOut: Result = "wiped";   break;
			case WEC_GameWon:      Result = "won";     break;
			default:               Result = string(WinCondition);
		}
	}
	CurTeam.Result = Result;
	if ( Replay != None )
	{
		Replay.End(Result);
	}
	// why the team wiped (#36): in chat now, on the results screen and in the match JSON
	if ( Wipe != None )
	{
		if ( Result == "wiped" )
		{
			Wipe.Analyze(CurTeam.Wave, CurTeam.Attempt);
			CurTeam.WipeJSON = Wipe.LastJSON;
			// the moment before it, to practice again (#70); a boss would end the practice match, and practice is not kept
			if ( !CurTeam.bBoss && MatchFamily != "training" )
			{
				SceneJSON = Wipe.SaveScene(CurTeam.Wave);
				if ( SceneJSON != "" )
				{
					CurTeam.WipeJSON = Left(CurTeam.WipeJSON, Len(CurTeam.WipeJSON) - 1) $ ", \"scene\": " $ SceneJSON $ "}";
				}
			}
			LastWipeRows = Wipe.LastRows;
			if ( Wipe.LastChat != "" )
			{
				BroadcastLocalizedEcho(Wipe.LastChat);
			}
		}
		else
		{
			Wipe.Stop();
		}
		// lanes (#44): every wave
		Wipe.Lanes();
		CurTeam.LaneJSON = Wipe.LastLaneJSON;
		if ( Wipe.LastLaneRow != "" )
		{
			LastLaneRow = Wipe.LastLaneRow;
		}
		if ( Result != "wiped" )
		{
			LastWipeRows = "";
		}
	}
	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.MatchStats != None )
		{
			CurTeam.DamageDealt += KFPC.MatchStats.GetDamageDealtInWave();
			CurTeam.DamageTaken += KFPC.MatchStats.GetDamageTakenInWave();
			CurTeam.HealsGiven += KFPC.MatchStats.GetHealGivenInWave();
			i = FindPlayer(KFPC, false);
			if ( i != INDEX_NONE )
			{
				Players[i].Cur.Heal = KFPC.MatchStats.GetHealGivenInWave();
			}
		}
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		if ( Players[i].Cur.Alive > 0.f || Players[i].Cur.ZedPts > 0.f || Players[i].Cur.LargePts > 0.f )
		{
			Players[i].Cur.Attempt = TeamWaves.Length;
			Players[i].Cur.WaveTime = CurTeam.Duration;
			Players[i].Contrib.AddItem(Players[i].Cur);
		}
		if ( Players[i].CurSeries.Dmg.Length > 0 || Players[i].CurSeries.HP.Length > 0 )
		{
			Players[i].CurSeries.Attempt = TeamWaves.Length;
			Players[i].Series.AddItem(Players[i].CurSeries);
		}
		Players[i].Cur = EmptyContrib;
		Players[i].CurSeries = EmptySeries;
	}
	TeamWaves.AddItem(CurTeam);
	LastTeamWaveEndTime = Now;
	bTeamWaveActive = false;
}

/* One line for the wave end summary: how soon MaxMonsters was reached and the share of time at it */
function string LastTeamWaveSummary()
{
	local TeamWaveRec R;

	if ( TeamWaves.Length == 0 )
	{
		return "";
	}
	R = TeamWaves[TeamWaves.Length - 1];
	if ( R.bBoss || R.MaxMonsters <= 0 )
	{
		return "";
	}
	if ( R.MMReachedAt < 0.f )
	{
		return "<local>CD_DetailStats.MMNotReachedString</local>";
	}
	return "<local>CD_DetailStats.MMReachedString</local>" $ class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(R.MMReachedAt)
		$ "<local>CD_DetailStats.SecondsString</local>, <local>CD_DetailStats.AtMMString</local>" $ Pct(Round(R.TimeAtMM * 10.f), Round(R.Duration * 10.f));
}

static function string Sec(float f)
{
	return class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(f);
}

/* The team record of one wave attempt as JSON */
function string TeamWaveJSON(TeamWaveRec R)
{
	return "{\"wave\": " $ R.Wave $ ", \"loop\": " $ R.Loop $ ", \"attempt\": " $ R.Attempt $ ", \"boss\": " $ (R.bBoss ? "true" : "false")
		$ ", \"result\": \"" $ R.Result $ "\", \"players\": " $ R.Players $ ", \"playersAlive\": " $ R.PlayersAlive
		$ ", \"maxMonsters\": " $ R.MaxMonsters $ ", \"waveTotal\": " $ R.WaveTotal $ ", \"spawned\": " $ R.Spawned
		$ ", \"traderBefore\": " $ Sec(R.TraderBefore) $ ", \"duration\": " $ Sec(R.Duration)
		$ ", \"mmReachedAt\": " $ (R.MMReachedAt < 0.f ? "null" : Sec(R.MMReachedAt))
		$ ", \"timeAtMM\": " $ Sec(R.TimeAtMM)
		$ ", \"timeAtMMPct\": " $ (R.Duration > 0.f ? Sec(100.f * R.TimeAtMM / R.Duration) : "0")
		$ ", \"allSpawnedAt\": " $ (R.AllSpawnedAt < 0.f ? "null" : Sec(R.AllSpawnedAt))
		$ ", \"peakAlive\": " $ R.PeakAlive $ ", \"avgAlive\": " $ (R.Samples > 0 ? Sec(R.AliveSum / R.Samples) : "0")
		$ ", \"peakLargeAlive\": " $ R.PeakLargeAlive $ ", \"peakWaiting\": " $ R.PeakWaiting
		$ ", \"zedKills\": " $ R.ZedKills $ ", \"largeKills\": " $ R.LargeKills $ ", \"largeUnraged\": " $ R.LargeUnraged
		$ ", \"largeTTK\": " $ (R.LargeKills > 0 ? Sec(R.LargeTTKSum / R.LargeKills) : "null") $ ", \"deaths\": " $ R.Deaths
		$ ", \"damageDealt\": " $ R.DamageDealt $ ", \"damageTaken\": " $ R.DamageTaken $ ", \"healsGiven\": " $ R.HealsGiven
		$ ", \"killsPerMinute\": " $ (R.Duration > 0.f ? Sec(60.f * R.ZedKills / R.Duration) : "0")
		$ ", \"damagePerSecond\": " $ (R.Duration > 0.f ? Sec(R.DamageDealt / R.Duration) : "0")
		$ ", \"zedTimes\": " $ R.ZTCount $ ", \"zedTimeSeconds\": " $ Sec(R.ZTTime) $ ", \"zedTimeLongest\": " $ Sec(R.ZTLongest)
		$ ", \"zedTimeExtensions\": " $ R.ZTExt $ ", \"zedTimeDamage\": " $ R.ZTDmg
		$ (R.WipeJSON != "" ? ", \"wipe\": " $ R.WipeJSON : "")
		$ (R.LaneJSON != "" ? ", \"lanes\": " $ R.LaneJSON : "") $ "}";
}

/* ------------------------------------------------------- sending to client */

/* The Details and Contribution lists of one player (Target, the requester by default),
   sent to the requester; for another player also the Player Stats numbers */
function SendTo(CD_PlayerController CDPC, optional Controller Target)
{
	local int i, k, TotalHP, TotalAR;
	local array<string> Rows;
	local string s;
	local array<DamageTakenRec> Taken;
	local byte b;

	if ( Target == None )
	{
		Target = CDPC;
	}
	i = FindPlayer(Target, Target == CDPC);
	if ( i == INDEX_NONE )
	{
		for ( b = 0; b < 11; b++ )
		{
			CDPC.ClientReceiveDetailStats(b, "");
		}
		CDPC.ClientReceiveDetailStats(11, LastWipeRows);
		CDPC.ClientReceiveDetailStats(12, LastLaneRow);
		CDPC.ClientReceiveDetailStats(13, "");
		CDPC.ClientReceiveDetailStats(14, "");
		return;
	}

	// 0: damage taken, most first
	Taken = Players[i].Taken;
	Taken.Sort(ByDamageTaken);
	for ( k = 0; k < Taken.Length; k++ )
	{
		TotalHP += Taken[k].HealthLost;
		TotalAR += Taken[k].ArmorLost;
	}
	for ( k = 0; k < Taken.Length && k < 30; k++ )
	{
		Rows.AddItem( Clean(class'CD_DeathRecap'.static.Label(Taken[k].Source, Taken[k].Kind)) $ "\n" $ Taken[k].Hits $ "\n"
			$ Taken[k].HealthLost $ "\n" $ Taken[k].ArmorLost $ "\n" $ Pct(Taken[k].HealthLost + Taken[k].ArmorLost, TotalHP + TotalAR) );
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(0, s);

	// 1: large zeds
	Rows.Length = 0;
	for ( k = 0; k < Players[i].Larges.Length; k++ )
	{
		Rows.AddItem( Players[i].Larges[k].ZedName $ "\n" $ Players[i].Larges[k].Kills $ "\n"
			$ Pct(Players[i].Larges[k].KilledUnraged, Players[i].Larges[k].Kills) $ "\n"
			$ class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(Players[i].Larges[k].TTKSum / float(Max(Players[i].Larges[k].Kills, 1))) $ "\n"
			$ Players[i].Larges[k].Raged );
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(1, s);

	// 2: waves
	Rows.Length = 0;
	for ( k = 0; k < Players[i].Waves.Length; k++ )
	{
		Rows.AddItem( Players[i].Waves[k].Wave $ "\n" $ class'CD_Object'.static.AddCommaToInt(Players[i].Waves[k].DamageDealt) $ "\n"
			$ Players[i].Waves[k].DamageTaken $ "\n" $ Players[i].Waves[k].Kills $ "\n" $ Players[i].Waves[k].LargeKills $ "\n"
			$ Players[i].Waves[k].HealsGiven $ "\n" $ Players[i].Waves[k].Deaths );
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(2, s);

	// 3: deaths
	Rows.Length = 0;
	for ( k = 0; k < Players[i].Deaths.Length && k < 20; k++ )
	{
		Rows.AddItem( "Wave " $ Players[i].Deaths[k].Wave $ ": " $ Clean(Players[i].Deaths[k].Killer) );
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(3, s);

	SendContribTo(CDPC, i);
	SendPlayerStatsTo(CDPC, i, Target);
	SendSeriesTo(CDPC, i);
	// 11: the latest wipe analysis (#36), the same for everyone
	CDPC.ClientReceiveDetailStats(11, LastWipeRows);
	// 12: the sides of the team in the latest wave (#44)
	CDPC.ClientReceiveDetailStats(12, LastLaneRow);
	// 13: the weapons of the viewed player (#46)
	CDPC.ClientReceiveDetailStats(13, WeaponUseRows(i));
	// 14: the Dosh of the viewed player (#51)
	CDPC.ClientReceiveDetailStats(14, DoshRow(i));
}

/*
 * Trends (#28): the player's damage and health over each wave attempt, the latest
 * MAX_SENT_SERIES, the running wave included. One call per attempt keeps each string short.
 */
const MAX_SENT_SERIES = 16;

function SendSeriesTo(CD_PlayerController CDPC, int i)
{
	local array<SeriesRec> All;
	local int k, First, TW, Score;
	local TeamWaveRec R;
	local array<ContribResult> Res;

	All = Players[i].Series;
	if ( bTeamWaveActive && (Players[i].CurSeries.Dmg.Length > 0 || Players[i].CurSeries.HP.Length > 0) )
	{
		All.AddItem(Players[i].CurSeries);
		All[All.Length - 1].Attempt = TeamWaves.Length;
	}
	First = Max(0, All.Length - MAX_SENT_SERIES);
	CDPC.ClientBeginSeries(All.Length - First, int(SERIES_STEP));
	for ( k = First; k < All.Length; k++ )
	{
		TW = All[k].Attempt;
		if ( TW < TeamWaves.Length )
		{
			R = TeamWaves[TW];
		}
		else
		{
			R = CurTeam;
		}
		// the player's contribution in that attempt (#45), 100 = what the perk is expected to do
		Score = -1;
		if ( TW < TeamWaves.Length )
		{
			ComputeContribution(TW, Res);
			if ( i < Res.Length && Res[i].Total >= 0.f )
			{
				Score = Round(Res[i].Total * 100.f);
			}
		}
		CDPC.ClientReceiveSeries(k - First, R.Wave, R.Loop, R.Attempt, R.bBoss, TW >= TeamWaves.Length,
			IntsCSV(All[k].Dmg), IntsCSV(All[k].HP), Score);
	}
}

static function string IntsCSV(const out array<int> A)
{
	local string S;
	local int k;

	for ( k = 0; k < A.Length; k++ )
	{
		S $= ( k == 0 ? "" : "," ) $ A[k];
	}
	return S;
}

/* 6-9: the Player Stats tab for another player (the player's own numbers come from their own machine).
   6: kills, shots fired, hits, headshots, damage dealt, damage taken, heals given, heals received, dosh, deaths
   7: large, medium, trash, robot and boss kills; 8: weapon path, damage, headshots, large kills, kills; 9: zed path, kills */
function SendPlayerStatsTo(CD_PlayerController CDPC, int i, Controller Target)
{
	local KFPlayerController KFPC;
	local EphemeralMatchStats MS;
	local array<string> Rows;
	local string s;
	local int k, w, HS, Large, Medium, Trash, Robot, BossK, Kills, LargeKills;
	local class<KFPawn_Monster> Cls;
	local array<WeaponDamage> WDL;
	local array<class<KFWeaponDefinition> > Done;

	KFPC = KFPlayerController(Target);
	if ( Target == CDPC || KFPC == None || KFPC.MatchStats == None || KFPC.PlayerReplicationInfo == None )
	{
		CDPC.ClientReceiveDetailStats(6, "");
		CDPC.ClientReceiveDetailStats(7, "");
		CDPC.ClientReceiveDetailStats(8, "");
		CDPC.ClientReceiveDetailStats(9, "");
		return;
	}
	MS = KFPC.MatchStats;

	if ( CD_Survival(WorldInfo.Game) != None && CD_Survival(WorldInfo.Game).bCountHeadshotsPerPellet )
	{
		HS = KFPC.ShotsHitHeadshot;
	}
	else
	{
		HS = MS.TotalHeadShots + MS.GetHeadShotsInWave();
	}
	CDPC.ClientReceiveDetailStats(6, KFPC.PlayerReplicationInfo.Kills $ "\n" $ KFPC.ShotsFired $ "\n" $ KFPC.ShotsHit $ "\n" $ HS
		$ "\n" $ (MS.TotalDamageDealt + MS.GetDamageDealtInWave()) $ "\n" $ (MS.TotalDamageTaken + MS.GetDamageTakenInWave())
		$ "\n" $ (MS.TotalAmountHealGiven + MS.GetHealGivenInWave()) $ "\n" $ (MS.TotalAmountHealReceived + MS.GetHealReceivedInWave())
		$ "\n" $ (MS.TotalDoshEarned + MS.GetDoshEarnedInWave()) $ "\n" $ KFPC.PlayerReplicationInfo.Deaths);

	for ( k = 0; k < Players[i].ZedKills.Length; k++ )
	{
		Cls = Players[i].ZedKills[k].Cls;
		if ( Cls == None )
		{
			continue;
		}
		if ( Cls.static.IsABoss() )
		{
			BossK += Players[i].ZedKills[k].Kills;
		}
		else if ( ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedDAR') )
		{
			Robot += Players[i].ZedKills[k].Kills;
		}
		else if ( Cls.static.IsLargeZed() )
		{
			Large += Players[i].ZedKills[k].Kills;
		}
		else if ( ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedBloat') || ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedHusk')
			|| ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedSiren') )
		{
			Medium += Players[i].ZedKills[k].Kills;
		}
		else
		{
			Trash += Players[i].ZedKills[k].Kills;
		}
		Rows.AddItem( PathName(Cls) $ "\n" $ Players[i].ZedKills[k].Kills );
	}
	CDPC.ClientReceiveDetailStats(7, Large $ "\n" $ Medium $ "\n" $ Trash $ "\n" $ Robot $ "\n" $ BossK);
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(9, s);

	// damage and headshots per weapon are recorded on the server; kills per weapon come from RecordKill
	Rows.Length = 0;
	WDL = MS.WeaponDamageList;
	for ( k = 0; k < WDL.Length; k++ )
	{
		if ( WDL[k].WeaponDef == None )
		{
			continue;
		}
		Kills = 0;
		LargeKills = 0;
		w = Players[i].WeapKills.Find('Def', WDL[k].WeaponDef);
		if ( w != INDEX_NONE )
		{
			Kills = Players[i].WeapKills[w].Kills;
			LargeKills = Players[i].WeapKills[w].LargeKills;
		}
		Done.AddItem(WDL[k].WeaponDef);
		Rows.AddItem( PathName(WDL[k].WeaponDef) $ "\n" $ WDL[k].DamageAmount $ "\n" $ WDL[k].HeadShots $ "\n" $ LargeKills $ "\n" $ Kills );
	}
	for ( w = 0; w < Players[i].WeapKills.Length; w++ )
	{
		if ( Done.Find(Players[i].WeapKills[w].Def) == INDEX_NONE )
		{
			Rows.AddItem( PathName(Players[i].WeapKills[w].Def) $ "\n0\n0\n" $ Players[i].WeapKills[w].LargeKills $ "\n" $ Players[i].WeapKills[w].Kills );
		}
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(8, s);
}

/* 4: everyone's indices, best total first; 5: this player's numbers and their share of the team's */
function SendContribTo(CD_PlayerController CDPC, int Me)
{
	local array<ContribResult> R;
	local array<string> Rows;
	local ContribWave Mine, Team, One;
	local int k, ax;
	local string s;
	local bool bShare;

	bShare = CD_Survival(WorldInfo.Game) == None || CD_Survival(WorldInfo.Game).bShareStats;
	ComputeContribution(-1, R);
	R.Sort(ByTotal);
	for ( k = 0; k < R.Length; k++ )
	{
		One = R[k].Sum;
		AddWave(Team, One);
		if ( R[k].P == Me )
		{
			Mine = One;
		}
		else if ( !bShare )
		{
			continue;
		}
		s = Clean(Players[R[k].P].PlayerName) $ (R[k].P == Me ? " *" : "") $ "\n" $ R[k].Perk;
		for ( ax = 0; ax < 4; ax++ )
		{
			s $= "\n" $ class'CD_Contribution'.static.IndexText(R[k].Idx[ax]);
		}
		s $= "\n" $ class'CD_Contribution'.static.IndexText(R[k].Total);
		Rows.AddItem(s);
	}
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(4, s);

	Rows.Length = 0;
	Rows.AddItem( "<local>CD_DetailStats.ItemZed</local>\n" $ Sec(Mine.ZedPts) $ "\n" $ Pct(Round(Mine.ZedPts * 10.f), Round(Team.ZedPts * 10.f)) );
	Rows.AddItem( "<local>CD_DetailStats.ItemLarge</local>\n" $ Sec(Mine.LargePts) $ "\n" $ Pct(Round(Mine.LargePts * 10.f), Round(Team.LargePts * 10.f)) );
	Rows.AddItem( "<local>CD_DetailStats.ItemStuns</local>\n" $ Mine.Stuns $ " (" $ Mine.LargeStuns $ ")\n" $ Pct(Mine.Stuns, Team.Stuns) );
	Rows.AddItem( "<local>CD_DetailStats.ItemHeal</local>\n" $ Mine.Heal $ "\n" $ Pct(Mine.Heal, Team.Heal) );
	Rows.AddItem( "<local>CD_DetailStats.ItemZT</local>\n" $ Mine.ZTExt $ "\n" $ Pct(Mine.ZTExt, Team.ZTExt) );
	Rows.AddItem( "<local>CD_DetailStats.ItemSupply</local>\n" $ Mine.Supplies $ "\n" $ Pct(Mine.Supplies, Team.Supplies) );
	Rows.AddItem( "<local>CD_DetailStats.ItemTaken</local>\n" $ Mine.Taken $ "\n" $ Pct(Mine.Taken, Team.Taken) );
	Rows.AddItem( "<local>CD_DetailStats.ItemGrabs</local>\n" $ Mine.Grabs $ "\n" $ Pct(Mine.Grabs, Team.Grabs) );
	Rows.AddItem( "<local>CD_DetailStats.ItemDeaths</local>\n" $ Mine.Deaths $ "\n" $ Pct(Mine.Deaths, Team.Deaths) );
	Rows.AddItem( "<local>CD_DetailStats.ItemAlive</local>\n" $ class'CD_Leaderboard'.static.FormatTime(Mine.Alive) $ "\n" $ Pct(Round(Mine.Alive), Round(Team.Alive)) );
	JoinArray(Rows, s, ROWSEP);
	CDPC.ClientReceiveDetailStats(5, s);
	CDPC.ClientReceiveDetailStats(10, PerkRows(Me));
}

/* --------------------------------------------- perk detail (#37), output */

/* The perk a player played longest, over the finished wave attempts */
function name MainPerk(int i)
{
	local array<name> Perks;
	local array<float> T;
	local int k, j, Best;

	for ( k = 0; k < Players[i].Contrib.Length; k++ )
	{
		if ( Players[i].Contrib[k].Perk == '' )
		{
			continue;
		}
		j = Perks.Find(Players[i].Contrib[k].Perk);
		if ( j == INDEX_NONE )
		{
			j = Perks.Length;
			Perks.AddItem(Players[i].Contrib[k].Perk);
			T.AddItem(0.f);
		}
		T[j] += Players[i].Contrib[k].Alive;
	}
	if ( Perks.Length == 0 )
	{
		return '';
	}
	Best = 0;
	for ( j = 1; j < Perks.Length; j++ )
	{
		if ( T[j] > T[Best] )
		{
			Best = j;
		}
	}
	return Perks[Best];
}

static function AddStat(out array<PerkStat> Out, string Key, string Label, float Num, string Unit, int Decimals)
{
	local PerkStat S;

	S.Key = Key;
	S.Label = "<local>CD_DetailStats." $ Label $ "</local>";
	S.Num = Num;
	S.Unit = Unit;
	S.Decimals = Decimals;
	Out.AddItem(S);
}

/* The numbers that tell how a player did at their perk's own job; the first three are kept in the player's history */
function PerkStats(int i, out name Perk, out array<PerkStat> Out)
{
	local ContribWave S, One;
	local float Min, TTKSum;
	local int k, LargeKills, Raged;

	Out.Length = 0;
	Perk = MainPerk(i);
	for ( k = 0; k < Players[i].Contrib.Length; k++ )
	{
		One = Players[i].Contrib[k];
		AddWave(S, One);
	}
	for ( k = 0; k < Players[i].Larges.Length; k++ )
	{
		LargeKills += Players[i].Larges[k].Kills;
		TTKSum += Players[i].Larges[k].TTKSum;
		Raged += Players[i].Larges[k].Raged;
	}
	Min = S.Alive / 60.f;
	switch ( Perk )
	{
		case '':
			return;
		case 'KFPerk_Commando':
			AddStat(Out, "zedTimeAvg", "PerkZTAvg", S.ZTSeen > 0 ? S.ZTTime / S.ZTSeen : -1.f, "s", 1);
			AddStat(Out, "zedTimeMaxedPct", "PerkZTMaxRate", (S.ZTMaxed + S.ZTShort) > 0 ? 100.f * S.ZTMaxed / (S.ZTMaxed + S.ZTShort) : -1.f, "%", 0);
			AddStat(Out, "extensionsPerZedTime", "PerkZTExtPer", S.ZTSeen > 0 ? float(S.ZTExt) / S.ZTSeen : -1.f, "", 1);
			AddStat(Out, "zedTimeLongest", "PerkZTLongest", S.ZTSeen > 0 ? S.ZTLongest : -1.f, "s", 1);
			AddStat(Out, "extensions", "PerkZTExt", S.ZTExt, "", 0);
			AddStat(Out, "zedTimesNotExtended", "PerkZTNoExt", S.ZTSeen - S.ZTExtended, "", 0);
			AddStat(Out, "zedTimeTeamDamage", "PerkZTTeamDmg", S.ZTTeamDmg, "", 0);
			AddStat(Out, "zedTimeOwnDamage", "PerkZTOwnDmg", S.ZTDmg, "", 0);
			break;
		case 'KFPerk_FieldMedic':
			AddStat(Out, "healPerMinute", "PerkHealRate", Min >= 0.5f ? S.Heal / Min : -1.f, "/min", 0);
			AddStat(Out, "healResponse", "PerkResponse", S.RespCount > 0 ? S.RespSum / S.RespCount : -1.f, "s", 1);
			AddStat(Out, "buffUptimePct", "PerkBuffUptime", S.BuffSamples > 0 ? 100.f * S.BuffOn / S.BuffSamples : -1.f, "%", 0);
			AddStat(Out, "healOnFullPct", "PerkHealWasted", S.HealEvents > 0 ? 100.f * S.HealWasted / S.HealEvents : -1.f, "%", 0);
			AddStat(Out, "aliveRatePct", "PerkSelfAlive", S.WaveTime > 0.f ? 100.f * FMin(S.Alive / S.WaveTime, 1.f) : -1.f, "%", 0);
			AddStat(Out, "healResponses", "PerkResponses", S.RespCount, "", 0);
			break;
		case 'KFPerk_Sharpshooter':
		case 'KFPerk_Gunslinger':
		case 'KFPerk_Demolitionist':
			AddStat(Out, "largePerMinute", "PerkLargeRate", Min >= 0.5f ? S.LargePts / Min : -1.f, "/min", 1);
			AddStat(Out, "largeTTK", "PerkLargeTTK", LargeKills > 0 ? TTKSum / LargeKills : -1.f, "s", 1);
			AddStat(Out, "largeEnraged", "PerkRages", Raged, "", 0);
			AddStat(Out, "largeKills", "PerkLargeKills", LargeKills, "", 0);
			AddStat(Out, "largeStuns", "PerkLargeStuns", S.LargeStuns, "", 0);
			break;
		case 'KFPerk_Firebug':
		case 'KFPerk_SWAT':
			AddStat(Out, "clearPerMinute", "PerkClearRate", Min >= 0.5f ? S.ZedPts / Min : -1.f, "/min", 1);
			AddStat(Out, "stunsPerMinute", "PerkStunRate", Min >= 0.5f ? S.Stuns / Min : -1.f, "/min", 1);
			AddStat(Out, "takenPerMinute", "PerkTakenRate", Min >= 0.5f ? S.Taken / Min : -1.f, "/min", 0);
			AddStat(Out, "largePerMinute", "PerkLargeRate", Min >= 0.5f ? S.LargePts / Min : -1.f, "/min", 1);
			break;
		default:
			AddStat(Out, "largePerMinute", "PerkLargeRate", Min >= 0.5f ? S.LargePts / Min : -1.f, "/min", 1);
			AddStat(Out, "clearPerMinute", "PerkClearRate", Min >= 0.5f ? S.ZedPts / Min : -1.f, "/min", 1);
			AddStat(Out, "takenPerMinute", "PerkTakenRate", Min >= 0.5f ? S.Taken / Min : -1.f, "/min", 0);
			AddStat(Out, "largeKills", "PerkLargeKills", LargeKills, "", 0);
			AddStat(Out, "grabs", "PerkGrabs", S.Grabs, "", 0);
	}
}

static function string StatText(const out PerkStat S)
{
	local string V;

	if ( S.Num < 0.f )
	{
		return "-";
	}
	// rounded here: the shared one-decimal formatter cuts off (0.67 would show 0.6)
	V = S.Decimals > 0 ? Sec(float(Round(S.Num * 10.f)) / 10.f) : string(Round(S.Num));
	switch ( S.Unit )
	{
		case "s":    return V $ "<local>CD_DetailStats.SecondsString</local>";
		case "%":    return V $ "%";
		case "/min": return V $ "<local>CD_DetailStats.PerMinString</local>";
	}
	return V;
}

/* "<perk class>|label\nshown\nnumber\nunit|..." for the Contribution tab; heals per teammate for a medic */
function string PerkRows(int i)
{
	local array<PerkStat> Stats;
	local array<string> Rows;
	local name Perk;
	local int k;
	local string s;

	PerkStats(i, Perk, Stats);
	if ( Perk == '' )
	{
		return "";
	}
	Rows.AddItem(string(Perk));
	for ( k = 0; k < Stats.Length; k++ )
	{
		Rows.AddItem( Stats[k].Label $ "\n" $ StatText(Stats[k]) $ "\n"
			$ (Stats[k].Num < 0.f ? "-1" : class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(Stats[k].Num)) $ "\n" $ Stats[k].Unit );
	}
	if ( Perk == 'KFPerk_FieldMedic' )
	{
		for ( k = 0; k < Players[i].HealTo.Length; k++ )
		{
			Rows.AddItem( "<local>CD_DetailStats.PerkHealTo</local>" $ Clean(Players[Players[i].HealTo[k].P].PlayerName)
				$ "\n" $ Players[i].HealTo[k].HP $ "\n" $ Players[i].HealTo[k].HP $ "\n" );
		}
	}
	JoinArray(Rows, s, ROWSEP);
	return s;
}

/* The same as JSON: {"perk", "stats": {key: number or null}, "healTo": [{"name", "hp"}]} */
function string PerkJSON(int i)
{
	local array<PerkStat> Stats;
	local name Perk;
	local int k;
	local string s;

	PerkStats(i, Perk, Stats);
	if ( Perk == '' )
	{
		return "null";
	}
	s = "{\"perk\": \"" $ Perk $ "\", \"stats\": {";
	for ( k = 0; k < Stats.Length; k++ )
	{
		s $= (k > 0 ? ", " : "") $ "\"" $ Stats[k].Key $ "\": "
			$ (Stats[k].Num < 0.f ? "null" : class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(Stats[k].Num));
	}
	s $= "}, \"healTo\": [";
	for ( k = 0; k < Players[i].HealTo.Length; k++ )
	{
		s $= (k > 0 ? ", " : "") $ "{\"name\": \"" $ Esc(Players[Players[i].HealTo[k].P].PlayerName) $ "\", \"hp\": " $ Players[i].HealTo[k].HP $ "}";
	}
	return s $ "]}";
}

private function int ByDamageTaken(DamageTakenRec A, DamageTakenRec B)
{
	return (A.HealthLost + A.ArmorLost) - (B.HealthLost + B.ArmorLost);
}

static function string Pct(int Part, int Whole)
{
	if ( Whole <= 0 )
	{
		return "0%";
	}
	return class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(100.f * float(Part) / float(Whole)) $ "%";
}

/* Player names may hold the row separator */
static function string Clean(string s)
{
	return Repl(s, ROWSEP, "/");
}

/* ------------------------------------------------------------ JSON output */

/* The match ended during a wave: its record ends too */
function CloseTeamWave()
{
	if ( bTeamWaveActive )
	{
		TeamWaveEnd(WEC_TeamWipedOut, 0, NumAISpawnsQueued, "unfinished");
	}
}

/* Everything, for every player, to KFGame/Stats/CDEvolved_Match-<time>.json */
function WriteJSON(bool bVictory, string Stamp)
{
	local FileWriter F;
	local array<string> Out, Items;
	local KFPlayerController KFPC;
	local array<WeaponDamage> WDL;
	local int i, k, a;
	local string ReplayFile;
	local array<ContribResult> Contribs;
	local array<WaveContribSet> PerWave;
	local PlayerTotals Tot;

	CloseTeamWave();
	if ( Players.Length == 0 && TeamWaves.Length == 0 )
	{
		return;
	}

	// the 2D replay (#38) goes in its own file, named in the match JSON
	ReplayFile = (Replay != None) ? Replay.Write(Stamp, WorldInfo.GetMapName(true), SpawnCycle) : "";
	Out.AddItem("{");
	// 3: the reason "cheat" is only given for cheats; before, every victory without a boss had it
	Out.AddItem("  \"version\": 3,");
	Out.AddItem("  \"mod\": \"CD Evolved " $ `CD_VERSION $ "\",");
	Out.AddItem("  \"time\": \"" $ Stamp $ "\",");
	Out.AddItem("  \"map\": \"" $ Esc(WorldInfo.GetMapName(true)) $ "\",");
	Out.AddItem("  \"cycle\": \"" $ Esc(SpawnCycle) $ "\",");
	Out.AddItem("  \"difficulty\": " $ int(GameDifficulty) $ ",");
	Out.AddItem("  \"gameLength\": " $ GameLength $ ",");
	Out.AddItem("  \"waveReached\": " $ MyKFGRI.WaveNum $ ",");
	Out.AddItem("  \"victory\": " $ (bVictory ? "true" : "false") $ ",");
	if ( bUsedWinMatch )
	{
		// ended by an admin: not in the totals of the map and the cycle
		Out.AddItem("  \"winMatch\": true,");
	}
	Out.AddItem("  \"settingsCode\": \"" $ Esc(class'CD_SettingsCode'.static.Build(AllSettings)) $ "\",");
	if ( ReplayFile != "" )
	{
		Out.AddItem("  \"replay\": \"" $ Esc(ReplayFile) $ "\",");
	}
	if ( DifficultyController != None )
	{
		Out.AddItem("  \"dynamicDifficulty\": " $ DifficultyController.JSON() $ ",");
	}
	// ranking rule 2 (#60): is this match on the official ranking, and if not why
	if ( Leaderboard != None )
	{
		Out.AddItem("  \"ranking\": " $ Leaderboard.RankingJSON() $ ",");
		Out.AddItem("  \"challenge\": " $ Leaderboard.ChallengeJSON() $ ",");
	}
	// the match's family and template (#61, docs/ARCHITECTURE.md 8); Classic: "classic", null, null
	Out.AddItem("  \"family\": \"" $ Esc(MatchFamily) $ "\", \"templateId\": " $ (MatchTemplate != "" ? "\"" $ Esc(MatchTemplate) $ "\"" : "null")
		$ ", \"rulesetVersion\": " $ (MatchTemplate != "" ? string(MatchRuleset) : "null")
		$ (MatchMix != "" ? ", \"mix\": \"" $ Esc(MatchMix) $ "\"" : "") $ ",");
	AddMapShape(Out);
	Out.AddItem("  \"teamWaves\": [");
	for ( i = 0; i < TeamWaves.Length; i++ )
	{
		Out.AddItem("    " $ TeamWaveJSON(TeamWaves[i]) $ (i < TeamWaves.Length - 1 ? "," : ""));
	}
	Out.AddItem("  ],");
	Out.AddItem("  \"players\": [");

	ComputeContribution(-1, Contribs);
	// everyone's indices in each wave attempt (#45)
	PerWave.Length = TeamWaves.Length;
	for ( a = 0; a < TeamWaves.Length; a++ )
	{
		ComputeContribution(a, PerWave[a].R);
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		Out.AddItem("    {");
		Out.AddItem("      \"name\": \"" $ Esc(Players[i].PlayerName) $ "\",");
		Out.AddItem("      \"steamId\": \"" $ Esc(Players[i].SteamID) $ "\",");

		// "left": not in the server (or only watching) when the match ended. Its totals are those on leaving;
		// before 0.12.1 a player who had left had no totals at all.
		Tot = TotalsOf(i);
		if ( !Tot.bHere )
		{
			Out.AddItem("      \"left\": true,");
		}
		if ( Tot.bKnown )
		{
			Out.AddItem("      \"totals\": {\"kills\": " $ Tot.Kills $ ", \"deaths\": " $ Tot.Deaths
				$ ", \"damageDealt\": " $ Tot.Dealt $ ", \"damageTaken\": " $ Tot.Taken $ ", \"healsGiven\": " $ Tot.Healed
				$ ", \"largeKills\": " $ Tot.Large $ ", \"shotsFired\": " $ Tot.Shots $ ", \"shotsHit\": " $ Tot.Hits
				$ ", \"headshots\": " $ Tot.Heads $ "},");
		}
		KFPC = KFPlayerController(Players[i].C);
		if ( KFPC != None && KFPC.MatchStats != None && KFPC.PlayerReplicationInfo != None )
		{
			Items.Length = 0;
			WDL = KFPC.MatchStats.WeaponDamageList;
			for ( k = 0; k < WDL.Length; k++ )
			{
				if ( WDL[k].WeaponDef == None )
				{
					continue;
				}
				Items.AddItem("{\"weapon\": \"" $ WDL[k].WeaponDef.Name $ "\", \"damage\": " $ WDL[k].DamageAmount
					$ ", \"headshots\": " $ WDL[k].HeadShots $ ", \"kills\": " $ WDL[k].Kills $ ", \"largeKills\": " $ WDL[k].LargeZedKills
					$ WeaponUseJSON(i, WDL[k].WeaponDef, WDL[k].DamageAmount) $ "}");
			}
			AddJSONArray(Out, "weapons", Items, ",");
		}

		Items.Length = 0;
		for ( k = 0; k < Players[i].Taken.Length; k++ )
		{
			Items.AddItem("{\"source\": \"" $ Esc(Plain(Players[i].Taken[k].Source)) $ "\", \"kind\": \"" $ Players[i].Taken[k].Kind
				$ "\", \"hits\": " $ Players[i].Taken[k].Hits $ ", \"health\": " $ Players[i].Taken[k].HealthLost
				$ ", \"armor\": " $ Players[i].Taken[k].ArmorLost $ "}");
		}
		AddJSONArray(Out, "damageTaken", Items, ",");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Larges.Length; k++ )
		{
			Items.AddItem("{\"zed\": \"" $ Players[i].Larges[k].ZedName $ "\", \"kills\": " $ Players[i].Larges[k].Kills
				$ ", \"killedUnraged\": " $ Players[i].Larges[k].KilledUnraged $ ", \"raged\": " $ Players[i].Larges[k].Raged
				$ ", \"avgTimeToKill\": " $ class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(Players[i].Larges[k].TTKSum / float(Max(Players[i].Larges[k].Kills, 1))) $ "}");
		}
		AddJSONArray(Out, "largeZeds", Items, ",");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Waves.Length; k++ )
		{
			Items.AddItem("{\"wave\": " $ Players[i].Waves[k].Wave $ ", \"damageDealt\": " $ Players[i].Waves[k].DamageDealt
				$ ", \"damageTaken\": " $ Players[i].Waves[k].DamageTaken $ ", \"kills\": " $ Players[i].Waves[k].Kills
				$ ", \"largeKills\": " $ Players[i].Waves[k].LargeKills $ ", \"healsGiven\": " $ Players[i].Waves[k].HealsGiven
				$ ", \"deaths\": " $ Players[i].Waves[k].Deaths $ "}");
		}
		AddJSONArray(Out, "waves", Items, ",");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Deaths.Length; k++ )
		{
			Items.AddItem("{\"wave\": " $ Players[i].Deaths[k].Wave $ ", \"killer\": \"" $ Esc(Plain(Players[i].Deaths[k].Killer)) $ "\"}");
		}
		AddJSONArray(Out, "deaths", Items, ",");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Series.Length; k++ )
		{
			Items.AddItem("{" $ WaveRefJSON(Players[i].Series[k].Attempt) $ ", \"step\": " $ int(SERIES_STEP)
				$ ", \"damage\": " $ IntsJSON(Players[i].Series[k].Dmg) $ ", \"health\": " $ IntsJSON(Players[i].Series[k].HP) $ "}");
		}
		AddJSONArray(Out, "series", Items, ",");
		Items.Length = 0;
		for ( k = 0; k < Players[i].DeathPos.Length; k++ )
		{
			Items.AddItem(PosJSON(Players[i].DeathPos[k]));
		}
		AddJSONArray(Out, "deathPositions", Items, ",");
		Items.Length = 0;
		for ( k = 0; k < Players[i].HitPos.Length; k++ )
		{
			Items.AddItem(PosJSON(Players[i].HitPos[k]));
		}
		AddJSONArray(Out, "hitPositions", Items, ",");

		Out.AddItem("      \"contribution\": " $ ContribJSON(i, Contribs) $ ",");
		Out.AddItem("      \"perkDetail\": " $ PerkJSON(i) $ ",");
		Out.AddItem("      \"dosh\": " $ DoshJSON(i) $ ",");
		Out.AddItem("      \"badges\": " $ ((Badges != None) ? Badges.JSONFor(Players[i].SteamID) : "[]") $ ",");
		Items.Length = 0;
		for ( k = 0; k < Players[i].Contrib.Length; k++ )
		{
			a = Players[i].Contrib[k].Attempt;
			Items.AddItem( ContribWaveJSON(Players[i].Contrib[k], WaveRefJSON(a),
				(a >= 0 && a < PerWave.Length && i < PerWave[a].R.Length) ? WaveIndexJSON(PerWave[a].R[i]) : "") );
		}
		AddJSONArray(Out, "contribWaves", Items, "");
		Out.AddItem( i < Players.Length - 1 ? "    }," : "    }" );
	}
	Out.AddItem("  ]");
	Out.AddItem("}");

	// a copy for the stats pages (the game cannot read the file back)
	class'CD_StatsWeb'.static.StoreMatch(Out, Stamp, MatchLog);

	F = Spawn(class'FileWriter');
	if ( F == None )
	{
		return;
	}
	if ( F.OpenFile("CDEvolved_Match-" $ Repl(Repl(Repl(Repl(Stamp, " - ", "-"), "/", ""), ":", ""), " ", "-"), FWFT_Stats, ".json", true) )
	{
		for ( i = 0; i < Out.Length; i++ )
		{
			WriteJSONLine(F, Out[i]);
		}
		F.CloseFile();
		LogInternal("Match stats written to " $ F.Filename, 'CD');
	}
	F.Destroy();
}

/* FileWriter cuts a line at about 1,000 characters: a longer line is written in parts,
   each ending after a comma outside a string, so the file stays valid JSON */
static function WriteJSONLine(FileWriter F, string S)
{
	local int i, Cut, Lim;
	local bool bInString, bEscape;
	local string C;

	while ( Len(S) > 800 )
	{
		Cut = -1;
		bInString = false;
		bEscape = false;
		Lim = Min(Len(S), 900);
		for ( i = 0; i < Lim; i++ )
		{
			C = Mid(S, i, 1);
			if ( bEscape )
			{
				bEscape = false;
			}
			else if ( C == "\\" )
			{
				bEscape = bInString;
			}
			else if ( C == "\"" )
			{
				bInString = !bInString;
			}
			else if ( C == "," && !bInString )
			{
				Cut = i;
			}
		}
		if ( Cut < 0 )
		{
			break;
		}
		F.Logf(Left(S, Cut + 1));
		S = Mid(S, Cut + 1);
	}
	F.Logf(S);
}

/* [1, 2, 3]: a timeline is at most a few dozen numbers, well under the line limit */
static function string IntsJSON(array<int> A)
{
	local string s;
	local int k;

	for ( k = 0; k < A.Length; k++ )
	{
		s $= (k > 0 ? ", " : "") $ A[k];
	}
	return "[" $ s $ "]";
}

/*
 * The shape of the map for the heatmap background (#26): KF2 has no top-view pictures, so
 * the cells (SHAPE_CELL units square) that hold a navigation point stand for the floor,
 * and the traders are marked. Written as "mapShape": {"cell", "points": [[x, y], ...],
 * "traders": [[x, y], ...]}, the points being cell centres in world units.
 */
const SHAPE_CELL = 250;
const SHAPE_SIDE = 200;     // cells across the grid that removes duplicates (+-25,000 units)

function AddMapShape(out array<string> Out)
{
	local NavigationPoint N;
	local KFTraderTrigger T;
	local array<byte> Seen;
	local array<string> Items;
	local string Line;
	local int CX, CY, Idx, Count;

	Seen.Length = SHAPE_SIDE * SHAPE_SIDE;
	foreach WorldInfo.AllNavigationPoints(class'NavigationPoint', N)
	{
		CX = FFloor(N.Location.X / SHAPE_CELL) + SHAPE_SIDE / 2;
		CY = FFloor(N.Location.Y / SHAPE_CELL) + SHAPE_SIDE / 2;
		if ( CX < 0 || CY < 0 || CX >= SHAPE_SIDE || CY >= SHAPE_SIDE )
		{
			continue;
		}
		Idx = CX * SHAPE_SIDE + CY;
		if ( Seen[Idx] != 0 )
		{
			continue;
		}
		Seen[Idx] = 1;
		// about 25 points a line: FileWriter breaks lines longer than about 1,000 characters
		Line $= ( Line == "" ? "" : ", " ) $ "[" $ ((CX - SHAPE_SIDE / 2) * SHAPE_CELL + SHAPE_CELL / 2)
			$ ", " $ ((CY - SHAPE_SIDE / 2) * SHAPE_CELL + SHAPE_CELL / 2) $ "]";
		if ( ++Count % 25 == 0 )
		{
			Items.AddItem(Line);
			Line = "";
		}
	}
	if ( Line != "" )
	{
		Items.AddItem(Line);
	}
	Out.AddItem("  \"mapShape\": {\"cell\": " $ SHAPE_CELL $ ",");
	AddJSONArray(Out, "points", Items, ",");
	Items.Length = 0;
	foreach WorldInfo.AllActors(class'KFTraderTrigger', T)
	{
		Items.AddItem("[" $ int(T.Location.X) $ ", " $ int(T.Location.Y) $ "]");
	}
	AddJSONArray(Out, "traders", Items, "");
	Out.AddItem("  },");
}

static function string PosJSON(vector V)
{
	return "[" $ int(V.X) $ ", " $ int(V.Y) $ ", " $ int(V.Z) $ "]";
}

/* A JSON array with one element per line: FileWriter breaks lines longer than about 1,000 characters */
function AddJSONArray(out array<string> Out, string Key, const out array<string> Items, string Tail)
{
	local int k;

	if ( Items.Length == 0 )
	{
		Out.AddItem("      \"" $ Key $ "\": []" $ Tail);
		return;
	}
	Out.AddItem("      \"" $ Key $ "\": [");
	for ( k = 0; k < Items.Length; k++ )
	{
		Out.AddItem("        " $ Items[k] $ (k < Items.Length - 1 ? "," : ""));
	}
	Out.AddItem("      ]" $ Tail);
}

/* One player's indices over the match as JSON (null where there was nothing to compare) */
function string ContribJSON(int P, const out array<ContribResult> R)
{
	local int k;

	for ( k = 0; k < R.Length; k++ )
	{
		if ( R[k].P == P )
		{
			return "{\"perk\": \"" $ R[k].Perk $ "\", \"vsTeam\": " $ (R[k].bSolo ? "false" : "true")
				$ ", \"clear\": " $ class'CD_Contribution'.static.IndexJSON(R[k].Idx[0])
				$ ", \"large\": " $ class'CD_Contribution'.static.IndexJSON(R[k].Idx[1])
				$ ", \"support\": " $ class'CD_Contribution'.static.IndexJSON(R[k].Idx[2])
				$ ", \"survival\": " $ class'CD_Contribution'.static.IndexJSON(R[k].Idx[3])
				$ ", \"total\": " $ class'CD_Contribution'.static.IndexJSON(R[k].Total) $ "}";
		}
	}
	return "null";
}

/* Which wave a per-wave record belongs to: its index in teamWaves and that wave's numbers */
function string WaveRefJSON(int TeamWave)
{
	if ( TeamWave < 0 || TeamWave >= TeamWaves.Length )
	{
		return "\"teamWave\": " $ TeamWave;
	}
	return "\"teamWave\": " $ TeamWave $ ", \"wave\": " $ TeamWaves[TeamWave].Wave $ ", \"loop\": " $ TeamWaves[TeamWave].Loop
		$ ", \"attempt\": " $ TeamWaves[TeamWave].Attempt;
}

/* the indices of one player in one wave attempt (#45) */
static function string WaveIndexJSON(ContribResult R)
{
	// the same keys as the match-wide "contribution" object
	return "{\"total\": " $ class'CD_Contribution'.static.IndexJSON(R.Total)
		$ ", \"clear\": " $ class'CD_Contribution'.static.IndexJSON(R.Idx[0])
		$ ", \"large\": " $ class'CD_Contribution'.static.IndexJSON(R.Idx[1])
		$ ", \"support\": " $ class'CD_Contribution'.static.IndexJSON(R.Idx[2])
		$ ", \"survival\": " $ class'CD_Contribution'.static.IndexJSON(R.Idx[3]) $ "}";
}

static function string ContribWaveJSON(ContribWave W, string WaveRef, optional string Index)
{
	return "{" $ WaveRef $ ", \"perk\": \"" $ W.Perk $ "\", \"alive\": " $ Sec(W.Alive)
		$ ", \"zedPoints\": " $ class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(W.ZedPts)
		$ ", \"largePoints\": " $ class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(W.LargePts)
		$ ", \"stuns\": " $ W.Stuns $ ", \"largeStuns\": " $ W.LargeStuns $ ", \"heal\": " $ W.Heal
		$ ", \"ztExtensions\": " $ W.ZTExt $ ", \"supplies\": " $ W.Supplies $ ", \"taken\": " $ W.Taken
		$ ", \"grabs\": " $ W.Grabs $ ", \"deaths\": " $ W.Deaths
		$ ", \"zedTimes\": " $ W.ZTSeen $ ", \"zedTimesExtended\": " $ W.ZTExtended $ ", \"zedTimesMaxed\": " $ W.ZTMaxed
		$ ", \"zedTimesShort\": " $ W.ZTShort $ ", \"zedTimeSeconds\": " $ Sec(W.ZTTime) $ ", \"zedTimeDamage\": " $ W.ZTDmg
		$ ", \"zedTimeTeamDamage\": " $ W.ZTTeamDmg $ ", \"heals\": " $ W.HealEvents $ ", \"healsOnFull\": " $ W.HealWasted
		$ ", \"healResponses\": " $ W.RespCount $ ", \"healResponseSeconds\": " $ Sec(W.RespSum)
		$ ", \"buffSamples\": " $ W.BuffSamples $ ", \"buffOn\": " $ W.BuffOn $ ", \"waveTime\": " $ Sec(W.WaveTime)
		$ (Index != "" ? ", \"index\": " $ Index : "") $ "}";
}

/* JSON string escaping */
static function string Esc(string s)
{
	s = Repl(s, "\\", "\\\\");
	s = Repl(s, "\"", "\\\"");
	return s;
}

/* "<local>CD_DeathRecap.Kind_Melee</local>" -> "Melee", "<local>CD_DeathRecap.SourceSelf</local>" -> "SourceSelf" */
static function string Plain(string s)
{
	s = Repl(s, "<local>CD_DeathRecap.Kind_", "");
	s = Repl(s, "<local>CD_DeathRecap.", "");
	s = Repl(s, "</local>", "");
	return s;
}
