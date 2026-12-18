//=============================================================================
// CD_CycleScorer
//=============================================================================
// Spawn cycle difficulty score, Tier and tags (ROADMAP #25), computed in the
// game from the wave definition strings.  This is a port of
// page/tierlist/scoring.js: the same model, weights, anchors, tier
// boundaries and tag thresholds, so the game and the web tier list agree.
// docs/TIERLIST.md explains the model.  When CONFIG in scoring.js changes,
// change the defaultproperties below the same way, then run
// tools/Check-CycleScores.ps1 (starts the game with ?CDScoreDump=1 and
// compares every preset with scoring.js).
//
// Works on any cycle: the presets in CDEvolvedCycles, SpawnCycle=ini
// (SpawnCycleDefs in KFCDEvolved.ini) and cycles made with the web editor.
//=============================================================================

class CD_CycleScorer extends Object;

// Zed keys (same as ZED_TABLE in scoring.js); ZK_EDAR is ST* / HU*.
enum EZedKey
{
	ZK_CY, ZK_HC, ZK_SL, ZK_BL, ZK_SI, ZK_SC, ZK_AL, ZK_GF, ZK_ST,
	ZK_CR, ZK_HU, ZK_FP, ZK_QP, ZK_DE, ZK_DR, ZK_DL, ZK_AS, ZK_EDAR
};

enum EZedCat
{
	ZC_Trash, ZC_Medium, ZC_Large
};

struct SpawnGroup
{
	var int N;
	var byte Key;     // EZedKey
	var byte Cat;     // EZedCat
	var bool bAlbino;
	var bool bRaged;
};

struct ScoreCondition
{
	var int GameLength;   // 0 Short, 1 Medium, 2 Long (GL_*)
	var int Difficulty;   // 0 Normal .. 3 Hell on Earth
	var int WSF;
	var int MM;
	var int CS;
};

struct CycleScore
{
	var bool bValid;
	var string Error;
	var float Score;          // rounded to 0.1, as shown
	var string Tier;          // S A B C D
	var array<string> Tags;   // tag ids
	var bool bShortOnly;
	var int GameLength;       // the length it was computed for
	var int TotalZeds;
	var float LargePct;
	var float FinalLargePct;
	var int PeakLarge;
	var float Metric[10];     // value of each metric (MetricId order)
	var float Part[10];       // points each metric adds to the score
};

// Metric order (scoring.js CONFIG.metrics):
// 0 largePct, 1 finalLargePct, 2 peakDensity, 3 fpPct, 4 scPct,
// 5 earlyLargePct, 6 mediumPct, 7 albinoPct, 8 avgSquad, 9 burstDensity
var const string MetricId[10];
var const float MetricWeight[10];
var const float MetricLo[10];
var const float MetricHi[10];

var const float PeakBlend;
var const float FPWeightFP, FPWeightQP, FPWeightRaged;

// Tiers, hardest first.  Lower bound inclusive; the last one catches the rest.
var const string TierId[5];
var const float TierMin[5];

// Baseline every published score/tier uses: Long / HoE / WSF 12 / MM 32 / CS 6.
var const ScoreCondition Baseline;

// KF2's own spawning (SpawnCycle=unmodded) scored at the baseline, Normal .. Hell on Earth:
// the mean of 50 sampled matches each (page/tierlist/data/vanilla.json, long/3/12/32/6)
var const float KF2Ref[4];

// Wave sizes (KF2): base numbers per game length, players multiplier, difficulty.
var const int BaseNumShort[4], BaseNumMedium[7], BaseNumLong[10];
var const float WSMulti[6];
var const float WSMultiCap;
var const float DiffMod[4];

//-----------------------------------------------------------------------------
// Public
//-----------------------------------------------------------------------------

function ScoreCondition GetBaseline()
{
	return Baseline;
}

/*
 * Score a cycle given by its wave definitions: 10 strings for a Long
 * cycle, 4 for a Short-only cycle, 7 for a Medium-only one.  Defs of a
 * Long cycle are shortened to the waves the game uses when Cond asks for
 * Short or Medium (same as CD_SpawnCycle_PresetBase).
 */
function CycleScore ScoreDefs(const out array<string> Defs, ScoreCondition Cond)
{
	local CycleScore R;
	local array<string> WaveDefs;
	local array<SpawnGroup> Groups;
	local array<int> RunStart, RunLen;
	local int GL, i, w, Size, Spawned, n, Early, WaveCount;
	local int SquadCount, SquadZeds, PeakMax, BurstMax;
	local int TotalSize, TotalLarge, TotalMedium, TotalAlbino, TotalRaged, EarlyLarge, EarlySize;
	local int WaveLarge, WaveAlbino, WaveRaged, GroupSum;
	local int Counts[18];
	local float PeakSum, BurstSum, T, Raw;
	local bool bProgress;
	local string Err;

	NormalizeCondition(Cond);
	R.bValid = false;

	// Which waves are played
	R.bShortOnly = (Defs.Length == 4);
	if (Defs.Length == 4)
	{
		GL = 0;
	}
	else if (Defs.Length == 7 && Cond.GameLength != 0)
	{
		GL = 1;
	}
	else
	{
		GL = Cond.GameLength;
	}
	if (!DefsForLength(Defs, GL, WaveDefs))
	{
		R.Error = "The cycle has " $ Defs.Length $ " waves (10 for Long, 7 for Medium, 4 for Short).";
		return R;
	}
	R.GameLength = GL;
	WaveCount = WaveDefs.Length;
	if (WaveCount == 4) Early = 1;
	else if (WaveCount == 7) Early = 2;
	else Early = 3;

	for (w = 0; w < WaveCount; w++)
	{
		if (!ParseWave(WaveDefs[w], Groups, SquadCount, SquadZeds, Err))
		{
			R.Error = "Wave " $ (w + 1) $ ": " $ Err;
			return R;
		}

		Size = WaveSize(w, GL, Cond.Difficulty, Cond.WSF);
		GroupSum = 0;
		for (i = 0; i < Groups.Length; i++)
		{
			GroupSum += Groups[i].N;
		}
		if (Groups.Length == 0 || GroupSum <= 0 || Size <= 0)
		{
			Size = 0;
		}

		// Expand in spawn order: repeat the squads until the wave size is reached.
		// Large zeds are kept as runs (start, length) instead of one flag per
		// zed: the engine stops a script call after 1,000,000 loop iterations.
		RunStart.Length = 0;
		RunLen.Length = 0;
		Spawned = 0;
		WaveLarge = 0;
		WaveAlbino = 0;
		WaveRaged = 0;
		while (Spawned < Size)
		{
			bProgress = false;
			for (i = 0; i < Groups.Length && Spawned < Size; i++)
			{
				n = Min(Groups[i].N, Size - Spawned);
				if (n <= 0)
				{
					continue;
				}
				bProgress = true;
				Counts[Groups[i].Key] += n;
				if (Groups[i].Cat == ZC_Large)
				{
					WaveLarge += n;
					RunStart.AddItem(Spawned);
					RunLen.AddItem(n);
				}
				else if (Groups[i].Cat == ZC_Medium)
				{
					TotalMedium += n;
				}
				if (Groups[i].bAlbino) WaveAlbino += n;
				if (Groups[i].bRaged) WaveRaged += n;
				Spawned += n;
			}
			if (!bProgress)
			{
				break;
			}
		}

		n = MaxWindowSum(RunStart, RunLen, Size, Cond.MM);
		PeakSum += n;
		PeakMax = Max(PeakMax, n);
		n = MaxWindowSum(RunStart, RunLen, Size, Cond.CS);
		BurstSum += n;
		BurstMax = Max(BurstMax, n);

		TotalSize += Size;
		TotalLarge += WaveLarge;
		TotalAlbino += WaveAlbino;
		TotalRaged += WaveRaged;
		if (w < Early)
		{
			EarlyLarge += WaveLarge;
			EarlySize += Size;
		}
		if (w == WaveCount - 1)
		{
			R.FinalLargePct = (Size > 0) ? 100.f * WaveLarge / Size : 0.f;
		}
	}

	T = float(Max(TotalSize, 1));
	R.TotalZeds = TotalSize;
	R.PeakLarge = PeakMax;
	R.LargePct = 100.f * TotalLarge / T;

	R.Metric[0] = R.LargePct;
	R.Metric[1] = R.FinalLargePct;
	R.Metric[2] = (PeakBlend * PeakMax + (1.f - PeakBlend) * PeakSum / WaveCount) / Baseline.MM;
	R.Metric[3] = 100.f * (FPWeightFP * Counts[ZK_FP] + FPWeightQP * Counts[ZK_QP] + FPWeightRaged * TotalRaged) / T;
	R.Metric[4] = 100.f * Counts[ZK_SC] / T;
	R.Metric[5] = (EarlySize > 0) ? 100.f * EarlyLarge / EarlySize : 0.f;
	R.Metric[6] = 100.f * TotalMedium / T;
	R.Metric[7] = 100.f * TotalAlbino / T;
	R.Metric[8] = (SquadCount > 0) ? float(SquadZeds) / SquadCount : 0.f;
	R.Metric[9] = (BurstSum / WaveCount) / Baseline.CS;

	Raw = 0.f;
	for (i = 0; i < 10; i++)
	{
		R.Part[i] = 100.f * MetricWeight[i] * (R.Metric[i] - MetricLo[i]) / (MetricHi[i] - MetricLo[i]);
		Raw += R.Part[i];
	}
	R.Score = FloorF(Raw * 10.f + 0.5f) / 10.f;   // Math.round in scoring.js
	R.Tier = TierFor(R.Score);

	// Tags (scoring.js CONFIG.tags; "run" is set by hand on the web only)
	if (100.f * Counts[ZK_HU] / T >= 5.5f) R.Tags.AddItem("husk");
	if (100.f * Counts[ZK_SI] / T >= 6.0f) R.Tags.AddItem("siren");
	if (100.f * Counts[ZK_BL] / T >= 5.5f) R.Tags.AddItem("bloat");
	if (Counts[ZK_DE] + Counts[ZK_DR] + Counts[ZK_DL] + Counts[ZK_EDAR] > 0) R.Tags.AddItem("edar");
	if (R.Metric[3] >= 8.0f) R.Tags.AddItem("fp_heavy");
	if (R.Metric[4] >= 11.0f) R.Tags.AddItem("sc_heavy");
	if (Counts[ZK_QP] > 0) R.Tags.AddItem("qp");
	if (TotalRaged > 0) R.Tags.AddItem("raged");
	if (R.Metric[7] >= 16.0f) R.Tags.AddItem("albino");
	if (R.Metric[5] >= 8.0f) R.Tags.AddItem("early_large");
	if (R.Metric[8] >= 5.5f) R.Tags.AddItem("big_squads");
	if (R.bShortOnly) R.Tags.AddItem("short");

	R.bValid = true;
	return R;
}

/*
 * Score of one wave (ROADMAP #39, the cycle generator): the cycle metrics that
 * make sense for a single wave (largePct, peakDensity, fpPct, scPct,
 * mediumPct, albinoPct, avgSquad, burstDensity), with the same anchors and
 * weights, scaled back to 100.  Not on the Tier scale: a wave score says how
 * hard this wave is for its place in the match, nothing more.
 * Returns false (Err set) when Def cannot be read.
 */
function bool ScoreWave(string Def, int WaveIdx, ScoreCondition Cond, out float Score, out string Err)
{
	local array<SpawnGroup> Groups;
	local array<int> RunStart, RunLen;
	local int i, Size, Spawned, n, SquadCount, SquadZeds, GroupSum;
	local int WaveLarge, WaveMedium, WaveAlbino, WaveRaged, NFP, NQP, NSC;
	local float T, M[10], Raw, WSum;
	local bool bProgress;

	NormalizeCondition(Cond);
	Score = 0.f;
	Spawned = 0;
	if (!ParseWave(Def, Groups, SquadCount, SquadZeds, Err))
	{
		return false;
	}
	Size = WaveSize(Clamp(WaveIdx, 0, (Cond.GameLength == 0 ? 3 : (Cond.GameLength == 1 ? 6 : 9))), Cond.GameLength, Cond.Difficulty, Cond.WSF);
	for (i = 0; i < Groups.Length; i++)
	{
		GroupSum += Groups[i].N;
	}
	if (Groups.Length == 0 || GroupSum <= 0 || Size <= 0)
	{
		Err = "empty wave";
		return false;
	}
	while (Spawned < Size)
	{
		bProgress = false;
		for (i = 0; i < Groups.Length && Spawned < Size; i++)
		{
			n = Min(Groups[i].N, Size - Spawned);
			if (n <= 0)
			{
				continue;
			}
			bProgress = true;
			if (Groups[i].Cat == ZC_Large)
			{
				WaveLarge += n;
				RunStart.AddItem(Spawned);
				RunLen.AddItem(n);
				if (Groups[i].Key == ZK_FP) NFP += n;
				else if (Groups[i].Key == ZK_QP) NQP += n;
				else if (Groups[i].Key == ZK_SC) NSC += n;
			}
			else if (Groups[i].Cat == ZC_Medium)
			{
				WaveMedium += n;
			}
			if (Groups[i].bAlbino) WaveAlbino += n;
			if (Groups[i].bRaged) WaveRaged += n;
			Spawned += n;
		}
		if (!bProgress)
		{
			break;
		}
	}
	T = float(Max(Spawned, 1));
	M[0] = 100.f * WaveLarge / T;
	M[2] = float(MaxWindowSum(RunStart, RunLen, Spawned, Cond.MM)) / Baseline.MM;
	M[3] = 100.f * (FPWeightFP * NFP + FPWeightQP * NQP + FPWeightRaged * WaveRaged) / T;
	M[4] = 100.f * NSC / T;
	M[6] = 100.f * WaveMedium / T;
	M[7] = 100.f * WaveAlbino / T;
	M[8] = (SquadCount > 0) ? float(SquadZeds) / SquadCount : 0.f;
	M[9] = float(MaxWindowSum(RunStart, RunLen, Spawned, Cond.CS)) / Baseline.CS;
	for (i = 0; i < 10; i++)
	{
		if (i == 1 || i == 5)
		{
			continue;   // finalLargePct and earlyLargePct belong to the whole cycle
		}
		Raw += 100.f * MetricWeight[i] * (M[i] - MetricLo[i]) / (MetricHi[i] - MetricLo[i]);
		WSum += MetricWeight[i];
	}
	Score = (WSum > 0.f) ? FloorF(Raw / WSum * 10.f + 0.5f) / 10.f : 0.f;
	return true;
}

/* How many times as hard as KF2's own Hell on Earth a score is, e.g. "2.1" */
function string VsHoE(float Score)
{
	return FormatScore(Score / KF2Ref[3]);
}

function string TierFor(float Score)
{
	local int i;

	for (i = 0; i < 4; i++)
	{
		if (Score >= TierMin[i])
		{
			return TierId[i];
		}
	}
	return TierId[4];
}

/*
 * One chat line, with <local> tags the client translates
 * (CD_PlayerController.LocalizeSentence):
 *   name: score 70.7 / Tier A (Elite) / tags: Husk-heavy, ...
 * With bParts, a second line lists the 3 metrics that add the most.
 */
function string Describe(string CycleName, const out CycleScore S, optional bool bParts)
{
	local string Msg, Tags;
	local int i, k, Best;
	local byte Used[10];

	if (!S.bValid)
	{
		return CycleName $ ": <local>CD_CycleScorer.CannotScoreMsg</local> " $ S.Error;
	}
	Msg = CycleName $ ": <local>CD_CycleScorer.ScoreLabel</local> " $ FormatScore(S.Score)
		$ " / Tier " $ S.Tier $ " (<local>CD_CycleScorer.Tier_" $ S.Tier $ "</local>)";
	for (i = 0; i < S.Tags.Length; i++)
	{
		Tags $= (i > 0 ? ", " : "") $ "<local>CD_CycleScorer.Tag_" $ S.Tags[i] $ "</local>";
	}
	if (Tags != "")
	{
		Msg $= " / <local>CD_CycleScorer.TagsLabel</local>: " $ Tags;
	}
	if (bParts)
	{
		Msg $= "\n<local>CD_CycleScorer.TopPartsLabel</local>:";
		for (k = 0; k < 3; k++)
		{
			Best = INDEX_NONE;
			for (i = 0; i < 10; i++)
			{
				if (Used[i] == 0 && (Best == INDEX_NONE || S.Part[i] > S.Part[Best]))
				{
					Best = i;
				}
			}
			Used[Best] = 1;
			Msg $= (k > 0 ? "," : "") $ " <local>CD_CycleScorer.Metric_" $ MetricId[Best] $ "</local> "
				$ (S.Part[Best] >= 0.f ? "+" : "") $ FormatScore(S.Part[Best]);
		}
	}
	return Msg;
}

/* 0 = S (hardest) .. 4 = D, or -1 */
function int TierIndex(string Tier)
{
	local int i;

	for (i = 0; i < 5; i++)
	{
		if (Caps(Tier) == TierId[i])
		{
			return i;
		}
	}
	return INDEX_NONE;
}

/* "70.7" */
static function string FormatScore(float Score)
{
	local int Tenths;
	local string S;

	Tenths = int(FloorF(Abs(Score) * 10.f + 0.5f));
	S = string(Tenths / 10) $ "." $ string(Tenths % 10);
	return (Score < 0.f && Tenths > 0) ? "-" $ S : S;
}

/* Sort key that orders scores as numbers in a text column. */
static function string ScoreSortKey(float Score)
{
	local string S;

	S = string(Clamp(int(FloorF(Score * 10.f + 0.5f)) + 50000, 0, 99999));
	while (Len(S) < 5)
	{
		S = "0" $ S;
	}
	return S;
}

//-----------------------------------------------------------------------------
// Parsing (same rules as the game's parser and scoring.js)
//-----------------------------------------------------------------------------

/*
 * One wave: squads separated by ",", groups by "_".  Empty pieces are
 * skipped like the game's ParseStringIntoArray(..., true).  Groups are
 * returned flattened in spawn order; squads only count for avgSquad.
 */
function bool ParseWave(string Def, out array<SpawnGroup> Groups, out int SquadCount, out int SquadZeds, out string Err)
{
	local array<string> Squads, Pieces;
	local SpawnGroup G;
	local int s, p, InSquad;
	local string Piece;

	Groups.Length = 0;
	ParseStringIntoArray(Def, Squads, ",", true);
	for (s = 0; s < Squads.Length; s++)
	{
		ParseStringIntoArray(Squads[s], Pieces, "_", true);
		InSquad = 0;
		for (p = 0; p < Pieces.Length; p++)
		{
			Piece = TrimSpaces(Pieces[p]);
			if (Piece == "")
			{
				continue;
			}
			if (!ParseGroup(Piece, G, Err))
			{
				return false;
			}
			Groups.AddItem(G);
			SquadZeds += G.N;
			InSquad++;
		}
		if (InSquad > 0)
		{
			SquadCount++;
		}
	}
	return true;
}

/* "3GF*" -> N=3, Key=GF, Albino.  Format: digits, letters, then * and ! */
function bool ParseGroup(string Piece, out SpawnGroup G, out string Err)
{
	local int L, NumEnd, Num;
	local string Rest, Core, Code, Suffix, NumStr;
	local bool bSpecial;
	local byte Special;   // 0 none, 1 albino, 2 edar
	local byte Ragable;

	// Mostly native string calls: loops count toward the engine's
	// 1,000,000-iteration limit per script call.
	L = Len(Piece);
	Num = int(Piece);                   // int() reads the leading digits
	NumStr = string(Num);
	NumEnd = Len(NumStr);
	if (L == 0 || !IsDigit(Asc(Piece)) || Left(Piece, NumEnd) != NumStr)
	{
		// leading zeros ("03CY") or no number
		NumEnd = 0;
		while (NumEnd < L && IsDigit(Asc(Mid(Piece, NumEnd, 1))))
		{
			NumEnd++;
		}
	}
	Rest = Mid(Piece, NumEnd);
	Core = Repl(Repl(Rest, "*", ""), "!", "");
	// a number, a code, then only * and !  (a code with other characters
	// is not a zed name, so ResolveZedCode rejects it)
	if (NumEnd == 0 || Core == "" || Left(Rest, Len(Core)) != Core)
	{
		Err = "cannot read \"" $ Piece $ "\"";
		return false;
	}

	Code = Caps(Core);
	Suffix = Mid(Rest, Len(Core));
	if (!ResolveZedCode(Code, G.Key, G.Cat, Special, Ragable))
	{
		Err = "unknown zed \"" $ Code $ "\" in \"" $ Piece $ "\"";
		return false;
	}

	G.N = Num;   // the same digits with or without leading zeros
	bSpecial = InStr(Suffix, "*") != INDEX_NONE;
	G.bRaged = InStr(Suffix, "!") != INDEX_NONE && Ragable != 0;
	G.bAlbino = bSpecial && Special == 1;
	if (bSpecial && Special == 2)
	{
		G.Key = ZK_EDAR;
		G.Cat = ZC_Medium;
	}
	return true;
}

/*
 * Mirrors CD_ZedNameUtils (and ZED_TABLE in scoring.js): an exact name,
 * or a prefix of the full name at least Min characters long, checked in
 * the game's order.
 */
function bool ResolveZedCode(string Up, out byte Key, out byte Cat, out byte Special, out byte Ragable)
{
	local string UpC;

	UpC = "," $ Up $ ",";   // built once for Named()
	Special = 0;
	Ragable = 0;
	Cat = ZC_Trash;

	if (Named(UpC, ",CLOTC,CC,") || Ranged(Up, "CYST", 2))                    { Key = ZK_CY; return true; }
	if (Named(UpC, ",CLOTH,HC,CH,"))                                          { Key = ZK_HC; return true; }
	if (Named(UpC, ",CLOTS,CS,") || Ranged(Up, "SLASHER", 2))                 { Key = ZK_SL; return true; }
	if (Ranged(Up, "BLOAT", 1))                                            { Key = ZK_BL; Cat = ZC_Medium; return true; }
	if (Ranged(Up, "SIREN", 2))                                            { Key = ZK_SI; Cat = ZC_Medium; return true; }
	if (Ranged(Up, "SCRAKE", 2))                                           { Key = ZK_SC; Cat = ZC_Large; return true; }
	if (Named(UpC, ",CLOTA,CA,") || Ranged(Up, "ALPHA", 2))                   { Key = ZK_AL; Special = 1; return true; }
	if (Named(UpC, ",G,GF,") || Ranged(Up, "GOREFAST", 1))                    { Key = ZK_GF; Special = 1; return true; }
	if (Ranged(Up, "STALKER", 2))                                          { Key = ZK_ST; Special = 2; return true; }
	if (Ranged(Up, "CRAWLER", 2))                                          { Key = ZK_CR; Special = 1; return true; }
	if (Ranged(Up, "HUSK", 1))                                             { Key = ZK_HU; Cat = ZC_Medium; Special = 2; return true; }
	if (Named(UpC, ",FP,") || Ranged(Up, "FLESHPOUND", 1))                    { Key = ZK_FP; Cat = ZC_Large; Ragable = 1; return true; }
	if (Named(UpC, ",MF,MFP,QP,") || Ranged(Up, "MINIFLESHPOUND", 2))         { Key = ZK_QP; Cat = ZC_Large; Ragable = 1; return true; }
	if (Named(UpC, ",TR,TRAPPER,DE,") || Ranged(Up, "DAREMP", 4))             { Key = ZK_DE; Cat = ZC_Medium; return true; }
	if (Named(UpC, ",BO,BOOMER,DR,") || Ranged(Up, "DARROCKET", 4))           { Key = ZK_DR; Cat = ZC_Medium; return true; }
	if (Named(UpC, ",BA,BLASTER,DL,") || Ranged(Up, "DARLASER", 4))           { Key = ZK_DL; Cat = ZC_Medium; return true; }
	if (Named(UpC, ",AS,POO,") || Ranged(Up, "ABOMINATIONSPAWN", 2))          { Key = ZK_AS; return true; }
	return false;
}

//-----------------------------------------------------------------------------
// Helpers
//-----------------------------------------------------------------------------

/* UpC is ",CODE," and Names is ",A,B," so that only whole names match */
private function bool Named(string UpC, string Names)
{
	return InStr(Names, UpC) != INDEX_NONE;
}

private function bool Ranged(string Up, string Full, int MinLen)
{
	return Len(Up) >= MinLen && Len(Up) <= Len(Full) && Left(Full, Len(Up)) == Up;
}

private static function bool IsDigit(int c)
{
	return c >= 48 && c <= 57;
}

static function string TrimSpaces(string S)
{
	while (Len(S) > 0 && (Left(S, 1) == " " || Left(S, 1) == Chr(9)))
	{
		S = Mid(S, 1);
	}
	while (Len(S) > 0 && (Right(S, 1) == " " || Right(S, 1) == Chr(9)))
	{
		S = Left(S, Len(S) - 1);
	}
	return S;
}

/* floor() that also works below zero (int() cuts toward zero) */
static function float FloorF(float X)
{
	local int I;

	I = int(X);
	if (float(I) > X)
	{
		I--;
	}
	return float(I);
}

private function NormalizeCondition(out ScoreCondition C)
{
	C.GameLength = Clamp(C.GameLength, 0, 2);
	C.Difficulty = Clamp(C.Difficulty, 0, 3);
	C.WSF = Max(C.WSF, 1);
	C.MM = Max(C.MM, 1);
	C.CS = Max(C.CS, 1);
}

/* Long (10) defs -> the waves played at a game length.  7 and 4 are taken as they are. */
private function bool DefsForLength(const out array<string> Defs, int GL, out array<string> Out)
{
	local int i;

	Out.Length = 0;
	if (GL == 2)
	{
		if (Defs.Length != 10) return false;
		Out = Defs;
		return true;
	}
	if (GL == 1)
	{
		if (Defs.Length == 7) { Out = Defs; return true; }
		if (Defs.Length != 10) return false;
		for (i = 0; i < 10; i++)
		{
			if (i != 2 && i != 4 && i != 7) Out.AddItem(Defs[i]);   // 1,2,4,6,7,9,10
		}
		return true;
	}
	if (Defs.Length == 4) { Out = Defs; return true; }
	if (Defs.Length == 7)
	{
		Out.AddItem(Defs[0]); Out.AddItem(Defs[2]); Out.AddItem(Defs[4]); Out.AddItem(Defs[6]);
		return true;
	}
	if (Defs.Length != 10) return false;
	Out.AddItem(Defs[0]); Out.AddItem(Defs[3]); Out.AddItem(Defs[6]); Out.AddItem(Defs[9]);
	return true;
}

/* KF2 wave size with WSF in place of the player count (int truncation, as the game). */
function int WaveSize(int WaveIdx, int GL, int Difficulty, int WSF)
{
	local float Multi;
	local int Base;

	// Same as KFGameDifficultyInfo.GetNumPlayersModifier: Lerp(4.5, 10) from 6 to 32
	if (WSF <= 6)
	{
		Multi = WSMulti[Max(1, WSF) - 1];
	}
	else
	{
		Multi = Lerp(WSMulti[5], WSMultiCap, (WSF - 6) / 26.f);
	}

	switch (GL)
	{
		case 0:  Base = BaseNumShort[WaveIdx];  break;
		case 1:  Base = BaseNumMedium[WaveIdx]; break;
		default: Base = BaseNumLong[WaveIdx];   break;
	}
	return int(Base * Multi * DiffMod[Difficulty]);
}

/*
 * Most Large zeds in any Win consecutive spawns of a wave of L spawns
 * (maxWindowSum in scoring.js).  Large zeds are given as runs in spawn
 * order.  A best window can always start where a run starts (moved left
 * to L - Win when it would pass the end), so only those windows are
 * counted, with two pointers: O(runs) instead of O(L).
 */
private function int MaxWindowSum(const out array<int> RS, const out array<int> RL, int L, int Win)
{
	local array<int> Pre;
	local int i, k, W, a, b, ka, kb, OnesA, OnesB, Best;

	if (L <= 0 || RS.Length == 0)
	{
		return 0;
	}
	W = Max(1, Min(Win, L));

	// Pre[k] = Large zeds in runs before run k
	Pre.Length = RS.Length + 1;
	for (k = 0; k < RS.Length; k++)
	{
		Pre[k + 1] = Pre[k] + RL[k];
	}

	for (i = 0; i < RS.Length; i++)
	{
		a = Max(0, Min(RS[i], L - W));
		b = a + W;
		// Large zeds before b: runs [0, kb) start before b
		while (kb < RS.Length && RS[kb] < b)
		{
			kb++;
		}
		OnesB = Pre[kb - 1] + Min(RL[kb - 1], b - RS[kb - 1]);
		// Large zeds before a
		while (ka < RS.Length && RS[ka] < a)
		{
			ka++;
		}
		OnesA = (ka == 0) ? 0 : Pre[ka - 1] + Min(RL[ka - 1], a - RS[ka - 1]);
		Best = Max(Best, OnesB - OnesA);
	}
	return Best;
}

defaultproperties
{
	MetricId(0)="largePct"
	MetricId(1)="finalLargePct"
	MetricId(2)="peakDensity"
	MetricId(3)="fpPct"
	MetricId(4)="scPct"
	MetricId(5)="earlyLargePct"
	MetricId(6)="mediumPct"
	MetricId(7)="albinoPct"
	MetricId(8)="avgSquad"
	MetricId(9)="burstDensity"

	MetricWeight(0)=0.14
	MetricWeight(1)=0.14
	MetricWeight(2)=0.16
	MetricWeight(3)=0.11
	MetricWeight(4)=0.05
	MetricWeight(5)=0.10
	MetricWeight(6)=0.10
	MetricWeight(7)=0.08
	MetricWeight(8)=0.06
	MetricWeight(9)=0.06

	MetricLo(0)=2.0
	MetricLo(1)=5.0
	MetricLo(2)=0.10
	MetricLo(3)=0.5
	MetricLo(4)=1.5
	MetricLo(5)=0.0
	MetricLo(6)=8.0
	MetricLo(7)=0.0
	MetricLo(8)=1.5
	MetricLo(9)=0.30

	MetricHi(0)=22.0
	MetricHi(1)=30.0
	MetricHi(2)=0.50
	MetricHi(3)=10.0
	MetricHi(4)=15.0
	MetricHi(5)=11.0
	MetricHi(6)=18.0
	MetricHi(7)=20.0
	MetricHi(8)=6.0
	MetricHi(9)=0.90

	PeakBlend=0.5
	FPWeightFP=1.0
	FPWeightQP=0.5
	FPWeightRaged=0.5

	TierId(0)="S"
	TierId(1)="A"
	TierId(2)="B"
	TierId(3)="C"
	TierId(4)="D"
	TierMin(0)=80.0
	TierMin(1)=60.0
	TierMin(2)=50.0
	TierMin(3)=35.0
	TierMin(4)=-1000000.0

	Baseline=(GameLength=2,Difficulty=3,WSF=12,MM=32,CS=6)

	KF2Ref(0)=0.0
	KF2Ref(1)=1.4
	KF2Ref(2)=13.6
	KF2Ref(3)=25.4

	BaseNumShort(0)=25
	BaseNumShort(1)=32
	BaseNumShort(2)=35
	BaseNumShort(3)=42
	BaseNumMedium(0)=25
	BaseNumMedium(1)=28
	BaseNumMedium(2)=32
	BaseNumMedium(3)=32
	BaseNumMedium(4)=35
	BaseNumMedium(5)=40
	BaseNumMedium(6)=42
	BaseNumLong(0)=25
	BaseNumLong(1)=28
	BaseNumLong(2)=32
	BaseNumLong(3)=32
	BaseNumLong(4)=35
	BaseNumLong(5)=35
	BaseNumLong(6)=35
	BaseNumLong(7)=40
	BaseNumLong(8)=42
	BaseNumLong(9)=42

	WSMulti(0)=1.0
	WSMulti(1)=2.0
	WSMulti(2)=2.75
	WSMulti(3)=3.5
	WSMulti(4)=4.0
	WSMulti(5)=4.5
	WSMultiCap=10.0

	DiffMod(0)=0.85
	DiffMod(1)=1.0
	DiffMod(2)=1.3
	DiffMod(3)=1.7
}
