//=============================================================================
// CD_CycleStats (ROADMAP #25, measured score)
//=============================================================================
// How each spawn cycle actually went on this server: matches played, won,
// team deaths, and the players' 1-5 ratings (!cdrate).  Kept in
// KFCDEvolved.ini ([CDEvolved.CD_CycleStats]) and shown with the computed
// score in the WebAdmin cycles page; also picks the recommended cycles.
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
};

var config array<CycleStatRec> Stats;

/* Team wipes per cycle, length and wave, for practice mode's weak wave (#29) */
struct WaveWipeRec
{
	var string Cycle;
	var int Len;
	var int Wave;
	var int Wipes;
};
var config array<WaveWipeRec> WaveWipes;

// Rated this match (Steam IDs), so each player rates a match once
var array<string> RatedBy;
var string RatedCycle;
var int RatedLen;

const MIN_RATINGS = 2;   // a rating counts for the recommendation from this many
const RECOMMEND_COUNT = 3;

var CD_SpawnCycleCatalog Catalog;
var int NextToScore;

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

	for ( i = 0; i < Stats.Length; i++ )
	{
		if ( Stats[i].Len == Len && Stats[i].Cycle ~= Cycle )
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
	Stats.AddItem(R);
	return Stats.Length - 1;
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
	Stats[i].Matches += 1;
	if ( bVictory )
	{
		Stats[i].Wins += 1;
	}
	Stats[i].Deaths += Deaths;
	Stats[i].PlayerMatches += Players;
	RatedBy.Length = 0;
	RatedCycle = Cycle;
	RatedLen = Len;
	SaveConfig();
}

function RecordWipe(string Cycle, int Len, int Wave)
{
	local int i;
	local WaveWipeRec R;

	if ( Cycle == "" || Wave <= 0 )
	{
		return;
	}
	for ( i = 0; i < WaveWipes.Length; i++ )
	{
		if ( WaveWipes[i].Cycle ~= Cycle && WaveWipes[i].Len == Len && WaveWipes[i].Wave == Wave )
		{
			WaveWipes[i].Wipes++;
			SaveConfig();
			return;
		}
	}
	R.Cycle = Cycle;
	R.Len = Len;
	R.Wave = Wave;
	R.Wipes = 1;
	WaveWipes.AddItem(R);
	SaveConfig();
}

/* The wave the team was wiped on most with this cycle and length (the later one on a tie), 0 when none */
function int WeakWave(string Cycle, int Len, out int Wipes)
{
	local int i, Best;

	Wipes = 0;
	for ( i = 0; i < WaveWipes.Length; i++ )
	{
		if ( WaveWipes[i].Cycle ~= Cycle && WaveWipes[i].Len == Len
			&& (WaveWipes[i].Wipes > Wipes || (WaveWipes[i].Wipes == Wipes && WaveWipes[i].Wave > Best)) )
		{
			Best = WaveWipes[i].Wave;
			Wipes = WaveWipes[i].Wipes;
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
	Stats[i].RatingSum += Stars;
	Stats[i].RatingCount += 1;
	SaveConfig();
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

	for ( i = 0; i < Stats.Length; i++ )
	{
		if ( Stats[i].Len != Len || Stats[i].Cycle ~= Current || Cat.FindPresetIndex(Stats[i].Cycle) == INDEX_NONE )
		{
			continue;
		}
		v = -1.f;
		if ( Stats[i].RatingCount >= MIN_RATINGS )
		{
			v = 100.f + AvgRating(Stats[i]) * 10.f;
		}
		else if ( Stats[i].Wins > 0 )
		{
			v = Stats[i].Wins + WinRate(Stats[i]);
		}
		if ( v > 0.f )
		{
			Out.AddItem(Stats[i].Cycle);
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
