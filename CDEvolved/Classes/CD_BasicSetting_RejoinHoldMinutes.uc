class CD_BasicSetting_RejoinHoldMinutes extends CD_BasicSetting
	within CD_Survival;

// Minutes a dropped player's slot stays theirs (ROADMAP #40, CD_RejoinRestore):
// others are put in the join queue or told the server is full meanwhile.
// 0: no hold.  Applies to slots held from now on and to those held now.

protected function string ReadIndicator()
{
	return Outer.RejoinHoldMinutes;
}

function KeepIndicator( const string Val )
{
	Outer.default.RejoinHoldMinutes = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.RejoinHoldMinutes = Val;
	Outer.RejoinHoldMinutesInt = int( Val );
	if ( Outer.RejoinRestorer != None )
	{
		Outer.RejoinRestorer.CheckHeldSlots();
	}
}

protected function string SanitizeIndicator( const string Raw )
{
	return string( Clamp( int(Raw), 0, 60 ) );
}

defaultproperties
{
	OptionName="RejoinHoldMinutes"
	DefaultSettingIndicator="3"

	ChatCommandNames=("!cdrejoinhold", "!cdrjh")
	ChatWriteParamHints=("0-60")
}
