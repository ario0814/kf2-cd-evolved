class CD_BasicSetting_StartDifficulty extends CD_BasicSetting
	within CD_Survival;

// The starting load of adaptive and progressive matches (ROADMAP #39):
// custom keeps MaxMonsters, WaveSizeFakes and CohortSize as set; easy,
// normal, hard and extreme use the preset values instead.  For generated
// cycles it also picks how hard the generated waves are.

protected function string ReadIndicator()
{
	return Outer.StartDifficulty;
}

function KeepIndicator( const string Val )
{
	Outer.default.StartDifficulty = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.StartDifficulty = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Locs( Repl( Raw, " ", "" ) );
	if ( S == "easy" || S == "normal" || S == "hard" || S == "extreme" )
	{
		return S;
	}
	return "custom";
}

defaultproperties
{
	OptionName="StartDifficulty"
	DefaultSettingIndicator="custom"

	ChatCommandNames=("!cdstartdifficulty", "!cdsdiff")
	ChatWriteParamHints=("custom|easy|normal|hard|extreme")
}
