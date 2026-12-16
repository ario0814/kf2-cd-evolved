//=============================================================================
// CD_StatsArchive
// One stored match for the stats pages, in KFCDEvolvedStats.ini, section
// "S<slot> CD_StatsArchive" (CD_StatsWeb reuses the oldest slot).  The game cannot read the match files it
// writes to KFGame/Stats, so CD_StatsWeb keeps a copy of the newest matches here.
// L holds the lines of the match JSON, made safe for the ini by CD_StatsWeb.EncodeLine.
//=============================================================================
class CD_StatsArchive extends Object
	config( CDEvolvedStats )
	perobjectconfig;

var config string Stamp;
var config array<string> L;
