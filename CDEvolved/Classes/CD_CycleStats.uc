//=============================================================================
// CD_CycleStats (ROADMAP #25, measured score)
//=============================================================================
// How each spawn cycle actually went on this server: matches played, won,
// team deaths, and the players' 1-5 ratings (!cdrate).  Kept in
// KFCDEvolvedRecords.ini (CD_RecordStore) and shown with the computed
// score in the WebAdmin cycles page; also picks the recommended cycles.
//
// Stats and WaveWipes here are the lists of the older versions, in
// KFCDEvolved.ini: CD_RecordStore takes them over once, and nothing else uses them.
//=============================================================================

class CD_CycleStats extends Info
	config( CDEvolved )
	DependsOn( CD_CycleScorer );

struct CycleStatRec
{
	var string Cycle;
	var int Len;          // 0 short, 1 normal, 2 long
	var int Matches;
	var int Wins;
	var int Deaths;       // team deaths, all matches
	var int PlayerMatches;
	var int RatingSum;
	var int RatingCount;
	var int Gen;          // CD_RecordStore: 0, or the reset that set it aside
};

var config array<CycleStatRec> Stats;

/* Team wipes per cycle, length and wave, for practice mode's weak wave (#29) */
struct WaveWipeRec
{
	var string Cycle;
	var int Len;
	var int Wave;
	var int Wipes;
	var int Gen;
};
var config array<WaveWipeRec> WaveWipes;

var CD_RecordStore Store;

// Rated this match (Steam IDs), so each player rates a match once
var array<string> RatedBy;
var string RatedCycle;
var int RatedLen;

const MIN_RATINGS = 2;   // a rating counts for the recommendation from this many
const RECOMMEND_COUNT = 3;

var CD_SpawnCycleCatalog Catalog;
var int NextToScore;

function PostBeginPlay()
{
	super.PostBeginPlay();
	Store = CD_Survival(Owner).RecordStore;
}

/* Score the built-in cycles a few at a time after the map starts (the engine
   stops a script that loops too long), so recommendations and the WebAdmin
   cycles page have every score ready */
function StartScoring(CD_SpawnCycleCatalog Cat)
{
	Catalog = Cat;
	NextToScore = 0;
	SetTimer(0.25, true, nameof(ScoreSome));
}

function ScoreSome()
{
	local CD_CycleScorer.CycleScore S;
	local int n;

	if ( Catalog == None )
	{
		ClearTimer(nameof(ScoreSome));
		return;
	}
	for ( n = 0; n < 2 && NextToScore < Catalog.SpawnCyclePresetList.Length; NextToScore++ )
	{
		if ( !Catalog.IsPresetScored(NextToScore) )
		{
			Catalog.GetPresetScore(NextToScore, S);
			n++;
		}
	}
	if ( NextToScore >= Catalog.SpawnCyclePresetList.Length )
	{
		ClearTimer(nameof(ScoreSome));
	}
}

function int Find(string Cycle, int Len, optional bool bCreate)
{
	local int i;
	local CycleStatRec R;

	for ( i = 0; i < Store.CycleTotals.Length; i++ )
	{
		if ( Store.CycleTotals[i].Len == Len && Store.CycleTotals[i].Cycle ~= Cycle )
		{
			return i;
		}
	}
	if ( !bCreate || Cycle == "" )
	{
		return INDEX_NONE;
	}
	R.Cycle = Locs(Cycle);
	R.Len = Len;
	Store.CycleTotals.AddItem(R);
	return Store.CycleTotals.Length - 1;
}

/* The match ended (CD_Survival.EndOfMatch) */
function RecordMatch(string Cycle, int Len, bool bVictory, int Players, int Deaths)
{
	local int i;

	if ( Cycle == "" || Cycle ~= "ini" || Cycle ~= "unmodded" || Players <= 0 )
	{
		return;
	}
	i = Find(Cycle, Len, true);
	Store.CycleTotals[i].Matches += 1;
	if ( bVictory )
	{
		Store.CycleTotals[i].Wins += 1;
	}
	Store.CycleTotals[i].Deaths += Deaths;
	Store.CycleTotals[i].PlayerMatches += Players;
	RatedBy.Length = 0;
	RatedCycle = Cycle;
	RatedLen = Len;
	Store.Save();
}

function RecordWipe(string Cycle, int Len, int Wave)
{
	if ( Cycle == "" || Wave <= 0 )
	{
		return;
	}
	Store.AddCycleWipes(Cycle, Len, Wave, 1);
	Store.Save();
}

/* The wave the team was wiped on most with this cycle and length (the later one on a tie), 0 when none */
function int WeakWave(string Cycle, int Len, out int Wipes)
{
	local int i, Best;

	Wipes = 0;
	for ( i = 0; i < Store.CycleWipes.Length; i++ )
	{
		if ( Store.CycleWipes[i].Cycle ~= Cycle && Store.CycleWipes[i].Len == Len
			&& (Store.CycleWipes[i].Wipes > Wipes || (Store.CycleWipes[i].Wipes == Wipes && Store.CycleWipes[i].Wave > Best)) )
		{
			Best = Store.CycleWipes[i].Wave;
			Wipes = Store.CycleWipes[i].Wipes;
		}
	}
	return Best;
}

/* !cdrate: once per player per match, after the match ended. Returns "" when taken, else why not. */
function string Rate(string SteamID, int Stars)
{
	local int i;

	if ( RatedCycle == "" )
	{
		return "<local>CD_CycleStats.RateNotYet</local>";
	}
	if ( Stars < 1 || Stars > 5 )
	{
		return "<local>CD_CycleStats.RateRange</local>";
	}
	if ( RatedBy.Find(SteamID) != INDEX_NONE )
	{
		return "<local>CD_CycleStats.RateTwice</local>";
	}
	RatedBy.AddItem(SteamID);
	i = Find(RatedCycle, RatedLen, true);
	Store.CycleTotals[i].RatingSum += Stars;
	Store.CycleTotals[i].RatingCount += 1;
	Store.Save();
	return "";
}

static function float WinRate(CycleStatRec R)
{
	return R.Matches > 0 ? float(R.Wins) / float(R.Matches) : -1.f;
}

static function float AvgDeaths(CycleStatRec R)
{
	return R.Matches > 0 ? float(R.Deaths) / float(R.Matches) : -1.f;
}

static function float AvgRating(CycleStatRec R)
{
	return R.RatingCount > 0 ? float(R.RatingSum) / float(R.RatingCount) : -1.f;
}

/*
 * Up to three cycles to suggest for this length, comma separated: the best
 * rated (with at least MIN_RATINGS ratings) first, then the ones with the most
 * wins; with no records, the cycles whose computed score is closest to the
 * current cycle's (the same kind of challenge).
 */
function string Recommend(CD_SpawnCycleCatalog Cat, int Len, string Current)
{
	local array<string> Out;
	local array<float> Key;
	local int i, k, Best, CurIdx;
	local float v, CurScore;
	local CD_CycleScorer.CycleScore S;
	local array<string> Defs;
	local string Tmp;

	for ( i = 0; i < Store.CycleTotals.Length; i++ )
	{
		if ( Store.CycleTotals[i].Len != Len || Store.CycleTotals[i].Cycle ~= Current || Cat.FindPresetIndex(Store.CycleTotals[i].Cycle) == INDEX_NONE )
		{
			continue;
		}
		v = -1.f;
		if ( Store.CycleTotals[i].RatingCount >= MIN_RATINGS )
		{
			v = 100.f + AvgRating(Store.CycleTotals[i]) * 10.f;
		}
		else if ( Store.CycleTotals[i].Wins > 0 )
		{
			v = Store.CycleTotals[i].Wins + WinRate(Store.CycleTotals[i]);
		}
		if ( v > 0.f )
		{
			Out.AddItem(Store.CycleTotals[i].Cycle);
			Key.AddItem(v);
		}
	}
	// best first
	for ( i = 0; i < Out.Length; i++ )
	{
		Best = i;
		for ( k = i + 1; k < Out.Length; k++ )
		{
			if ( Key[k] > Key[Best] )
			{
				Best = k;
			}
		}
		if ( Best != i )
		{
			v = Key[i]; Key[i] = Key[Best]; Key[Best] = v;
			Tmp = Out[i]; Out[i] = Out[Best]; Out[Best] = Tmp;
		}
	}
	if ( Out.Length > RECOMMEND_COUNT )
	{
		Out.Length = RECOMMEND_COUNT;
	}

	// fill up with the closest computed scores
	CurIdx = Cat.FindPresetIndex(Current);
	if ( Out.Length < RECOMMEND_COUNT && CurIdx != INDEX_NONE && Cat.GetPresetScore(CurIdx, S) && S.bValid )
	{
		CurScore = S.Score;
		Key.Length = 0;
		Defs.Length = 0;
		for ( i = 0; i < Cat.SpawnCyclePresetList.Length; i++ )
		{
			if ( i == CurIdx || !Cat.IsPresetScored(i) || !Cat.GetPresetScore(i, S) || !S.bValid || !SupportsLength(Cat, i, Len) )
			{
				continue;
			}
			if ( Out.Find(Cat.SpawnCyclePresetList[i].GetName()) != INDEX_NONE )
			{
				continue;
			}
			Defs.AddItem(Cat.SpawnCyclePresetList[i].GetName());
			Key.AddItem(Abs(S.Score - CurScore));
		}
		while ( Out.Length < RECOMMEND_COUNT && Defs.Length > 0 )
		{
			Best = 0;
			for ( k = 1; k < Defs.Length; k++ )
			{
				if ( Key[k] < Key[Best] )
				{
					Best = k;
				}
			}
			Out.AddItem(Defs[Best]);
			Defs.Remove(Best, 1);
			Key.Remove(Best, 1);
		}
	}
	JoinArray(Out, Current, ", ");
	return Current;
}

static function bool SupportsLength(CD_SpawnCycleCatalog Cat, int i, int Len)
{
	local array<string> Defs;

	switch ( Len )
	{
		case 0:  Cat.SpawnCyclePresetList[i].GetShortSpawnCycleDefs(Defs);  break;
		case 1:  Cat.SpawnCyclePresetList[i].GetNormalSpawnCycleDefs(Defs); break;
		default: Cat.SpawnCyclePresetList[i].GetLongSpawnCycleDefs(Defs);
	}
	return Defs.Length > 0;
}
