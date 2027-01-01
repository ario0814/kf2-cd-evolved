class CD_BasicSetting_MatchEndResults extends CD_BasicSetting
	within CD_Survival;

// When the result screen opens by itself at the end of a match: after a victory
// (the default), after a defeat, after both, or never.  Otherwise the map vote
// opens, with the results one tab away.  Each player can choose for themselves
// (CD_PlayerController.MatchEndResultsMode); this is for those who leave it to the server.

const MER_Victory = 1;
const MER_Defeat = 2;

protected function string ReadIndicator()
{
	return Outer.MatchEndResults;
}

function KeepIndicator( const string Val )
{
	Outer.default.MatchEndResults = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.MatchEndResults = Val;
	if ( Outer.CDGRI != None )
	{
		Outer.CDGRI.MatchEndResults = ModeOf( Val );
	}
}

/* The outcomes the results open after: MER_Victory, MER_Defeat, their sum, or 0 */
static function byte ModeOf( string Val )
{
	switch ( Locs( Val ) )
	{
		case "defeat": return MER_Defeat;
		case "both":   return MER_Victory + MER_Defeat;
		case "off":    return 0;
	}
	return MER_Victory;
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Locs( Repl( Raw, " ", "" ) );
	if ( S == "defeat" || S == "both" || S == "off" )
	{
		return S;
	}
	return "victory";
}

defaultproperties
{
	OptionName="MatchEndResults"
	DefaultSettingIndicator="victory"

	ChatCommandNames=("!cdmatchendresults", "!cdmer")
	ChatWriteParamHints=("victory|defeat|both|off")
}
