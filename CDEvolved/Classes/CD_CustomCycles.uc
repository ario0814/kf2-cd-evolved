//=============================================================================
// CD_CustomCycles (ROADMAP #17)
//=============================================================================
// Spawn cycles added without recompiling, in KFCDEvolved.ini:
//
//   [CDEvolved.CD_CustomCycles]
//   CycleInfos=(Cycle="my_cycle_v1",Author="me",Date="2026-12-16")
//   Waves=(Cycle="my_cycle_v1",Length="long",Wave=1,Def="4CY_2GF,2SL,...")
//   Waves=(Cycle="my_cycle_v1",Length="long",Wave=2,Def="...")
//   ...
//
// Length is short (4 waves), normal (7) or long (10); a cycle can have any of
// them, each with all its waves.  Def is a wave line in the same form as
// SpawnCycleDefs.  The web cycle editor (page/editor.html) writes these lines.
// A name that is already a built-in cycle is ignored.
//=============================================================================

class CD_CustomCycles extends Object
	config( CDEvolved );

struct CustomCycleInfo
{
	var string Cycle;
	var string Author;
	var string Date;
};

struct CustomCycleWave
{
	var string Cycle;
	var string Length;  // short, normal, long
	var int Wave;       // 1-based
	var string Def;
};

var config array<CustomCycleInfo> CycleInfos;
var config array<CustomCycleWave> Waves;

static function int LengthIndex( string L )
{
	if ( L ~= "short" || L == "0" ) return 0;
	if ( L ~= "normal" || L ~= "medium" || L == "1" ) return 1;
	return 2;
}
