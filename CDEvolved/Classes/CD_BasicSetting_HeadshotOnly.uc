class CD_BasicSetting_HeadshotOnly extends CD_BasicSetting
	within CD_Survival;

// Restriction mode (ROADMAP #4): true makes players' hits on a zed's body do no damage;
// only headshots count.  Explosions, fire and bleeding, which hit no bone, still do.

protected function string ReadIndicator()
{
	return Outer.HeadshotOnly;
}

function KeepIndicator( const string Val )
{
	Outer.default.HeadshotOnly = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.HeadshotOnly = Val;
	Outer.bHeadshotOnly = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="HeadshotOnly"
	DefaultSettingIndicator="false"

	ChatCommandNames=("!cdheadshotonly", "!cdhso")
	ChatWriteParamHints=("true|false")
}
