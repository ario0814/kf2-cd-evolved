//=============================================================================
// CD_MMGuide
// How many zeds at once (MaxMonsters, MM) make which difficulty, for 1 to 6
// players. Standard is KF2's own number on Hell on Earth. The welcome screen
// shows it for the players in the room; page/commands/build.js reads the
// numbers below for the beginner's guide (web and in the game).
//=============================================================================
class CD_MMGuide extends Object
	abstract;

const LEVELS = 4;

var const int Easy[6], Standard[6], Hard[6], Expert[6];

/* The number a level starts at. Level: 0 easy, 1 standard, 2 hard, 3 expert */
static function int From( int Level, int Players )
{
	Players = Clamp( Players, 1, 6 ) - 1;
	switch ( Level )
	{
		case 0:  return default.Easy[Players];
		case 1:  return default.Standard[Players];
		case 2:  return default.Hard[Players];
	}
	return default.Expert[Players];
}

/* The level an MM is in, -1 when it is below the first */
static function int LevelOf( int MM, int Players )
{
	local int i;

	for ( i = LEVELS - 1; i >= 0 && MM < From( i, Players ); i-- ) {}
	return i;
}

defaultproperties
{
	Easy(0)=8
	Easy(1)=12
	Easy(2)=24
	Easy(3)=24
	Easy(4)=24
	Easy(5)=24
	Standard(0)=12
	Standard(1)=18
	Standard(2)=32
	Standard(3)=32
	Standard(4)=32
	Standard(5)=32
	Hard(0)=16
	Hard(1)=24
	Hard(2)=36
	Hard(3)=36
	Hard(4)=40
	Hard(5)=44
	Expert(0)=24
	Expert(1)=32
	Expert(2)=44
	Expert(3)=48
	Expert(4)=52
	Expert(5)=56
}
