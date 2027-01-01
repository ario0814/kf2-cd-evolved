class CD_BasicSetting_DisabledFeatures extends CD_BasicSetting
	within CD_Survival;

// Feature flags (ROADMAP #16): the CD features this room turns off, as a
// comma-separated list.  "none" keeps everything on.
//   scoreboard   the CD scoreboard (players get the game's own)
//   deathrecap   the damage recap shown on death
//   leaderboard  the leaderboard: no record announcements, !cdlb is off
//   badges       achievement badges at the end of the match
//   profilevote  votes for room profiles
//   replay       the 2D replay file written next to the match file (#38)

protected function string ReadIndicator()
{
	return Outer.DisabledFeatures;
}

function KeepIndicator( const string Val )
{
	Outer.default.DisabledFeatures = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.DisabledFeatures = Val;
	if ( Outer.CDGRI != None )
	{
		Outer.CDGRI.FeatureOffMask = Outer.FeatureMask();
	}
}

protected function string SanitizeIndicator( const string Raw )
{
	local array<string> Parts, Out;
	local int i;
	local string P, S;

	ParseStringIntoArray( Locs(Repl(Raw, " ", "")), Parts, ",", true );
	for ( i = 0; i < Parts.Length; i++ )
	{
		P = Parts[i];
		if ( class'CD_Survival'.default.FeatureNames.Find(P) != INDEX_NONE && Out.Find(P) == INDEX_NONE )
		{
			Out.AddItem( P );
		}
	}
	if ( Out.Length == 0 )
	{
		return "none";
	}
	JoinArray( Out, S, "," );
	return S;
}

defaultproperties
{
	OptionName="DisabledFeatures"
	DefaultSettingIndicator="none"

	ChatCommandNames=("!cddisabledfeatures", "!cddf")
	ChatWriteParamHints=("none|scoreboard|deathrecap|leaderboard|badges|profilevote|replay")
}
