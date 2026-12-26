//=============================================================================
// Solo practice: the loop. One or more drills again and again, in order or at
// random, with a rest between them, and the score of each run.
//
// Spawned by CD_Module_Training for the template "free" only (not by
// CD_Module_Cert, which extends it). The module still places the zeds, watches
// them and saves the player; it calls RepEnded when a run is over, and the loop
// asks for the next one with Module.RunDrill.
//
// Every run starts with full health, armor, magazines, spare ammo and grenades,
// so runs can be compared; that is not an aid. Runs with an aid that changes
// the result (god mode, healing in the run, cheats) show a score "for
// reference" and are not kept. Ammo that refills during the run is kept apart.
//
// A course (CD_TrainCourse) is a loop of three drills played with lent weapons:
// they are lent when it begins and go back in EndLoop, the only way out of a
// loop. Its runs have their own keys, and enough cleared ones pass the level.
//=============================================================================
class CD_TrainLoop extends Info
	DependsOn( CD_Module_Training, CD_TrainRecord, CD_TrainCourse, CD_GameReplicationInfo );

const MAX_DRILLS = 5;
const MAX_REPS = 999;
const FIRST_REST = 3.0;
const ONE_REST = 2.0;       // a single drill, as before the loop
const REP_LIMIT = 120.0;   // seconds: a zed that got stuck does not stop the loop
const SAVE_EVERY = 5;

enum ELoopPhase
{
	LP_Idle,
	LP_Rest,               // the next run starts when the clock runs out
	LP_Running,
	LP_Paused
};

struct LoopDrill
{
	var array<string> Kinds;
	var int Count, Meters;
};

/* What is kept about one player for the length of the loop */
struct LoopPlayer
{
	var CD_PlayerController PC;
	var bool bAssist;      // this run is for reference
	var bool bAmmo;        // the ammo aid was on at some point of this run
	var string Key;        // what this run is compared with
	var TrainStats Stats;  // read once per run, before it
	var int Last;          // the score of the run that just ended, -1 none
	var int Sum, Passed;   // for the summary
	var int Top;
	var string Text;       // the score of the run that just ended, for the module's report
};

var CD_Module_Training Module;
var CD_PlayerController Caller;
var array<LoopDrill> Drills;
var array<LoopPlayer> Players;
var ELoopPhase Phase;
var int Reps;              // 0: no end
var int Rep;               // the run being played, or the last one; from 1
var int Rest;
var string Area;           // CD_TrainArea, "": where the player stands
var bool bPlaced;          // in this rest the players have been put on their places
var bool bRandom, bStopWhenDown, bPauseNext;
var int Cur;               // in Drills
var float RestEnds, RunBegan;
var int Runs, Passes;
var bool bHeld;            // it waits only because its player has the window open
var bool bUnsaved;         // runs that are not in the file yet
var int Course;            // the level being played, 0: free practice. Only the caller borrows and passes
var name CoursePerk;
var int CoursePasses;      // cleared without an aid
var bool bCoursePassed;
var bool bLoop;            // false: a single drill (the old !cdtrain sc 1 10)

/* ---------------------------------------------------------------- start and stop */

/* "reps,rest,random,stopdown,area/zeds:count:meters/..." from the window, or a course: "reps,rest,0,0,,level",
   of which only the level counts. Returns the reply */
function string StartText( CD_PlayerController PC, string Text )
{
	local array<string> L, F;
	local array<LoopDrill> List;
	local LoopDrill D;
	local int i;

	if ( class'CD_TrainCourse'.static.LevelOf( Text ) != 0 )
	{
		return StartCourse( PC, class'CD_TrainCourse'.static.LevelOf( Text ) );
	}
	ParseStringIntoArray( Text, L, "/", true );
	if ( L.Length < 2 || L.Length > MAX_DRILLS + 1 )
	{
		return "<local>CD_Module_Training.UsageMsg</local>";
	}
	for ( i = 1; i < L.Length; i++ )
	{
		if ( !ReadDrill( L[i], D ) )
		{
			return "<local>CD_Module_Training.UsageMsg</local>";
		}
		List.AddItem( D );
	}
	ParseStringIntoArray( L[0], F, ",", false );
	F.Length = 5;
	EndLoop( false );
	Drills = List;
	SetArea( F[4] );
	Reps = Clamp( int( F[0] ), 0, MAX_REPS );
	Rest = Clamp( int( F[1] ), 2, 10 );
	bRandom = F[2] == "1" && Drills.Length > 1;
	bStopWhenDown = F[3] == "1";
	bLoop = true;
	Course = 0;
	return Begin( PC );
}

/* A level of the course of the perk PC has now, with the weapons it lends */
function string StartCourse( CD_PlayerController PC, int Level )
{
	local CourseLevel L;
	local array< class<KFWeapon> > Weapons;
	local LoopDrill D;
	local string S;
	local int i;

	if ( !class'CD_TrainCourse'.static.Read( PerkOf( PC ), Level, L, Weapons ) )
	{
		return "<local>CD_TrainCourse.NoCourseMsg</local>";
	}
	EndLoop( false );
	Drills.Length = 0;
	for ( i = 0; i < L.Drills.Length; i++ )
	{
		ReadDrill( L.Drills[i], D );
		Drills.AddItem( D );
	}
	SetArea( L.Area );
	Reps = class'CD_TrainCourse'.const.RUNS;
	Rest = class'CD_TrainCourse'.const.REST;
	bRandom = false;
	bStopWhenDown = false;
	bLoop = true;
	Course = Level;
	CoursePerk = PerkOf( PC );
	S = Begin( PC );
	if ( Phase == LP_Idle )
	{
		return S;
	}
	Module.LendWeapons( PC, Weapons, true );
	LogInternal( "Training: course " $ CoursePerk $ " " $ Level, 'CD' );
	return "<local>CD_TrainCourse.StartMsg|@Level" $ Level $ "|" $ Reps $ "|" $ class'CD_TrainCourse'.const.NEEDED $ "</local>";
}

/* An area of the practice map; the takedown room when there is none in S. Any other map has none: where the player stands */
function SetArea( string S )
{
	local int i;

	Area = AreaFor( S );
	for ( i = 0; i < Drills.Length; i++ )
	{
		Drills[i].Meters = MetersIn( Area, Drills[i].Meters );
	}
}

function string AreaFor( string S )
{
	if ( Module.Areas == None )
	{
		return "";
	}
	return Module.Areas.Has( S ) ? Caps( S ) : ( Module.Areas.Has( "TAKEDOWN" ) ? "TAKEDOWN" : "" );
}

/* A drill is named and scored by the distance there is, not by the one asked for */
function int MetersIn( string InArea, int Meters )
{
	return InArea == "" ? Meters : Module.Areas.NearestRow( class'CD_TrainArea'.static.Base( InArea ), Meters );
}

function bool ReadDrill( string S, out LoopDrill D )
{
	local array<string> F;

	ParseStringIntoArray( S, F, ":", false );
	F.Length = 3;
	D.Kinds.Length = 0;
	ParseStringIntoArray( Caps( F[0] ), D.Kinds, "+", true );
	if ( !Module.GoodKinds( D.Kinds ) )
	{
		return false;
	}
	D.Count = Clamp( int( F[1] ), 1, class'CD_Module_Training'.const.MAX_ZEDS );
	D.Meters = Clamp( int( F[2] ), 3, 40 );
	return true;
}

/* The same again: the last loop, or the last single drill */
function string Again( CD_PlayerController PC )
{
	if ( Drills.Length == 0 )
	{
		return "<local>CD_Module_Training.UsageMsg</local>";
	}
	if ( Course > 0 )
	{
		return StartCourse( PC, Course );
	}
	EndLoop( false );
	return Begin( PC );
}

/* !cdtrain loop: the last loop, or the last single drill 10 times, or one Scrake 10 times */
function string LoopLast( CD_PlayerController PC )
{
	if ( bLoop )
	{
		return Again( PC );
	}
	EndLoop( false );
	if ( Drills.Length == 0 )
	{
		Drills.Length = 1;
		Drills[0].Kinds.AddItem( "SC" );
		Drills[0].Count = 1;
		Drills[0].Meters = 10;
		SetArea( "" );
	}
	bLoop = true;
	Reps = 10;
	Rest = 3;
	return Begin( PC );
}

/* The reply when it starts */
function string StartedText()
{
	local string S;
	local int i;

	for ( i = 0; i < Drills.Length; i++ )
	{
		S $= ( i > 0 ? " / " : "" ) $ LabelOf( i );
	}
	if ( !bLoop )
	{
		return "<local>CD_Module_Training.ReadyMsg|" $ S $ "</local>";
	}
	return Reps > 0 ? "<local>CD_TrainLoop.StartMsg|" $ S $ "|" $ Reps $ "</local>" : "<local>CD_TrainLoop.EndlessMsg|" $ S $ "</local>";
}

/* "SC+FP x2, 15m" */
function string LabelOf( int i )
{
	return class'CD_Module_Training'.static.NameDrill( Drills[i].Kinds, Drills[i].Count, Drills[i].Meters );
}

/* One drill, once: the words of !cdtrain as before, scored like the others */
function string StartOne( CD_PlayerController PC, array<string> Kinds, int Count, int Meters )
{
	EndLoop( false );
	Area = "";
	Drills.Length = 1;
	Drills[0].Kinds = Kinds;
	Drills[0].Count = Count;
	Drills[0].Meters = Meters;
	Reps = 1;
	Rest = 3;
	bRandom = false;
	bStopWhenDown = false;
	bLoop = false;
	Course = 0;
	return Begin( PC );
}

function string Begin( CD_PlayerController PC )
{
	if ( !Module.InTrader() )
	{
		return "<local>CD_Module_Training.TraderOnlyMsg</local>";
	}
	if ( PC == None || PC.Pawn == None || !PC.Pawn.IsAliveAndWell() )
	{
		return "<local>CD_Module_Training.PlayersOnlyMsg</local>";
	}
	Caller = PC;
	Players.Length = 0;
	Rep = 0;
	Runs = 0;
	Passes = 0;
	CoursePasses = 0;
	bCoursePassed = false;
	bPauseNext = false;
	bHeld = false;
	Cur = bRandom ? Rand( Drills.Length ) : 0;
	RestFor( bLoop ? FIRST_REST : ONE_REST );
	SetTimer( 0.25, true, 'Tick4' );
	return StartedText();
}

/* bTell: the player asked for it or the loop is done; false: something else takes its place */
function EndLoop( bool bTell )
{
	local bool bWas;

	bWas = Phase != LP_Idle;
	Phase = LP_Idle;
	ClearTimer( 'Tick4' );
	ClearTimer( 'Finish' );
	if ( !bWas )
	{
		return;
	}
	Module.EndDrill();
	if ( Module.Areas != None )
	{
		Module.Areas.SendBack();
	}
	Module.GiveBackAll( true );
	Save();
	if ( bTell )
	{
		Summary();
	}
	Module.Publish();
}

/* The window opens: the loop waits until it closes, unless it was held already */
function Hold( CD_PlayerController PC )
{
	if ( PC == Caller && Phase != LP_Idle && Phase != LP_Paused && !bPauseNext )
	{
		bHeld = true;
		Pause();
	}
}

function Release( CD_PlayerController PC )
{
	if ( PC == Caller && bHeld )
	{
		Resume();
	}
}

/* The Next button: leaves this run without a score, or the rest before the next one */
function string Skip()
{
	if ( Phase == LP_Idle )
	{
		return "<local>CD_TrainLoop.NotOnMsg</local>";
	}
	bPauseNext = false;
	bHeld = false;
	if ( Phase == LP_Running )
	{
		RestFor( FIRST_REST );
		Module.EndDrill();
		if ( Reps > 0 && Rep >= Reps )
		{
			EndLoop( true );
			return "";
		}
	}
	RestFor( FIRST_REST );
	Module.Publish();
	return "";
}

/* From "pause" or Hold: the run being played goes on, the next one waits */
function Pause()
{
	if ( Phase == LP_Rest )
	{
		Phase = LP_Paused;
		Save();
	}
	else if ( Phase == LP_Running )
	{
		bPauseNext = true;
	}
	Module.Publish();
}

/* !cdtrain pause: holds the loop, or lets it go on */
function string TogglePause()
{
	if ( Phase == LP_Idle )
	{
		return "<local>CD_TrainLoop.NotOnMsg</local>";
	}
	if ( Phase == LP_Paused || bPauseNext )
	{
		Resume();
		return "<local>CD_TrainLoop.ResumedMsg</local>";
	}
	Pause();
	return "<local>CD_TrainLoop.PausedMsg</local>";
}

function Resume()
{
	bPauseNext = false;
	bHeld = false;
	if ( Phase == LP_Paused )
	{
		RestFor( FIRST_REST );
	}
	Module.Publish();
}

function bool IsOn()
{
	return Phase != LP_Idle;
}

function RestFor( float Secs )
{
	Phase = LP_Rest;
	bPlaced = false;
	RestEnds = WorldInfo.TimeSeconds + Secs;
}

/* Writing the file can be felt: not after every run */
function Save()
{
	if ( bUnsaved )
	{
		bUnsaved = false;
		class'CD_TrainRecord'.static.StaticSaveConfig();
	}
}

function PlayerGone( Controller C )
{
	local int i;

	i = Players.Find( 'PC', CD_PlayerController( C ) );
	if ( i != INDEX_NONE )
	{
		Players.Remove( i, 1 );
	}
	if ( Caller == C )
	{
		Caller = None;
		EndLoop( false );
	}
}

/* ---------------------------------------------------------------- the runs */

function Tick4()
{
	local int i;

	if ( Phase == LP_Idle )
	{
		return;
	}
	if ( Course > 0 && Caller != None && PerkOf( Caller ) != CoursePerk )
	{
		EndLoop( true );
		Caller.LocalizedClientMessage( "<local>CD_TrainCourse.PerkChangedMsg</local>" );
		return;
	}
	if ( Phase == LP_Paused )
	{
		return;
	}
	if ( !Module.InTrader() || Caller == None || Caller.PlayerReplicationInfo == None || Caller.PlayerReplicationInfo.bOnlySpectator )
	{
		EndLoop( false );
		return;
	}
	if ( Phase == LP_Rest )
	{
		// here and not when the run ended: that may be inside a damage call. The rest is the time to look around
		if ( !bPlaced && Area != "" )
		{
			Module.Areas.PutPlayers( Area, Caller, false );
		}
		bPlaced = true;
		if ( WorldInfo.TimeSeconds >= RestEnds )
		{
			NextRun();
		}
		else
		{
			// the clock on the HUD
			Module.Publish();
		}
		return;
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		CheckAids( i );
	}
	if ( WorldInfo.TimeSeconds - RunBegan >= REP_LIMIT )
	{
		Module.RanOut();
	}
}

function CheckAids( int i )
{
	if ( Players[i].PC != None )
	{
		Players[i].bAssist = Players[i].bAssist || Module.Cheated( Players[i].PC );
		Players[i].bAmmo = Players[i].bAmmo || Module.AmmoUsers.Find( Players[i].PC ) != INDEX_NONE;
	}
}

/* The Heal button during a run */
function NoteAssist( CD_PlayerController PC )
{
	local int i;

	i = Players.Find( 'PC', PC );
	if ( Phase == LP_Running && i != INDEX_NONE )
	{
		Players[i].bAssist = true;
	}
}

function NextRun()
{
	local CD_PlayerController PC;
	local int i;

	if ( Caller.Pawn == None || !Caller.Pawn.IsAliveAndWell() )
	{
		EndLoop( true );
		return;
	}
	if ( Rep > 0 )
	{
		// at random: any other one, never the same twice in a row
		Cur = ( Cur + ( bRandom ? 1 + Rand( Drills.Length - 1 ) : 1 ) ) % Drills.Length;
	}
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( KFPawn_Human( PC.Pawn ) != None && PC.Pawn.IsAliveAndWell() )
		{
			Restock( PC );
			i = Players.Find( 'PC', PC );
			if ( i == INDEX_NONE )
			{
				i = Players.Length;
				Players.Add( 1 );
				Players[i].PC = PC;
				Players[i].Top = -1;
			}
			Players[i].bAssist = false;
			Players[i].bAmmo = false;
			Players[i].Last = -1;
			CheckAids( i );
		}
	}
	if ( Area != "" )
	{
		Module.Areas.PutPlayers( Area, Caller, true );
	}
	Rep++;
	if ( !Module.RunDrill( Caller, Drills[Cur].Kinds, Drills[Cur].Count, Drills[Cur].Meters ) )
	{
		// no room here: the module has said so
		Rep--;
		EndLoop( Runs > 0 );
		return;
	}
	Phase = LP_Running;
	RunBegan = WorldInfo.TimeSeconds;
	for ( i = 0; i < Players.Length; i++ )
	{
		Players[i].Key = KeyFor( Players[i].PC, DrillText(), Module.Team.Length, Players[i].bAmmo );
		Players[i].Stats = class'CD_TrainRecord'.static.GetStats( Players[i].Key );
	}
	Module.Publish();
}

/* "SC+FP x2, 15m"; with fewer zeds than asked for it is another drill */
function string DrillText()
{
	return class'CD_Module_Training'.static.NameDrill( Drills[Cur].Kinds, Module.Targets.Length, Drills[Cur].Meters );
}

function name PerkOf( CD_PlayerController PC )
{
	return ( PC != None && PC.GetPerk() != None ) ? PC.GetPerk().Class.Name : 'None';
}

function string KeyFor( CD_PlayerController PC, string Drill, int N, bool bAmmo )
{
	return KeyIn( PC, Area, Drill, N, bAmmo, PC == Caller ? Course : 0 );
}

/* A course's runs, with lent weapons, are never compared with the ones of the same drill with own weapons */
function string KeyIn( CD_PlayerController PC, string InArea, string Drill, int N, bool bAmmo, int InCourse )
{
	local UniqueNetId Id;

	Id = PC.PlayerReplicationInfo.UniqueId;
	return class'CD_TrainRecord'.static.MakeKey( class'OnlineSubsystem'.static.UniqueNetIdToString( Id ),
		Drill, WorldInfo.GetMapName( true ), InArea, PerkOf( PC ), Module.Conditions() $ ( InCourse > 0 ? " c" $ InCourse : "" ), N, bAmmo );
}

/* The loop that the window's first button starts again (PC.TrainShown): the key of its drill played last, or of
   its first drill when none has been played with this perk. "" when there is no such loop */
function string ShownKey( CD_PlayerController PC )
{
	local array<string> L, F, Keys;
	local LoopDrill D;
	local CourseLevel C;
	local array< class<KFWeapon> > Weapons;
	local string A, S;
	local int i, Level;

	ParseStringIntoArray( PC.TrainShown, L, "/", true );
	Level = class'CD_TrainCourse'.static.LevelOf( PC.TrainShown );
	if ( Level > 0 && class'CD_TrainCourse'.static.Read( PerkOf( PC ), Level, C, Weapons ) )
	{
		// the drills are the course's own, after its options in L[0]
		L.Length = 1;
		for ( i = 0; i < C.Drills.Length; i++ )
		{
			L.AddItem( C.Drills[i] );
		}
	}
	else
	{
		Level = 0;
	}
	if ( L.Length < 2 )
	{
		return "";
	}
	ParseStringIntoArray( L[0], F, ",", false );
	F.Length = 5;
	A = AreaFor( Level > 0 ? C.Area : F[4] );
	for ( i = 1; i < L.Length && i <= MAX_DRILLS; i++ )
	{
		if ( ReadDrill( L[i], D ) )
		{
			S = class'CD_Module_Training'.static.NameDrill( D.Kinds, D.Count, MetersIn( A, D.Meters ) );
			Keys.AddItem( KeyIn( PC, A, S, 1, false, Level ) );
			Keys.AddItem( KeyIn( PC, A, S, 1, true, Level ) );
		}
	}
	if ( Keys.Length == 0 )
	{
		return "";
	}
	S = class'CD_TrainRecord'.static.NewestOf( Keys );
	return S != "" ? S : Keys[0];
}

/* For the window: this player's numbers of the drill picked in its boxes, of the one being played, or of the one its first button starts again,
   from this match or an earlier one on this map with this perk.
   "drill|best|tenths|runs|passed|recent|before|score,score,...|area|difficulty|difficulties of other records|course", "" for none */
function string ProgressOf( CD_PlayerController PC )
{
	local TrainStats St;
	local string Key, S;
	local int i;

	i = Players.Find( 'PC', PC );
	Key = ( IsOn() && !PC.bTrainChosen ) ? "" : ShownKey( PC );
	if ( Key == "" && i != INDEX_NONE )
	{
		Key = Players[i].Key;
	}
	if ( Key == "" )
	{
		Key = class'CD_TrainRecord'.static.NewestKey( KeyFor( PC, "", 1, false ) );
	}
	if ( Key == "" )
	{
		return "";
	}
	St = class'CD_TrainRecord'.static.GetStats( Key );
	for ( i = 0; i < St.Scores.Length; i++ )
	{
		S $= ( i > 0 ? "," : "" ) $ St.Scores[i];
	}
	return class'CD_TrainRecord'.static.DrillOf( Key ) $ "|" $ St.Best $ "|" $ St.BestTenths $ "|" $ St.Runs $ "|" $ St.Passed
		$ "|" $ St.Recent $ "|" $ St.Before $ "|" $ S $ "|" $ class'CD_TrainRecord'.static.AreaOf( Key )
		$ "|" $ class'CD_TrainRecord'.static.DifficultyOf( Key ) $ "|" $ class'CD_TrainRecord'.static.OtherDifficulties( Key )
		$ "|" $ class'CD_TrainRecord'.static.CourseOf( Key );
}

function string IdOf( CD_PlayerController PC )
{
	local UniqueNetId Id;

	Id = PC.PlayerReplicationInfo.UniqueId;
	return class'OnlineSubsystem'.static.UniqueNetIdToString( Id );
}

/* For the window's course page */
function SendCourses( CD_PlayerController PC )
{
	PC.ClientTrainCourses( !class'CD_TrainRecord'.static.HasAny( IdOf( PC ) ), class'CD_TrainRecord'.static.PassText( IdOf( PC ) ) );
}

/* A cleared run of a course; an aid makes it one for reference only */
function CountCourse()
{
	local int i;

	i = Players.Find( 'PC', Caller );
	if ( Course == 0 || i == INDEX_NONE || Players[i].bAssist )
	{
		return;
	}
	CoursePasses++;
	if ( CoursePasses >= class'CD_TrainCourse'.const.NEEDED && !bCoursePassed )
	{
		bCoursePassed = true;
		class'CD_TrainRecord'.static.AddPass( IdOf( Caller ), CoursePerk, Course, int( Module.Game.GameDifficulty ), TimeStamp() );
		bUnsaved = true;
		LogInternal( "Training: course " $ CoursePerk $ " " $ Course $ " passed", 'CD' );
	}
}

/* The end of a course: passed or not, and what comes next. "" when it was stopped before that was decided */
function string CourseText()
{
	local string S;

	if ( Course == 0 || ( !bCoursePassed && Rep < Reps ) )
	{
		return "";
	}
	S = "|@Level" $ Course $ "|" $ Runs $ "|" $ CoursePasses;
	if ( !bCoursePassed )
	{
		return "<local>CD_TrainCourse.FailMsg" $ S $ "|" $ class'CD_TrainCourse'.const.NEEDED $ "</local>\n";
	}
	S = "<local>CD_TrainCourse.PassMsg" $ S $ "</local>";
	if ( Course < class'CD_TrainCourse'.const.LEVELS )
	{
		S $= " <local>CD_TrainCourse.NextMsg|@Level" $ ( Course + 1 ) $ "</local>";
	}
	return S $ "\n";
}

/* From the module, before it reports and clears Team and Targets: "pass", "down" or "time" */
function RepEnded( string Result )
{
	local int i;

	if ( Phase != LP_Running )
	{
		return;
	}
	Runs++;
	if ( Result == "pass" )
	{
		Passes++;
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		Players[i].Text = "";
		if ( Players[i].PC != None )
		{
			ScoreRun( i, Result, WorldInfo.TimeSeconds - RunBegan );
		}
	}
	if ( Result == "pass" )
	{
		CountCourse();
	}
	if ( Runs % SAVE_EVERY == 0 )
	{
		Save();
	}
	RestFor( Rest );
	if ( ( Reps > 0 && Rep >= Reps ) || ( Result == "down" && bStopWhenDown ) )
	{
		// not inside the damage call that ended the run
		SetTimer( 0.1, false, 'Finish' );
	}
	else if ( bPauseNext )
	{
		bPauseNext = false;
		Pause();
	}
}

function Finish()
{
	EndLoop( bLoop );
}

function ScoreRun( int i, string Result, float Secs )
{
	local TrainRun R;
	local CD_PlayerController PC;
	local int k, Fired, Hit, HeadHits, Hurt;

	PC = Players[i].PC;
	k = Module.Team.Find( 'PC', PC );
	if ( k == INDEX_NONE )
	{
		return;
	}
	CheckAids( i );
	Fired = PC.ShotsFired - Module.Team[k].Fired;
	Hit = PC.ShotsHit - Module.Team[k].Hit;
	HeadHits = PC.ShotsHitHeadshot - Module.Team[k].Head;
	Hurt = Module.Team[k].Hurt;
	R.Score = -1;
	if ( Result == "pass" )
	{
		R.Score = class'CD_TrainRecord'.static.Points( PerkOf( PC ),
			class'CD_TrainRecord'.static.GoalSecs( Drills[Cur].Kinds, Module.Targets.Length ), Secs, Fired, Hit, HeadHits, Hurt );
		Players[i].Last = R.Score;
	}
	// the ammo aid may have been turned on, or the perk changed, after the run began
	R.Key = KeyFor( Players[i].PC, DrillText(), Module.Team.Length, Players[i].bAmmo );
	if ( R.Key != Players[i].Key )
	{
		Players[i].Key = R.Key;
		Players[i].Stats = class'CD_TrainRecord'.static.GetStats( R.Key );
	}
	if ( Result == "pass" )
	{
		Players[i].Text = ScoreText( i, R.Score, Secs );
	}
	if ( Players[i].bAssist )
	{
		return;
	}
	if ( Result == "pass" )
	{
		Players[i].Sum += R.Score;
		Players[i].Passed++;
		Players[i].Top = Max( Players[i].Top, R.Score );
	}
	R.Stamp = TimeStamp();
	R.Result = Result;
	R.Tenths = Round( Secs * 10.0 );
	R.Acc = class'CD_TrainRecord'.static.Share( Hit, Fired );
	R.Head = class'CD_TrainRecord'.static.Share( HeadHits, Hit );
	R.Hurt = Hurt;
	R.Level = ( PC.GetPerk() != None ) ? int( PC.GetPerk().GetLevel() ) : 0;
	R.Weapon = ( PC.Pawn != None && PC.Pawn.Weapon != None ) ? string( PC.Pawn.Weapon.Class.Name ) : "";
	class'CD_TrainRecord'.static.Add( R );
	bUnsaved = true;
}

/* The line of this run: the score, the last one and the best. The module puts it between the time and the shots */
function string ScoreText( int i, int Score, float Secs )
{
	local string S;

	S = "<local>CD_TrainLoop.ScoreMsg|" $ Score $ "</local>";
	if ( Players[i].bAssist )
	{
		return S $ " <local>CD_TrainLoop.ReferenceMsg</local>";
	}
	if ( Players[i].Stats.Best < 0 )
	{
		return S $ " <local>CD_TrainLoop.FirstMsg</local>";
	}
	S $= " <local>CD_TrainLoop.AgainstMsg|" $ Signed( Score - Players[i].Stats.Last ) $ "|" $ Signed( Score - Players[i].Stats.Best ) $ "</local>";
	if ( Score > Players[i].Stats.Best || ( Score == Players[i].Stats.Best && Round( Secs * 10.0 ) < Players[i].Stats.BestTenths ) )
	{
		S $= " <local>CD_Module_Training.NewBestMsg</local>";
	}
	return S;
}

/* What the module adds to its report for this player, "" for nothing */
function string TextFor( CD_PlayerController PC )
{
	local int i;

	i = Players.Find( 'PC', PC );
	return ( i == INDEX_NONE ) ? "" : Players[i].Text;
}

static function string Signed( int N )
{
	return ( N >= 0 ? "+" : "" ) $ N;
}

/* Once, when the loop is over: runs, passed, average and best of this loop */
function Summary()
{
	local int i;

	if ( Runs == 0 )
	{
		return;
	}
	for ( i = 0; i < Players.Length; i++ )
	{
		if ( Players[i].PC != None )
		{
			Players[i].PC.TrainLast = ( Players[i].PC == Caller ? CourseText() : "" ) $ "<local>CD_TrainLoop.SummaryMsg|" $ Runs $ "|" $ Passes $ "|"
				$ ( Players[i].Passed > 0 ? string( Round( float( Players[i].Sum ) / Players[i].Passed ) ) : "-" ) $ "|"
				$ ( Players[i].Top >= 0 ? string( Players[i].Top ) : "-" ) $ "</local>";
			Players[i].PC.LocalizedClientMessage( Players[i].PC.TrainLast );
			SendCourses( Players[i].PC );
			Module.SendState( Players[i].PC );
		}
	}
}

/* Full health, armor, magazines, spare ammo and grenades before every run */
function Restock( CD_PlayerController PC )
{
	local KFWeapon W;

	Module.Heal( PC );
	Module.Refill( PC );
	if ( PC.Pawn.InvManager == None )
	{
		return;
	}
	foreach PC.Pawn.InvManager.InventoryActors( class'KFWeapon', W )
	{
		// a reload that is under way would fill the magazine a second time from the spare ammo; harmless, it is full
		W.AmmoCount[0] = Max( W.AmmoCount[0], W.MagazineCapacity[0] );
		W.AmmoCount[1] = Max( W.AmmoCount[1], W.MagazineCapacity[1] );
		W.ClientForceAmmoUpdate( W.AmmoCount[0], W.SpareAmmoCount[0] );
		W.ClientForceSecondaryAmmoUpdate( W.AmmoCount[1] );
		W.bNetDirty = true;
	}
}

/* ---------------------------------------------------------------- the HUD */

/* The score if every zed died now */
function int ScoreNow()
{
	local CD_PlayerController PC;
	local int k;

	PC = Players[0].PC;
	k = Module.Team.Find( 'PC', PC );
	if ( PC == None || k == INDEX_NONE )
	{
		return -1;
	}
	return class'CD_TrainRecord'.static.Points( PerkOf( PC ), class'CD_TrainRecord'.static.GoalSecs( Drills[Cur].Kinds, Module.Targets.Length ),
		WorldInfo.TimeSeconds - RunBegan, PC.ShotsFired - Module.Team[k].Fired, PC.ShotsHit - Module.Team[k].Hit,
		PC.ShotsHitHeadshot - Module.Team[k].Head, Module.Team[k].Hurt );
}

function AddHUDInfo( out TrainHUDInfo Info )
{
	Info.Score = -1;
	Info.Best = -1;
	Info.Last = -1;
	if ( Phase == LP_Idle )
	{
		return;
	}
	Info.LoopPhase = Phase;
	if ( bLoop )
	{
		// between two runs the next one is shown, during the lead before the first run too
		Info.Rep = ( Phase == LP_Running ) ? Rep : ( Reps > 0 ? Min( Rep + 1, Reps ) : Rep + 1 );
		Info.Reps = Reps;
	}
	if ( Phase == LP_Rest )
	{
		Info.Next = byte( Clamp( FCeil( RestEnds - WorldInfo.TimeSeconds ), 0, 255 ) );
	}
	// one box for everyone: with more players it cannot show each one's own score
	if ( Players.Length == 1 )
	{
		Info.Score = ( Phase == LP_Running ) ? ScoreNow() : Players[0].Last;
		Info.Best = Players[0].Stats.Best;
		Info.Last = Players[0].Stats.Last;
		Info.bReference = Players[0].bAssist;
	}
}

event Destroyed()
{
	Save();
	super.Destroyed();
}

defaultproperties
{
}
