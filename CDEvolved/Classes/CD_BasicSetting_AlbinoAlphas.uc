class CD_BasicSetting_AlbinoAlphas extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.AlbinoAlphas;
}

function KeepIndicator( const string Val )
{
	Outer.default.AlbinoAlphas = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.AlbinoAlphas = Val; 
	Outer.AlbinoAlphasBool = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="AlbinoAlphas"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdalbinoalphas","!cdaa")
	ChatWriteParamHints=("true|false")
}
