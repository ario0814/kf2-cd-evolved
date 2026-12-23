//=============================================================================
// The runs of the Perk Certification trials (#75), kept in KFCDEvolvedStats.ini
// [CDEvolved.CD_CertRecord]: passed, failed and void ones. No player name, only
// the Steam ID. Two runs are compared only when the trial, its version, the map
// and the conditions (difficulty, health fakes, zed speed) are the same.
//=============================================================================
class CD_CertRecord extends Object
	config( CDEvolvedStats );

const KEEP = 300;

struct CertRun
{
	var string Stamp;
	var string Player;     // Steam ID
	var string Trial;
	var int Version;
	var string Map;
	var string Cond;
	var int Level;         // the perk's
	var string Result;     // pass | down | time | void
	var float Secs;
	var string Splits;     // the clock at the end of each stage, "12.3,30.1"
	var int Head;          // headshots of the hits, percent; -1 none
	var int Acc;           // hits of the shots, percent; -1 none
	var int Hurt;
};

// stamp|player|trial|version|map|cond|level|result|secs|splits|head|acc|hurt
var config array<string> Runs;

static function bool Read( string Line, out CertRun R )
{
	local array<string> F;

	ParseStringIntoArray( Line, F, "|", false );
	if ( F.Length < 13 )
	{
		return false;
	}
	R.Stamp = F[0];
	R.Player = F[1];
	R.Trial = F[2];
	R.Version = int( F[3] );
	R.Map = F[4];
	R.Cond = F[5];
	R.Level = int( F[6] );
	R.Result = F[7];
	R.Secs = float( F[8] );
	R.Splits = F[9];
	R.Head = int( F[10] );
	R.Acc = int( F[11] );
	R.Hurt = int( F[12] );
	return true;
}

static function bool SameTrial( const out CertRun A, const out CertRun B )
{
	return A.Player == B.Player && A.Trial == B.Trial && A.Version == B.Version && A.Map ~= B.Map && A.Cond == B.Cond;
}

/* The fastest pass of the same player, trial and conditions as Want; Tries: its runs to the end (not stopped or void ones) */
static function bool Best( const out CertRun Want, out CertRun Found, out int Tries )
{
	local CertRun R;
	local int i;
	local bool bAny;

	Tries = 0;
	for ( i = 0; i < default.Runs.Length; i++ )
	{
		if ( !Read( default.Runs[i], R ) || !SameTrial( R, Want ) )
		{
			continue;
		}
		if ( R.Result == "pass" || R.Result == "down" || R.Result == "time" )
		{
			Tries++;
		}
		if ( R.Result == "pass" && ( !bAny || R.Secs < Found.Secs ) )
		{
			Found = R;
			bAny = true;
		}
	}
	return bAny;
}

/* Over KEEP, the oldest run that is not someone's best goes */
static function Add( const out CertRun R )
{
	local CertRun Old, B;
	local int i, n;

	default.Runs.AddItem( R.Stamp $ "|" $ R.Player $ "|" $ R.Trial $ "|" $ R.Version $ "|" $ R.Map $ "|" $ R.Cond $ "|" $ R.Level $ "|" $ R.Result
		$ "|" $ R.Secs $ "|" $ R.Splits $ "|" $ R.Head $ "|" $ R.Acc $ "|" $ R.Hurt );
	for ( i = 0; i < default.Runs.Length && default.Runs.Length > KEEP; i++ )
	{
		if ( !Read( default.Runs[i], Old ) || !Best( Old, B, n ) || B.Stamp != Old.Stamp )
		{
			default.Runs.Remove( i, 1 );
			break;
		}
	}
	StaticSaveConfig();
}
