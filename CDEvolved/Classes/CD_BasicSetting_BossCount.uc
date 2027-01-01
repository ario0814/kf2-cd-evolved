class CD_BasicSetting_BossCount extends CD_BasicSetting
	within CD_Survival;

// Zed modifier (ROADMAP #9): how many bosses the boss wave spawns (1 - 5).
// The wave ends when all of them are dead.  Boss=all always spawns the five.

protected function string ReadIndicator()
{
	return Outer.BossCount;
}

function KeepIndicator( const string Val )
{
	Outer.default.BossCount = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.BossCount = Val;
	Outer.BossCountInt = int( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	if ( Raw == "" || int(Raw) <= 0 )
	{
		return DefaultSettingIndicator;
	}
	return string( Clamp(int(Raw), 1, 5) );
}

defaultproperties
{
	OptionName="BossCount"
	DefaultSettingIndicator="1"

	ChatCommandNames=("!cdbosscount", "!cdbc")
	ChatWriteParamHints=("1|2|3|4|5")
}
