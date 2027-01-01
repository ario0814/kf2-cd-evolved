class CD_BasicSetting_ZedsTeleportCloser extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.ZedsTeleportCloser;
}

function KeepIndicator( const string Val )
{
	Outer.default.ZedsTeleportCloser = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ZedsTeleportCloser = Val; 
	Outer.ZedsTeleportCloserBool = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="ZedsTeleportCloser"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdzedsteleportcloser","!cdztc")
	ChatWriteParamHints=("true|false")
}
