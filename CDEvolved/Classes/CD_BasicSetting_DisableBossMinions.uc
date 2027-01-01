class CD_BasicSetting_DisableBossMinions extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.DisableBossMinions;
}

function KeepIndicator( const string Val )
{
	Outer.default.DisableBossMinions = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DisableBossMinions = Val; 
	Outer.bDisableBossMinions = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="DisableBossMinions"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cddisablebossminions","!cddbm")
	ChatWriteParamHints=("true|false")
}
