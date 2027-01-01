class CD_BasicSetting_ZedDamage extends CD_BasicSetting
	within CD_Survival;

// Zed modifier (ROADMAP #9): multiplies the damage zeds deal to players
// (0.25 - 4.0).

protected function string ReadIndicator()
{
	return Outer.ZedDamage;
}

function KeepIndicator( const string Val )
{
	Outer.default.ZedDamage = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ZedDamage = Val;
	Outer.ZedDamageMult = float( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	if ( Raw == "" || float(Raw) <= 0 )
	{
		return DefaultSettingIndicator;
	}
	return ShortFloat( FClamp(float(Raw), 0.25, 4.0) );
}

defaultproperties
{
	OptionName="ZedDamage"
	DefaultSettingIndicator="1.0"

	ChatCommandNames=("!cdzeddamage", "!cdzd")
	ChatWriteParamHints=("0.5|1.0|1.5|2.0|<float 0.25-4.0>")
}
