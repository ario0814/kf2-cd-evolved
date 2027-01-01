class CD_BasicSetting_SpecialWave extends CD_BasicSetting
	within CD_Survival;

// Special waves (ROADMAP #9): every zed of a wave spawns as one kind, as
// comma-separated WAVE:ZED pairs (3:FP makes wave 3 all Fleshpounds).  The
// number of zeds stays as the cycle says.  "none" turns it off.

protected function string ReadIndicator()
{
	return Outer.SpecialWave;
}

function KeepIndicator( const string Val )
{
	Outer.default.SpecialWave = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.SpecialWave = Val;
	Outer.ParseSpecialWave();
}

protected function string SanitizeIndicator( const string Raw )
{
	local array<string> Pairs, AB, Ok;
	local int i;
	local string S;

	S = Caps( Repl( Raw, " ", "" ) );
	if ( S == "" || S == "NONE" )
	{
		return "none";
	}
	ParseStringIntoArray( S, Pairs, ",", true );
	for ( i = 0; i < Pairs.Length; i++ )
	{
		ParseStringIntoArray( Pairs[i], AB, ":", true );
		if ( AB.Length == 2 && int(AB[0]) >= 1 && int(AB[0]) <= 10 && class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[1] ) != INDEX_NONE )
		{
			Ok.AddItem( int(AB[0]) $ ":" $ AB[1] );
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
	OptionName="SpecialWave"
	DefaultSettingIndicator="none"

	ChatCommandNames=("!cdspecialwave", "!cdsw")
	ChatWriteParamHints=("none|<WAVE:ZED,...> e.g. 3:FP,5:CR")
}
