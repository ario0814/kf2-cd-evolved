class CD_BasicSetting_NoZedTime extends CD_BasicSetting
	within CD_Survival;

// Restriction mode (ROADMAP #4): true turns ZED time off for the whole match.

protected function string ReadIndicator()
{
	return Outer.NoZedTime;
}

function KeepIndicator( const string Val )
{
	Outer.default.NoZedTime = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.NoZedTime = Val;
	Outer.bNoZedTime = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="NoZedTime"
	DefaultSettingIndicator="false"

	ChatCommandNames=("!cdnozedtime", "!cdnzt")
	ChatWriteParamHints=("true|false")
}
