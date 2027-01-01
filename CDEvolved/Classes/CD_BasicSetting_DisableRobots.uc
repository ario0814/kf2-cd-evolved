class CD_BasicSetting_DisableRobots extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.DisableRobots;
}

function KeepIndicator( const string Val )
{
	Outer.default.DisableRobots = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DisableRobots = Val; 
	Outer.bDisableRobots = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="DisableRobots"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cddisablerobots","!cddr")
	ChatWriteParamHints=("true|false")
}
