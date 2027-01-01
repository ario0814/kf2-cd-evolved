class CD_BasicSetting_ZedReplace extends CD_BasicSetting
	within CD_Survival;

// Zed replacement (ROADMAP #9): zeds of one kind spawn as another, as
// comma-separated FROM:TO pairs of the cycle names (CY:CL, SC:FP, ...).
// Albino zeds stay albino when the new kind has an albino version.  Boss
// waves are left alone.  "none" turns it off.

protected function string ReadIndicator()
{
	return Outer.ZedReplace;
}

function KeepIndicator( const string Val )
{
	Outer.default.ZedReplace = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.ZedReplace = Val;
	Outer.ParseZedReplace();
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
		if ( AB.Length == 2 && class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[0] ) != INDEX_NONE
			&& class'CD_ZedNameUtils'.static.FindZedInfoByName( AB[1] ) != INDEX_NONE )
		{
			Ok.AddItem( AB[0] $ ":" $ AB[1] );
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
	OptionName="ZedReplace"
	DefaultSettingIndicator="none"

	ChatCommandNames=("!cdzedreplace", "!cdzr")
	ChatWriteParamHints=("none|<FROM:TO,...> e.g. CY:CL,SC:FP")
}
