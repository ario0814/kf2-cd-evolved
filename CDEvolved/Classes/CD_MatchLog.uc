//=============================================================================
// CD_MatchLog
//=============================================================================
// One line for every match played to its end on this server, won, lost or
// left by everyone, kept for good in KFCDEvolvedMatches.ini. The stats pages,
// the records window (xUI_RecordsMenu) and the WebAdmin list the matches from
// here; the timelines and maps of the newest ones are in CD_StatsArchive, and
// everything of every match in the JSON files of KFGame/Stats.
//
// A line, Enc'ed (CD_RecordStore), its fields split by "|":
//   0 "1"  1 time  2 map  3 cycle  4 W, L or A (everyone left)  5 wave  6 last wave (the boss)
//   7 length  8 difficulty  9 MM  10 WSF  11 seconds in waves  12 players  13 deaths
//   14 board ("" in Classic, "labs/chaos/1")  15 why it is off the ranking  16 challenge score (-1: none)
//   17 tier  18 the large zeds' HP fakes when below 6  19 and on: a player each,
//   "Steam ID,perk,kills,deaths,damage,taken,healed,large zeds,shots,hits,headshots,name"
//
// tools/rebuild-records.py makes the same lines from the JSON files.
//=============================================================================
class CD_MatchLog extends Info
	config( CDEvolvedMatches )
	DependsOn( CD_CycleScorer );

const F_TIME = 1;
const F_MAP = 2;
const F_CYCLE = 3;
const F_RESULT = 4;
const F_WAVE = 5;
const F_WAVEMAX = 6;
const F_LENGTH = 7;
const F_DIFF = 8;
const F_MM = 9;
const F_WSF = 10;
const F_SECS = 11;
const F_PLAYERS = 12;
const F_DEATHS = 13;
const F_BOARD = 14;
const F_OFF = 15;
const F_SCORE = 16;
const F_TIER = 17;
const F_HPF = 18;
const F_TEAM = 19;

var config array<string> M;       // oldest first
var config bool bIndexed;         // Slots is filled in
var config array<string> Slots;   // the time of the match in slot S<i> of CD_StatsArchive, "" when free

/* The match ended. Call after CD_DetailStats closed its last wave. */
function Add( bool bVictory, string Stamp )
{
	local CD_Survival CD;
	local CD_DetailStats DS;
	local CD_CycleScorer.CycleScore Score;
	local string S;
	local float Secs;
	local int i, Deaths;

	CD = CD_Survival( Owner );
	DS = CD != None ? CD.DetailStats : None;
	if ( CD != None && CD.bIsUTM )
	{
		SaveConfig(); // the slots: a test session's match can have details, but no line
		return;
	}
	if ( DS == None || ( DS.Players.Length == 0 && DS.TeamWaves.Length == 0 ) )
	{
		return;
	}
	for ( i = 0; i < DS.TeamWaves.Length; i++ )
	{
		Secs += DS.TeamWaves[i].Duration;
		Deaths += DS.TeamWaves[i].Deaths;
	}
	S = "1|" $ Stamp $ "|" $ Plain( WorldInfo.GetMapName( true ) ) $ "|" $ Plain( CD.SpawnCycle ) $ "|"
		$ ( bVictory ? "W" : ( CD.bAbandoned ? "A" : "L" ) ) $ "|" $ CD.MyKFGRI.WaveNum $ "|" $ CD.MyKFGRI.WaveMax $ "|"
		$ CD.GameLength $ "|" $ int( CD.GameDifficulty ) $ "|" $ CD.NumberOfMM( CD.MaxMonstersInt, CD.PlayerCountToRec ) $ "|" $ CD.WaveSizeFakesInt $ "|"
		$ Round( Secs ) $ "|" $ DS.Players.Length $ "|" $ Deaths $ "|";
	if ( CD.Leaderboard != None )
	{
		S $= CD.Leaderboard.CurrentBoard() $ "|" $ CD.Leaderboard.OffReasons( CD.Leaderboard.CountRetries() ) $ "|";
		if ( CD.Leaderboard.MatchScore( Score ) )
		{
			S $= class'CD_CycleScorer'.static.FormatScore( Score.Score ) $ "|" $ Score.Tier $ "|";
		}
		else
		{
			S $= "-1||";
		}
	}
	else
	{
		S $= "||-1||";
	}
	S $= CD.LowHPFakes() >= 0 ? string( CD.LowHPFakes() ) : "";
	for ( i = 0; i < DS.Players.Length; i++ )
	{
		S $= "|" $ PlayerText( DS, i );
	}
	M.AddItem( class'CD_RecordStore'.static.Enc( S ) );
	SaveConfig();
}

private function string PlayerText( CD_DetailStats DS, int i )
{
	local KFPlayerController KFPC;
	local string S;
	local name Perk;

	Perk = DS.MainPerk( i );
	S = DS.Players[i].SteamID $ "," $ ( Perk != '' ? Repl( string( Perk ), "KFPerk_", "" ) : "" );
	KFPC = KFPlayerController( DS.Players[i].C );
	if ( KFPC != None && KFPC.MatchStats != None && KFPC.PlayerReplicationInfo != None )
	{
		S $= "," $ KFPC.PlayerReplicationInfo.Kills $ "," $ KFPC.PlayerReplicationInfo.Deaths
			$ "," $ ( KFPC.MatchStats.TotalDamageDealt + KFPC.MatchStats.GetDamageDealtInWave() )
			$ "," $ ( KFPC.MatchStats.TotalDamageTaken + KFPC.MatchStats.GetDamageTakenInWave() )
			$ "," $ ( KFPC.MatchStats.TotalAmountHealGiven + KFPC.MatchStats.GetHealGivenInWave() )
			$ "," $ KFPC.MatchStats.TotalLargeZedKills $ "," $ KFPC.ShotsFired $ "," $ KFPC.ShotsHit $ "," $ KFPC.ShotsHitHeadshot;
	}
	else
	{
		S $= ",0,0,0,0,0,0,0,0,0"; // left before the end
	}
	return S $ "," $ Plain( DS.Players[i].PlayerName );
}

static function string Plain( string S )
{
	return Repl( S, "|", "/" );
}

/* ---------------------------------------------------------------- reading */

/* The first line that counts (CD_RecordStore "matches"); the lines are in the order of time */
function int First()
{
	local string From;
	local int i;

	From = CD_Survival( Owner ).RecordStore != None ? CD_Survival( Owner ).RecordStore.CountsFrom( "matches" ) : "";
	if ( From == "" )
	{
		return 0;
	}
	for ( i = M.Length; i > 0 && TimeOf( i - 1 ) >= From; i-- ) {}
	return i;
}

/* "1|2026/12/16 - 00:50:35|..." */
function string TimeOf( int i )
{
	return Mid( M[i], 2, 21 );
}

/* How many lines count, all or those with this Steam ID */
function int Count( optional string SteamID )
{
	local int i, n;

	if ( SteamID == "" )
	{
		return M.Length - First();
	}
	for ( i = First(); i < M.Length; i++ )
	{
		if ( InStr( M[i], "|" $ SteamID $ "," ) != INDEX_NONE )
		{
			n++;
		}
	}
	return n;
}

/* The rows (indices of M) From .. From + Num - 1, newest first, all or those with this Steam ID */
function Page( int From, int Num, string SteamID, out array<int> Rows )
{
	local int i, Low;

	Rows.Length = 0;
	Low = First();
	for ( i = M.Length - 1; i >= Low && Rows.Length < Num; i-- )
	{
		if ( SteamID != "" && InStr( M[i], "|" $ SteamID $ "," ) == INDEX_NONE )
		{
			continue;
		}
		if ( From > 0 )
		{
			From--;
			continue;
		}
		Rows.AddItem( i );
	}
}

/* A row of the records window: "index|time|map|cycle|W|wave|last wave|length|difficulty|MM|WSF|seconds|players|deaths|why off|HP fakes" */
function string RowText( int i )
{
	local array<string> F;
	local string S;
	local int k;

	Fields( i, F );
	F.Length = Max( F.Length, F_TEAM );
	S = string( i );
	for ( k = F_TIME; k <= F_DEATHS; k++ )
	{
		S $= "|" $ class'CD_RecordStore'.static.Dec( F[k] );
	}
	return S $ "|" $ class'CD_Leaderboard'.static.WithoutCond( F[F_OFF] ) $ "|" $ F[F_HPF];
}

/* The players of match i, a line each: "perk,kills,...,headshots,name"; with a Steam ID only that player.
   At most what fits in one call to the client. */
function string PlayersText( int i, optional string OnlyID )
{
	local array<string> F;
	local string S, P;
	local int k, n;

	if ( i < First() || i >= M.Length )
	{
		return "";
	}
	Fields( i, F );
	for ( k = F_TEAM; k < F.Length && n < 8; k++ )
	{
		if ( F[k] == "" || ( OnlyID != "" && Left( F[k], Len( OnlyID ) + 1 ) != ( OnlyID $ "," ) ) )
		{
			continue;
		}
		P = Mid( F[k], InStr( F[k], "," ) + 1 );
		S $= ( n > 0 ? Chr( 10 ) : "" ) $ class'CD_RecordStore'.static.Dec( P );
		n++;
	}
	return S;
}

/* The fields of a line, not decoded: Dec() what is shown */
function Fields( int i, out array<string> F )
{
	ParseStringIntoArray( M[i], F, "|", false );
}

defaultproperties
{
}
