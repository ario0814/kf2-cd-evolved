class CD_Recorder extends Info
	config( CDEvolved );

`include(CD_Log.uci)
struct MatchResult
{
	var string TimeStamp;
	var string MapName;
	var string SpawnCycle;
	var string MaxMonsters;
	var string UniqueSettings;
	var int Result;
};

struct UserStat
{
	var float PlayTimeSeconds;
	var int DamageDealt;
	var int DamageTaken;
	var int HeadShots;
	var int ShotsHit;
	var int ShotsFired;
	var int HealGiven;
	var int HealReceived;
	var int Deaths;
	var array<ZedKillType> ZedKillLogs;
	var array<WeaponDamage> WeaponDamageLogs;
	var array<PerkUseNum> PerkUseNumLogs;
	var MatchResult MatchLog;
};

struct StatIDCombo
{
	var string ID;
	var array<UserStat> Stats;
};

var config array<StatIDCombo> UserStats;

var config array<string> CDRecords;
var config int MaxStrage;
var config int IniVer;

var config CDSettingCond RecordConditions;

public simulated function bool SafeDestroy()
{
	return (bPendingDelete || bDeleteMe || Destroy());
}

public event PreBeginPlay()
{
	if (WorldInfo.NetMode == NM_Client)
	{
		SafeDestroy();
		return;
	}

	super.PreBeginPlay();
}

function PostBeginPlay()
{
	local int Excess;

	if (bPendingDelete || bDeleteMe) return;

	super.PostBeginPlay();

	InitConfig();

	// Drop the oldest records so that this match's record still fits in MaxStrage.
	// (Remove, not RemoveItem: two records with the same text must not both go.)
	if(MaxStrage > 0)
	{
		Excess = CDRecords.length - (MaxStrage - 1);
		if(Excess > 0)
			CDRecords.Remove(0, Excess);
	}

	SaveConfig();
}

function RegisterRecord(string Record)
{
	CDRecords.AddItem(Record);
	SaveConfig();
}

function InitConfig()
{
	if(IniVer < 1)
	{
		MaxStrage=30;
		IniVer=1;
	}
	// The leaderboard (#13) is built from these records: keep more of them
	// unless the server owner chose another number.
	if(IniVer < 2)
	{
		if(MaxStrage == 30)
			MaxStrage=300;
		IniVer=2;
	}
}
