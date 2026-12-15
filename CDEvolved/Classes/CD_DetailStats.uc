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

struct DeathRec
{
	var int Wave;
	var string Killer; // "<Source> (<local>...Kind_X</local>)"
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
};

var array<PlayerDetail> Players;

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
	Players[i].Taken[k].Hits += 1;
	Players[i].Taken[k].HealthLost += Hit.HealthLost;
	Players[i].Taken[k].ArmorLost += Hit.ArmorLost;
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
	Players[i].Deaths.AddItem(D);
}

/* A zed killed by a player (CD_Survival.Killed): large zeds only */
function RecordKill(Controller Killer, KFPawn_Monster Zed)
{
	local int i, k;
	local string ZedName;
	local LargeKillRec R;

	if ( Zed == None || !Zed.bLargeZed )
	{
		return;
	}
	i = FindPlayer(Killer);
	if ( i == INDEX_NONE )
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

/* ------------------------------------------------------- sending to client */

/* The three Details lists of one player, sent to that player */
function SendTo(CD_PlayerController CDPC)
{
	local int i, k, TotalHP, TotalAR;
	local array<string> Rows;
	local string s;
	local array<DamageTakenRec> Taken;

	i = FindPlayer(CDPC);
	if ( i == INDEX_NONE )
	{
		CDPC.ClientReceiveDetailStats(0, "");
		CDPC.ClientReceiveDetailStats(1, "");
		CDPC.ClientReceiveDetailStats(2, "");
		CDPC.ClientReceiveDetailStats(3, "");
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
			$ class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(Players[i].Larges[k].TTKSum / float(Max(Players[i].Larges[k].Kills, 1))) );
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

/* Everything, for every player, to KFGame/Stats/CDEvolved_Match-<time>.json */
function WriteJSON(bool bVictory)
{
	local FileWriter F;
	local array<string> Out, Items;
	local KFPlayerController KFPC;
	local array<WeaponDamage> WDL;
	local int i, k;
	local string s, Stamp;

	if ( Players.Length == 0 )
	{
		return;
	}

	Stamp = TimeStamp();
	Out.AddItem("{");
	Out.AddItem("  \"version\": 1,");
	Out.AddItem("  \"mod\": \"CD Evolved " $ `CD_VERSION $ "\",");
	Out.AddItem("  \"time\": \"" $ Stamp $ "\",");
	Out.AddItem("  \"map\": \"" $ Esc(WorldInfo.GetMapName(true)) $ "\",");
	Out.AddItem("  \"cycle\": \"" $ Esc(SpawnCycle) $ "\",");
	Out.AddItem("  \"difficulty\": " $ int(GameDifficulty) $ ",");
	Out.AddItem("  \"gameLength\": " $ GameLength $ ",");
	Out.AddItem("  \"waveReached\": " $ MyKFGRI.WaveNum $ ",");
	Out.AddItem("  \"victory\": " $ (bVictory ? "true" : "false") $ ",");
	Out.AddItem("  \"settingsCode\": \"" $ Esc(class'CD_SettingsCode'.static.Build(AllSettings)) $ "\",");
	Out.AddItem("  \"players\": [");

	for ( i = 0; i < Players.Length; i++ )
	{
		Out.AddItem("    {");
		Out.AddItem("      \"name\": \"" $ Esc(Players[i].PlayerName) $ "\",");
		Out.AddItem("      \"steamId\": \"" $ Esc(Players[i].SteamID) $ "\",");

		KFPC = KFPlayerController(Players[i].C);
		if ( KFPC != None && KFPC.MatchStats != None && KFPC.PlayerReplicationInfo != None )
		{
			Out.AddItem("      \"totals\": {\"kills\": " $ KFPC.PlayerReplicationInfo.Kills
				$ ", \"deaths\": " $ KFPC.PlayerReplicationInfo.Deaths
				$ ", \"damageDealt\": " $ (KFPC.MatchStats.TotalDamageDealt + KFPC.MatchStats.GetDamageDealtInWave())
				$ ", \"damageTaken\": " $ (KFPC.MatchStats.TotalDamageTaken + KFPC.MatchStats.GetDamageTakenInWave())
				$ ", \"healsGiven\": " $ (KFPC.MatchStats.TotalAmountHealGiven + KFPC.MatchStats.GetHealGivenInWave())
				$ ", \"largeKills\": " $ KFPC.MatchStats.TotalLargeZedKills
				$ ", \"shotsFired\": " $ KFPC.ShotsFired $ ", \"shotsHit\": " $ KFPC.ShotsHit
				$ ", \"headshots\": " $ KFPC.ShotsHitHeadshot $ "},");

			Items.Length = 0;
			WDL = KFPC.MatchStats.WeaponDamageList;
			for ( k = 0; k < WDL.Length; k++ )
			{
				if ( WDL[k].WeaponDef == None )
				{
					continue;
				}
				Items.AddItem("{\"weapon\": \"" $ WDL[k].WeaponDef.Name $ "\", \"damage\": " $ WDL[k].DamageAmount
					$ ", \"headshots\": " $ WDL[k].HeadShots $ ", \"kills\": " $ WDL[k].Kills $ ", \"largeKills\": " $ WDL[k].LargeZedKills $ "}");
			}
			JoinArray(Items, s, ", ");
			Out.AddItem("      \"weapons\": [" $ s $ "],");
		}

		Items.Length = 0;
		for ( k = 0; k < Players[i].Taken.Length; k++ )
		{
			Items.AddItem("{\"source\": \"" $ Esc(Plain(Players[i].Taken[k].Source)) $ "\", \"kind\": \"" $ Players[i].Taken[k].Kind
				$ "\", \"hits\": " $ Players[i].Taken[k].Hits $ ", \"health\": " $ Players[i].Taken[k].HealthLost
				$ ", \"armor\": " $ Players[i].Taken[k].ArmorLost $ "}");
		}
		JoinArray(Items, s, ", ");
		Out.AddItem("      \"damageTaken\": [" $ s $ "],");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Larges.Length; k++ )
		{
			Items.AddItem("{\"zed\": \"" $ Players[i].Larges[k].ZedName $ "\", \"kills\": " $ Players[i].Larges[k].Kills
				$ ", \"killedUnraged\": " $ Players[i].Larges[k].KilledUnraged
				$ ", \"avgTimeToKill\": " $ class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(Players[i].Larges[k].TTKSum / float(Max(Players[i].Larges[k].Kills, 1))) $ "}");
		}
		JoinArray(Items, s, ", ");
		Out.AddItem("      \"largeZeds\": [" $ s $ "],");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Waves.Length; k++ )
		{
			Items.AddItem("{\"wave\": " $ Players[i].Waves[k].Wave $ ", \"damageDealt\": " $ Players[i].Waves[k].DamageDealt
				$ ", \"damageTaken\": " $ Players[i].Waves[k].DamageTaken $ ", \"kills\": " $ Players[i].Waves[k].Kills
				$ ", \"largeKills\": " $ Players[i].Waves[k].LargeKills $ ", \"healsGiven\": " $ Players[i].Waves[k].HealsGiven
				$ ", \"deaths\": " $ Players[i].Waves[k].Deaths $ "}");
		}
		JoinArray(Items, s, ", ");
		Out.AddItem("      \"waves\": [" $ s $ "],");

		Items.Length = 0;
		for ( k = 0; k < Players[i].Deaths.Length; k++ )
		{
			Items.AddItem("{\"wave\": " $ Players[i].Deaths[k].Wave $ ", \"killer\": \"" $ Esc(Plain(Players[i].Deaths[k].Killer)) $ "\"}");
		}
		JoinArray(Items, s, ", ");
		Out.AddItem("      \"deaths\": [" $ s $ "]");
		Out.AddItem( i < Players.Length - 1 ? "    }," : "    }" );
	}
	Out.AddItem("  ]");
	Out.AddItem("}");

	F = Spawn(class'FileWriter');
	if ( F == None )
	{
		return;
	}
	if ( F.OpenFile("CDEvolved_Match-" $ Repl(Repl(Repl(Repl(Stamp, " - ", "-"), "/", ""), ":", ""), " ", "-"), FWFT_Stats, ".json", true) )
	{
		for ( i = 0; i < Out.Length; i++ )
		{
			F.Logf(Out[i]);
		}
		F.CloseFile();
		LogInternal("Match stats written to " $ F.Filename, 'CD');
	}
	F.Destroy();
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
