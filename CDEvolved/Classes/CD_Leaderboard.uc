//=============================================================================
// CD_Leaderboard
//=============================================================================
// Leaderboard (ROADMAP #13), built from the cleared runs the recorder keeps
// (CD_Recorder.CDRecords).  CD_Survival.CDRecord adds a field to each new
// record (BuildMeta): difficulty, length, WSF, cohort size, players, wave
// time (seconds in waves, trader time left out), wave retries, deaths, and
// the run's challenge score: the cycle scorer run at the difficulty, length,
// MM, WSF and cohort size the run was played at.
//
// Two rankings, of runs without a wave retry (#1) only:
//   hardest clears          by challenge score, highest first
//   fastest, same settings  same cycle, MM, WSF, difficulty and length,
//                           by wave time, shortest first
// Runs with a retry are kept and listed, but not ranked.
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
	var int Rec;             // index in CD_Recorder.CDRecords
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
};

const META = "#cde2";
const LIST_SIZE = 5;

function PostBeginPlay()
{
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

/* The extra field of a new record (CD_Survival.CDRecord) */
function string BuildMeta()
{
	local CD_Survival G;
	local CD_CycleScorer.ScoreCondition Cond;
	local CD_CycleScorer.CycleScore S;
	local int i, Idx, Retries, Deaths;
	local float WaveTime;
	local string Score, Tier;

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
	if ( G.SpawnCycleCatalog != None )
	{
		Idx = G.SpawnCycleCatalog.FindPresetIndex( G.SpawnCycle );
		if ( Idx != INDEX_NONE )
		{
			Cond.GameLength = G.GameLength;
			Cond.Difficulty = int( G.GameDifficulty );
			Cond.WSF = G.WaveSizeFakesInt;
			Cond.MM = G.MaxMonstersInt;
			Cond.CS = G.CohortSizeInt;
			if ( G.SpawnCycleCatalog.ScorePreset( Idx, Cond, S ) )
			{
				Score = class'CD_CycleScorer'.static.FormatScore( S.Score );
				Tier = S.Tier;
			}
		}
	}

	return META $ " d=" $ int( G.GameDifficulty ) $ " l=" $ G.GameLength $ " w=" $ G.WaveSizeFakesInt $ " c=" $ G.CohortSizeInt
		$ " p=" $ G.PlayerCountToRec $ " t=" $ class'CD_SpawnManager'.static.FormatFloatToOneDecimalPlace( WaveTime )
		$ " r=" $ Retries $ " x=" $ Deaths $ " s=" $ Score $ ( Tier != "" ? " k=" $ Tier : "" );
}

/* One record of CD_Recorder.CDRecords: "time|map|cycle|MM|?options?|ID : Perk : Name|...|#cde2 k=v ...|" */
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
					case "t": E.WaveTime = float( Val ); break;
					case "r": E.Retries = int( Val ); break;
					case "x": E.Deaths = int( Val ); break;
					case "s": E.Score = float( Val ); break;
					case "k": E.Tier = Val; break;
				}
			}
			continue;
		}
		E.Players++;
		E.Team $= ( E.Team != "" ? ", " : "" ) $ MemberLabel( F[i] );
	}
	return true;
}

/* "?GameLength=0?WaveSizeFakes=8?" -> 8 for WaveSizeFakes */
static function int OptionInt( string Opts, string Key, int Fallback )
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
	return int( p == INDEX_NONE ? Rest : Left( Rest, p ) );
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

function GetEntries( out array<LBEntry> All )
{
	local CD_Survival G;
	local LBEntry E;
	local int i;

	All.Length = 0;
	G = Game();
	if ( G == None || G.Recorder == None )
	{
		return;
	}
	for ( i = 0; i < G.Recorder.CDRecords.Length; i++ )
	{
		if ( ParseRecord( G.Recorder.CDRecords[i], i, E ) )
		{
			All.AddItem( E );
		}
	}
}

/* ---------------------------------------------------------------- ranking */

static function bool IsRanked( const out LBEntry E )
{
	return E.Retries == 0;
}

static function bool SameSettings( const out LBEntry A, const out LBEntry B )
{
	return A.Cycle ~= B.Cycle && A.MM == B.MM && A.WSF == B.WSF && A.Diff == B.Diff && A.Len == B.Len;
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
		if ( !IsRanked( All[i] ) || All[i].Score < 0.f )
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
function FastList( const out array<LBEntry> All, string Cycle, int MM, int WSF, int Diff, int Length, out array<LBEntry> Out )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < All.Length; i++ )
	{
		if ( IsRanked( All[i] ) && All[i].WaveTime >= 0.f && All[i].Cycle ~= Cycle && All[i].MM == MM && All[i].WSF == WSF
			&& All[i].Diff == Diff && All[i].Len == Length )
		{
			Out.AddItem( All[i] );
		}
	}
	Out.Sort( ByTime );
}

/* The ranked runs with a score, hardest first */
function HardList( const out array<LBEntry> All, out array<LBEntry> Out )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < All.Length; i++ )
	{
		if ( IsRanked( All[i] ) && All[i].Score >= 0.f )
		{
			Out.AddItem( All[i] );
		}
	}
	Out.Sort( ByScore );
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
	local string S;
	local int i, Diff;

	G = Game();
	GetEntries( All );
	Diff = int( G.GameDifficulty );

	S = "<local>CD_Leaderboard.FastTitle</local>\n" $ G.SpawnCycle $ " / MM " $ G.MaxMonstersInt $ " / WSF " $ G.WaveSizeFakesInt
		$ " / " $ DiffTag( Diff ) $ " / " $ LenTag( G.GameLength );
	FastList( All, G.SpawnCycle, G.MaxMonstersInt, G.WaveSizeFakesInt, Diff, G.GameLength, L );
	for ( i = 0; i < Min( L.Length, LIST_SIZE ); i++ )
	{
		S $= "\n " $ ( i + 1 ) $ ". " $ FormatTime( L[i].WaveTime ) $ "  " $ L[i].Team $ "  [" $ L[i].Map $ ", " $ L[i].When $ "]";
	}
	if ( L.Length == 0 )
	{
		S $= "\n <local>CD_Leaderboard.NoneText</local>";
	}

	S $= "\n\n<local>CD_Leaderboard.HardTitle</local>";
	HardList( All, L );
	for ( i = 0; i < Min( L.Length, LIST_SIZE ); i++ )
	{
		S $= "\n " $ ( i + 1 ) $ ". " $ ScoreText( L[i] ) $ "  " $ L[i].Cycle $ " / MM " $ L[i].MM $ " / WSF " $ L[i].WSF
			$ " / " $ DiffTag( L[i].Diff ) $ " / " $ LenTag( L[i].Len ) $ "  " $ FormatTime( L[i].WaveTime ) $ "  " $ L[i].Team;
	}
	if ( L.Length == 0 )
	{
		S $= "\n <local>CD_Leaderboard.NoneText</local>";
	}
	S $= "\n\n<local>CD_Leaderboard.RetryNote</local>";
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
	if ( !IsRanked( E ) )
	{
		S $= "\n<local>CD_Leaderboard.NotRankedText</local>";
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
		Ranks = "Not ranked (wave retried " $ E.Retries $ " time" $ ( E.Retries == 1 ? "" : "s" ) $ ")";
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
		$ " player" $ ( E.Players == 1 ? "" : "s" );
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

defaultproperties
{
}
