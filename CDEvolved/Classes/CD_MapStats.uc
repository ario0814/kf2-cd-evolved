//=============================================================================
// CD_MapStats (ROADMAP #43)
//=============================================================================
// How each map went on this server, by game length: matches, wins, the wave
// reached, team deaths, the day it was last played, and the team wipes per
// wave. Kept in KFCDEvolvedRecords.ini (CD_RecordStore) and shown on the
// map vote tab of the results screen when a player picks a map there
// (xVotingReplication.ServerRequestMapInfo).
//
// Only matches played after this was added are counted; the vote list's own
// play count (xVotingHandler NumPlays) covers the older ones.
//
// Stats and Wipes here are the lists of the older versions, in
// KFCDEvolved.ini: CD_RecordStore takes them over once, and nothing else uses them.
//=============================================================================

class CD_MapStats extends Info
	config( CDEvolved );

struct MapStatRec
{
	var string Map;
	var int Len;          // 0 short, 1 normal, 2 long
	var int Matches;
	var int Wins;
	var int WaveSum;      // waves reached, all matches (a win counts the last wave)
	var int Deaths;       // team deaths, all matches
	var string Last;      // the day it was last played, yyyy/mm/dd
	var int Gen;          // CD_RecordStore: 0, or the reset that set it aside
};
var config array<MapStatRec> Stats;

struct MapWipeRec
{
	var string Map;
	var int Len;
	var int Wave;
	var int Wipes;
	var int Gen;
};
var config array<MapWipeRec> Wipes;

var CD_RecordStore Store;

const FEW_MATCHES = 3;    // fewer matches than this: no difficulty label

function PostBeginPlay()
{
	super.PostBeginPlay();
	Store = CD_Survival(Owner).RecordStore;
}

function int Find(string Map, int Len, optional bool bCreate)
{
	local int i;
	local MapStatRec R;

	for ( i = 0; i < Store.MapTotals.Length; i++ )
	{
		if ( Store.MapTotals[i].Len == Len && Store.MapTotals[i].Map ~= Map )
		{
			return i;
		}
	}
	if ( !bCreate || Map == "" )
	{
		return INDEX_NONE;
	}
	R.Map = Map;
	R.Len = Len;
	Store.MapTotals.AddItem(R);
	return Store.MapTotals.Length - 1;
}

/* The match ended (CD_Survival.RecordCycleStats) */
function RecordMatch(string Map, int Len, bool bVictory, int WaveReached, int Deaths)
{
	local int i;

	if ( Map == "" )
	{
		return;
	}
	i = Find(Map, Len, true);
	Store.MapTotals[i].Matches += 1;
	if ( bVictory )
	{
		Store.MapTotals[i].Wins += 1;
	}
	Store.MapTotals[i].WaveSum += Max(WaveReached, 0);
	Store.MapTotals[i].Deaths += Max(Deaths, 0);
	Store.MapTotals[i].Last = Left(TimeStamp(), 10);
	Store.Save();
}

function RecordWipe(string Map, int Len, int Wave)
{
	if ( Map == "" || Wave <= 0 )
	{
		return;
	}
	Store.AddMapWipes(Map, Len, Wave, 1);
	Store.Save();
}

/* The wave wiped on most on this map and length (the later one on a tie), 0 when none */
function int WeakWave(string Map, int Len, out int Count)
{
	local int i, Best;

	Count = 0;
	for ( i = 0; i < Store.MapWipes.Length; i++ )
	{
		if ( Store.MapWipes[i].Map ~= Map && Store.MapWipes[i].Len == Len
			&& (Store.MapWipes[i].Wipes > Count || (Store.MapWipes[i].Wipes == Count && Store.MapWipes[i].Wave > Best)) )
		{
			Best = Store.MapWipes[i].Wave;
			Count = Store.MapWipes[i].Wipes;
		}
	}
	return Best;
}

/*
 * What the vote screen shows for a map, as "matches|wins|avg wave x10|avg deaths x10|last|weak wave|its wipes|level",
 * level 0 too few matches, 1 easy, 2 normal, 3 hard (by the win rate). Empty when it was never played here.
 */
function string Info(string Map, int Len)
{
	local int i, Weak, WeakWipes, Level;
	local float WinRate;

	i = Find(Map, Len);
	if ( i == INDEX_NONE || Store.MapTotals[i].Matches <= 0 )
	{
		return "";
	}
	Weak = WeakWave(Map, Len, WeakWipes);
	if ( Store.MapTotals[i].Matches >= FEW_MATCHES )
	{
		WinRate = float(Store.MapTotals[i].Wins) / float(Store.MapTotals[i].Matches);
		Level = WinRate >= 0.6f ? 1 : (WinRate >= 0.3f ? 2 : 3);
	}
	return Store.MapTotals[i].Matches $ "|" $ Store.MapTotals[i].Wins $ "|"
		$ Round(10.f * Store.MapTotals[i].WaveSum / Store.MapTotals[i].Matches) $ "|" $ Round(10.f * Store.MapTotals[i].Deaths / Store.MapTotals[i].Matches) $ "|"
		$ Store.MapTotals[i].Last $ "|" $ Weak $ "|" $ WeakWipes $ "|" $ Level;
}
