class CD_BasicSetting_LoopWaves extends CD_BasicSetting
	within CD_Survival;

// Endless play (ROADMAP #5): with DisableBoss=true, clearing the last wave starts
// wave 1 again instead of ending the match.  The loop count is shown in chat.

protected function string ReadIndicator()
{
	return Outer.LoopWaves;
}

function KeepIndicator( const string Val )
{
	Outer.default.LoopWaves = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.LoopWaves = Val;
	Outer.bLoopWaves = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="LoopWaves"
	DefaultSettingIndicator="false"

	ChatCommandNames=("!cdloopwaves", "!cdloop")
	ChatWriteParamHints=("true|false")
}
