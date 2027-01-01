//=============================================================================
// CD_Schedule (ROADMAP #76, Event Scheduler)
//=============================================================================
// Weekly rules of one server: on these days, from this time to that one, use
// this room profile (CD_ProfileVote) and, on a Labs or Training server, this
// template.  KFCDEvolved.ini:
//
//   [CDEvolved.CD_Schedule]
//   bEnabled=true
//   Rules=sat,sun|20:00|23:00|hard|
//   Rules=all|00:00|00:00|normal|
//
// days: mon tue wed thu fri sat sun, comma separated, or all.  Times are the
// server's own clock.  An end at or before the start is on the next day (the
// same time twice: 24 hours).  The first rule that covers the moment wins, so
// a rule for "the rest of the time" goes last.  Outside every rule nothing is
// changed: the settings stay as they are.
//
// A profile is loaded only in the lobby, before a match has started; a match
// that runs is never changed.  It is loaded once per slot (Applied), so a
// setting an admin changes by hand afterwards stays until the next slot.  A
// template is fixed when the map starts (CD_Survival.ResolveMatchContext).
//
// The rules live in the class defaults (like CD_Welcome): the instance is only
// the timer.
//=============================================================================
class CD_Schedule extends Info
	config( CDEvolved );

const MAX_RULES = 20;
const DAY = 1440;
const WEEK = 10080;

struct ScheduleRule
{
	var byte On[7];        // Monday first
	var int From;          // minutes of the day
	var int Length;        // minutes, 1 to 1440
	var string Profile;
	var string Template;
};

var config bool bEnabled;
var config array<string> Rules;
var config string Applied;     // the slot whose profile was loaded last: start day and rule

var string Problem;            // told once
var const string DayIds[7];

function PostBeginPlay()
{
	super.PostBeginPlay();
	SetTimer( 3.0, false, 'FirstCheck' );
}

function FirstCheck()
{
	Check();
	SetTimer( 15.0, true, 'Check' );
}

/* ---------------------------------------------------------------- rules */

/* "20:05" as minutes, -1 when it is not a time. 24:00 is 00:00 */
static function int ReadTime( string S )
{
	local array<string> P;
	local int H, M;

	ParseStringIntoArray( S, P, ":", false );
	if ( P.Length != 2 || !Digits( P[0] ) || !Digits( P[1] ) || Len( P[1] ) != 2 )
	{
		return -1;
	}
	H = int( P[0] );
	M = int( P[1] );
	if ( M > 59 || H > 24 || ( H == 24 && M > 0 ) )
	{
		return -1;
	}
	return ( H * 60 + M ) % DAY;
}

static function bool Digits( string S )
{
	local int i;

	if ( Len( S ) < 1 || Len( S ) > 2 )
	{
		return false;
	}
	for ( i = 0; i < Len( S ); i++ )
	{
		if ( Asc( Mid( S, i, 1 ) ) < 48 || Asc( Mid( S, i, 1 ) ) > 57 )
		{
			return false;
		}
	}
	return true;
}

static function string TimeText( int M )
{
	return Right( "0" $ ( M / 60 ), 2 ) $ ":" $ Right( "0" $ ( M % 60 ), 2 );
}

/* Why: "format", "day", "time" or "empty" when the line is no rule */
static function bool Read( string Line, out ScheduleRule R, out string Why )
{
	local array<string> F, D;
	local ScheduleRule Blank;
	local int i, k, T;

	R = Blank;
	ParseStringIntoArray( Line, F, "|", false );
	if ( F.Length < 4 || F.Length > 5 )
	{
		Why = "format";
		return false;
	}
	ParseStringIntoArray( Repl( F[0], " ", "" ), D, ",", true );
	Why = "day";
	if ( D.Length == 0 )
	{
		return false;
	}
	for ( i = 0; i < D.Length; i++ )
	{
		for ( k = 0; k < 7; k++ )
		{
			if ( D[i] ~= default.DayIds[k] || D[i] ~= "all" )
			{
				R.On[k] = 1;
				if ( !( D[i] ~= "all" ) )
				{
					break;
				}
			}
		}
		if ( k == 7 && !( D[i] ~= "all" ) )
		{
			return false;
		}
	}
	R.From = ReadTime( F[1] );
	T = ReadTime( F[2] );
	Why = "time";
	if ( R.From < 0 || T < 0 )
	{
		return false;
	}
	R.Length = T > R.From ? T - R.From : T - R.From + DAY;
	R.Profile = F[3];
	R.Template = F.Length > 4 ? Locs( F[4] ) : "";
	Why = "empty";
	if ( R.Profile == "" && R.Template == "" )
	{
		return false;
	}
	Why = "";
	return true;
}

/* What is wrong with a rule on this server, "" when nothing: also "profile" and "template" */
static function string RuleProblem( CD_Survival G, string Line )
{
	local ScheduleRule R;
	local CD_Templates.TemplateDef T;
	local string Why, Fam;

	if ( !Read( Line, R, Why ) )
	{
		return Why;
	}
	if ( R.Profile != "" && ( G.ProfileVote == None || G.ProfileVote.FindProfile( R.Profile ) == INDEX_NONE ) )
	{
		return "profile";
	}
	if ( R.Template != "" )
	{
		Fam = class'CD_Templates'.static.NormFamily( G.ServerFamily );
		if ( Fam == "" || Fam == "classic" || !class'CD_Templates'.static.Find( R.Template, T ) || !class'CD_Templates'.static.InFamily( T, Fam )
			|| !T.bReady || !G.IsTemplatePublished( T.Id ) )
		{
			return "template";
		}
	}
	return "";
}

/* ---------------------------------------------------------------- the clock */

/* The minute of the week (Monday 00:00 is 0) and the number of the day */
static function int WeekMinute( WorldInfo W, out int DayNo )
{
	local int Y, Mo, DoW, D, H, Mi, S, MS;

	W.GetSystemTime( Y, Mo, DoW, D, H, Mi, S, MS );
	DayNo = class'CD_Leaderboard'.static.DaysFromCivil( Y, Mo, D );
	return ( ( DayNo + 3 ) % 7 ) * DAY + H * 60 + Mi;     // 1970-01-01 was a Thursday
}

/* The rule in force at this minute of the week, INDEX_NONE when none; Into: minutes since its slot began */
static function int ActiveAt( const out array<ScheduleRule> L, int M, out int Into )
{
	local int i, k;

	for ( i = 0; i < L.Length; i++ )
	{
		for ( k = 0; k < 7; k++ )
		{
			if ( L[i].On[k] != 0 )
			{
				Into = ( M - k * DAY - L[i].From + 2 * WEEK ) % WEEK;
				if ( Into < L[i].Length )
				{
					return i;
				}
			}
		}
	}
	Into = 0;
	return INDEX_NONE;
}

/* Every rule; one that cannot be read keeps its place with no day on */
static function ReadAll( out array<ScheduleRule> L )
{
	local ScheduleRule R, Blank;
	local string Why;
	local int i;

	L.Length = 0;
	for ( i = 0; i < default.Rules.Length && i < MAX_RULES; i++ )
	{
		if ( !Read( default.Rules[i], R, Why ) )
		{
			R = Blank;
		}
		L.AddItem( R );
	}
}

/* The rule of now; Slot names this run of it. INDEX_NONE when the schedule is off or no rule covers now */
static function int Current( WorldInfo W, out ScheduleRule R, out string Slot )
{
	local array<ScheduleRule> L;
	local int i, M, DayNo, Into;

	Slot = "";
	if ( !default.bEnabled || default.Rules.Length == 0 )
	{
		return INDEX_NONE;
	}
	ReadAll( L );
	M = WeekMinute( W, DayNo );
	i = ActiveAt( L, M, Into );
	if ( i != INDEX_NONE )
	{
		R = L[i];
		// Into minutes back from now: that many days before today
		Slot = ( DayNo - ( Into - ( M % DAY ) + DAY - 1 ) / DAY ) $ " " $ Repl( default.Rules[i], "|", "/" );   // no blank at the end: the ini would drop it
	}
	return i;
}

/* The next moment another rule takes over (within a week): the rule, INDEX_NONE for "no rule"; In: minutes from now, 0 when nothing changes */
static function int NextChange( WorldInfo W, out ScheduleRule R, out int In )
{
	local array<ScheduleRule> L;
	local int i, k, e, M, DayNo, Into, Cur, D, Best, Found, A;

	In = 0;
	ReadAll( L );
	M = WeekMinute( W, DayNo );
	Cur = ActiveAt( L, M, Into );
	Best = WEEK + 1;
	Found = INDEX_NONE;
	for ( i = 0; i < L.Length; i++ )
	{
		for ( k = 0; k < 7; k++ )
		{
			if ( L[i].On[k] == 0 )
			{
				continue;
			}
			for ( e = 0; e < 2; e++ )
			{
				D = ( k * DAY + L[i].From + e * L[i].Length - M + 2 * WEEK ) % WEEK;
				if ( D > 0 && D < Best )
				{
					A = ActiveAt( L, ( M + D ) % WEEK, Into );
					// the same rule starting again on another day is a new slot too
					if ( A != Cur || ( A != INDEX_NONE && Into == 0 ) )
					{
						Best = D;
						Found = A;
					}
				}
			}
		}
	}
	if ( Best <= WEEK )
	{
		In = Best;
		if ( Found != INDEX_NONE )
		{
			R = L[Found];
		}
	}
	return Found;
}

/* The template of now's rule, for ResolveMatchContext when the URL names none */
static function string TemplateNow( WorldInfo W )
{
	local ScheduleRule R;
	local string Slot;

	return ( Current( W, R, Slot ) != INDEX_NONE ) ? R.Template : "";
}

/* ---------------------------------------------------------------- applying */

function Check()
{
	local CD_Survival G;
	local ScheduleRule R;
	local string Slot;
	local int i, Index, Loaded, Bad;

	G = CD_Survival( Owner );
	if ( G == None || G.ProfileVote == None || !G.IsInState( 'PendingMatch' ) )
	{
		return;
	}
	i = Current( WorldInfo, R, Slot );
	if ( i == INDEX_NONE || Slot == default.Applied )
	{
		return;
	}
	if ( R.Profile != "" )
	{
		Index = G.ProfileVote.FindProfile( R.Profile );
		if ( Index == INDEX_NONE )
		{
			// tried again at every check: the profile may be saved later
			if ( Problem != Slot )
			{
				Problem = Slot;
				LogInternal( "Schedule: rule " $ ( i + 1 ) $ " names the profile " $ R.Profile $ ", which does not exist", 'CD' );
			}
			return;
		}
		Loaded = G.ChatCommander.LoadSettingsCodeQuietly( G.ProfileVote.GetCode( Index ), "Schedule", Bad );
		G.BroadcastLocalizedEcho( "<local>CD_Schedule.AppliedMsg|" $ G.ProfileVote.Profiles[Index].Name $ "</local>" );
	}
	default.Applied = Slot;
	StaticSaveConfig();
	LogInternal( "Schedule: rule " $ ( i + 1 ) $ " (" $ Slot $ "), " $ Loaded $ " settings" $ ( Bad > 0 ? ", " $ Bad $ " unknown" : "" ), 'CD' );
}

/* The settings are the server's standard again (CD_RoomStandard): the rule of now is loaded once more */
static function ApplyAgain()
{
	if ( default.Applied != "" )
	{
		default.Applied = "";
		StaticSaveConfig();
	}
}

/* ---------------------------------------------------------------- changing the rules */

static function SetEnabled( CD_Survival G, bool bOn, string Who )
{
	if ( default.bEnabled == bOn )
	{
		return;
	}
	default.bEnabled = bOn;
	default.Applied = "";     // turned on again: the rule of now is loaded again
	StaticSaveConfig();
	NoteChange( G, Who, bOn ? "off" : "on", bOn ? "on" : "off" );
}

static function NoteChange( CD_Survival G, string Who, string Before, string After )
{
	if ( G != None && G.SettingsHistory != None )
	{
		G.SettingsHistory.Add( Who, "Schedule", Before, After );
	}
}

/* All the rules at once; Bad: the number (from 1) of the first that is refused, and Why */
static function bool SetRules( CD_Survival G, const out array<string> L, string Who, out int Bad, out string Why )
{
	local string Before, After;
	local int i;

	if ( L.Length > MAX_RULES )
	{
		Bad = MAX_RULES + 1;
		Why = "many";
		return false;
	}
	for ( i = 0; i < L.Length; i++ )
	{
		Why = RuleProblem( G, L[i] );
		if ( Why != "" )
		{
			Bad = i + 1;
			return false;
		}
	}
	JoinArray( default.Rules, Before, " ; " );
	JoinArray( L, After, " ; " );
	if ( Before != After )
	{
		default.Rules = L;
		StaticSaveConfig();
		NoteChange( G, Who, Before == "" ? "none" : Before, After == "" ? "none" : After );
	}
	return true;
}

/* !cdschedule [on|off|add <days> <from> <to> <profile|-> [template]|remove <n>] */
static function string Command( CD_Survival G, const out array<string> P, string Who )
{
	local array<string> L;
	local string Why;
	local int n;

	L = default.Rules;
	switch ( Locs( P[0] ) )
	{
		case "on":
		case "off":
			SetEnabled( G, P[0] ~= "on", Who );
			return Text( G );
		case "add":
			if ( P.Length < 5 )
			{
				break;
			}
			// first in the list, so it wins over the rules for the rest of the time
			L.InsertItem( 0, Locs( P[1] ) $ "|" $ P[2] $ "|" $ P[3] $ "|" $ ( P[4] == "-" ? "" : P[4] ) $ "|" $ ( P.Length > 5 ? Locs( P[5] ) : "" ) );
			// only the new one is checked: an old rule that no longer works must not block it
			Why = ( L.Length > MAX_RULES ) ? "many" : RuleProblem( G, L[0] );
			if ( Why != "" )
			{
				return "<local>CD_Schedule.BadRuleMsg|@Why_" $ Why $ "</local>";
			}
			default.Rules = L;
			StaticSaveConfig();
			NoteChange( G, Who, "none", L[0] );
			return Text( G );
		case "remove":
			n = P.Length > 1 ? int( P[1] ) : 0;
			if ( n < 1 || n > L.Length )
			{
				break;
			}
			// not through SetRules: a rule that no longer works must not keep another from being removed
			NoteChange( G, Who, L[n - 1], "removed" );
			default.Rules.Remove( n - 1, 1 );
			StaticSaveConfig();
			return Text( G );
	}
	return "<local>CD_Schedule.UsageMsg</local>";
}

/* ---------------------------------------------------------------- showing it */

/* "hard", "chaos", "hard + chaos" */
static function string What( const out ScheduleRule R )
{
	return R.Profile $ ( ( R.Profile != "" && R.Template != "" ) ? " + " : "" ) $ R.Template;
}

static function string DaysText( const out ScheduleRule R )
{
	local string S;
	local int k, n;

	for ( k = 0; k < 7; k++ )
	{
		if ( R.On[k] != 0 )
		{
			S $= ( n > 0 ? "/" : "" ) $ "<local>CD_Schedule.Day" $ k $ "</local>";
			n++;
		}
	}
	return ( n == 7 ) ? "<local>CD_Schedule.DayAll</local>" : S;
}

/* !cdschedule: now, next and the rules */
static function string Text( CD_Survival G )
{
	local ScheduleRule R;
	local string S, Slot, Why;
	local int i, In, M, DayNo;

	if ( default.Rules.Length == 0 )
	{
		return "<local>CD_Schedule.NoneMsg</local>";
	}
	M = WeekMinute( G.WorldInfo, DayNo );
	S = "<local>CD_Schedule.HeadMsg|@Day" $ ( M / DAY ) $ "|" $ TimeText( M % DAY ) $ "</local>";
	if ( !default.bEnabled )
	{
		S $= "\n<local>CD_Schedule.OffMsg</local>";
	}
	else
	{
		S $= "\n" $ ( ( Current( G.WorldInfo, R, Slot ) != INDEX_NONE ) ? "<local>CD_Schedule.NowMsg|" $ What( R ) $ "</local>" : "<local>CD_Schedule.NowNoneMsg</local>" );
		i = NextChange( G.WorldInfo, R, In );
		if ( In > 0 )
		{
			M = ( M + In ) % WEEK;
			S $= "\n<local>CD_Schedule." $ ( ( i != INDEX_NONE ) ? "NextMsg" : "NextNoneMsg" ) $ "|@Day" $ ( M / DAY ) $ "|" $ TimeText( M % DAY )
				$ ( ( i != INDEX_NONE ) ? "|" $ What( R ) : "" ) $ "</local>";
		}
	}
	for ( i = 0; i < default.Rules.Length && i < MAX_RULES; i++ )
	{
		Why = RuleProblem( G, default.Rules[i] );
		if ( Read( default.Rules[i], R, Slot ) )
		{
			S $= "\n" $ ( i + 1 ) $ ". " $ DaysText( R ) $ " " $ TimeText( R.From ) $ "-" $ TimeText( ( R.From + R.Length ) % DAY ) $ " " $ What( R );
		}
		else
		{
			S $= "\n" $ ( i + 1 ) $ ". " $ Repl( default.Rules[i], "|", " " );
		}
		S $= ( Why != "" ) ? " (<local>CD_Schedule.Why_" $ Why $ "</local>)" : "";
	}
	return S;
}

/* For the status API and the WebAdmin: on, the server's clock, now's rule and the next change */
static function string JSON( CD_Survival G )
{
	local ScheduleRule R;
	local string S, Slot;
	local int i, In, M, DayNo;

	M = WeekMinute( G.WorldInfo, DayNo );
	S = "{\"on\": " $ ( default.bEnabled ? "true" : "false" ) $ ", \"day\": " $ ( M / DAY ) $ ", \"time\": \"" $ TimeText( M % DAY ) $ "\", \"now\": ";
	i = Current( G.WorldInfo, R, Slot );
	S $= ( i != INDEX_NONE ) ? "{\"rule\": " $ ( i + 1 ) $ ", \"profile\": " $ class'CD_AdminV2'.static.JS( R.Profile ) $ ", \"template\": "
		$ class'CD_AdminV2'.static.JS( R.Template ) $ ", \"loaded\": " $ ( Slot == default.Applied ? "true" : "false" ) $ "}" : "null";
	S $= ", \"next\": ";
	if ( default.bEnabled )
	{
		i = NextChange( G.WorldInfo, R, In );
	}
	if ( In > 0 )
	{
		M = ( M + In ) % WEEK;
		S $= "{\"in\": " $ In $ ", \"day\": " $ ( M / DAY ) $ ", \"time\": \"" $ TimeText( M % DAY ) $ "\", \"rule\": " $ ( i + 1 )
			$ ", \"profile\": " $ class'CD_AdminV2'.static.JS( ( i != INDEX_NONE ) ? R.Profile : "" ) $ ", \"template\": "
			$ class'CD_AdminV2'.static.JS( ( i != INDEX_NONE ) ? R.Template : "" ) $ "}";
	}
	else
	{
		S $= "null";
	}
	return S $ "}";
}

defaultproperties
{
	DayIds(0)="mon"
	DayIds(1)="tue"
	DayIds(2)="wed"
	DayIds(3)="thu"
	DayIds(4)="fri"
	DayIds(5)="sat"
	DayIds(6)="sun"
}
