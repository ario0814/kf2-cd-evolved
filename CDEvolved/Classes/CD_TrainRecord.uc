//=============================================================================
// The runs of the solo practice (docs: solo training) and their score.
//
// Kept in KFCDEvolvedTraining.ini, [CDEvolved.CD_TrainRecord], one line each:
//   key|stamp|result|score|tenths|acc|head|hurt|level|weapon
// The key is everything that must be the same for two runs to be compared:
//   score version^Steam ID^drill^map^area^perk^conditions^players^ammo aid
// The perk's level and the weapon are kept to be shown, never compared.
// No player name. Never part of a ranking or of the match statistics.
//
// Add keeps the run in memory. CD_TrainLoop.Save writes the file every few
// runs and when the loop ends or pauses, not after each run.
//=============================================================================
class CD_TrainRecord extends Object
	config( CDEvolvedTraining );

const SCORE_VERSION = 1;   // the points and the goal times below: change them, raise this
const KEEP = 600;
const RECENT = 10;
const KEEP_PASSES = 3000;

struct TrainRun
{
	var string Key;
	var string Stamp;
	var string Result;     // pass | down | time
	var int Score;         // 0 to 100; -1 when not passed
	var int Tenths;        // of a second
	var int Acc;           // hits of the shots, percent; -1 none
	var int Head;          // headshots of the hits, percent; -1 none
	var int Hurt;          // health and armor lost
	var int Level;
	var string Weapon;     // the class of the one held at the end
};

/* What the window and the HUD show for one key */
struct TrainStats
{
	var int Runs;          // passed, down and out of time
	var int Passed;
	var int Best;          // score, -1 none
	var int BestTenths;    // the time of that run
	var int Last;          // the score of the newest passed run, -1 none
	var int Recent;        // the average of the newest RECENT passed runs, -1 none
	var int Before;        // of the RECENT ones before them, -1 when there are fewer
	var array<int> Scores; // the newest 2 * RECENT, oldest first
};

/* How the 100 points are shared out */
struct ScoreShare
{
	var int Speed, Acc, Head, Hurt;
};

struct GoalTime
{
	var string Code;
	var float Secs;
};

var config array<string> Runs;
// the passed levels of the courses (CD_TrainCourse), one line each: Steam ID^perk^level|difficulty|stamp
var config array<string> CoursePasses;
var const array<GoalTime> Goals;
var const float OtherGoal;

/* ---------------------------------------------------------------- the score */

/* The perks that aim for the head, the ones that aim, and the ones that do not (as page/stats/coach.js) */
static function ScoreShare ShareOf( name Perk )
{
	local ScoreShare S;

	switch ( Perk )
	{
		case 'KFPerk_Commando':
		case 'KFPerk_Sharpshooter':
		case 'KFPerk_Gunslinger':
		case 'KFPerk_SWAT':
			S.Speed = 45;
			S.Acc = 20;
			S.Head = 25;
			S.Hurt = 10;
			break;
		case 'KFPerk_Berserker':
		case 'KFPerk_Firebug':
		case 'KFPerk_Demolitionist':
			S.Speed = 75;
			S.Hurt = 25;
			break;
		default:
			S.Speed = 60;
			S.Acc = 25;
			S.Hurt = 15;
	}
	return S;
}

/* The time that earns all the points for speed: the zeds in the order they come */
static function float GoalSecs( array<string> Kinds, int Count )
{
	local float Sum;
	local int i, k;

	if ( Kinds.Length == 0 )
	{
		return 0.0;
	}
	for ( i = 0; i < Count; i++ )
	{
		k = default.Goals.Find( 'Code', Caps( Kinds[i % Kinds.Length] ) );
		Sum += ( k == INDEX_NONE ) ? default.OtherGoal : default.Goals[k].Secs;
	}
	return Sum;
}

/* 0 to 100. Twice the goal time earns half the points for speed */
static function int Points( name Perk, float Goal, float Secs, int Fired, int Hit, int HeadHits, int Hurt )
{
	local ScoreShare S;
	local float P;

	S = ShareOf( Perk );
	P = S.Speed * FMin( 1.0, Goal / FMax( Secs, 0.1 ) );
	if ( Fired > 0 )
	{
		P += S.Acc * FClamp( float( Hit ) / Fired, 0.0, 1.0 );
	}
	if ( Hit > 0 )
	{
		P += S.Head * FClamp( float( HeadHits ) / Hit, 0.0, 1.0 );
	}
	P += S.Hurt * FClamp( 1.0 - Hurt / 100.0, 0.0, 1.0 );
	return Clamp( Round( P ), 0, 100 );
}

/* Percent, -1 when there was nothing to count */
static function int Share( int Part, int Whole )
{
	return ( Whole > 0 ) ? Clamp( Round( 100.0 * Part / Whole ), 0, 100 ) : -1;
}

/* ---------------------------------------------------------------- the lines */

/* A part of the key or a field: without the two separators */
static function string Clean( string S )
{
	return Repl( Repl( S, "|", "" ), "^", "" );
}

/* Between the parts "^": a ";" could be read as the start of a comment in an ini file */
static function string MakeKey( string Player, string Drill, string Map, string Area, name Perk, string Cond, int Players, bool bAmmo )
{
	return SCORE_VERSION $ "^" $ Clean( Player ) $ "^" $ Clean( Drill ) $ "^" $ Caps( Clean( Map ) ) $ "^" $ Clean( Area ) $ "^" $ Perk
		$ "^" $ Clean( Cond ) $ "^" $ Players $ "^" $ ( bAmmo ? 1 : 0 );
}

/* The drill of a key, "" when it is no key */
static function string DrillOf( string Key )
{
	local array<string> F;

	ParseStringIntoArray( Key, F, "^", false );
	return F.Length > 2 ? F[2] : "";
}

static function string AreaOf( string Key )
{
	local array<string> F;

	ParseStringIntoArray( Key, F, "^", false );
	return F.Length > 4 ? F[4] : "";
}

/* The difficulty of a key, from its conditions ("d3 t1 ..."); -1 when it is no key */
static function int DifficultyOf( string Key )
{
	local array<string> F;

	ParseStringIntoArray( Key, F, "^", false );
	return ( F.Length > 6 && Left( F[6], 1 ) == "d" ) ? int( Mid( F[6], 1, 1 ) ) : -1;
}

/* The course of a key: its conditions end with " c2" (CD_TrainLoop.KeyIn). 0: free practice */
static function int CourseOf( string Key )
{
	local array<string> F;

	ParseStringIntoArray( Key, F, "^", false );
	return ( F.Length > 6 && Left( Right( F[6], 3 ), 2 ) == " c" ) ? int( Right( F[6], 1 ) ) : 0;
}

/* The other difficulties this drill was played on with everything else the same, "0,2"; "" for none */
static function string OtherDifficulties( string Key )
{
	local array<int> Found;
	local string Like, S, K;
	local int i, D, Mine;

	Mine = DifficultyOf( Key );
	if ( Mine < 0 )
	{
		return "";
	}
	Like = Repl( Key, "^d" $ Mine $ " ", "^d* " );
	for ( i = 0; i < default.Runs.Length; i++ )
	{
		K = KeyOf( default.Runs[i] );
		D = DifficultyOf( K );
		if ( D >= 0 && D != Mine && Found.Find( D ) == INDEX_NONE && Repl( K, "^d" $ D $ " ", "^d* " ) == Like )
		{
			Found.AddItem( D );
		}
	}
	for ( D = 0; D < 4; D++ )
	{
		if ( Found.Find( D ) != INDEX_NONE )
		{
			S $= ( S != "" ? "," : "" ) $ D;
		}
	}
	return S;
}

/* The newest key that is Like in everything but the drill and the area, "" for none */
static function string NewestKey( string Like )
{
	local array<string> F, G;
	local string Key;
	local int i, k;

	ParseStringIntoArray( Like, F, "^", false );
	for ( i = default.Runs.Length - 1; i >= 0; i-- )
	{
		Key = KeyOf( default.Runs[i] );
		ParseStringIntoArray( Key, G, "^", false );
		if ( G.Length != F.Length )
		{
			continue;
		}
		for ( k = 0; k < F.Length && ( k == 2 || k == 4 || F[k] == G[k] ); k++ ) {}
		if ( k == F.Length )
		{
			return Key;
		}
	}
	return "";
}

/* The one of Keys that was played last, "" when none was */
static function string NewestOf( array<string> Keys )
{
	local int i;

	for ( i = default.Runs.Length - 1; i >= 0; i-- )
	{
		if ( Keys.Find( KeyOf( default.Runs[i] ) ) != INDEX_NONE )
		{
			return KeyOf( default.Runs[i] );
		}
	}
	return "";
}

static function string KeyOf( string Line )
{
	return Left( Line, InStr( Line, "|" ) );
}

static function bool Read( string Line, out TrainRun R )
{
	local array<string> F;

	ParseStringIntoArray( Line, F, "|", false );
	if ( F.Length < 10 )
	{
		return false;
	}
	R.Key = F[0];
	R.Stamp = F[1];
	R.Result = F[2];
	R.Score = int( F[3] );
	R.Tenths = int( F[4] );
	R.Acc = int( F[5] );
	R.Head = int( F[6] );
	R.Hurt = int( F[7] );
	R.Level = int( F[8] );
	R.Weapon = F[9];
	return true;
}

static function bool Better( const out TrainRun A, const out TrainRun B )
{
	return A.Score > B.Score || ( A.Score == B.Score && A.Tenths < B.Tenths );
}

/* Reads every line once: call it when a drill is chosen or a run was added, not every second */
static function TrainStats GetStats( string Key )
{
	local TrainStats St;
	local TrainRun R, Top;
	local array<int> All;
	local int i, n, Sum;

	St.Best = -1;
	St.Last = -1;
	St.Recent = -1;
	St.Before = -1;
	for ( i = 0; i < default.Runs.Length; i++ )
	{
		if ( KeyOf( default.Runs[i] ) != Key || !Read( default.Runs[i], R ) )
		{
			continue;
		}
		St.Runs++;
		if ( R.Result != "pass" )
		{
			continue;
		}
		if ( All.Length == 0 || Better( R, Top ) )
		{
			Top = R;
		}
		All.AddItem( R.Score );
	}
	St.Passed = All.Length;
	n = All.Length;
	if ( n == 0 )
	{
		return St;
	}
	St.Best = Top.Score;
	St.BestTenths = Top.Tenths;
	St.Last = All[n - 1];
	for ( i = Max( 0, n - RECENT ); i < n; i++ )
	{
		Sum += All[i];
	}
	St.Recent = Round( float( Sum ) / Min( n, RECENT ) );
	if ( n >= RECENT * 2 )
	{
		Sum = 0;
		for ( i = n - RECENT * 2; i < n - RECENT; i++ )
		{
			Sum += All[i];
		}
		St.Before = Round( float( Sum ) / RECENT );
	}
	for ( i = Max( 0, n - RECENT * 2 ); i < n; i++ )
	{
		St.Scores.AddItem( All[i] );
	}
	return St;
}

/* A level of a perk's course was passed; the highest difficulty is kept */
static function AddPass( string Player, name Perk, int Level, int Difficulty, string Stamp )
{
	local array<string> F;
	local string Key;
	local int i;

	Key = Clean( Player ) $ "^" $ Perk $ "^" $ Level;
	for ( i = 0; i < default.CoursePasses.Length; i++ )
	{
		if ( KeyOf( default.CoursePasses[i] ) == Key )
		{
			ParseStringIntoArray( default.CoursePasses[i], F, "|", false );
			if ( F.Length > 1 && int( F[1] ) >= Difficulty )
			{
				return;
			}
			default.CoursePasses.Remove( i, 1 );
			break;
		}
	}
	default.CoursePasses.AddItem( Key $ "|" $ Difficulty $ "|" $ Stamp );
	if ( default.CoursePasses.Length > KEEP_PASSES )
	{
		default.CoursePasses.Remove( 0, 1 );
	}
}

/* For the window: this player's passed levels, "KFPerk_Commando^1=0;KFPerk_SWAT^1=3;" (perk, level, difficulty) */
static function string PassText( string Player )
{
	local array<string> F;
	local string S, Head;
	local int i;

	Head = Clean( Player ) $ "^";
	for ( i = 0; i < default.CoursePasses.Length; i++ )
	{
		if ( Left( default.CoursePasses[i], Len( Head ) ) == Head )
		{
			ParseStringIntoArray( Mid( default.CoursePasses[i], Len( Head ) ), F, "|", false );
			if ( F.Length > 1 )
			{
				S $= F[0] $ "=" $ F[1] $ ";";
			}
		}
	}
	return S;
}

/* This player has practiced before, whatever the perk, the map and the difficulty */
static function bool HasAny( string Player )
{
	local int i;

	for ( i = default.Runs.Length - 1; i >= 0; i-- )
	{
		if ( InStr( KeyOf( default.Runs[i] ), "^" $ Clean( Player ) $ "^" ) != INDEX_NONE )
		{
			return true;
		}
	}
	return PassText( Player ) != "";
}

static function Add( const out TrainRun R )
{
	default.Runs.AddItem( R.Key $ "|" $ R.Stamp $ "|" $ R.Result $ "|" $ R.Score $ "|" $ R.Tenths $ "|" $ R.Acc $ "|" $ R.Head
		$ "|" $ R.Hurt $ "|" $ R.Level $ "|" $ Clean( R.Weapon ) );
	if ( default.Runs.Length > KEEP )
	{
		default.Runs.Remove( Oldest(), 1 );
	}
}

/* The oldest run that is not the best of its key; the oldest of all when every one is */
static function int Oldest()
{
	local int i;

	for ( i = 0; i < default.Runs.Length - 1; i++ )
	{
		if ( !IsBest( i ) )
		{
			return i;
		}
	}
	return 0;
}

static function bool IsBest( int Index )
{
	local TrainRun R, O;
	local string Key;
	local int i;

	if ( !Read( default.Runs[Index], R ) || R.Result != "pass" )
	{
		return false;
	}
	Key = R.Key;
	for ( i = 0; i < default.Runs.Length; i++ )
	{
		if ( i != Index && KeyOf( default.Runs[i] ) == Key && Read( default.Runs[i], O ) && O.Result == "pass" && Better( O, R ) )
		{
			return false;
		}
	}
	return true;
}

defaultproperties
{
	// provisional: to be measured before the release (then SCORE_VERSION stays 1)
	Goals(0)=(Code="SC",Secs=4.0)
	Goals(1)=(Code="FP",Secs=5.0)
	Goals(2)=(Code="QP",Secs=3.0)
	Goals(3)=(Code="HU",Secs=2.0)
	Goals(4)=(Code="BL",Secs=2.0)
	Goals(5)=(Code="SI",Secs=1.5)
	Goals(6)=(Code="GF",Secs=0.8)
	OtherGoal=0.5
}
