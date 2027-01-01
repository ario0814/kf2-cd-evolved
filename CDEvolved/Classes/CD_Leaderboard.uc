//=============================================================================
// CD_Leaderboard
//=============================================================================
// Leaderboard (ROADMAP #13), built from the cleared runs the server keeps
// (CD_RecordStore.Clears).  CD_Survival.CDRecord adds a field to each new
// record (BuildMeta): difficulty, length, WSF, cohort size, players, wave
// time (seconds in waves, trader time left out), wave retries, deaths, and
// the run's challenge score: the cycle scorer run at the difficulty, length,
// MM, WSF and cohort size the run was played at.
//
// Two rankings, of runs without a wave retry (#1) only:
//   hardest clears          by challenge score, highest first
//   fastest, same settings  same cycle, MM, WSF, difficulty and length,
//                           by wave time, shortest first
// Runs with a retry are kept and listed, but not ranked. Every setting counts:
// how hard a run was shows in its score, and its MM is shown everywhere.
//
// !cdlb (and the Actions page) shows both for the current settings; the
// WebAdmin has a page with filters (xVoteWebApp.handleLeaderboard).  A new
// clear is announced in chat with its ranks and, if the server owner sets
// DiscordWebhookURL in KFCDEvolved.ini, posted to that Discord channel.
// Nothing is sent anywhere by default.
//=============================================================================

class CD_Leaderboard extends Info
	config( CDEvolved )
	DependsOn( CD_CycleScorer );

`include(CD_BuildInfo.uci)
`include(CD_Log.uci)

// Discord webhook (https://discord.com/api/webhooks/...).  Empty: no notice.
var config string DiscordWebhookURL;
// Post only runs that are ranked (no wave retry)
var config bool bDiscordRankedOnly;
var config int IniVer;

struct LBEntry
{
	var int Rec;             // index in CD_RecordStore.Clears
	var string When;
	var string Map;
	var string Cycle;
	var int MM;
	var int WSF;
	var int Diff;            // 0 Normal .. 3 Hell on Earth, -1 unknown (old record)
	var int Len;             // 0 Short, 1 Medium, 2 Long
	var int CS;
	var int Players;
	var int Retries;         // -1 unknown
	var int Deaths;          // -1 unknown
	var float WaveTime;      // seconds, -1 unknown
	var float Score;         // challenge score, -1 unknown
	var string Tier;
	var string Team;         // "Name (Perk), ..."
	var int Weekly;          // the week number of a Weekly CD run (#12), 0 otherwise
	var string Dyn;          // dynamic difficulty (#39): adaptive, progressive, or "generated"; empty for classic runs
	var int Rule;            // ranking rule (#60): 0 for older records, RANK_RULE from v1.0.0
	var string Off;          // rule 2: why the run is off the official ranking (retry,cheat,practice,setting,mode...), empty if not
	var string Opts;         // the record's option string (CD_Survival.SearchUniqueSettings)
	var int HPF;             // the lowest HP fakes of the large zeds when below the usual 6 (easier), -1 otherwise
	var string MMBy;         // the MaxMonsters setting when it is a table or a formula (MM is what it gave), empty for a number
	var string Extra;        // rule 2: other settings that change the challenge and are not at their default (CompetitiveExtras)
	var string Board;        // #61: "" for Classic; "labs/<template>/<ruleset>" (or training/...) for the other families
};

const META = "#cde2";
// the ranking rule written in new records (#60, docs/ARCHITECTURE.md 7). Older records keep the old rule.
const RANK_RULE = 2;
const LIST_SIZE = 5;
const USUAL_HPF = 6;

// The records read so far, all of them, in their order. Reading one takes many steps and the engine
// stops a script that loops too long, so they are read a few at a time after the map starts.
var array<LBEntry> Cache;
var int CacheRead;       // records of CD_RecordStore.Clears looked at
var int CacheCuts;       // CD_RecordStore.Cuts when they were read: another number now means their order changed, read again

function PostBeginPlay()
{
	SetTimer( 2.f, false, 'PublishWeekly' );
	SetTimer( 0.05, true, nameof(ReadSome) );
	super.PostBeginPlay();
	if ( IniVer < 1 )
	{
		IniVer = 1;
		bDiscordRankedOnly = false;
		SaveConfig();
	}
}

final function CD_Survival Game()
{
	return CD_Survival(Owner);
}

/* --------------------------------------------------------------- records */

/* The challenge score and Tier of this match: its cycle at the difficulty, length, WSF, MM and CS it is played with */
function bool MatchScore( out CD_CycleScorer.CycleScore S )
{
	local CD_Survival G;
	local CD_CycleScorer.ScoreCondition Cond;
	local int Idx;

	G = Game();
	if ( G.SpawnCycleCatalog == None )
	{
		return false;
	}
	Idx = G.SpawnCycleCatalog.FindPresetIndex( G.RecordCycle() );
	if ( Idx == INDEX_NONE )
	{
		return false;
	}
	Cond.GameLength = G.GameLength;
	Cond.Difficulty = int( G.GameDifficulty );
	Cond.WSF = G.WaveSizeFakesInt;
	Cond.MM = G.MaxMonstersInt;
	Cond.CS = G.CohortSizeInt;
	return G.SpawnCycleCatalog.ScorePreset( Idx, Cond, S );
}

/* The "challenge" object of the match JSON (#75, map mastery), "null" when the cycle has no score */
function string ChallengeJSON()
{
	local CD_CycleScorer.CycleScore S;

	return MatchScore( S ) ? "{\"score\": " $ class'CD_CycleScorer'.static.FormatScore( S.Score ) $ ", \"tier\": \"" $ S.Tier $ "\"}" : "null";
}

/* The extra field of a new record (CD_Survival.CDRecord) */
function string BuildMeta()
{
	local CD_Survival G;
	local CD_CycleScorer.CycleScore S;
	local int i, Retries, Deaths;
	local float WaveTime;
	local string Score, Tier, Off, Extra;

	G = Game();
	WaveTime = -1.f;
	Retries = -1;
	Deaths = -1;
	if ( G.DetailStats != None )
	{
		WaveTime = 0.f;
		Retries = 0;
		Deaths = 0;
		for ( i = 0; i < G.DetailStats.TeamWaves.Length; i++ )
		{
			Deaths += G.DetailStats.TeamWaves[i].Deaths;
			if ( G.DetailStats.TeamWaves[i].Result == "wiped" )
			{
				// a wipe before the last wave was cleared: the wave was retried
				Retries++;
			}
			else
			{
				WaveTime += G.DetailStats.TeamWaves[i].Duration;
			}
		}
	}

	Score = "-1";
	if ( MatchScore( S ) )
	{
		Score = class'CD_CycleScorer'.static.FormatScore( S.Score );
		Tier = S.Tier;
	}

	Off = OffReasons( Retries );
	Extra = G.CompetitiveExtras();
	// mm: the number; the record's own field has the setting's text, which can be a table
	return META $ " d=" $ int( G.GameDifficulty ) $ " l=" $ G.GameLength $ " w=" $ G.WaveSizeFakesInt $ " c=" $ G.CohortSizeInt
		$ " mm=" $ G.NumberOfMM( G.MaxMonstersInt, G.PlayerCountToRec ) $ " p=" $ G.PlayerCountToRec $ " t=" $ class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace( WaveTime )
		$ " r=" $ Retries $ " x=" $ Deaths $ " s=" $ Score $ ( Tier != "" ? " k=" $ Tier : "" )
		$ ( IsWeeklyRun() ? " e=" $ WeekIndex() : "" )
		$ ( G.DifficultyController != None ? G.DifficultyController.MetaTag() : "" )
		$ " rk=" $ RANK_RULE $ ( Off != "" ? " q=" $ Off : "" ) $ ( Extra != "" ? " u=" $ Extra : "" )
		$ ( CurrentBoard() != "" ? " b=" $ CurrentBoard() : "" );
}

/* The board of this match (#61): "" in Classic, "<family>/<template>/<ruleset>" otherwise */
function string CurrentBoard()
{
	local CD_Survival G;

	G = Game();
	if ( G.MatchTemplate == "" )
	{
		return "";
	}
	return G.MatchFamily $ "/" $ G.MatchTemplate $ "/" $ G.MatchRuleset;
}

/* Ranking rule 2 (#60): why this match is off the official ranking, "" if it is not.
   retry: a wave was retried; cheat: EndCurrentWave, SetWave, WinMatch or EnableCheats; practice: the practice wave;
   setting: a setting that changes the challenge was changed during the match; mode: adaptive / progressive / generated;
   unsure: only in records rebuilt from match files (tools/rebuild-records.py) of versions that marked every
   victory without a boss as a cheat */
function string OffReasons( int Retries )
{
	local CD_Survival G;
	local array<string> R;
	local string S;

	G = Game();
	if ( Retries > 0 || G.bUsedWaveRetry )
	{
		R.AddItem( "retry" );
	}
	if ( G.bUsedEndCurrentWave || G.bUsedSetWave || G.bUsedWinMatch || G.bUsedEnableCheats )
	{
		R.AddItem( "cheat" );
	}
	if ( G.bUsedPractice || G.bIsUTM )
	{
		R.AddItem( "practice" );
	}
	if ( G.bCompetitiveChangeMidMatch )
	{
		R.AddItem( "setting" );
	}
	// a template that fixes its own mode (Roguelite: progressive) ranks on its own board with it
	if ( G.DifficultyController != None && G.DifficultyController.IsDynamic() && G.ForcedDifficultyMode == "" )
	{
		R.AddItem( "mode" );
	}
	// #61: Training runs are practice; Custom Labs and the selftest have no ranking
	if ( G.MatchFamily == "training" )
	{
		R.AddItem( "training" );
	}
	else if ( G.MatchTemplate != "" && !G.bMatchRanked )
	{
		R.AddItem( "unranked" );
	}
	JoinArray( R, S, "," );
	return S;
}

/* The wave retries of this match, from the team waves (-1: no stats). A wipe that nothing follows ended the match: no retry */
function int CountRetries()
{
	local CD_Survival G;
	local int i, Retries;

	G = Game();
	if ( G.DetailStats == None )
	{
		return -1;
	}
	for ( i = 0; i < G.DetailStats.TeamWaves.Length - 1; i++ )
	{
		if ( G.DetailStats.TeamWaves[i].Result == "wiped" )
		{
			Retries++;
		}
	}
	return Retries;
}

/* The "ranking" object of the match JSON (#60) */
function string RankingJSON()
{
	local array<string> R;
	local string Off, S;
	local int i;

	Off = OffReasons( CountRetries() );
	ParseStringIntoArray( Off, R, ",", true );
	for ( i = 0; i < R.Length; i++ )
	{
		S $= ( i > 0 ? ", " : "" ) $ "\"" $ R[i] $ "\"";
	}
	return "{\"rule\": " $ RANK_RULE $ ", \"eligible\": " $ ( Off == "" ? "true" : "false" ) $ ", \"reasons\": [" $ S $ "]"
		$ ", \"board\": " $ ( CurrentBoard() != "" ? "\"" $ CurrentBoard() $ "\"" : "null" ) $ "}";
}

/* The settings key of a run: the same key means the same challenge (rule 2 only) */
static function string EntryKey( const out LBEntry E )
{
	// Classic keeps the key of v1.0.0; each Labs board (#61) is apart, and so is a MaxMonsters that changes with the players
	return E.Opts $ "#" $ E.Extra $ ( E.MMBy != "" ? "#MM=" $ E.MMBy : "" ) $ ( E.Board != "" ? "#" $ E.Board : "" );
}

/* The settings key of the current room, as EntryKey of a clear of this match */
function string CurrentKey()
{
	return Game().SearchUniqueSettings( true ) $ "#" $ Game().CompetitiveExtras()
		$ ( class'CD_Survival'.static.LooksNumeric( Game().MaxMonsters ) ? "" : "#MM=" $ Game().MaxMonsters )
		$ ( CurrentBoard() != "" ? "#" $ CurrentBoard() : "" );
}

/* MaxMonsters and WaveSizeFakes, as a clear of this match would have them */
function int CurrentMM()
{
	return Game().NumberOfMM( Round( Game().ClearValue( "MaxMonsters", Game().MaxMonstersInt ) ), Game().NumPlayers );
}

function int CurrentWSF()
{
	return Round( Game().ClearValue( "WaveSizeFakes", Game().WaveSizeFakesInt ) );
}

/* One record of CD_RecordStore.Clears: "time|map|cycle|MM|?options?|ID : Perk : Name|...|#cde2 k=v ...|" */
static function bool ParseRecord( string Record, int RecIndex, out LBEntry E )
{
	local array<string> F, KV;
	local int i, k, p;
	local string Opts, Key, Val;

	ParseStringIntoArray( Record, F, "|", true );
	if ( F.Length < 4 )
	{
		return false;
	}
	E.Rec = RecIndex;
	E.When = F[0];
	E.Map = F[1];
	E.Cycle = F[2];
	E.MM = int( F[3] );
	Opts = ( F.Length > 4 ) ? F[4] : "";
	E.WSF = OptionInt( Opts, "WaveSizeFakes", 12 );
	E.Len = OptionInt( Opts, "GameLength", 2 );
	E.CS = OptionInt( Opts, "CohortSize", 0 );
	E.Diff = -1;
	E.Players = 0;
	E.Retries = -1;
	E.Deaths = -1;
	E.WaveTime = -1.f;
	E.Score = -1.f;
	E.Tier = "";
	E.Team = "";
	E.Dyn = "";
	E.Rule = 0;
	E.Off = "";
	E.Opts = Opts;
	E.MMBy = class'CD_Survival'.static.LooksNumeric( F[3] ) ? "" : F[3];
	E.Extra = "";
	E.Board = "";

	for ( i = 5; i < F.Length; i++ )
	{
		if ( Left( F[i], Len( META ) ) == META )
		{
			ParseStringIntoArray( F[i], KV, " ", true );
			for ( k = 1; k < KV.Length; k++ )
			{
				p = InStr( KV[k], "=" );
				if ( p == INDEX_NONE )
				{
					continue;
				}
				Key = Left( KV[k], p );
				Val = Mid( KV[k], p + 1 );
				switch ( Key )
				{
					case "d": E.Diff = int( Val ); break;
					case "l": E.Len = int( Val ); break;
					case "w": E.WSF = int( Val ); break;
					case "c": E.CS = int( Val ); break;
					case "mm": E.MM = int( Val ); break;
					case "t": E.WaveTime = float( Val ); break;
					case "r": E.Retries = int( Val ); break;
					case "x": E.Deaths = int( Val ); break;
					case "s": E.Score = float( Val ); break;
					case "k": E.Tier = Val; break;
					case "e": E.Weekly = int( Val ); break;
					case "m": if ( Val != "classic" ) E.Dyn = Val; break;
					case "g": if ( E.Dyn == "" ) E.Dyn = "generated"; break;
					case "rk": E.Rule = int( Val ); break;
					case "q": E.Off = WithoutCond( Val ); break;
					case "u": E.Extra = Val; break;
					case "b": E.Board = Val; break;
				}
			}
			continue;
		}
		E.Players++;
		E.Team $= ( E.Team != "" ? ", " : "" ) $ MemberLabel( F[i] );
	}
	E.HPF = LowHPFakes( Opts, E.Len, E.Players );
	return true;
}

/* "cond" was a reason while development versions had record conditions: such a run counts now */
static function string WithoutCond( string Off )
{
	Off = Repl( "," $ Off $ ",", ",cond,", "," );
	return Len( Off ) > 2 ? Mid( Off, 1, Len( Off ) - 2 ) : "";
}

/* The lowest HP fakes of the large zeds in a record's options (its last wave), -1 when all are 6 or more */
static function int LowHPFakes( string Opts, int Length, int Players )
{
	local array<string> Keys;
	local int i, Wave, V, Low;

	Keys.AddItem( "ScrakeHPFakes" );
	Keys.AddItem( "FleshpoundHPFakes" );
	Keys.AddItem( "QuarterpoundHPFakes" );
	Wave = Length == 0 ? 4 : ( Length == 1 ? 7 : 10 );
	Low = USUAL_HPF;
	for ( i = 0; i < Keys.Length; i++ )
	{
		V = Round( class'CD_DynamicSetting'.static.TextValue( OptionText( Opts, Keys[i], string( USUAL_HPF ) ), Wave, Players ) );
		Low = Min( Low, V );
	}
	return Low < USUAL_HPF ? Low : -1;
}

/* " HPF3": the large zeds have the health for 3 players, not the usual 6; "" for a usual run */
static function string HPMark( int HPF )
{
	return HPF >= 0 ? " HPF" $ HPF : "";
}

/* "MM 32 / 4P HPF3": how many zeds at once, for how many players */
static function string SizeText( const out LBEntry E )
{
	return "MM " $ E.MM $ " / " $ E.Players $ "P" $ HPMark( E.HPF );
}

/* "?GameLength=0?WaveSizeFakes=8?" -> 8 for WaveSizeFakes */
static function int OptionInt( string Opts, string Key, int Fallback )
{
	return int( OptionText( Opts, Key, string( Fallback ) ) );
}

static function string OptionText( string Opts, string Key, string Fallback )
{
	local int p;
	local string Rest;

	p = InStr( "?" $ Opts, "?" $ Key $ "=" );
	if ( p == INDEX_NONE )
	{
		return Fallback;
	}
	Rest = Mid( Opts, p + Len( Key ) + 1 );
	p = InStr( Rest, "?" );
	return p == INDEX_NONE ? Rest : Left( Rest, p );
}

/* "ID : Perk : Name" -> "Name (Perk)"; "ID : Perk" -> "ID (Perk)" */
static function string MemberLabel( string Entry )
{
	local array<string> P;

	ParseStringIntoArray( Entry, P, " : ", false );
	if ( P.Length >= 3 && P[2] != "" )
	{
		return P[2] $ " (" $ P[1] $ ")";
	}
	if ( P.Length == 2 )
	{
		return P[0] $ " (" $ P[1] $ ")";
	}
	return Entry;
}

/* Read up to Num records more. True when all have been read. */
private function bool ReadRecords( int Num )
{
	local CD_RecordStore Store;
	local LBEntry E;

	Store = Game() != None ? Game().RecordStore : None;
	if ( Store == None || Store.DataVer < class'CD_RecordStore'.const.DATA_VER )
	{
		return false;
	}
	if ( Store.Cuts != CacheCuts )
	{
		CacheCuts = Store.Cuts;
		Cache.Length = 0;
		CacheRead = 0;
	}
	while ( Num > 0 && CacheRead < Store.Clears.Length )
	{
		Num--;
		E.Weekly = 0;
		if ( ParseRecord( Store.ClearText( CacheRead ), CacheRead, E ) )
		{
			Cache.AddItem( E );
		}
		CacheRead++;
	}
	return CacheRead >= Store.Clears.Length;
}

function ReadSome()
{
	if ( ReadRecords( 25 ) )
	{
		ClearTimer( nameof(ReadSome) );
	}
}

/* The runs that count (an admin can start the rankings again, CD_RecordStore.StartAgain) */
function GetEntries( out array<LBEntry> All )
{
	local string From;
	local int i;

	All.Length = 0;
	if ( Game() == None || Game().RecordStore == None )
	{
		return;
	}
	if ( !ReadRecords( 100 ) )
	{
		// the rest follows (also after the list was cut)
		SetTimer( 0.05, true, nameof(ReadSome) );
	}
	From = Game().RecordStore.CountsFrom( "ranking" );
	if ( From == "" )
	{
		All = Cache;
		return;
	}
	for ( i = 0; i < Cache.Length; i++ )
	{
		if ( Cache[i].When >= From )
		{
			All.AddItem( Cache[i] );
		}
	}
}

/* ---------------------------------------------------------------- ranking */

static function bool IsRanked( const out LBEntry E )
{
	// rule 2 (#60): no retry, cheat, practice, mid-match change of the challenge, or dynamic difficulty
	if ( E.Rule >= RANK_RULE )
	{
		return E.Off == "" && E.Retries == 0 && E.Dyn == "";
	}
	// older records: dynamic difficulty runs (#39) have their own records
	return E.Retries == 0 && E.Dyn == "";
}

/* Runs ranked against each other. Rule 2 runs are compared only with rule 2 runs, with all the settings
   that change the challenge; older records keep the old comparison among themselves. */
static function bool SameSettings( const out LBEntry A, const out LBEntry B )
{
	if ( ( A.Rule >= RANK_RULE ) != ( B.Rule >= RANK_RULE ) )
	{
		return false;
	}
	if ( !( A.Cycle ~= B.Cycle && A.MM == B.MM && A.WSF == B.WSF && A.Diff == B.Diff && A.Len == B.Len ) )
	{
		return false;
	}
	return A.Board == B.Board && ( A.Rule < RANK_RULE || ( A.CS == B.CS && EntryKey( A ) == EntryKey( B ) ) );
}

/* Rank of E among ranked runs with the same settings, by wave time (0: not ranked) */
static function int FastRank( const out array<LBEntry> All, const out LBEntry E, out int Count )
{
	local int i, Rank;

	Count = 0;
	if ( !IsRanked( E ) || E.WaveTime < 0.f )
	{
		return 0;
	}
	Rank = 1;
	for ( i = 0; i < All.Length; i++ )
	{
		if ( !IsRanked( All[i] ) || All[i].WaveTime < 0.f || !SameSettings( All[i], E ) )
		{
			continue;
		}
		Count++;
		if ( All[i].WaveTime < E.WaveTime || ( All[i].WaveTime == E.WaveTime && All[i].Rec < E.Rec ) )
		{
			Rank++;
		}
	}
	return Rank;
}

/* Rank of E among ranked runs with a score, by score (0: not ranked) */
static function int HardRank( const out array<LBEntry> All, const out LBEntry E, out int Count )
{
	local int i, Rank;

	Count = 0;
	if ( !IsRanked( E ) || E.Score < 0.f )
	{
		return 0;
	}
	Rank = 1;
	for ( i = 0; i < All.Length; i++ )
	{
		if ( !IsRanked( All[i] ) || All[i].Score < 0.f || All[i].Board != E.Board )
		{
			continue;
		}
		Count++;
		if ( All[i].Score > E.Score || ( All[i].Score == E.Score && ( All[i].WaveTime < E.WaveTime
			|| ( All[i].WaveTime == E.WaveTime && All[i].Rec < E.Rec ) ) ) )
		{
			Rank++;
		}
	}
	return Rank;
}

/* The ranked runs with the given settings, fastest first */
function FastList( const out array<LBEntry> All, string Cycle, int MM, int WSF, int Diff, int Length, out array<LBEntry> Out, optional string Key )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < All.Length; i++ )
	{
		// with a settings key (#60), rule 2 runs must have all the same settings
		if ( IsRanked( All[i] ) && All[i].WaveTime >= 0.f && All[i].Cycle ~= Cycle && All[i].MM == MM && All[i].WSF == WSF
			&& All[i].Diff == Diff && All[i].Len == Length && ( Key == "" || All[i].Rule < RANK_RULE || EntryKey( All[i] ) == Key ) )
		{
			Out.AddItem( All[i] );
		}
	}
	Out.Sort( ByTime );
}

/* The ranked runs with a score on one board (#61, "" = Classic), hardest first */
function HardList( const out array<LBEntry> All, out array<LBEntry> Out, optional string Board )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < All.Length; i++ )
	{
		if ( IsRanked( All[i] ) && All[i].Score >= 0.f && All[i].Board == Board )
		{
			Out.AddItem( All[i] );
		}
	}
	Out.Sort( ByScore );
}

/* The runs that are kept but not ranked, newest first */
function OffList( const out array<LBEntry> All, out array<LBEntry> Out )
{
	local int i;

	Out.Length = 0;
	for ( i = All.Length - 1; i >= 0; i-- )
	{
		if ( !IsRanked( All[i] ) )
		{
			Out.AddItem( All[i] );
		}
	}
}

/* A row of the records window (xUI_RecordsMenu.Cells): "rank|when|map|cycle|MM|WSF|difficulty|length|CS|wave time|score|team|why off|players|HP fakes".
   With Shown, that name takes the place of the team. */
static function string RowText( const out LBEntry E, int Rank, optional string Shown )
{
	local string Off;

	Off = E.Off;
	if ( Off == "" && !IsRanked( E ) && E.Retries >= 0 )
	{
		Off = E.Retries > 0 ? "retry" : "mode"; // records of the first ranking rule have no reasons
	}
	return Rank $ "|" $ E.When $ "|" $ E.Map $ "|" $ E.Cycle $ "|" $ E.MM $ "|" $ E.WSF $ "|" $ E.Diff $ "|" $ E.Len $ "|" $ E.CS
		$ "|" $ FormatTime( E.WaveTime ) $ "|" $ ( E.Score >= 0.f ? ScoreText( E ) : "" ) $ "|" $ ( Shown != "" ? Shown : E.Team ) $ "|" $ Off
		$ "|" $ E.Players $ "|" $ ( E.HPF >= 0 ? string( E.HPF ) : "" );
}

// Sort delegates: a negative value swaps A and B
function int ByTime( LBEntry A, LBEntry B )
{
	if ( A.WaveTime != B.WaveTime )
	{
		return ( A.WaveTime < B.WaveTime ) ? 1 : -1;
	}
	return B.Rec - A.Rec;
}

function int ByScore( LBEntry A, LBEntry B )
{
	if ( A.Score != B.Score )
	{
		return ( A.Score > B.Score ) ? 1 : -1;
	}
	// same score: the faster clear first
	if ( A.WaveTime != B.WaveTime )
	{
		return ( A.WaveTime < B.WaveTime ) ? 1 : -1;
	}
	return B.Rec - A.Rec;
}

/* ---------------------------------------------------------------- text */

/* 754.3 -> "12:34.3" */
static function string FormatTime( float Seconds )
{
	local int M;
	local string S;

	if ( Seconds < 0.f )
	{
		return "-";
	}
	M = int( Seconds / 60.f );
	S = class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace( Seconds - M * 60.f );
	if ( InStr( S, "." ) == INDEX_NONE )
	{
		S $= ".0";
	}
	if ( InStr( S, "." ) < 2 )
	{
		S = "0" $ S;
	}
	return M $ ":" $ S;
}

static function string DiffTag( int Diff )
{
	return ( Diff >= 0 && Diff <= 3 ) ? "<local>CD_Leaderboard.Diff" $ Diff $ "</local>" : "?";
}

static function string LenTag( int Length )
{
	return ( Length >= 0 && Length <= 2 ) ? "<local>CD_Leaderboard.Len" $ Length $ "</local>" : "?";
}

static function string ScoreText( const out LBEntry E )
{
	return class'CD_CycleScorer'.static.FormatScore( E.Score ) $ ( E.Tier != "" ? " (" $ E.Tier $ ")" : "" );
}

/* !cdlb: the fastest runs with the current settings and the hardest clears */
function string ChatText()
{
	local CD_Survival G;
	local array<LBEntry> All, L;
	local string S, Board;
	local int i, Diff;

	G = Game();
	GetEntries( All );
	Diff = int( G.GameDifficulty );

	S = "<local>CD_Leaderboard.FastTitle</local>\n" $ G.RecordCycle() $ " / MM " $ CurrentMM() $ " / WSF " $ CurrentWSF()
		$ " / " $ DiffTag( Diff ) $ " / " $ LenTag( G.GameLength );
	FastList( All, G.RecordCycle(), CurrentMM(), CurrentWSF(), Diff, G.GameLength, L, CurrentKey() );
	for ( i = 0; i < Min( L.Length, LIST_SIZE ); i++ )
	{
		S $= "\n " $ ( i + 1 ) $ ". " $ FormatTime( L[i].WaveTime ) $ "  " $ SizeText( L[i] ) $ "  " $ L[i].Team $ "  [" $ L[i].Map $ ", " $ L[i].When $ "]" $ OldMark( L[i] );
	}
	if ( L.Length == 0 )
	{
		S $= "\n <local>CD_Leaderboard.NoneText</local>";
	}

	S $= "\n\n<local>CD_Leaderboard.HardTitle</local>";
	HardList( All, L, CurrentBoard() );
	for ( i = 0; i < Min( L.Length, LIST_SIZE ); i++ )
	{
		S $= "\n " $ ( i + 1 ) $ ". " $ ScoreText( L[i] ) $ "  " $ L[i].Cycle $ " / " $ SizeText( L[i] ) $ " / WSF " $ L[i].WSF
			$ " / " $ DiffTag( L[i].Diff ) $ " / " $ LenTag( L[i].Len ) $ "  " $ FormatTime( L[i].WaveTime ) $ "  " $ L[i].Team $ OldMark( L[i] );
	}
	if ( L.Length == 0 )
	{
		S $= "\n <local>CD_Leaderboard.NoneText</local>";
	}
	S $= "\n\n<local>CD_Leaderboard.RetryNote</local>";
	if ( G.DifficultyController != None )
	{
		Board = G.DifficultyController.ProgressiveBoardText();
		if ( Board != "" )
		{
			S $= "\n\n" $ Board;
		}
	}
	return S;
}

/* ------------------------------------------------------------ Weekly CD (#12) */

/* Days since 1970-01-01 (proleptic Gregorian calendar) */
static function int DaysFromCivil( int Y, int M, int D )
{
	local int Era, YoE, DoY, DoE;

	if ( M <= 2 )
	{
		Y -= 1;
	}
	Era = (Y >= 0 ? Y : Y - 399) / 400;
	YoE = Y - Era * 400;
	DoY = (153 * (M + (M > 2 ? -3 : 9)) + 2) / 5 + D - 1;
	DoE = YoE * 365 + YoE / 4 - YoE / 100 + DoY;
	return Era * 146097 + DoE - 719468;
}

/* The date of a day number, as YYYY-MM-DD */
static function string CivilFromDays( int Z )
{
	local int Era, DoE, YoE, Y, DoY, MP, D, M;

	Z += 719468;
	Era = (Z >= 0 ? Z : Z - 146096) / 146097;
	DoE = Z - Era * 146097;
	YoE = (DoE - DoE / 1460 + DoE / 36524 - DoE / 146096) / 365;
	Y = YoE + Era * 400;
	DoY = DoE - (365 * YoE + YoE / 4 - YoE / 100);
	MP = (5 * DoY + 2) / 153;
	D = DoY - (153 * MP + 2) / 5 + 1;
	M = MP + (MP < 10 ? 3 : -9);
	if ( M <= 2 )
	{
		Y += 1;
	}
	return Y $ "-" $ Right("0" $ M, 2) $ "-" $ Right("0" $ D, 2);
}

/* The week number: weeks start on Monday; 1970-01-01 was a Thursday */
function int WeekIndex()
{
	local int Y, Mo, DoW, D, H, Mi, S, MS;

	WorldInfo.GetSystemTime( Y, Mo, DoW, D, H, Mi, S, MS );
	return (DaysFromCivil( Y, Mo, D ) + 3) / 7;
}

/* The fixed settings of a week: a Tier S or A cycle that has waves for the
   current game length, picked by the week number, and MM 32 / 40 / 48 in turn.
   The same on every server, so clears can be compared. */
function WeeklyPreset( int Week, out string Cycle, out int MM, out int WSF )
{
	local CD_SpawnCycleCatalog Cat;
	local CD_CycleScorer.CycleScore S;
	local array<string> Names, Defs;
	local int i, Pass;

	Cat = Game().SpawnCycleCatalog;
	Cycle = "";
	MM = 32 + 8 * (Week % 3);
	WSF = 12;
	// the pick needs every cycle's Tier: until the background scoring is done there is no Weekly cycle yet.
	// Scoring the rest here, in one script call, passes the engine's loop limit and crashes the game.
	if ( Cat != None && !Cat.AllPresetsScored() )
	{
		return;
	}
	for ( Pass = 0; Pass < 2 && Names.Length == 0; Pass++ )
	{
		for ( i = 0; Cat != None && i < Cat.SpawnCyclePresetList.Length; i++ )
		{
			if ( Pass == 0 && !(Cat.GetPresetScore( i, S ) && (S.Tier == "S" || S.Tier == "A")) )
			{
				continue;
			}
			switch ( Game().GameLength )
			{
				case GL_Short:  Cat.SpawnCyclePresetList[i].GetShortSpawnCycleDefs( Defs );  break;
				case GL_Normal: Cat.SpawnCyclePresetList[i].GetNormalSpawnCycleDefs( Defs ); break;
				default:        Cat.SpawnCyclePresetList[i].GetLongSpawnCycleDefs( Defs );   break;
			}
			if ( Defs.Length > 0 )
			{
				Names.AddItem( Cat.SpawnCyclePresetList[i].GetName() );
			}
		}
	}
	if ( Names.Length > 0 )
	{
		Cycle = Names[(Week * 7 + 3) % Names.Length];
	}
	MM = 32 + 8 * (Week % 3);
	WSF = 12;
}

/* Puts this week's settings in the GRI for the clients (map vote header) */
function PublishWeekly()
{
	local string Cycle;
	local int MM, WSF;

	if ( Game().CDGRI == None || ( Game().SpawnCycleCatalog != None && !Game().SpawnCycleCatalog.AllPresetsScored() ) )
	{
		SetTimer( 1.f, false, 'PublishWeekly' );
		return;
	}
	WeeklyPreset( WeekIndex(), Cycle, MM, WSF );
	Game().CDGRI.WeeklyInfo = (Cycle == "") ? "" : (Cycle $ " / MM " $ MM $ " / WSF " $ WSF);
}

/* The match is played with this week's settings */
function bool IsWeeklyRun()
{
	local string Cycle;
	local int MM, WSF;

	WeeklyPreset( WeekIndex(), Cycle, MM, WSF );
	return Cycle != "" && Game().RecordCycle() ~= Cycle && Game().MaxMonstersInt == MM && Game().WaveSizeFakesInt == WSF;
}

function string WeeklyText()
{
	local array<LBEntry> All, L;
	local string Cycle, S;
	local int Week, MM, WSF, i;

	Week = WeekIndex();
	WeeklyPreset( Week, Cycle, MM, WSF );
	S = "<local>CD_Leaderboard.WeeklyTitle</local>" $ CivilFromDays( Week * 7 - 3 ) $ " - " $ CivilFromDays( Week * 7 + 3 )
		$ "\n" $ Cycle $ " / MM " $ MM $ " / WSF " $ WSF $ " / " $ LenTag( Game().GameLength )
		$ ( IsWeeklyRun() ? "  <local>CD_Leaderboard.WeeklyActive</local>" : "  <local>CD_Leaderboard.WeeklyHowTo</local>" );

	GetEntries( All );
	for ( i = 0; i < All.Length; i++ )
	{
		if ( All[i].Weekly == Week && IsRanked( All[i] ) && All[i].WaveTime > 0 )
		{
			L.AddItem( All[i] );
		}
	}
	L.Sort( ByTime );
	for ( i = 0; i < Min( L.Length, LIST_SIZE ); i++ )
	{
		S $= "\n " $ ( i + 1 ) $ ". " $ FormatTime( L[i].WaveTime ) $ "  " $ DiffTag( L[i].Diff ) $ "  " $ SizeText( L[i] ) $ "  " $ L[i].Team $ "  [" $ L[i].Map $ "]";
	}
	if ( L.Length == 0 )
	{
		S $= "\n <local>CD_Leaderboard.NoneText</local>";
	}
	return S;
}

/* ------------------------------------------------------------ a new clear */

/* After CD_Recorder.RegisterRecord: tell the players its ranks, and Discord */
function NewRecord( int RecIndex )
{
	local array<LBEntry> All;
	local LBEntry E;
	local int i, FastPos, FastCount, HardPos, HardCount;
	local string S;

	GetEntries( All );
	for ( i = 0; i < All.Length; i++ )
	{
		if ( All[i].Rec == RecIndex )
		{
			E = All[i];
			break;
		}
	}
	if ( i == All.Length )
	{
		return;
	}
	FastPos = FastRank( All, E, FastCount );
	HardPos = HardRank( All, E, HardCount );

	S = "<local>CD_Leaderboard.NewClearText</local>" $ FormatTime( E.WaveTime );
	if ( E.Score >= 0.f )
	{
		S $= ", <local>CD_Leaderboard.ScoreText</local>" $ ScoreText( E );
	}
	S $= "  (" $ SizeText( E ) $ " / WSF " $ E.WSF $ ")";
	if ( !IsRanked( E ) )
	{
		S $= "\n<local>CD_Leaderboard.NotRankedText</local>" $ OffText( E );
	}
	else
	{
		if ( FastPos > 0 )
		{
			S $= "\n<local>CD_Leaderboard.FastRankText</local>" $ FastPos $ " / " $ FastCount;
		}
		if ( HardPos > 0 )
		{
			S $= "\n<local>CD_Leaderboard.HardRankText</local>" $ HardPos $ " / " $ HardCount;
		}
	}
	Game().BroadcastLocalizedEcho( S );

	if ( DiscordWebhookURL != "" && ( IsRanked( E ) || !bDiscordRankedOnly ) )
	{
		PostDiscord( E, FastPos, FastCount, HardPos, HardCount );
	}
}

/* ---------------------------------------------------------------- Discord */

static function string DiffName( int Diff )
{
	switch ( Diff )
	{
		case 0: return "Normal";
		case 1: return "Hard";
		case 2: return "Suicidal";
		case 3: return "Hell on Earth";
	}
	return "?";
}

static function string LenName( int Length )
{
	switch ( Length )
	{
		case 0: return "Short";
		case 1: return "Medium";
		case 2: return "Long";
	}
	return "?";
}

static function string J( string S )
{
	return class'CD_DetailStats'.static.Esc( S );
}

static function string Field( string FieldName, string Value, bool bInline )
{
	return "{\"name\": \"" $ J( FieldName ) $ "\", \"value\": \"" $ J( Value ) $ "\", \"inline\": " $ ( bInline ? "true" : "false" ) $ "}";
}

/* The Discord message (English: a dedicated server runs in English) */
function string DiscordBody( const out LBEntry E, int FastPos, int FastCount, int HardPos, int HardCount )
{
	local string Ranks, Title, Desc, ServerName;

	if ( !IsRanked( E ) )
	{
		Ranks = "Not ranked (" $ ( E.Off != "" ? Repl( E.Off, ",", ", " ) : "wave retried " $ E.Retries $ " time" $ ( E.Retries == 1 ? "" : "s" ) ) $ ")";
	}
	else
	{
		if ( FastPos > 0 )
		{
			Ranks = "#" $ FastPos $ " of " $ FastCount $ " with these settings";
		}
		if ( HardPos > 0 )
		{
			Ranks $= ( Ranks != "" ? "\\n" : "" ) $ "#" $ HardPos $ " of " $ HardCount $ " hardest clears";
		}
		if ( Ranks == "" )
		{
			Ranks = "-";
		}
	}
	Title = "Cleared: " $ E.Cycle $ ( E.Score >= 0.f ? "  (" $ ScoreText( E ) $ ")" : "" );
	Desc = E.Map $ " | " $ DiffName( E.Diff ) $ " | " $ LenName( E.Len ) $ " | MM " $ E.MM $ " | WSF " $ E.WSF $ " | " $ E.Players
		$ " player" $ ( E.Players == 1 ? "" : "s" )
		$ ( E.HPF >= 0 ? " | large zed health for " $ E.HPF : "" );
	ServerName = ( WorldInfo.GRI != None ) ? WorldInfo.GRI.ServerName : "";

	// Ranks already has its line breaks as \n escapes; J() leaves them alone
	// only because it escapes backslashes first: build that field by hand.
	return "{\"username\": \"CD Evolved\", \"embeds\": [{\"title\": \"" $ J( Title ) $ "\", \"description\": \"" $ J( Desc ) $ "\", \"color\": 15105570, \"fields\": ["
		$ Field( "Wave time", FormatTime( E.WaveTime ), true ) $ ", "
		$ "{\"name\": \"Rank\", \"value\": \"" $ Ranks $ "\", \"inline\": true}, "
		$ Field( "Deaths", ( E.Deaths >= 0 ? string( E.Deaths ) : "-" ), true ) $ ", "
		$ Field( "Team", E.Team, false ) $ "], \"footer\": {\"text\": \"" $ J( ( ServerName != "" ? ServerName $ " | " : "" ) $ "CD Evolved " $ `CD_VERSION ) $ "\"}}]}";
}

function PostDiscord( const out LBEntry E, int FastPos, int FastCount, int HardPos, int HardCount )
{
	Send( DiscordBody( E, FastPos, FastCount, HardPos, HardCount ) );
}

/* WebAdmin "Send a test" */
function PostTest()
{
	local string ServerName;

	ServerName = ( WorldInfo.GRI != None ) ? WorldInfo.GRI.ServerName : "";
	Send( "{\"username\": \"CD Evolved\", \"content\": \"" $ J( "Test from CD Evolved" $ ( ServerName != "" ? " on " $ ServerName : "" )
		$ ". New clears will be posted here." ) $ "\"}" );
}

function Send( string Body )
{
	if ( class'HttpFactory'.static.CreateRequest()
		.SetURL( DiscordWebhookURL )
		.SetVerb( "POST" )
		.SetHeader( "Content-Type", "application/json" )
		.SetContentAsString( Body )
		.SetProcessRequestCompleteDelegate( DiscordDone )
		.ProcessRequest() )
	{
		LogInternal( "Leaderboard: posting to Discord", 'CD' );
	}
	else
	{
		LogInternal( "Leaderboard: could not post to Discord", 'CD' );
	}
}

function DiscordDone( HttpRequestInterface OriginalRequest, HttpResponseInterface Response, bool bDidSucceed )
{
	LogInternal( "Leaderboard: Discord answered " $ ( Response != None ? string( Response.GetResponseCode() ) : "nothing" )
		$ ( bDidSucceed ? "" : " (failed)" ), 'CD' );
}


/* " (old rule)" after a record made before ranking rule 2 (#60) */
static function string OldMark( const out LBEntry E )
{
	return E.Rule < RANK_RULE ? " <local>CD_Leaderboard.OldRuleMark</local>" : "";
}

/* The reasons a rule 2 run is off the official ranking, in the reader's language (#60) */
static function string OffText( const out LBEntry E )
{
	local array<string> R;
	local string S;
	local int i;

	if ( E.Off == "" )
	{
		return "";
	}
	ParseStringIntoArray( E.Off, R, ",", true );
	for ( i = 0; i < R.Length; i++ )
	{
		S $= ( i > 0 ? ", " : " " ) $ "<local>CD_Leaderboard.Off_" $ R[i] $ "</local>";
	}
	return S;
}

defaultproperties
{
}
