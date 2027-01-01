class CD_BasicSetting_FakesMode extends CD_BasicSetting
	within CD_Survival;

// How the fakes settings count (ROADMAP #9): ignore_humans uses the fakes
// values as the player count (CD's usual way); add_with_humans adds the human
// players to them, so the wave size and zed health grow as people join.

protected function string ReadIndicator()
{
	return Outer.FakesMode;
}

function KeepIndicator( const string Val )
{
	Outer.default.FakesMode = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.FakesMode = Val;
	Outer.bFakesAddHumans = ( Val == "add_with_humans" );
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Locs( Repl( Raw, " ", "" ) );
	if ( S == "add_with_humans" || S == "add" || S == "addwithhumans" )
	{
		return "add_with_humans";
	}
	return "ignore_humans";
}

defaultproperties
{
	OptionName="FakesMode"
	DefaultSettingIndicator="ignore_humans"

	ChatCommandNames=("!cdfakesmode", "!cdfm")
	ChatWriteParamHints=("ignore_humans|add_with_humans")
}
