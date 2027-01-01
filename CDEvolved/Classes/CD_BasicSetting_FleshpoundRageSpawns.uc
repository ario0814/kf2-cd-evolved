class CD_BasicSetting_FleshpoundRageSpawns extends CD_BasicSetting
	within CD_Survival;

protected function string ReadIndicator()
{
	return Outer.FleshpoundRageSpawns;
}

function KeepIndicator( const string Val )
{
	Outer.default.FleshpoundRageSpawns = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.FleshpoundRageSpawns = Val; 
	Outer.FleshpoundRageSpawnsBool = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="FleshpoundRageSpawns"
	DefaultSettingIndicator="false"

	ChatCommandNames=("!cdfleshpoundragespawns","!cdfprs")
	ChatWriteParamHints=("true|false")
}
