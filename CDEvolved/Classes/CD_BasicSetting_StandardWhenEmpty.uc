class CD_BasicSetting_StandardWhenEmpty extends CD_BasicSetting
	within CD_Survival;

// Dedicated servers: what is changed in the game is for now only, and when everyone
// has left the settings go back to the server's standard (CD_RoomStandard). Off: every
// change is saved, as it always was. Only an admin can change this one.

protected function string ReadIndicator()
{
	return Outer.StandardWhenEmpty;
}

function KeepIndicator( const string Val )
{
	Outer.default.StandardWhenEmpty = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.StandardWhenEmpty = Val;
	Outer.bStandardWhenEmpty = bool( Val );
}

protected function string SanitizeIndicator( const string Raw )
{
	return CanonicalBool( Raw );
}

function bool GetChatWriteCommand( out StructChatCommand scc )
{
	super.GetChatWriteCommand( scc );
	scc.AuthLevel = 4;
	return true;
}

defaultproperties
{
	OptionName="StandardWhenEmpty"
	DefaultSettingIndicator="true"

	ChatCommandNames=("!cdstandardwhenempty", "!cdswe")
	ChatWriteParamHints=("true|false")
}
