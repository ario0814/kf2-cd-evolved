class CD_BasicSetting_AllowedPerks extends CD_BasicSetting
	within CD_Survival;

// The perks that can be chosen (0.11.0), as a comma-separated list. The usual six
// unless changed; "all" is short for the ten. An unknown name is left out, and a
// list without any perk becomes the usual six. A change takes effect from the next
// map (CD_Survival.MatchPerks): nobody loses their perk during a match. A practice
// alone always has all ten.

protected function string ReadIndicator()
{
	return Outer.AllowedPerks;
}

function KeepIndicator( const string Val )
{
	Outer.default.AllowedPerks = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.AllowedPerks = Val;
}

protected function string SanitizeIndicator( const string Raw )
{
	local array<string> Out;
	local string Given, S;
	local int i;

	Given = "," $ Locs( Repl( Raw, " ", "" ) ) $ ",";
	for ( i = 0; i < class'CD_Survival'.default.PerkIds.Length; i++ )
	{
		S = class'CD_Survival'.default.PerkIds[i];
		if ( Given == ",all," || InStr( Given, "," $ S $ "," ) != INDEX_NONE )
		{
			Out.AddItem( S );
		}
	}
	if ( Out.Length == 0 )
	{
		return DefaultSettingIndicator;
	}
	JoinArray( Out, S, "," );
	return S;
}

defaultproperties
{
	OptionName="AllowedPerks"
	DefaultSettingIndicator="commando,support,fieldmedic,gunslinger,sharpshooter,swat"

	ChatCommandNames=("!cdallowedperks", "!cdperks")
	ChatWriteParamHints=("all|commando,support,fieldmedic,gunslinger,sharpshooter,swat,berserker,demolitionist,firebug,survivalist")
}
