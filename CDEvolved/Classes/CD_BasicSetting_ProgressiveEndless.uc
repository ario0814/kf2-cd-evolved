class CD_BasicSetting_ProgressiveEndless extends CD_BasicSetting
	within CD_Survival;

// Endless progressive matches (ROADMAP #39): with DifficultyMode=progressive,
// clearing the last wave goes back to wave 1 (no boss) and the load keeps
// rising, until the team is wiped out.

protected function string ReadIndicator()
{
	return Outer.ProgressiveEndless;
}

function KeepIndicator( const string Val )
{
	Outer.default.ProgressiveEndless = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ProgressiveEndless = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="ProgressiveEndless"
	DefaultSettingIndicator="false"

	ChatCommandNames=("!cdprogressiveendless", "!cdendless")
	ChatWriteParamHints=("true|false")
}
