class CD_BasicSetting_ShareStats extends CD_BasicSetting
	within CD_Survival;

// true: on the result screen anyone can pick another player on the Player Stats,
// Details and Contribution tabs, and the contribution table and the wave-end chat
// line show everyone.  false: each player sees only their own numbers.

protected function string ReadIndicator()
{
	return Outer.ShareStats;
}

function KeepIndicator( const string Val )
{
	Outer.default.ShareStats = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ShareStats = Val;
	Outer.bShareStats = bool( Val );
	if ( Outer.CDGRI != None )
	{
		Outer.CDGRI.bShareStats = Outer.bShareStats;
	}
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="ShareStats"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdsharestats", "!cdshs")
	ChatWriteParamHints=("true|false")
}
