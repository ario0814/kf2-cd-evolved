class CD_BasicSetting_DifficultyMode extends CD_BasicSetting
	within CD_Survival;

// Dynamic difficulty (ROADMAP #39): classic keeps the settings as they are;
// adaptive raises or lowers the load of the next wave from the team's margin
// in the last one; progressive raises it after every cleared wave.  The mode
// in effect is fixed when the match starts (CD_DifficultyController).

protected function string ReadIndicator()
{
	return Outer.DifficultyMode;
}

function KeepIndicator( const string Val )
{
	Outer.default.DifficultyMode = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DifficultyMode = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Locs( Repl( Raw, " ", "" ) );
	if ( S == "adaptive" || S == "a" )
	{
		return "adaptive";
	}
	if ( S == "progressive" || S == "p" )
	{
		return "progressive";
	}
	return "classic";
}

defaultproperties
{
	OptionName="DifficultyMode"
	DefaultSettingIndicator="classic"

	ChatCommandNames=("!cddifficultymode", "!cddmode")
	ChatWriteParamHints=("classic|adaptive|progressive")
}
