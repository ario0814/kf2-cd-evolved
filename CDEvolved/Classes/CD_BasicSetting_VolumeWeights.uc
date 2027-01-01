class CD_BasicSetting_VolumeWeights extends CD_BasicSetting
	within CD_Survival;

// Spawn volume weights (ROADMAP #10): make some spawn volumes more or less
// likely, as comma-separated NAME:WEIGHT pairs (KFSpawnVolume_12:2,
// KFSpawnVolume_3:0.5).  The weight multiplies the volume's own desirability
// (0-10; 0 keeps it for when nothing else fits).  "none" turns it off.

protected function string ReadIndicator()
{
	return Outer.VolumeWeights;
}

function KeepIndicator( const string Val )
{
	Outer.default.VolumeWeights = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.VolumeWeights = Val;
	if ( Outer.SpawnManager != None )
	{
		Outer.SpawnManager.RegisterSpawnVolumes();
	}
}

protected function string SanitizeIndicator( const string Raw )
{
	local array<string> Pairs, AB, Ok;
	local int i;
	local string S;

	S = Repl( Raw, " ", "" );
	if ( S == "" || Locs(S) == "none" )
	{
		return "none";
	}
	ParseStringIntoArray( S, Pairs, ",", true );
	for ( i = 0; i < Pairs.Length; i++ )
	{
		ParseStringIntoArray( Pairs[i], AB, ":", true );
		if ( AB.Length == 2 && AB[0] != "" && float(AB[1]) >= 0.f )
		{
			Ok.AddItem( AB[0] $ ":" $ ShortFloat( FClamp( float(AB[1]), 0.f, 10.f ) ) );
		}
	}
	if ( Ok.Length == 0 )
	{
		return "none";
	}
	JoinArray( Ok, S, "," );
	return S;
}

defaultproperties
{
	OptionName="VolumeWeights"
	DefaultSettingIndicator="none"

	ChatCommandNames=("!cdvolumeweights", "!cdvw")
	ChatWriteParamHints=("none|<NAME:WEIGHT,...> e.g. KFSpawnVolume_12:2")
}
