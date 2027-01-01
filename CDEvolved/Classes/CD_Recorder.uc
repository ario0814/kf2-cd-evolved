//=============================================================================
// CD_Recorder
//=============================================================================
// How many clears are kept (MaxStrage, 0: all). The clears themselves are in
// CD_RecordStore; every setting counts for the rankings (CD_Leaderboard). UserStats and CDRecords are the lists of the older versions,
// in KFCDEvolved.ini: CD_RecordStore takes CDRecords over once.
//=============================================================================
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
	if (bPendingDelete || bDeleteMe) return;

	super.PostBeginPlay();

	InitConfig();

	SaveConfig();
}

function RegisterRecord(string Record)
{
	CD_Survival(Owner).RecordStore.AddClear(Record, MaxStrage);
}

function InitConfig()
{
	// 30 and 300 were the numbers of the older versions. The records are kept for good now (0),
	// unless the server owner chose another number.
	if(IniVer < 3)
	{
		if(MaxStrage == 30 || MaxStrage == 300)
			MaxStrage=0;
		IniVer=3;
	}
}
