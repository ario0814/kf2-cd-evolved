class CD_BasicSetting_CycleSource extends CD_BasicSetting
	within CD_Survival;

// Where the squads come from (ROADMAP #39): existing uses SpawnCycle;
// generated builds each wave from squad templates, aimed at a wave score
// (CD_CycleGenerator), with DifficultySeed.  Fixed when the match starts.

protected function string ReadIndicator()
{
	return Outer.CycleSource;
}

function KeepIndicator( const string Val )
{
	Outer.default.CycleSource = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.CycleSource = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Locs( Repl( Raw, " ", "" ) );
	if ( S == "generated" || S == "g" || S == "random" )
	{
		return "generated";
	}
	return "existing";
}

defaultproperties
{
	OptionName="CycleSource"
	DefaultSettingIndicator="existing"

	ChatCommandNames=("!cdcyclesource", "!cdcsrc")
	ChatWriteParamHints=("existing|generated")
}
