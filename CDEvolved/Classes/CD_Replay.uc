//=============================================================================
// CD_Replay
//=============================================================================
// The 2D replay (ROADMAP #38). While a wave runs, once a second: every living
// player (position, facing, health, armor) and every living zed (a number that
// stays the same while it lives, its kind, position; large zeds and bosses also
// their health in percent and whether they are enraged). Events with their time:
// player deaths (and the killer), large zeds and bosses killed, ZED time.
//
// At the end of the match it is written next to the match JSON as
// CDEvolved_Replay-<time>.json; the match JSON names the file in "replay".
// The stats web page (page/stats.html) reads both files and plays the waves
// back from above. Turned off with DisabledFeatures=replay.
//
// File (version 1). Positions are in Unreal units divided by "scale" and rounded.
//   {"kind": "cdevolved-replay", "version": 1, "time", "map", "cycle" (as in the
//    match JSON, to pair the two), "scale", "step",
//    "types": [{"name", "size": trash|medium|large|boss|robot}, ...],
//    "players": [{"name", "steamId"}, ...],
//    "waves": [{"teamWave" (index in the match's teamWaves), "result",
//      "events": [[t, "death", player, killer], [t, "large", type, id], [t, "zt"], [t, "zte"]],
//      "frames": [[t, [player, x, y, yaw, health, armor, ...],
//                     [id, type, x, y, ...],
//                     [id, type, x, y, health %, enraged 0/1, ...]], ...]}]}
// Times are seconds since the wave started, as in the match JSON's wipe analysis.
//=============================================================================

class CD_Replay extends Object
	within CD_Survival;

const SCALE = 50;          // one stored unit = 50 Unreal units (about half a metre)
const STEP = 1.0;          // seconds between frames

struct ReplayWave
{
	var int TeamWave;
	var string Result;
	var array<string> Frames;   // one JSON array per frame
	var array<string> Events;   // one JSON array per event
};

var array<ReplayWave> Waves;
var ReplayWave Cur;
var bool bActive;
var float StartTime, LastFrameTime;

// zed numbers: the same while the zed lives, new for each wave
var array<KFPawn_Monster> IdPawns;
var array<int> IdNums;
var int NextId;

// kinds of zeds seen in the match, in the order first seen
var array< class<KFPawn_Monster> > TypeClasses;

// players by their index in CD_DetailStats.Players (the match JSON's order)
var array<string> PlayerNames, PlayerIds;

function Begin(int TeamWaveIndex)
{
	local ReplayWave Empty;

	Cur = Empty;
	Cur.TeamWave = TeamWaveIndex;
	bActive = true;
	StartTime = WorldInfo.RealTimeSeconds;
	LastFrameTime = -100.f;
	IdPawns.Length = 0;
	IdNums.Length = 0;
	NextId = 1;
}

function End(string Result)
{
	if ( !bActive )
	{
		return;
	}
	bActive = false;
	Cur.Result = Result;
	if ( Cur.Frames.Length > 0 )
	{
		Waves.AddItem(Cur);
	}
}

/* Seconds since the wave started, one decimal */
function string T()
{
	return class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(WorldInfo.RealTimeSeconds - StartTime);
}

static function int Coord(float V)
{
	return Round(V / SCALE);
}

function int TypeOf(class<KFPawn_Monster> Cls)
{
	local int i;

	i = TypeClasses.Find(Cls);
	if ( i == INDEX_NONE )
	{
		TypeClasses.AddItem(Cls);
		i = TypeClasses.Length - 1;
	}
	return i;
}

static function string SizeOf(class<KFPawn_Monster> Cls)
{
	if ( Cls.static.IsABoss() )
	{
		return "boss";
	}
	if ( ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedDAR') )
	{
		return "robot";
	}
	if ( Cls.static.IsLargeZed() )
	{
		return "large";
	}
	if ( ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedBloat') || ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedHusk')
		|| ClassIsChildOf(Cls, class'KFGameContent.KFPawn_ZedSiren') )
	{
		return "medium";
	}
	return "trash";
}

/* The zed's number this wave (a new one the first time it is seen) */
function int IdOf(KFPawn_Monster M)
{
	local int i;

	i = IdPawns.Find(M);
	if ( i == INDEX_NONE )
	{
		IdPawns.AddItem(M);
		IdNums.AddItem(NextId++);
		i = IdPawns.Length - 1;
	}
	return IdNums[i];
}

/* The player's index in the replay (the same as in CD_DetailStats.Players), or -1 */
function int PlayerOf(Controller C)
{
	local int i;

	if ( DetailStats == None )
	{
		return -1;
	}
	i = DetailStats.FindPlayer(C, false);
	if ( i == INDEX_NONE )
	{
		return -1;
	}
	if ( PlayerNames.Length <= i )
	{
		PlayerNames.Length = i + 1;
		PlayerIds.Length = i + 1;
	}
	PlayerNames[i] = DetailStats.Players[i].PlayerName;
	PlayerIds[i] = DetailStats.Players[i].SteamID;
	return i;
}

/* Called every half second while a wave runs (CD_DetailStats.TeamSample): one frame a second */
function Sample()
{
	local KFPlayerController KFPC;
	local KFPawn_Monster M;
	local KFPawn_Human KFPH;
	local array<string> P, Z, L;
	local array<KFPawn_Monster> SeenPawns;
	local array<int> SeenNums;
	local int i, Id, Yaw, Armor;
	local string S;

	if ( !bActive || WorldInfo.RealTimeSeconds - LastFrameTime < STEP * 0.95f )
	{
		return;
	}
	LastFrameTime = WorldInfo.RealTimeSeconds;

	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.Pawn == None || !KFPC.Pawn.IsAliveAndWell() || KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			continue;
		}
		i = PlayerOf(KFPC);
		if ( i < 0 )
		{
			continue;
		}
		Yaw = (KFPC.Rotation.Yaw & 65535) * 360 / 65536;
		KFPH = KFPawn_Human(KFPC.Pawn);
		Armor = KFPH != None ? int(KFPH.Armor) : 0;
		P.AddItem(i $ "," $ Coord(KFPC.Pawn.Location.X) $ "," $ Coord(KFPC.Pawn.Location.Y) $ "," $ Yaw $ "," $ KFPC.Pawn.Health $ "," $ Armor);
	}

	foreach WorldInfo.AllPawns(class'KFPawn_Monster', M)
	{
		if ( !M.IsAliveAndWell() )
		{
			continue;
		}
		Id = IdOf(M);
		SeenPawns.AddItem(M);
		SeenNums.AddItem(Id);
		S = Id $ "," $ TypeOf(M.Class) $ "," $ Coord(M.Location.X) $ "," $ Coord(M.Location.Y);
		if ( M.bLargeZed || M.IsABoss() )
		{
			L.AddItem(S $ "," $ (M.HealthMax > 0 ? Clamp(M.Health * 100 / M.HealthMax, 0, 100) : 0) $ "," $ (M.bIsEnraged ? "1" : "0"));
		}
		else
		{
			Z.AddItem(S);
		}
	}
	// zeds that are gone this second are forgotten (their numbers are not used again)
	IdPawns = SeenPawns;
	IdNums = SeenNums;

	JoinArray(P, S, ",");
	Cur.Frames.AddItem("[" $ T() $ ", [" $ S $ "], [" $ Joined(Z) $ "], [" $ Joined(L) $ "]]");
}

static function string Joined(array<string> A)
{
	local string S;

	JoinArray(A, S, ",");
	return S;
}

function NoteDeath(Controller C, optional Controller Killer, optional Pawn Victim)
{
	local int i;

	if ( !bActive )
	{
		return;
	}
	i = PlayerOf(C);
	if ( i < 0 )
	{
		return;
	}
	Cur.Events.AddItem("[" $ T() $ ", \"death\", " $ i $ ", \"" $ class'CD_DetailStats'.static.Esc(class'CD_DetailStats'.static.Plain(class'CD_DeathRecap'.static.SourceOf(Killer, C, None))) $ "\"]");
}

function NoteZedKilled(KFPawn_Monster Zed)
{
	local int i;

	if ( !bActive || Zed == None || !(Zed.bLargeZed || Zed.IsABoss()) )
	{
		return;
	}
	i = IdPawns.Find(Zed);
	Cur.Events.AddItem("[" $ T() $ ", \"large\", " $ TypeOf(Zed.Class) $ ", " $ (i != INDEX_NONE ? IdNums[i] : 0) $ "]");
}

function NoteZedTime(bool bStart)
{
	if ( bActive )
	{
		Cur.Events.AddItem("[" $ T() $ ", \"" $ (bStart ? "zt" : "zte") $ "\"]");
	}
}

/* Writes CDEvolved_Replay-<time>.json and gives its name (without the folder), or "" */
function string Write(string Stamp, string MapName, string Cycle)
{
	local FileWriter F;
	local array<string> Out, Items;
	local string FileName, S;
	local int i, k;

	End("unfinished");
	if ( Waves.Length == 0 )
	{
		return "";
	}
	Out.AddItem("{");
	Out.AddItem("  \"kind\": \"cdevolved-replay\", \"version\": 1,");
	Out.AddItem("  \"time\": \"" $ Stamp $ "\", \"map\": \"" $ class'CD_DetailStats'.static.Esc(MapName) $ "\", \"cycle\": \"" $ class'CD_DetailStats'.static.Esc(Cycle) $ "\",");
	Out.AddItem("  \"scale\": " $ SCALE $ ", \"step\": " $ int(STEP) $ ",");
	for ( i = 0; i < TypeClasses.Length; i++ )
	{
		S = class'CD_ZedNameUtils'.static.GetZedNameFromClass(TypeClasses[i]);
		if ( S == "" )
		{
			S = string(TypeClasses[i].Name);
		}
		Items.AddItem("{\"name\": \"" $ class'CD_DetailStats'.static.Esc(S) $ "\", \"size\": \"" $ SizeOf(TypeClasses[i]) $ "\"}");
	}
	Out.AddItem("  \"types\": [" $ Joined(Items) $ "],");
	Items.Length = 0;
	for ( i = 0; i < PlayerNames.Length; i++ )
	{
		Items.AddItem("{\"name\": \"" $ class'CD_DetailStats'.static.Esc(PlayerNames[i]) $ "\", \"steamId\": \"" $ class'CD_DetailStats'.static.Esc(PlayerIds[i]) $ "\"}");
	}
	Out.AddItem("  \"players\": [" $ Joined(Items) $ "],");
	Out.AddItem("  \"waves\": [");
	for ( i = 0; i < Waves.Length; i++ )
	{
		Out.AddItem("    {\"teamWave\": " $ Waves[i].TeamWave $ ", \"result\": \"" $ Waves[i].Result $ "\",");
		Out.AddItem("     \"events\": [" $ Joined(Waves[i].Events) $ "],");
		Out.AddItem("     \"frames\": [");
		for ( k = 0; k < Waves[i].Frames.Length; k++ )
		{
			Out.AddItem("      " $ Waves[i].Frames[k] $ (k < Waves[i].Frames.Length - 1 ? "," : ""));
		}
		Out.AddItem("    ]}" $ (i < Waves.Length - 1 ? "," : ""));
	}
	Out.AddItem("  ]");
	Out.AddItem("}");

	FileName = "CDEvolved_Replay-" $ Repl(Repl(Repl(Repl(Stamp, " - ", "-"), "/", ""), ":", ""), " ", "-");
	F = Outer.Spawn(class'FileWriter');
	if ( F == None )
	{
		return "";
	}
	if ( !F.OpenFile(FileName, FWFT_Stats, ".json", true) )
	{
		F.Destroy();
		return "";
	}
	for ( i = 0; i < Out.Length; i++ )
	{
		class'CD_DetailStats'.static.WriteJSONLine(F, Out[i]);
	}
	F.CloseFile();
	`log("Replay written to" @ F.Filename @ "(" $ Waves.Length @ "waves)", , 'CD');
	F.Destroy();
	Waves.Length = 0;
	return FileName $ ".json";
}
