//=============================================================================
// CD_MapStats (ROADMAP #43)
//=============================================================================
// How each map went on this server, by game length: matches, wins, the wave
// reached, team deaths, the day it was last played, and the team wipes per
// wave. Kept in KFCDEvolved.ini ([CDEvolved.CD_MapStats]) and shown on the
// map vote tab of the results screen when a player picks a map there
// (xVotingReplication.ServerRequestMapInfo).
//
// Only matches played after this was added are counted; the vote list's own
// play count (xVotingHandler NumPlays) covers the older ones.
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
};
var config array<MapStatRec> Stats;

struct MapWipeRec
{
	var string Map;
	var int Len;
	var int Wave;
	var int Wipes;
};
var config array<MapWipeRec> Wipes;

const FEW_MATCHES = 3;    // fewer matches than this: no difficulty label

function int Find(string Map, int Len, optional bool bCreate)
{
	local int i;
	local MapStatRec R;

	for ( i = 0; i < Stats.Length; i++ )
	{
		if ( Stats[i].Len == Len && Stats[i].Map ~= Map )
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
	Stats.AddItem(R);
	return Stats.Length - 1;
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
	Stats[i].Matches += 1;
	if ( bVictory )
	{
		Stats[i].Wins += 1;
	}
	Stats[i].WaveSum += Max(WaveReached, 0);
	Stats[i].Deaths += Max(Deaths, 0);
	Stats[i].Last = Left(TimeStamp(), 10);
	SaveConfig();
}

function RecordWipe(string Map, int Len, int Wave)
{
	local int i;
	local MapWipeRec R;

	if ( Map == "" || Wave <= 0 )
	{
		return;
	}
	for ( i = 0; i < Wipes.Length; i++ )
	{
		if ( Wipes[i].Map ~= Map && Wipes[i].Len == Len && Wipes[i].Wave == Wave )
		{
			Wipes[i].Wipes++;
			SaveConfig();
			return;
		}
	}
	R.Map = Map;
	R.Len = Len;
	R.Wave = Wave;
	R.Wipes = 1;
	Wipes.AddItem(R);
	SaveConfig();
}

/* The wave wiped on most on this map and length (the later one on a tie), 0 when none */
function int WeakWave(string Map, int Len, out int Count)
{
	local int i, Best;

	Count = 0;
	for ( i = 0; i < Wipes.Length; i++ )
	{
		if ( Wipes[i].Map ~= Map && Wipes[i].Len == Len
			&& (Wipes[i].Wipes > Count || (Wipes[i].Wipes == Count && Wipes[i].Wave > Best)) )
		{
			Best = Wipes[i].Wave;
			Count = Wipes[i].Wipes;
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
	if ( i == INDEX_NONE || Stats[i].Matches <= 0 )
	{
		return "";
	}
	Weak = WeakWave(Map, Len, WeakWipes);
	if ( Stats[i].Matches >= FEW_MATCHES )
	{
		WinRate = float(Stats[i].Wins) / float(Stats[i].Matches);
		Level = WinRate >= 0.6f ? 1 : (WinRate >= 0.3f ? 2 : 3);
	}
	return Stats[i].Matches $ "|" $ Stats[i].Wins $ "|"
		$ Round(10.f * Stats[i].WaveSum / Stats[i].Matches) $ "|" $ Round(10.f * Stats[i].Deaths / Stats[i].Matches) $ "|"
		$ Stats[i].Last $ "|" $ Weak $ "|" $ WeakWipes $ "|" $ Level;
}
