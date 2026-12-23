//=============================================================================
// CD_WipeAnalysis
//=============================================================================
// Why a wave was lost (ROADMAP #36). While a wave runs, one sample a second:
// zeds alive and whether they are at MaxMonsters, the large zeds by kind, the
// team's kills and damage taken so far, where the living players stand (their
// centre, how far apart, which way they face) and the zeds near the team in
// eight directions; and each player death with the killer, whether the player
// was a medic and how far the nearest living teammate was.
//
// When the team wipes, fixed rules are applied to the last WINDOW seconds,
// compared with the rest of the wave (no AI: the same record always gives the
// same result). Each rule that holds adds a timed line and a likely cause with
// a strength; the three strongest causes are named. Directions are told from
// the team: the way the players faced on average in the window is the front.
//
// The text goes out as <local>Section.Key|arg|arg</local> tags, so each player
// reads it in their own language (CD_PlayerController.LocalizeSentence); an
// argument starting with @ is a key of the same section. The same lines go
// into the match JSON as keys and arguments for the stats web page.
//
// Every SNAP_EVERY seconds the zeds near the team and the players are also kept
// for a moment; at a wipe the one from about 25 seconds before becomes a scene
// that can be practiced again (#70, CD_WipeScene).
//=============================================================================

class CD_WipeAnalysis extends Object
	within CD_Survival;

struct WSample
{
	var float T;          // seconds since the wave started
	var int Alive;        // zeds alive
	var bool bAtMM;       // zeds alive at MaxMonsters
	var int SC, FP, QP;   // large zeds alive by kind
	var int Kills;        // team kills so far this wave
	var int Taken;        // team damage taken so far (health and armor)
	var int Living;       // living players
	var float Spread;     // the farthest living player from the team's centre
	var float FX, FY;     // sum of the players' facing (unit vectors, flat)
	var int Near[8];      // zeds within NEAR_DIST of the centre, by direction (45 degrees each, from +X)
	var int Side[4];      // the same zeds by side of the team (front, right, back, left), from this second's facing
};

struct WDeath
{
	var float T;
	var string Who;
	var string Killer;    // a zed name or a <local> label (CD_DeathRecap)
	var bool bMedic;
	var int DistM;        // metres to the nearest living teammate, -1 if none
};

struct WLine
{
	var float T;
	var string Key;
	var string Args;      // joined with "|"
	var string Killer;    // death lines only
};

struct WFactor
{
	var float Strength;
	var string Key;
	var string Args;
};

/* #70: the zeds near the team and the living players, as the lines of CD_WipeScene */
struct WSnap
{
	var float T;
	var int Kills, Alive, More;
	var vector Center;
	var int Face;
	var array<string> Team, Zeds;
};

var array<WSnap> Snaps;
var array<WSample> Samples;
var array<WDeath> Deaths;
var array<float> ZTStarts;
// lanes (#44): where the team stood and faced at the last sample, and the kills on each side
var vector LastCenter;
var float LastFaceAng;
var bool bHaveFacing;
var int LaneKills[4];
var string LastLaneRow;   // one row for the results screen
var string LastLaneJSON;
var float StartTime, LastSampleTime;
var int Kills, Taken, StartPlayers;
var bool bActive;

// The latest analysis: rows for the results screen, the JSON object, the chat line
var string LastRows;
var string LastJSON;
var string LastChat;

const WINDOW = 75.f;          // seconds before the wipe that are looked at
const MIN_BASE = 20.f;        // seconds of the wave before the window needed to compare with it
const MAX_SAMPLES = 1800;     // half an hour of samples
const NEAR_DIST = 1500.f;     // 15 m
const ISOLATED_DIST = 2000.f; // 20 m
const UU_PER_M = 100.f;
const SNAP_EVERY = 5.f;
const MAX_SNAPS = 9;          // 40 seconds and a little more
const SNAP_BEFORE = 25.f;     // the scene starts at least this long before the wipe
const SNAP_ZEDS = 32;         // the nearest ones

/* ---------------------------------------------------------------- record */

function Begin(int LivingPlayers)
{
	local int k;

	Samples.Length = 0;
	Snaps.Length = 0;
	Deaths.Length = 0;
	ZTStarts.Length = 0;
	Kills = 0;
	Taken = 0;
	for ( k = 0; k < 4; k++ )
	{
		LaneKills[k] = 0;
	}
	bHaveFacing = false;
	StartPlayers = LivingPlayers;
	StartTime = WorldInfo.RealTimeSeconds;
	LastSampleTime = 0.f;
	bActive = true;
}

function Stop()
{
	bActive = false;
}

function NoteKill(optional Pawn Zed)
{
	local vector D;

	if ( !bActive )
	{
		return;
	}
	Kills += 1;
	// lanes (#44): the side of the team the zed died on
	if ( Zed != None && bHaveFacing )
	{
		D = Zed.Location - LastCenter;
		D.Z = 0.f;
		if ( VSize(D) > 1.f )
		{
			LaneKills[SideOf(NormAngle(Atan2(D.Y, D.X) - LastFaceAng))] += 1;
		}
	}
}

/* an angle in (-Pi, Pi] */
static function float NormAngle(float A)
{
	while ( A > Pi ) A -= 2.f * Pi;
	while ( A <= -Pi ) A += 2.f * Pi;
	return A;
}

function NoteTaken(int Amount)
{
	if ( bActive )
	{
		Taken += Amount;
	}
}

function NoteZedTime()
{
	if ( bActive )
	{
		ZTStarts.AddItem(WorldInfo.RealTimeSeconds - StartTime);
	}
}

/* CD_Survival.Killed: a player died (before the game checks for the end of the wave) */
function NoteDeath(Controller C, Pawn Victim, Controller Killer)
{
	local WDeath D;
	local KFPlayerController KFPC, Other;
	local float Dist;

	if ( !bActive || C == None )
	{
		return;
	}
	KFPC = KFPlayerController(C);
	D.T = WorldInfo.RealTimeSeconds - StartTime;
	D.Who = C.PlayerReplicationInfo != None ? Tidy(C.PlayerReplicationInfo.PlayerName) : "?";
	D.Killer = class'CD_DeathRecap'.static.SourceOf(Killer, C, None);
	D.bMedic = KFPC != None && KFPerk_FieldMedic(KFPC.GetPerk()) != None;
	D.DistM = -1;
	if ( Victim != None )
	{
		foreach WorldInfo.AllControllers(class'KFPlayerController', Other)
		{
			if ( Other != C && Other.Pawn != None && Other.Pawn.IsAliveAndWell() )
			{
				Dist = VSize(Other.Pawn.Location - Victim.Location) / UU_PER_M;
				if ( D.DistM < 0 || Dist < D.DistM )
				{
					D.DistM = Round(Dist);
				}
			}
		}
	}
	Deaths.AddItem(D);
}

/* Every half second during a wave (CD_DetailStats.TeamSample); one sample a second is kept */
function Sample(int Alive, int MM)
{
	local WSample S;
	local KFPlayerController KFPC;
	local KFPawn_Monster M;
	local array<vector> Locs;
	local vector Center, D, Face;
	local float Now, Ang;
	local int k, Bin;

	if ( !bActive )
	{
		return;
	}
	Now = WorldInfo.RealTimeSeconds;
	if ( Samples.Length > 0 && Now - LastSampleTime < 0.95f )
	{
		return;
	}
	LastSampleTime = Now;

	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		if ( KFPC.Pawn == None || !KFPC.Pawn.IsAliveAndWell() || KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			continue;
		}
		Locs.AddItem(KFPC.Pawn.Location);
		Center += KFPC.Pawn.Location;
		Face = vector(KFPC.Rotation);
		Face.Z = 0.f;
		if ( VSize(Face) > 0.01f )
		{
			Face = Normal(Face);
			S.FX += Face.X;
			S.FY += Face.Y;
		}
	}
	S.Living = Locs.Length;
	if ( S.Living > 0 )
	{
		Center /= S.Living;
		for ( k = 0; k < Locs.Length; k++ )
		{
			S.Spread = FMax(S.Spread, VSize2D(Locs[k] - Center));
		}
	}

	foreach WorldInfo.AllPawns(class'KFPawn_Monster', M)
	{
		if ( !M.IsAliveAndWell() )
		{
			continue;
		}
		if ( M.IsA('KFPawn_ZedFleshpoundMini') )
		{
			S.QP += 1;
		}
		else if ( M.IsA('KFPawn_ZedFleshpound') )
		{
			S.FP += 1;
		}
		else if ( M.IsA('KFPawn_ZedScrake') )
		{
			S.SC += 1;
		}
		if ( S.Living > 0 )
		{
			D = M.Location - Center;
			D.Z = 0.f;
			if ( VSize(D) <= NEAR_DIST )
			{
				Ang = Atan2(D.Y, D.X);
				if ( Ang < 0.f )
				{
					Ang += 2.f * Pi;
				}
				Bin = Clamp(int(Ang / (Pi / 4.f)), 0, 7);
				S.Near[Bin] += 1;
				if ( Abs(S.FX) + Abs(S.FY) > 0.01f )
				{
					S.Side[SideOf(NormAngle(Atan2(D.Y, D.X) - Atan2(S.FY, S.FX)))] += 1;
				}
			}
		}
	}

	if ( S.Living > 0 && Abs(S.FX) + Abs(S.FY) > 0.01f )
	{
		LastCenter = Center;
		LastFaceAng = Atan2(S.FY, S.FX);
		bHaveFacing = true;
	}
	S.T = Now - StartTime;
	S.Alive = Alive;
	S.bAtMM = MM > 0 && Alive >= MM;
	S.Kills = Kills;
	S.Taken = Taken;
	Samples.AddItem(S);
	if ( Samples.Length > MAX_SAMPLES )
	{
		Samples.Remove(0, 1);
	}
	if ( S.Living > 0 && (Snaps.Length == 0 || S.T - Snaps[Snaps.Length - 1].T >= SNAP_EVERY) )
	{
		TakeSnap(S.T, Center);
	}
}

/* ----------------------------------------------------------- scenes (#70) */

function TakeSnap(float T, vector Center)
{
	local WSnap N;
	local KFPlayerController KFPC;
	local KFPawn_Human P;
	local KFPawn_Monster M;
	local array<KFPawn_Monster> Near;
	local array<float> Dist;
	local float D;
	local string Code;
	local int i, k;
	local byte bSpecial;

	N.T = T;
	N.Kills = Kills;
	N.Center = Center;
	N.Face = int(LastFaceAng * RadToUnrRot);
	foreach WorldInfo.AllControllers(class'KFPlayerController', KFPC)
	{
		P = KFPawn_Human(KFPC.Pawn);
		if ( P != None && P.IsAliveAndWell() && P.PlayerReplicationInfo != None )
		{
			N.Team.AddItem(class'CD_WipeScene'.static.PlayerText(P, KFPC.GetPerk() != None ? KFPC.GetPerk().Class.Name : 'None'));
		}
	}
	foreach WorldInfo.AllPawns(class'KFPawn_Monster', M)
	{
		if ( !M.IsAliveAndWell() || KFPawn_MonsterBoss(M) != None )
		{
			continue;
		}
		N.Alive += 1;
		D = VSizeSq(M.Location - Center);
		for ( k = Dist.Length; k > 0 && Dist[k - 1] > D; k-- ) {}
		if ( k < SNAP_ZEDS )
		{
			Dist.InsertItem(k, D);
			Near.InsertItem(k, M);
			if ( Near.Length > SNAP_ZEDS )
			{
				Dist.Length = SNAP_ZEDS;
				Near.Length = SNAP_ZEDS;
			}
		}
	}
	for ( k = 0; k < Near.Length; k++ )
	{
		i = class'CD_ZedNameUtils'.static.FindZedInfo(Near[k].Class, bSpecial);
		if ( i != INDEX_NONE )
		{
			Code = class'CD_ZedNameUtils'.default.ZedInfoArray[i].ZedName_Wave[1];
			N.Zeds.AddItem((Code == "MF" ? "QP" : Code) $ "|" $ int(Near[k].Location.X) $ "|" $ int(Near[k].Location.Y)
				$ "|" $ int(Near[k].Location.Z) $ "|" $ Clamp(Round(100.f * Near[k].Health / Max(1, Near[k].HealthMax)), 1, 100));
		}
	}
	N.More = N.Alive - N.Zeds.Length;
	Snaps.AddItem(N);
	if ( Snaps.Length > MAX_SNAPS )
	{
		Snaps.Remove(0, 1);
	}
}

/* The team wiped: keeps the moment SNAP_BEFORE seconds before it, or the first one of a short wave.
   Returns its JSON, "" when there was nothing to keep */
function string SaveScene(int Wave)
{
	local CD_WipeScene C;
	local string Time;
	local float Before;
	local int k;

	if ( Snaps.Length == 0 )
	{
		return "";
	}
	Before = WorldInfo.RealTimeSeconds - StartTime;
	for ( k = Snaps.Length - 1; k > 0 && Before - Snaps[k].T < SNAP_BEFORE; k-- ) {}
	Before -= Snaps[k].T;
	if ( Before < 3.f || Snaps[k].Zeds.Length == 0 || Snaps[k].Team.Length == 0 )
	{
		return "";
	}
	Time = TimeStamp();
	C = class'CD_WipeScene'.static.Slot(class'CD_WipeScene'.static.MakeId(Time, Wave));
	C.Stamp = Time;
	C.Id = class'CD_WipeScene'.static.MakeId(Time, Wave);
	C.Map = WorldInfo.GetMapName(true);
	C.SpawnCycle = SpawnCycle;
	C.Wave = Wave;
	C.Players = StartPlayers;
	C.Before = Round(Before);
	C.More = Snaps[k].More;
	C.Later = Max(0, Kills - Snaps[k].Kills + (Samples.Length > 0 ? Samples[Samples.Length - 1].Alive : 0) - Snaps[k].Alive);
	C.CX = int(Snaps[k].Center.X);
	C.CY = int(Snaps[k].Center.Y);
	C.CZ = int(Snaps[k].Center.Z);
	C.Face = Snaps[k].Face;
	C.Team = Snaps[k].Team;
	C.Zeds = Snaps[k].Zeds;
	C.SaveConfig();
	Snaps.Length = 0;
	LogInternal("Wipe scene " $ C.Id $ " kept: " $ C.ZedText() $ ", " $ C.Before $ " s before", 'CD');
	return C.JSON();
}

/* --------------------------------------------------------------- analyse */

/* The team wiped in wave Wave (attempt Attempt): fills LastRows, LastJSON and LastChat */
function Analyze(int Wave, int Attempt)
{
	local array<WLine> Lines;
	local array<WFactor> Factors;
	local WLine L;
	local int N, w0, k, j, Peak, PeakSC, PeakFP, PeakQP, Run, BestRun, RunStart, BestStart, Large, Q, Tot;
	local int QSecs[4], QFirst[4], QPeak[4], QShare[4];
	local float EndT, WinStart, BaseDur, BaseKills, BaseTaken, WinKPS, BaseKPS, AtMM, Ratio, Best5, Best5T, Avg5, d;
	local float FaceX, FaceY, FaceAng, Rel, BaseSpread, MaxSpread, MaxSpreadT;
	local int BaseSpreadN, LargeSecs, ZTInWin;
	local string Kinds;

	bActive = false;
	N = Samples.Length;
	LastRows = "";
	LastJSON = "";
	LastChat = "";

	if ( N >= 5 )
	{
		EndT = Samples[N - 1].T;
		WinStart = FMax(0.f, EndT - WINDOW);
		w0 = 0;
		while ( w0 < N - 1 && Samples[w0].T < WinStart )
		{
			w0++;
		}

		// the rest of the wave to compare with; the whole wave when the window is most of it
		if ( w0 > 0 && Samples[w0 - 1].T >= MIN_BASE )
		{
			BaseDur = Samples[w0 - 1].T;
			BaseKills = Samples[w0 - 1].Kills;
			BaseTaken = Samples[w0 - 1].Taken;
		}
		else
		{
			BaseDur = EndT;
			BaseKills = Samples[N - 1].Kills;
			BaseTaken = Samples[N - 1].Taken;
		}

		// 1. large zeds left alive: two or more for 10 seconds, or three or more at once
		Run = 0;
		for ( k = w0; k < N; k++ )
		{
			Large = Samples[k].SC + Samples[k].FP + Samples[k].QP;
			if ( Large > Peak )
			{
				Peak = Large;
				PeakSC = Samples[k].SC;
				PeakFP = Samples[k].FP;
				PeakQP = Samples[k].QP;
			}
			if ( Large >= 2 )
			{
				if ( Run == 0 )
				{
					RunStart = k;
				}
				Run += 1;
				if ( Run > BestRun )
				{
					BestRun = Run;
					BestStart = RunStart;
				}
			}
			else
			{
				Run = 0;
			}
			if ( Large > 0 )
			{
				LargeSecs += 1;
			}
		}
		if ( BestRun >= 10 || Peak >= 3 )
		{
			Kinds = "";
			if ( PeakSC > 0 ) Kinds = "SC " $ PeakSC;
			if ( PeakFP > 0 ) Kinds $= (Kinds != "" ? " / " : "") $ "FP " $ PeakFP;
			if ( PeakQP > 0 ) Kinds $= (Kinds != "" ? " / " : "") $ "QP " $ PeakQP;
			AddLine(Lines, BestRun >= 10 ? Samples[BestStart].T : Samples[w0].T, "LargeBacklog", Kinds);
			AddFactor(Factors, 1.f + Peak * 0.4f + BestRun / 20.f, "FactorLarge", "");
		}

		// 2. zeds pressing from one side: half or more of the near zeds (6 or more) on one side for 8 seconds
		for ( k = w0; k < N; k++ )
		{
			FaceX += Samples[k].FX;
			FaceY += Samples[k].FY;
		}
		FaceAng = (Abs(FaceX) + Abs(FaceY) > 0.01f) ? Atan2(FaceY, FaceX) : 0.f;
		for ( Q = 0; Q < 4; Q++ )
		{
			QFirst[Q] = -1;
		}
		for ( k = w0; k < N; k++ )
		{
			Tot = 0;
			for ( j = 0; j < 8; j++ )
			{
				Tot += Samples[k].Near[j];
			}
			if ( Tot < 6 )
			{
				continue;
			}
			for ( Q = 0; Q < 4; Q++ )
			{
				Large = 0;   // zeds on side Q in this sample
				for ( j = 0; j < 8; j++ )
				{
					Rel = (j + 0.5f) * Pi / 4.f - FaceAng;
					while ( Rel > Pi ) Rel -= 2.f * Pi;
					while ( Rel <= -Pi ) Rel += 2.f * Pi;
					if ( SideOf(Rel) == Q )
					{
						Large += Samples[k].Near[j];
					}
				}
				if ( Large * 2 >= Tot )
				{
					QSecs[Q] += 1;
					if ( QFirst[Q] < 0 )
					{
						QFirst[Q] = k;
					}
					if ( Large > QPeak[Q] )
					{
						QPeak[Q] = Large;
						QShare[Q] = Round(100.f * Large / Tot);
					}
				}
			}
		}
		j = -1;
		for ( Q = 0; Q < 4; Q++ )
		{
			if ( QSecs[Q] >= 8 && (j < 0 || QSecs[Q] > QSecs[j]) )
			{
				j = Q;
			}
		}
		if ( j >= 0 )
		{
			AddLine(Lines, Samples[QFirst[j]].T, "DirPressure", "@" $ SideKey(j) $ "|" $ QPeak[j] $ "|" $ QShare[j]);
			AddFactor(Factors, 1.f + QSecs[j] / 15.f + QShare[j] / 100.f, "FactorDir", "@" $ SideKey(j));
		}

		// 3. kills slowed down while the zeds stayed at MaxMonsters
		if ( EndT - Samples[w0].T >= 10.f && BaseDur > 0.f && BaseKills > 0 )
		{
			WinKPS = (Samples[N - 1].Kills - Samples[w0].Kills) / (EndT - Samples[w0].T);
			BaseKPS = BaseKills / BaseDur;
			for ( k = w0; k < N; k++ )
			{
				if ( Samples[k].bAtMM )
				{
					AtMM += 1.f;
				}
			}
			Ratio = WinKPS / BaseKPS;
			if ( Ratio < 0.5f && AtMM * 2.f >= (N - w0) )
			{
				AddLine(Lines, Samples[w0].T, "KillRateDrop", string(Round(100.f * Ratio)));
				AddFactor(Factors, 1.f + (0.5f - Ratio) * 2.f, "FactorKillRate", "");
			}
		}

		// 4. damage taken in 5 seconds: twice the wave's usual, or a lot when there was none before
		for ( k = w0; k < N; k++ )
		{
			j = k;
			while ( j > 0 && Samples[k].T - Samples[j - 1].T <= 5.f )
			{
				j--;
			}
			if ( Samples[k].T - Samples[j].T >= 3.f )
			{
				d = (Samples[k].Taken - Samples[j].Taken) * 5.f / (Samples[k].T - Samples[j].T);
				if ( d > Best5 )
				{
					Best5 = d;
					Best5T = Samples[j].T;
				}
			}
		}
		Avg5 = BaseDur > 0.f ? BaseTaken * 5.f / BaseDur : 0.f;
		if ( Avg5 >= 10.f && Best5 >= 2.f * Avg5 && Best5 >= 50.f )
		{
			AddLine(Lines, Best5T, "DamageSpike", OneDecimal(Best5 / Avg5));
			AddFactor(Factors, Best5 / Avg5 / 2.f, "FactorDamage", "");
		}
		else if ( Avg5 < 10.f && Best5 >= 100.f )
		{
			AddLine(Lines, Best5T, "DamageSpikeNew", string(Round(Best5)));
			AddFactor(Factors, 1.2f, "FactorDamage", "");
		}

		// 5. the team spread out: twice as far apart as before, 15 m or more (three or more players)
		for ( k = 0; k < w0; k++ )
		{
			if ( Samples[k].Living >= 3 )
			{
				BaseSpread += Samples[k].Spread;
				BaseSpreadN += 1;
			}
		}
		if ( BaseSpreadN > 0 )
		{
			BaseSpread /= BaseSpreadN;
			for ( k = w0; k < N; k++ )
			{
				if ( Samples[k].Living >= 3 && Samples[k].Spread > MaxSpread )
				{
					MaxSpread = Samples[k].Spread;
					MaxSpreadT = Samples[k].T;
				}
			}
			if ( MaxSpread >= 2.f * BaseSpread && MaxSpread >= NEAR_DIST )
			{
				AddLine(Lines, MaxSpreadT, "LineCollapse", string(Round(MaxSpread / UU_PER_M)));
				AddFactor(Factors, 1.2f, "FactorLine", "");
			}
		}

		// 6. no ZED time while large zeds were around for 20 seconds (shown, not a cause)
		for ( k = 0; k < ZTStarts.Length; k++ )
		{
			if ( ZTStarts[k] >= WinStart )
			{
				ZTInWin += 1;
			}
		}
		if ( LargeSecs >= 20 && ZTInWin == 0 )
		{
			AddLine(Lines, Samples[w0].T, "NoZedTime", string(LargeSecs));
		}
	}

	// 7. deaths in the window: a medic's, and dying away from the team, count as causes
	for ( k = 0; k < Deaths.Length; k++ )
	{
		if ( Deaths[k].T < WinStart )
		{
			continue;
		}
		L.T = Deaths[k].T;
		L.Killer = Deaths[k].Killer;
		if ( StartPlayers >= 2 && Deaths[k].bMedic && k < Deaths.Length - 1 )
		{
			L.Key = "MedicDied";
			L.Args = Deaths[k].Who;
			AddFactor(Factors, 1.5f, "FactorMedic", "");
		}
		else if ( StartPlayers >= 2 && Deaths[k].DistM * UU_PER_M >= ISOLATED_DIST )
		{
			L.Key = "IsolatedDeath";
			L.Args = Deaths[k].Who $ "|" $ Deaths[k].DistM;
			AddFactor(Factors, 1.f, "FactorIsolated", "");
		}
		else
		{
			L.Key = "PlayerDied";
			L.Args = Deaths[k].Who;
		}
		InsertLine(Lines, L);
	}
	L.Killer = "";

	Factors.Sort(ByStrength);
	while ( Factors.Length > 3 )
	{
		Factors.Remove(3, 1);
	}
	while ( Lines.Length > 12 )
	{
		Lines.Remove(0, 1);
	}
	Build(Wave, Attempt, Lines, Factors);
}

/* 0 front, 1 right, 2 back, 3 left, from an angle relative to the team's facing (positive is to the right) */
static function int SideOf(float Rel)
{
	if ( Abs(Rel) < Pi / 4.f )
	{
		return 0;
	}
	if ( Abs(Rel) >= 3.f * Pi / 4.f )
	{
		return 2;
	}
	return Rel > 0.f ? 1 : 3;
}

static function string SideKey(int Q)
{
	switch ( Q )
	{
		case 0:  return "DirFront";
		case 1:  return "DirRight";
		case 2:  return "DirBack";
	}
	return "DirLeft";
}

function AddLine(out array<WLine> Lines, float T, string Key, string Args)
{
	local WLine L;

	L.T = T;
	L.Key = Key;
	L.Args = Args;
	InsertLine(Lines, L);
}

/* kept in time order */
static function InsertLine(out array<WLine> Lines, WLine L)
{
	local int k;

	k = Lines.Length;
	while ( k > 0 && Lines[k - 1].T > L.T )
	{
		k--;
	}
	Lines.InsertItem(k, L);
}

/* the same cause twice keeps the stronger */
static function AddFactor(out array<WFactor> Factors, float Strength, string Key, string Args)
{
	local WFactor F;
	local int k;

	for ( k = 0; k < Factors.Length; k++ )
	{
		if ( Factors[k].Key == Key )
		{
			Factors[k].Strength = FMax(Factors[k].Strength, Strength);
			return;
		}
	}
	F.Strength = Strength;
	F.Key = Key;
	F.Args = Args;
	Factors.AddItem(F);
}

function int ByStrength(WFactor A, WFactor B)
{
	return A.Strength < B.Strength ? -1 : 0;
}

/* ----------------------------------------------------------------- lanes */

/*
 * Lanes (#44), at the end of every wave: for each side of the team (front, right, back,
 * left, from where the players faced each second), the share of the zeds that came
 * within NEAR_DIST, the most at once, the kills on that side and the seconds that side
 * held half or more of six or more near zeds. The weakest side is the one under pressure longest.
 */
function Lanes()
{
	local int k, q, Tot, Sum[4], Peak[4], Press[4], All, Weak;
	local array<string> Parts, Items;
	local string s;

	LastLaneRow = "";
	LastLaneJSON = "";
	for ( k = 0; k < Samples.Length; k++ )
	{
		Tot = 0;
		for ( q = 0; q < 4; q++ )
		{
			Tot += Samples[k].Side[q];
		}
		for ( q = 0; q < 4; q++ )
		{
			Sum[q] += Samples[k].Side[q];
			Peak[q] = Max(Peak[q], Samples[k].Side[q]);
			if ( Tot >= 6 && Samples[k].Side[q] * 2 >= Tot )
			{
				Press[q] += 1;
			}
		}
		All += Tot;
	}
	if ( All <= 0 )
	{
		return;
	}
	Weak = -1;
	for ( q = 0; q < 4; q++ )
	{
		Parts.AddItem(Tag("LaneSide", "@" $ SideKey(q) $ "|" $ Round(100.f * Sum[q] / All) $ "|" $ LaneKills[q]));
		Items.AddItem("{\"side\": \"" $ Mid(Locs(SideKey(q)), 3) $ "\", \"nearPct\": " $ Round(100.f * Sum[q] / All)
			$ ", \"peak\": " $ Peak[q] $ ", \"kills\": " $ LaneKills[q] $ ", \"pressureSeconds\": " $ Press[q] $ "}");
		if ( Press[q] >= 5 && (Weak < 0 || Press[q] > Press[Weak]) )
		{
			Weak = q;
		}
	}
	JoinArray(Parts, s, " / ");
	LastLaneRow = "N\n\n" $ Tag("LaneHead") $ s $ (Weak >= 0 ? Tag("LaneWeak", "@" $ SideKey(Weak) $ "|" $ Press[Weak]) : "");
	JoinArray(Items, s, ", ");
	LastLaneJSON = "[" $ s $ "]";
}

/* ---------------------------------------------------------------- output */

static function string Tag(string Key, optional string Args)
{
	return "<local>CD_WipeAnalysis." $ Key $ (Args != "" ? "|" $ Args : "") $ "</local>";
}

function Build(int Wave, int Attempt, const out array<WLine> Lines, const out array<WFactor> Factors)
{
	local array<string> Rows, Items, FactorTags, FactorItems;
	local string s, Title;
	local int k;

	Title = Attempt > 1 ? Tag("TitleAttempt", Wave $ "|" $ Attempt) : Tag("Title", string(Wave));
	Rows.AddItem("H\n\n" $ Title);
	for ( k = 0; k < Lines.Length; k++ )
	{
		s = Tag(Lines[k].Key, Lines[k].Args);
		if ( Lines[k].Killer != "" )
		{
			s $= " (" $ Lines[k].Killer $ ")";
		}
		Rows.AddItem("E\n" $ MinSec(Lines[k].T) $ "\n" $ s);
		Items.AddItem("{\"t\": " $ OneDecimal(Lines[k].T) $ ", \"key\": \"" $ Lines[k].Key $ "\", \"args\": " $ ArgsJSON(Lines[k].Args)
			$ (Lines[k].Killer != "" ? ", \"killer\": \"" $ class'CD_DetailStats'.static.Esc(class'CD_DetailStats'.static.Plain(Lines[k].Killer)) $ "\"" : "") $ "}");
	}
	for ( k = 0; k < Factors.Length; k++ )
	{
		FactorTags.AddItem(Tag(Factors[k].Key, Factors[k].Args));
		FactorItems.AddItem("{\"key\": \"" $ Factors[k].Key $ "\", \"args\": " $ ArgsJSON(Factors[k].Args) $ "}");
	}
	if ( FactorTags.Length == 0 )
	{
		FactorTags.AddItem(Tag("FactorNone"));
	}
	JoinArray(FactorTags, s, " / ");
	Rows.AddItem("F\n\n" $ Tag("Factors") $ s);
	LastChat = Tag("ChatLine", string(Wave)) $ s $ Tag("ChatMore");
	JoinArray(Rows, LastRows, "|");

	JoinArray(Items, s, ", ");
	LastJSON = "{\"window\": " $ int(WINDOW) $ ", \"events\": [" $ s $ "], \"factors\": [";
	JoinArray(FactorItems, s, ", ");
	LastJSON $= s $ "]}";
}

/* "a|@DirRight|3" -> ["a", "@DirRight", "3"] */
static function string ArgsJSON(string Args)
{
	local array<string> A;
	local string s;
	local int k;

	if ( Args == "" )
	{
		return "[]";
	}
	ParseStringIntoArray(Args, A, "|", false);
	for ( k = 0; k < A.Length; k++ )
	{
		A[k] = "\"" $ class'CD_DetailStats'.static.Esc(A[k]) $ "\"";
	}
	JoinArray(A, s, ", ");
	return "[" $ s $ "]";
}

/* a player name as an argument: no characters that end a tag, an argument or a row */
static function string Tidy(string s)
{
	s = Repl(s, "|", "/");
	s = Repl(s, "<", "(");
	s = Repl(s, ">", ")");
	s = Repl(s, "\n", " ");
	return s;
}

static function string MinSec(float Secs)
{
	local int S;

	S = Max(0, Round(Secs));
	return (S / 60) $ ":" $ Right("0" $ (S % 60), 2);
}

static function string OneDecimal(float f)
{
	return class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace(f);
}
