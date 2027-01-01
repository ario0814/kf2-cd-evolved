class CD_BasicSetting_ZedSpeed extends CD_BasicSetting
	within CD_Survival;

// Zed modifier (ROADMAP #9): multiplies the movement speed of zeds that spawn
// from now on (0.5 - 2.0).

protected function string ReadIndicator()
{
	return Outer.ZedSpeed;
}

function KeepIndicator( const string Val )
{
	Outer.default.ZedSpeed = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ZedSpeed = Val;
	Outer.ZedSpeedMult = float( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	if ( Raw == "" || float(Raw) <= 0 )
	{
		return DefaultSettingIndicator;
	}
	return ShortFloat( FClamp(float(Raw), 0.5, 2.0) );
}

defaultproperties
{
	OptionName="ZedSpeed"
	DefaultSettingIndicator="1.0"

	ChatCommandNames=("!cdzedspeed", "!cdzs")
	ChatWriteParamHints=("0.75|1.0|1.25|1.5|<float 0.5-2.0>")
}
