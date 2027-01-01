class CD_BasicSetting_RejoinRestore extends CD_BasicSetting
	within CD_Survival;

// true: a player whose connection drops gets their Dosh, weapons, ammo,
// grenades and armor back when they rejoin the same match (ROADMAP #40,
// CD_RejoinRestore).  false: KF2's own rejoin (starting weapons).

protected function string ReadIndicator()
{
	return Outer.RejoinRestore;
}

function KeepIndicator( const string Val )
{
	Outer.default.RejoinRestore = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.RejoinRestore = Val;
	Outer.bRejoinRestore = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

defaultproperties
{
	OptionName="RejoinRestore"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdrejoin", "!cdrejoinrestore")
	ChatWriteParamHints=("true|false")
}
