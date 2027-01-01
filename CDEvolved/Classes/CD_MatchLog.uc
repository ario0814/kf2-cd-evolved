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
//   0 "2"  1 time  2 map  3 cycle  4 W, L or A (everyone left)  5 wave  6 last wave (the boss)
//   7 length  8 difficulty  9 MM  10 WSF  11 seconds in waves
//   12 players in the server when the match ended, spectators not counted (0 when everyone left)
//   13 deaths  14 board ("" in Classic, "labs/chaos/1")  15 why it is off the ranking
//   16 challenge score (-1: none)  17 tier  18 the large zeds' HP fakes when below 6
//   19 and on: a player each, one for every Steam ID that played, the field-12 players first and then
//   those who left before the end, with what they had on leaving:
//   "Steam ID,perk,kills,deaths,damage,taken,healed,large zeds,shots,hits,headshots,name"
//
// Before 0.12.1 a line began with "1": field 12 counted every stay (a player who left and came back
// twice) and a player who had left had zeros. Line() reads such a line in the form of today.
//
// tools/rebuild-records.py makes the same lines from the JSON files.
//=============================================================================
class CD_MatchLog extends Info
	config( CDEvolvedMatches )
	DependsOn( CD_CycleScorer, CD_DetailStats );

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
const SHOWN = 8;                  // players of a match sent to the records window: what fits in one call

var config array<string> M;       // oldest first
var config bool bIndexed;         // Slots is filled in
var config array<string> Slots;   // the time of the match in slot S<i> of CD_StatsArchive, "" when free

/* The match ended. Call after CD_DetailStats closed its last wave. */
function Add( bool bVictory, string Stamp )
{
	local CD_Survival CD;
	local CD_DetailStats DS;
	local CD_CycleScorer.CycleScore Score;
	local string S, Team;
	local float Secs;
	local int i, Deaths, Here;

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
	Team = TeamText( DS, Here );
	S = "2|" $ Stamp $ "|" $ Plain( WorldInfo.GetMapName( true ) ) $ "|" $ Plain( CD.SpawnCycle ) $ "|"
		$ ( bVictory ? "W" : ( CD.bAbandoned ? "A" : "L" ) ) $ "|" $ CD.MyKFGRI.WaveNum $ "|" $ CD.MyKFGRI.WaveMax $ "|"
		$ CD.GameLength $ "|" $ int( CD.GameDifficulty ) $ "|" $ CD.NumberOfMM( CD.MaxMonstersInt, CD.PlayerCountToRec ) $ "|" $ CD.WaveSizeFakesInt $ "|"
		$ Round( Secs ) $ "|" $ Here $ "|" $ Deaths $ "|";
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
	S $= ( CD.LowHPFakes() >= 0 ? string( CD.LowHPFakes() ) : "" ) $ Team;
	M.AddItem( class'CD_RecordStore'.static.Enc( S ) );
	SaveConfig();
}

/* "|player|player...": one for every Steam ID, the stays of a player who left and came back added up.
   Here: how many were in the server at the end; they come first. */
private function string TeamText( CD_DetailStats DS, out int Here )
{
	local array<CD_DetailStats.PlayerTotals> Ts;
	local CD_DetailStats.PlayerTotals T;
	local array<string> IDs, Names;
	local array<name> Perks;
	local name Perk;
	local string S, Gone;
	local int i, k;

	Here = 0;
	for ( i = 0; i < DS.Players.Length; i++ )
	{
		T = DS.TotalsOf( i );
		Perk = DS.MainPerk( i );
		// watching, and never played: not a player of the match
		if ( !T.bHere && DS.Players[i].C != None && Perk == '' && T.Kills + T.Dealt + T.Taken + T.Healed + T.Shots == 0 )
		{
			continue;
		}
		k = DS.Players[i].SteamID != "" ? IDs.Find( DS.Players[i].SteamID ) : INDEX_NONE;
		if ( k == INDEX_NONE )
		{
			IDs.AddItem( DS.Players[i].SteamID );
			Names.AddItem( DS.Players[i].PlayerName );
			Perks.AddItem( Perk );
			Ts.AddItem( T );
			continue;
		}
		Ts[k].Kills += T.Kills;
		Ts[k].Deaths += T.Deaths;
		Ts[k].Dealt += T.Dealt;
		Ts[k].Taken += T.Taken;
		Ts[k].Healed += T.Healed;
		Ts[k].Large += T.Large;
		Ts[k].Shots += T.Shots;
		Ts[k].Hits += T.Hits;
		Ts[k].Heads += T.Heads;
		// the perk and the name of the stay at the end, or of the last one
		if ( Perk != '' && ( T.bHere || !Ts[k].bHere || Perks[k] == '' ) )
		{
			Perks[k] = Perk;
		}
		if ( T.bHere || !Ts[k].bHere )
		{
			Names[k] = DS.Players[i].PlayerName;
		}
		Ts[k].bHere = Ts[k].bHere || T.bHere;
	}
	for ( k = 0; k < IDs.Length; k++ )
	{
		T = Ts[k];
		Perk = Perks[k];
		if ( T.bHere )
		{
			Here++;
			S $= "|" $ PlayerText( IDs[k], Perk, T, Names[k] );
		}
		else
		{
			Gone $= "|" $ PlayerText( IDs[k], Perk, T, Names[k] );
		}
	}
	return S $ Gone;
}

private function string PlayerText( string ID, name Perk, CD_DetailStats.PlayerTotals T, string PlayerName )
{
	return ID $ "," $ ( Perk != '' ? Repl( string( Perk ), "KFPerk_", "" ) : "" )
		$ "," $ T.Kills $ "," $ T.Deaths $ "," $ T.Dealt $ "," $ T.Taken $ "," $ T.Healed
		$ "," $ T.Large $ "," $ T.Shots $ "," $ T.Hits $ "," $ T.Heads $ "," $ Plain( PlayerName );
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

/* A row of the records window: "index|time|map|cycle|W|wave|last wave|length|difficulty|MM|WSF|seconds|players
   at the end|deaths|why off|HP fakes|players in all" */
function string RowText( int i )
{
	local array<string> F;
	local string S;
	local int k, All;

	Fields( i, F );
	F.Length = Max( F.Length, F_TEAM );
	S = string( i );
	for ( k = F_TIME; k <= F_DEATHS; k++ )
	{
		S $= "|" $ class'CD_RecordStore'.static.Dec( F[k] );
	}
	for ( k = F_TEAM; k < F.Length; k++ )
	{
		if ( F[k] != "" )
		{
			All++;
		}
	}
	return S $ "|" $ class'CD_Leaderboard'.static.WithoutCond( F[F_OFF] ) $ "|" $ F[F_HPF] $ "|" $ All;
}

/* The players of match i, a line each: "how,perk,kills,...,headshots,name", those there at the end first.
   how: "" there at the end, "L" left before it, "?" not known (a line of before 0.12.1). With a Steam ID
   only that player. At most SHOWN, what fits in one call to the client; then a last line "#" and how
   many more there are. */
function string PlayersText( int i, optional string OnlyID )
{
	local array<string> F;
	local string S, P, How;
	local int k, n, Seen, Here, More;

	if ( i < First() || i >= M.Length )
	{
		return "";
	}
	Fields( i, F );
	F.Length = Max( F.Length, F_TEAM );
	Here = int( F[F_PLAYERS] );
	for ( k = F_TEAM; k < F.Length; k++ )
	{
		if ( F[k] == "" )
		{
			continue;
		}
		Seen++;
		if ( OnlyID != "" && Left( F[k], Len( OnlyID ) + 1 ) != ( OnlyID $ "," ) )
		{
			continue;
		}
		if ( n >= SHOWN )
		{
			More++;
			continue;
		}
		How = Seen <= Here ? "" : ( Right( F[F_PLAYERS], 1 ) == "+" ? "?" : "L" );
		P = Mid( F[k], InStr( F[k], "," ) + 1 );
		S $= ( n > 0 ? Chr( 10 ) : "" ) $ How $ "," $ class'CD_RecordStore'.static.Dec( P );
		n++;
	}
	return S $ ( More > 0 ? Chr( 10 ) $ "#" $ More : "" );
}

/* The fields of a line in the form of today, not decoded: Dec() what is shown */
function Fields( int i, out array<string> F )
{
	ParseStringIntoArray( Line( i ), F, "|", false );
}

/* Line i in the form of today. A line of before 0.12.1 has a player for every stay, zeros for the stays that
   ended before the match did, and counts the stays. Its players are put together by Steam ID; those with
   any number were there at the end, and field 12 gets a "+" when there are others, who may have been. */
function string Line( int i )
{
	local array<string> F, C, D, IDs, Rows;
	local string S, Gone, Head;
	local int k, j, n, Here;

	if ( Left( M[i], 2 ) != "1|" )
	{
		return M[i];
	}
	ParseStringIntoArray( M[i], F, "|", false );
	if ( F.Length < F_TEAM )
	{
		return M[i];
	}
	for ( k = F_TEAM; k < F.Length; k++ )
	{
		ParseStringIntoArray( F[k], C, ",", false );
		if ( C.Length < 12 )
		{
			continue;
		}
		j = C[0] != "" ? IDs.Find( C[0] ) : INDEX_NONE;
		if ( j == INDEX_NONE )
		{
			IDs.AddItem( C[0] );
			Rows.AddItem( F[k] );
			continue;
		}
		ParseStringIntoArray( Rows[j], D, ",", false );
		for ( n = 2; n <= 10; n++ )
		{
			C[n] = string( int( C[n] ) + int( D[n] ) );
		}
		if ( C[1] == "" )
		{
			C[1] = D[1];
		}
		JoinArray( C, Rows[j], ",", false );
	}
	for ( j = 0; j < Rows.Length; j++ )
	{
		ParseStringIntoArray( Rows[j], C, ",", false );
		for ( n = 2; n <= 10 && int( C[n] ) == 0; n++ ) {}
		if ( n <= 10 )
		{
			Here++;
			S $= "|" $ Rows[j];
		}
		else
		{
			Gone $= "|" $ Rows[j];
		}
	}
	F[0] = "2";
	F[F_PLAYERS] = Here $ ( Gone != "" ? "+" : "" );
	F.Length = F_TEAM;
	JoinArray( F, Head, "|", false );
	return Head $ S $ Gone;
}

defaultproperties
{
}
