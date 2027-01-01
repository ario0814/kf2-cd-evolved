//=============================================================================
// CD_RecordStore
//=============================================================================
// What this server remembers about its matches, in a file of its own
// (KFCDEvolvedRecords.ini), apart from the settings in KFCDEvolved.ini: when
// the settings file is lost or put back, the records stay.
//
//   Clears        every cleared run, for the rankings (CD_Leaderboard)
//   MapTotals, CycleTotals  per map (CD_MapStats) and per cycle (CD_CycleStats)
//   Badges        each player's badge totals (CD_Badges)
//   Progressive   the runs of the progressive mode (CD_DifficultyController)
//
// Nothing here is deleted by itself. An admin can start one kind again
// (StartAgain): that only sets a mark, "count from this moment", and TakeBack takes the
// mark away again. The list of all matches is in CD_MatchLog.
//
// The first start with this file takes over what KFCDEvolved.ini has
// (DataVer); the old lists stay there and are not read again.
//
// The text is kept in plain ASCII (Enc): a player name in another script
// would make the game write the whole file in another encoding.
//=============================================================================
class CD_RecordStore extends Info
	config( CDEvolvedRecords )
	DependsOn( CD_MapStats, CD_CycleStats, CD_Badges );

`include(CD_Log.uci)

const DATA_VER = 1;

/* "Count from here" (Kind: ranking, stats, matches). The last one of a kind is in force. */
struct ResetMark
{
	var string Kind;
	var string When;    // TimeStamp()
	var string By;      // Enc: who did it
};

var const array<string> Kinds;   // what can be started again on its own (StartAgain)

var config int DataVer;
var config array<ResetMark> Marks;
var config array<string> Clears;      // Enc: CD_Survival.CDRecord, oldest first
var config array<CD_MapStats.MapStatRec> MapTotals;
var config array<CD_MapStats.MapWipeRec> MapWipes;
var config array<CD_CycleStats.CycleStatRec> CycleTotals;
var config array<CD_CycleStats.WaveWipeRec> CycleWipes;
// the totals set aside by a reset; Gen: which reset (1 is the first)
var config array<CD_MapStats.MapStatRec> OldMaps;
var config array<CD_MapStats.MapWipeRec> OldMapWipes;
var config array<CD_CycleStats.CycleStatRec> OldCycles;
var config array<CD_CycleStats.WaveWipeRec> OldCycleWipes;
var config array<CD_Badges.BadgeRecord> Badges;   // Name is Enc
var config array<string> Progressive;             // Enc

var int Cuts;                  // times old clears were dropped: their numbers in Clears have changed
var array<string> ToImport;    // the old file's clears, taken over a few at a time

function PostBeginPlay()
{
	super.PostBeginPlay();
	if ( DataVer < DATA_VER )
	{
		TakeOver();
	}
}

/* The first start: what the settings file kept until now. The engine stops a script that loops too
   long, so the clears follow a few at a time; the file is written once, with everything in it. */
function TakeOver()
{
	local int i;

	MapTotals = class'CD_MapStats'.default.Stats;
	MapWipes = class'CD_MapStats'.default.Wipes;
	CycleTotals = class'CD_CycleStats'.default.Stats;
	CycleWipes = class'CD_CycleStats'.default.WaveWipes;
	Badges = class'CD_Badges'.default.BadgeTotals;
	for ( i = 0; i < Badges.Length; i++ )
	{
		Badges[i].Name = Enc( Badges[i].Name );
	}
	Progressive.Length = 0;
	for ( i = 0; i < class'CD_DifficultyController'.default.ProgressiveRecords.Length; i++ )
	{
		Progressive.AddItem( Enc( class'CD_DifficultyController'.default.ProgressiveRecords[i] ) );
	}
	Clears.Length = 0;
	ToImport = class'CD_Recorder'.default.CDRecords;
	TakeOverSome();
	if ( DataVer < DATA_VER )
	{
		SetTimer( 0.05, true, nameof(TakeOverSome) );
	}
}

function TakeOverSome()
{
	local int n;

	for ( n = 0; n < 40 && ToImport.Length > 0; n++ )
	{
		Clears.AddItem( Enc( ToImport[0] ) );
		ToImport.Remove( 0, 1 );
	}
	if ( ToImport.Length == 0 )
	{
		ClearTimer( nameof(TakeOverSome) );
		DataVer = DATA_VER;
		SaveConfig();
		`log( "Records: taken over from KFCDEvolved.ini: " $ Clears.Length $ " clears, " $ MapTotals.Length $ " maps, "
			$ CycleTotals.Length $ " cycles, " $ Badges.Length $ " players' badges", , 'CD' );
	}
}

/* Everything has been taken over (saving earlier would lose the rest) */
function Save()
{
	while ( DataVer < DATA_VER )
	{
		TakeOverSome();
	}
	SaveConfig();
}

/* ---------------------------------------------------------------- clears */

/* A new clear; Limit > 0: only the newest are kept (CD_Recorder.MaxStrage, the owner's own choice) */
function AddClear( string Record, int Limit )
{
	while ( DataVer < DATA_VER )
	{
		TakeOverSome();
	}
	Clears.AddItem( Enc( Record ) );
	if ( Limit > 0 && Clears.Length > Limit )
	{
		Clears.Remove( 0, Clears.Length - Limit );
		Cuts++;
	}
	SaveConfig();
}

function string ClearText( int i )
{
	return ( i >= 0 && i < Clears.Length ) ? Dec( Clears[i] ) : "";
}

/* ---------------------------------------------------------------- resets */

static function bool IsKind( string Kind )
{
	return default.Kinds.Find( Kind ) != INDEX_NONE;
}

private function int LastMark( string Kind )
{
	local int i;

	for ( i = Marks.Length - 1; i >= 0; i-- )
	{
		if ( Marks[i].Kind == Kind )
		{
			return i;
		}
	}
	return INDEX_NONE;
}

private function int CountMarks( string Kind )
{
	local int i, n;

	for ( i = 0; i < Marks.Length; i++ )
	{
		if ( Marks[i].Kind == Kind )
		{
			n++;
		}
	}
	return n;
}

/* Only what is newer than this counts, "" when everything does */
function string CountsFrom( string Kind )
{
	local int i;

	i = LastMark( Kind );
	return i != INDEX_NONE ? Marks[i].When : "";
}

function string ResetBy( string Kind )
{
	local int i;

	i = LastMark( Kind );
	return i != INDEX_NONE ? Dec( Marks[i].By ) : "";
}

/* Start this kind again from now. Nothing is deleted. */
function bool StartAgain( string Kind, string By )
{
	local ResetMark M;
	local int i, Gen;

	if ( !IsKind( Kind ) )
	{
		return false;
	}
	while ( DataVer < DATA_VER )
	{
		TakeOverSome();
	}
	M.Kind = Kind;
	M.When = TimeStamp();
	M.By = Enc( By );
	Marks.AddItem( M );
	if ( Kind == "stats" )
	{
		// totals have no dates: they are set aside, to be added back by an undo
		Gen = CountMarks( Kind );
		for ( i = 0; i < MapTotals.Length; i++ )
		{
			MapTotals[i].Gen = Gen;
			OldMaps.AddItem( MapTotals[i] );
		}
		for ( i = 0; i < MapWipes.Length; i++ )
		{
			MapWipes[i].Gen = Gen;
			OldMapWipes.AddItem( MapWipes[i] );
		}
		for ( i = 0; i < CycleTotals.Length; i++ )
		{
			CycleTotals[i].Gen = Gen;
			OldCycles.AddItem( CycleTotals[i] );
		}
		for ( i = 0; i < CycleWipes.Length; i++ )
		{
			CycleWipes[i].Gen = Gen;
			OldCycleWipes.AddItem( CycleWipes[i] );
		}
		MapTotals.Length = 0;
		MapWipes.Length = 0;
		CycleTotals.Length = 0;
		CycleWipes.Length = 0;
	}
	SaveConfig();
	`log( "Records: " $ Kind $ " counted from " $ M.When, , 'CD' );
	return true;
}

/* Take the last reset of this kind back: what it hid counts again, with what came since */
function bool TakeBack( string Kind )
{
	local int i, k, Gen;

	i = LastMark( Kind );
	if ( i == INDEX_NONE )
	{
		return false;
	}
	if ( Kind == "stats" )
	{
		Gen = CountMarks( Kind );
		for ( k = OldMaps.Length - 1; k >= 0; k-- )
		{
			if ( OldMaps[k].Gen == Gen )
			{
				MergeMap( OldMaps[k] );
				OldMaps.Remove( k, 1 );
			}
		}
		for ( k = OldMapWipes.Length - 1; k >= 0; k-- )
		{
			if ( OldMapWipes[k].Gen == Gen )
			{
				AddMapWipes( OldMapWipes[k].Map, OldMapWipes[k].Len, OldMapWipes[k].Wave, OldMapWipes[k].Wipes );
				OldMapWipes.Remove( k, 1 );
			}
		}
		for ( k = OldCycles.Length - 1; k >= 0; k-- )
		{
			if ( OldCycles[k].Gen == Gen )
			{
				MergeCycle( OldCycles[k] );
				OldCycles.Remove( k, 1 );
			}
		}
		for ( k = OldCycleWipes.Length - 1; k >= 0; k-- )
		{
			if ( OldCycleWipes[k].Gen == Gen )
			{
				AddCycleWipes( OldCycleWipes[k].Cycle, OldCycleWipes[k].Len, OldCycleWipes[k].Wave, OldCycleWipes[k].Wipes );
				OldCycleWipes.Remove( k, 1 );
			}
		}
	}
	`log( "Records: the reset of " $ Kind $ " at " $ Marks[i].When $ " was taken back", , 'CD' );
	Marks.Remove( i, 1 );
	SaveConfig();
	return true;
}

private function MergeMap( CD_MapStats.MapStatRec R )
{
	local int i;

	R.Gen = 0;
	for ( i = 0; i < MapTotals.Length; i++ )
	{
		if ( MapTotals[i].Len == R.Len && MapTotals[i].Map ~= R.Map )
		{
			MapTotals[i].Matches += R.Matches;
			MapTotals[i].Wins += R.Wins;
			MapTotals[i].WaveSum += R.WaveSum;
			MapTotals[i].Deaths += R.Deaths;
			if ( MapTotals[i].Last < R.Last )
			{
				MapTotals[i].Last = R.Last;
			}
			return;
		}
	}
	MapTotals.AddItem( R );
}

private function MergeCycle( CD_CycleStats.CycleStatRec R )
{
	local int i;

	R.Gen = 0;
	for ( i = 0; i < CycleTotals.Length; i++ )
	{
		if ( CycleTotals[i].Len == R.Len && CycleTotals[i].Cycle ~= R.Cycle )
		{
			CycleTotals[i].Matches += R.Matches;
			CycleTotals[i].Wins += R.Wins;
			CycleTotals[i].Deaths += R.Deaths;
			CycleTotals[i].PlayerMatches += R.PlayerMatches;
			CycleTotals[i].RatingSum += R.RatingSum;
			CycleTotals[i].RatingCount += R.RatingCount;
			return;
		}
	}
	CycleTotals.AddItem( R );
}

/* ---------------------------------------------------------------- wipes */

function AddMapWipes( string Map, int Length, int Wave, int Count )
{
	local CD_MapStats.MapWipeRec R;
	local int i;

	for ( i = 0; i < MapWipes.Length; i++ )
	{
		if ( MapWipes[i].Wave == Wave && MapWipes[i].Len == Length && MapWipes[i].Map ~= Map )
		{
			MapWipes[i].Wipes += Count;
			return;
		}
	}
	R.Map = Map;
	R.Len = Length;
	R.Wave = Wave;
	R.Wipes = Count;
	MapWipes.AddItem( R );
}

function AddCycleWipes( string Cycle, int Length, int Wave, int Count )
{
	local CD_CycleStats.WaveWipeRec R;
	local int i;

	for ( i = 0; i < CycleWipes.Length; i++ )
	{
		if ( CycleWipes[i].Wave == Wave && CycleWipes[i].Len == Length && CycleWipes[i].Cycle ~= Cycle )
		{
			CycleWipes[i].Wipes += Count;
			return;
		}
	}
	R.Cycle = Cycle;
	R.Len = Length;
	R.Wave = Wave;
	R.Wipes = Count;
	CycleWipes.AddItem( R );
}

/* ---------------------------------------------------------------- text */

/* ASCII only, and nothing an ini line cannot hold: %uXXXX for other characters, %25 %22 %5C for % " \ */
static function string Enc( string S )
{
	local string R;
	local int i, n, Pos;

	S = Repl( S, "%", "%25" );
	Pos = 0;
	for ( i = 0; i < Len( S ); i++ )
	{
		n = Asc( Mid( S, i, 1 ) );
		if ( n > 126 || n < 32 )
		{
			R $= Mid( S, Pos, i - Pos ) $ "%u" $ class'CD_StatsWeb'.static.HexDigits( n, 4 );
			Pos = i + 1;
		}
	}
	if ( Pos > 0 )
	{
		S = R $ Mid( S, Pos );
	}
	return Repl( Repl( S, "\"", "%22" ), "\\", "%5C" );
}

static function string Dec( string S )
{
	if ( InStr( S, "%" ) == INDEX_NONE )
	{
		return S;
	}
	S = class'CD_StatsWeb'.static.Decode( S );
	return Repl( Repl( Repl( S, "%22", "\"" ), "%5C", "\\" ), "%25", "%" );
}

defaultproperties
{
	Kinds=("ranking","stats","matches")
}
