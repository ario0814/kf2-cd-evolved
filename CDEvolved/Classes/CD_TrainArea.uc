//=============================================================================
// Solo practice: the areas of a practice map (KF-CDTrainingCenter).
//
// A practice map has target points whose Tag says what they are:
//   CDTC_<AREA>_PLAYER_01 ..      where the players stand, and the way they face
//   CDTC_<AREA>_ZED_01 ..         where the zeds come
//   CDTC_<AREA>_ZED_10M_01 ..     the same at one distance (RANGE, TAKEDOWN)
// Which distances there are is read from the map too; the window shows those.
// An area can be chosen when it has at least one place for a player and one for
// a zed; the number of points is not fixed, so the map can change. On a map
// without them this class is not kept, and drills start where the player stands.
//
// The range has still targets ("RANGE") or ones that slide from side to side
// ("RANGE_MOVE", the same places). Players go back to where they were when the
// practice is over: some rooms have no door.
//=============================================================================
class CD_TrainArea extends Info;

const SWING = 300.0;       // units to each side
const SWING_TIME = 4.0;    // seconds there and back
const DRIFT = 1.0;
const STRAY = 200.0;

struct TrainSpot
{
	var string Area;
	var int Meters;        // 0: one distance only
	var int Slot;
	var bool bPlayer;
	var Actor Where;
};

struct StillZed
{
	var KFPawn_Monster Zed;
	var vector Home;
	var vector Side;       // sideways for one that slides, 0 for one that stands
	var float Began;
};

/* Where a player was before the first run */
struct WayBack
{
	var CD_PlayerController PC;
	var vector Loc;
	var int Yaw;
};

var array<WayBack> Ways;
var array<TrainSpot> Spots;
var array<string> Found;   // the areas that can be chosen
var array<StillZed> Still;
var const array<string> Areas; // the ones this version knows, in the order of the window

/* Reads the map once. Returns whether there is an area to choose */
function bool ReadMap()
{
	local TargetPoint T;
	local string S;
	local int i;

	Spots.Length = 0;
	Found.Length = 0;
	foreach WorldInfo.AllActors( class'TargetPoint', T )
	{
		S = Caps( string( T.Tag ) );
		if ( Left( S, 5 ) != "CDTC_" )
		{
			continue;
		}
		S = Mid( S, 5 );
		for ( i = 0; i < Areas.Length; i++ )
		{
			if ( Left( S, Len( Areas[i] ) + 1 ) == ( Areas[i] $ "_" ) )
			{
				ReadSpot( Areas[i], Mid( S, Len( Areas[i] ) + 1 ), T );
				break;
			}
		}
	}
	for ( i = 0; i < Areas.Length; i++ )
	{
		if ( Count( Areas[i], true ) > 0 && Count( Areas[i], false ) > 0 )
		{
			Found.AddItem( Areas[i] );
		}
	}
	return Found.Length > 0;
}

/* "PLAYER_01", "ZED_01" or "ZED_10M_01"; anything else is not a place */
function ReadSpot( string Area, string What, Actor Where )
{
	local array<string> F;
	local TrainSpot S;
	local int i;

	ParseStringIntoArray( What, F, "_", true );
	if ( F.Length < 2 || F.Length > 3 || ( F[0] != "PLAYER" && F[0] != "ZED" ) )
	{
		return;
	}
	S.Area = Area;
	S.bPlayer = F[0] == "PLAYER";
	S.Slot = int( F[F.Length - 1] );
	S.Meters = ( F.Length == 3 && Right( F[1], 1 ) == "M" ) ? int( F[1] ) : 0;
	S.Where = Where;
	if ( S.Slot < 1 || ( F.Length == 3 && S.Meters == 0 ) )
	{
		return;
	}
	for ( i = 0; i < Spots.Length && Spots[i].Slot <= S.Slot; i++ ) {}
	Spots.InsertItem( i, S );
}

function int Count( string Area, bool bPlayer )
{
	local int i, N;

	for ( i = 0; i < Spots.Length; i++ )
	{
		if ( Spots[i].Area == Area && Spots[i].bPlayer == bPlayer )
		{
			N++;
		}
	}
	return N;
}

function bool Has( string Area )
{
	return Found.Find( Base( Area ) ) != INDEX_NONE && ( !Moves( Area ) || Base( Area ) == "RANGE" );
}

static function bool Moves( string Area )
{
	return Right( Area, 5 ) ~= "_MOVE";
}

/* "RANGE_MOVE" -> "RANGE" */
static function string Base( string Area )
{
	return Caps( Moves( Area ) ? Left( Area, Len( Area ) - 5 ) : Area );
}

/* For the window: "TAKEDOWN:5,10,20,30|RANGE:...|RANGE_MOVE:...|MELEE:~4-13|..." The distances to choose from, or
   after "~" how far the zeds are where there is no choice */
function string ListText()
{
	local string S, Rows;
	local int i;

	for ( i = 0; i < Found.Length; i++ )
	{
		Rows = RowsOf( Found[i] );
		S $= ( i > 0 ? "|" : "" ) $ Found[i] $ ":" $ Rows;
		if ( Found[i] == "RANGE" )
		{
			S $= "|RANGE_MOVE:" $ Rows;
		}
	}
	return S;
}

function string RowsOf( string Area )
{
	local array<int> Rows;
	local Actor P;
	local string S;
	local int i, k, D, Near, Far;

	P = PlayerSpot( Area, 0 );
	Near = MaxInt;
	for ( i = 0; i < Spots.Length; i++ )
	{
		if ( Spots[i].Area != Area || Spots[i].bPlayer )
		{
			continue;
		}
		D = Round( VSize2D( Spots[i].Where.Location - P.Location ) / 100.0 );
		Near = Min( Near, D );
		Far = Max( Far, D );
		if ( Spots[i].Meters > 0 && Rows.Find( Spots[i].Meters ) == INDEX_NONE )
		{
			for ( k = 0; k < Rows.Length && Rows[k] < Spots[i].Meters; k++ ) {}
			Rows.InsertItem( k, Spots[i].Meters );
		}
	}
	if ( Rows.Length == 0 )
	{
		return "~" $ Near $ ( Far > Near ? "-" $ Far : "" );
	}
	for ( i = 0; i < Rows.Length; i++ )
	{
		S $= ( i > 0 ? "," : "" ) $ Rows[i];
	}
	return S;
}

/* The place of player Index (from 0) in this area; None when there are fewer */
function Actor PlayerSpot( string Area, int Index )
{
	local int i;

	for ( i = 0; i < Spots.Length; i++ )
	{
		if ( Spots[i].Area == Area && Spots[i].bPlayer && Index-- == 0 )
		{
			return Spots[i].Where;
		}
	}
	return None;
}

/* The place of zed Index (from 0): in the row nearest to Meters where the area has rows. None: the module finds one itself */
function Actor ZedSpot( string Area, int Meters, int Index )
{
	local int i, Row;

	Row = NearestRow( Area, Meters );
	for ( i = 0; i < Spots.Length; i++ )
	{
		if ( Spots[i].Area == Area && !Spots[i].bPlayer && Spots[i].Meters == Row && Index-- == 0 )
		{
			return Spots[i].Where;
		}
	}
	return None;
}

/* The distance the area really has: the drill is named after it, not after what was asked for. 0: no rows */
function int NearestRow( string Area, int Meters )
{
	local int i, Row;

	Row = -1;
	for ( i = 0; i < Spots.Length; i++ )
	{
		if ( Spots[i].Area == Area && !Spots[i].bPlayer && ( Row < 0 || Abs( Spots[i].Meters - Meters ) < Abs( Row - Meters ) ) )
		{
			Row = Spots[i].Meters;
		}
	}
	return Max( Row, 0 );
}

/* Every living player to their place, First to the first one. bStrayed: only those who walked away since */
function PutPlayers( string Area, CD_PlayerController First, bool bStrayed )
{
	local CD_PlayerController PC;
	local int N;

	Area = Base( Area );
	PutPlayer( First, Area, 0, bStrayed );
	foreach WorldInfo.AllControllers( class'CD_PlayerController', PC )
	{
		if ( PC != First && KFPawn_Human( PC.Pawn ) != None && PC.Pawn.IsAliveAndWell() )
		{
			N++;
			PutPlayer( PC, Area, N, bStrayed );
		}
	}
}

/* Facing the zeds. The pawn and what it carries stay */
function PutPlayer( CD_PlayerController PC, string Area, int Index, bool bStrayed )
{
	local Actor Spot;
	local WayBack W;

	Spot = PlayerSpot( Area, Index );
	if ( Spot == None || PC == None || PC.Pawn == None || !PC.Pawn.IsAliveAndWell()
		|| ( bStrayed && VSize( PC.Pawn.Location - Spot.Location ) < STRAY ) )
	{
		return;
	}
	if ( Ways.Find( 'PC', PC ) == INDEX_NONE )
	{
		W.PC = PC;
		W.Loc = PC.Pawn.Location;
		W.Yaw = PC.Rotation.Yaw;
		Ways.AddItem( W );
	}
	PlaceAt( PC, Spot.Location, Spot.Rotation.Yaw );
}

/* The practice is over: back to where they were */
function SendBack()
{
	local int i;

	for ( i = 0; i < Ways.Length; i++ )
	{
		if ( Ways[i].PC != None && Ways[i].PC.Pawn != None && Ways[i].PC.Pawn.IsAliveAndWell() )
		{
			PlaceAt( Ways[i].PC, Ways[i].Loc, Ways[i].Yaw );
		}
	}
	Ways.Length = 0;
}

function bool PlaceAt( CD_PlayerController PC, vector Loc, int Yaw )
{
	local rotator R;

	if ( !PC.Pawn.SetLocation( Loc ) )
	{
		return false;
	}
	R.Yaw = Yaw;
	PC.Pawn.Velocity = vect(0,0,0);
	PC.Pawn.SetRotation( R );
	PC.SetRotation( R );
	PC.ClientSetRotation( R );
	return true;
}

/* ---------------------------------------------------------------- targets that do not attack */

/* The zeds of the range stand still, or slide: call it for each one after it came */
function Hold( KFPawn_Monster Z, bool bMoving )
{
	local StillZed S;
	local vector X, Y, Up;

	if ( Z == None )
	{
		return;
	}
	S.Zed = Z;
	S.Home = Z.Location;
	S.Began = WorldInfo.TimeSeconds;
	if ( bMoving )
	{
		GetAxes( Z.Rotation, X, Y, Up );
		S.Side = Y;
	}
	Still.AddItem( S );
	Freeze( Z );
	SetTimer( 0.025, true, 'MoveStill' );
}

function Freeze( KFPawn_Monster Z )
{
	local KFAIController AI;

	AI = KFAIController( Z.Controller );
	if ( AI != None )
	{
		AI.bCanTeleportCloser = false;
		// the game kills or moves a zed that has not got anywhere for five seconds
		AI.StuckCheckInterval = 3600.0;
		AI.StuckPossiblityThreshhold = 1000000.0;
		AI.DoPauseAI( 3600.0, true, true, false );
	}
}

function MoveStill()
{
	local vector Want;
	local int i;

	for ( i = Still.Length - 1; i >= 0; i-- )
	{
		if ( Still[i].Zed == None || Still[i].Zed.bDeleteMe || !Still[i].Zed.IsAliveAndWell() )
		{
			Still.Remove( i, 1 );
			continue;
		}
		Want = Still[i].Home + Still[i].Side * SWING * Sin( 2.0 * Pi * ( WorldInfo.TimeSeconds - Still[i].Began ) / SWING_TIME );
		Want.Z = Still[i].Zed.Location.Z;
		if ( VSizeSq( Still[i].Side ) > 0.0 )
		{
			Still[i].Zed.Move( Want - Still[i].Zed.Location );
		}
		else if ( VSize2D( Still[i].Zed.Location - Still[i].Home ) > DRIFT )
		{
			// a stumble moved it, and may have woken it
			Still[i].Zed.SetLocation( Want );
			Still[i].Zed.Velocity = vect(0,0,0);
			Freeze( Still[i].Zed );
		}
	}
	if ( Still.Length == 0 )
	{
		ClearTimer( 'MoveStill' );
	}
}

/* From the module's EndDrill */
function Release()
{
	Still.Length = 0;
	ClearTimer( 'MoveStill' );
}

defaultproperties
{
	Areas(0)="TAKEDOWN"
	Areas(1)="RANGE"
	Areas(2)="MELEE"
	Areas(3)="LANE_STRAIGHT"
	Areas(4)="LANE_CORNER"
	Areas(5)="LANE_MULTI"
	Areas(6)="LANE_HEIGHT"
}
