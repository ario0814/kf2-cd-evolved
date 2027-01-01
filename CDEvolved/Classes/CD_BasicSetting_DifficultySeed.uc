class CD_BasicSetting_DifficultySeed extends CD_BasicSetting
	within CD_Survival;

// Seed of the generated cycle (ROADMAP #39): 0 picks a new one each match;
// any other number gives the same squads again (same seed, targets and
// generator version).

protected function string ReadIndicator()
{
	return Outer.DifficultySeed;
}

function KeepIndicator( const string Val )
{
	Outer.default.DifficultySeed = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DifficultySeed = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	local int N;

	N = int( Raw );
	if ( N < 0 )
	{
		N = -N;
	}
	return string( Min( N, 999999999 ) );
}

defaultproperties
{
	OptionName="DifficultySeed"
	DefaultSettingIndicator="0"

	ChatCommandNames=("!cddifficultyseed", "!cdseed")
	ChatWriteParamHints=("int, 0 = random")
}
