//=============================================================================
// CD_CustomCyclePreset (ROADMAP #17)
//=============================================================================
// A spawn cycle defined in KFCDEvolved.ini ([CDEvolved.CD_CustomCycles])
// instead of a compiled class.  The server reads them at start and sends
// them to every player, so they show in the cycle menu and the analyzer and
// can be picked by name like the built-in ones.
//=============================================================================

class CD_CustomCyclePreset extends Object
	implements(CD_SpawnCycle_Preset);

var string CycleName, Author, PubDate;
var array<string> ShortDefs, NormalDefs, LongDefs;

function GetShortSpawnCycleDefs( out array<string> sink )  { sink.Length = 0; if ( Complete( ShortDefs, 4 ) ) sink = ShortDefs; }
function GetNormalSpawnCycleDefs( out array<string> sink ) { sink.Length = 0; if ( Complete( NormalDefs, 7 ) ) sink = NormalDefs; }
function GetLongSpawnCycleDefs( out array<string> sink )   { sink.Length = 0; if ( Complete( LongDefs, 10 ) ) sink = LongDefs; }
function string GetName()   { return CycleName; }
function string GetDate()   { return PubDate; }
function string GetAuthor() { return Author; }

/* All waves of a length are there (a half-written cycle is not offered for it) */
static function bool Complete( const out array<string> Defs, int Waves )
{
	local int i;

	if ( Defs.Length != Waves )
	{
		return false;
	}
	for ( i = 0; i < Waves; i++ )
	{
		if ( Defs[i] == "" )
		{
			return false;
		}
	}
	return true;
}

/* Length: 0 short, 1 normal, 2 long.  Wave: 1-based. */
function SetWave( int Length, int Wave, string Def )
{
	if ( Wave < 1 || Wave > 10 )
	{
		return;
	}
	switch ( Length )
	{
		case 0:
			if ( Wave > 4 ) return;
			if ( ShortDefs.Length < Wave ) ShortDefs.Length = Wave;
			ShortDefs[Wave - 1] = Def;
			break;
		case 1:
			if ( Wave > 7 ) return;
			if ( NormalDefs.Length < Wave ) NormalDefs.Length = Wave;
			NormalDefs[Wave - 1] = Def;
			break;
		default:
			if ( LongDefs.Length < Wave ) LongDefs.Length = Wave;
			LongDefs[Wave - 1] = Def;
	}
}
