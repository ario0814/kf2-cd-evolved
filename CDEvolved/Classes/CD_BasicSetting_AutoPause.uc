class CD_BasicSetting_AutoPause extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.AutoPause;
}

function KeepIndicator( const string Val )
{
	Outer.default.AutoPause = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.AutoPause = Val;
	Outer.bAutoPause = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="AutoPause"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdautopause", "!cdap")
	ChatWriteParamHints=("true|false")
}
