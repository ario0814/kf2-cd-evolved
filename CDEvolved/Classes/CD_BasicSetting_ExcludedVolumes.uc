class CD_BasicSetting_ExcludedVolumes extends CD_BasicSetting
	within CD_Survival;

// Spawn volume control (ROADMAP #10): spawn volumes zeds never use, as a
// comma-separated list of names (KFSpawnVolume_12,...).  The names are shown
// by the practice HUD's volume overlay.  "none" uses all of them.  When the
// list would remove every volume of the map, nothing is removed.

protected function string ReadIndicator()
{
	return Outer.ExcludedVolumes;
}

function KeepIndicator( const string Val )
{
	Outer.default.ExcludedVolumes = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ExcludedVolumes = Val;
	if ( Outer.SpawnManager != None )
	{
		Outer.SpawnManager.RegisterSpawnVolumes();
	}
}

protected function string SanitizeIndicator( const string Raw )
{
	local string S;

	S = Repl( Raw, " ", "" );
	if ( S == "" || Locs(S) == "none" )
	{
		return "none";
	}
	return S;
}

defaultproperties
{
	OptionName="ExcludedVolumes"
	DefaultSettingIndicator="none"

	ChatCommandNames=("!cdexcludedvolumes", "!cdev")
	ChatWriteParamHints=("none|<names, comma-separated>")
}
