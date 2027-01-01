class CD_BasicSetting_DisableBoss extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.DisableBoss;
}

function KeepIndicator( const string Val )
{
	Outer.default.DisableBoss = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DisableBoss = Val; 
	Outer.bDisableBoss = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="DisableBoss"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cddisableboss","!cddb")
	ChatWriteParamHints=("true|false")
}
