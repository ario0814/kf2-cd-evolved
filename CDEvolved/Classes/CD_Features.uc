//=============================================================================
// CD_Features
//=============================================================================
// Turning CD Evolved's features on and off in one place (ROADMAP #16, #54).
// The admin menu's Features page, the WebAdmin CD Status page and the chat
// command !cdfeature all call Set(); the status API (#48) reads JSON().
//
// Three kinds of switch, so each feature keeps the setting it always had:
//   0  on unless listed in the room setting DisabledFeatures (!cddf). The change
//      goes through that setting, so like any setting it waits for the end of
//      a wave and goes into the settings history (#52).
//   1  off unless listed in EnabledFeatures (KFCDEvolved.ini, [CDEvolved.CD_Survival]):
//      autoupdate, read by the server watchdog (tools/Watch-CDServer.ps1).
//   2  chat translation: CD_ChatTranslator.bEnabled.
// Kinds 1 and 2 change at once and also go into the settings history.
//
// Text goes out as <local>CD_Features.Key|arg</local> tags; an argument
// starting with @ is another key of the section (a feature's name, on or off).
//=============================================================================

class CD_Features extends Object
	within CD_Survival;

`include(CD_Log.uci)

struct FeatureInfo
{
	var string Name;
	var byte Kind;
};

var const array<FeatureInfo> List;

function int Find( string F )
{
	local int i;

	F = Locs( F );
	for ( i = 0; i < List.Length; i++ )
	{
		if ( List[i].Name == F )
		{
			return i;
		}
	}
	return INDEX_NONE;
}

static function bool InList( string Csv, string F )
{
	return InStr( "," $ Locs(Repl(Csv, " ", "")) $ ",", "," $ F $ "," ) != INDEX_NONE;
}

/* The list with F added or taken out ("none" when empty) */
static function string Edit( string Csv, string F, bool bAdd )
{
	local array<string> Parts;
	local string S;

	ParseStringIntoArray( Locs(Repl(Csv, " ", "")), Parts, ",", true );
	Parts.RemoveItem( "none" );
	Parts.RemoveItem( F );
	if ( bAdd )
	{
		Parts.AddItem( F );
	}
	if ( Parts.Length == 0 )
	{
		return "none";
	}
	JoinArray( Parts, S, "," );
	return S;
}

function bool IsOn( string F )
{
	local int i;

	i = Find( F );
	if ( i == INDEX_NONE )
	{
		return false;
	}
	switch ( List[i].Kind )
	{
		case 1:  return InList( EnabledFeatures, List[i].Name );
		case 2:  return ChatTranslator != None && ChatTranslator.bEnabled;
	}
	return !InList( DisabledFeatures, List[i].Name );
}

/* A kind-0 change that waits for the end of the wave: what it will be */
function bool StagedValue( string F, out byte bOn )
{
	local int i;

	i = Find( F );
	if ( i == INDEX_NONE || List[i].Kind != 0 || DisabledFeaturesSetting == None || !DisabledFeaturesSetting.HasStagedChanges() )
	{
		return false;
	}
	bOn = InList( DisabledFeaturesSetting.GetStagedIndicator(), List[i].Name ) ? 0 : 1;
	return bOn != byte(IsOn(F));
}

/* Turns a feature on or off.  Who: the player's name, or WebAdmin; bInGame: for now only (CD_RoomStandard).  Returns a <local> message. */
function string Set( string F, bool bOn, string Who, optional bool bInGame )
{
	local int i;
	local string Before, After, Key;
	local bool bWasActive;
	local byte Staged;

	i = Find( F );
	if ( i == INDEX_NONE )
	{
		return "<local>CD_Features.UnknownMsg|" $ F $ "</local>";
	}
	F = List[i].Name;
	Key = "@Name_" $ F;
	switch ( List[i].Kind )
	{
		case 0:
			Before = (DisabledFeaturesSetting != None && DisabledFeaturesSetting.HasStagedChanges()) ? DisabledFeaturesSetting.GetStagedIndicator() : DisabledFeatures;
			After = Edit( Before, F, !bOn );
			if ( After != Before )
			{
				SettingByOverride = Who;
				ChatCommander.RunAsWebAdmin( "!cddf " $ After, true );
				SettingByOverride = "";
			}
			if ( !bInGame )
			{
				RoomStandard.KeepFeature( F, bOn );
			}
			`cdlog( "Features: " $ F $ (bOn ? " on" : " off") $ " by " $ Who $ " (DisabledFeatures=" $ After $ ")" );
			if ( StagedValue(F, Staged) )
			{
				return "<local>CD_Features.StagedMsg|" $ Key $ "|" $ (bOn ? "@On" : "@Off") $ "</local>";
			}
			break;

		case 1:
			Before = EnabledFeatures;
			After = Edit( Before, F, bOn );
			if ( After == "none" )
			{
				After = "";
			}
			if ( After != Before )
			{
				EnabledFeatures = After;
				// always kept: an update waits until nobody is here, when a change for now would be gone
				RoomStandard.ExtraChanged( "EnabledFeatures", false );
				LastSettingBy = Who;
				NoteSettingChange( "EnabledFeatures", Before == "" ? "none" : Before, After == "" ? "none" : After );
			}
			`cdlog( "Features: " $ F $ (bOn ? " on" : " off") $ " by " $ Who $ " (EnabledFeatures=" $ EnabledFeatures $ ")" );
			break;

		case 2:
			if ( ChatTranslator == None )
			{
				return "<local>CD_Features.UnknownMsg|" $ F $ "</local>";
			}
			if ( ChatTranslator.bEnabled != bOn )
			{
				bWasActive = ChatTranslator.IsActive();
				ChatTranslator.bEnabled = bOn;
				RoomStandard.ExtraChanged( "ChatTranslation", bInGame );
				// turned on now: the players in the game are asked for their language and told
				ChatTranslator.Apply( !bWasActive );
				LastSettingBy = Who;
				NoteSettingChange( "ChatTranslation", bOn ? "false" : "true", bOn ? "true" : "false" );
			}
			`cdlog( "Features: " $ F $ (bOn ? " on" : " off") $ " by " $ Who );
			if ( bOn && !ChatTranslator.IsActive() )
			{
				return "<local>CD_Features.NeedKeyMsg|" $ Key $ "|" $ ChatTranslator.ServiceName() $ "</local>";
			}
			break;
	}
	return "<local>CD_Features.SetMsg|" $ Key $ "|" $ (bOn ? "@On" : "@Off") $ "</local>";
}

/* For the admin menu: name:on (1|0):staged (1|0), comma-separated, in the order of Features */
function string StateString()
{
	local array<string> Items;
	local string S;
	local byte Staged;
	local int i;

	for ( i = 0; i < List.Length; i++ )
	{
		// a change that waits for the end of the wave: the value it will have
		if ( StagedValue(List[i].Name, Staged) )
		{
			Items.AddItem( List[i].Name $ ":" $ Staged $ ":1" );
		}
		else
		{
			Items.AddItem( List[i].Name $ ":" $ (IsOn(List[i].Name) ? "1" : "0") $ ":0" );
		}
	}
	JoinArray( Items, S, "," );
	return S;
}

/* For the status API: {"scoreboard": true, ...} */
function string JSON()
{
	local array<string> Items;
	local string S;
	local int i;

	for ( i = 0; i < List.Length; i++ )
	{
		Items.AddItem( "\"" $ List[i].Name $ "\": " $ (IsOn(List[i].Name) ? "true" : "false") );
	}
	JoinArray( Items, S, ", " );
	return "{" $ S $ "}";
}

/* !cdfeature with nothing after it: every feature, on or off */
function string ChatText()
{
	local string S;
	local byte Staged;
	local int i;

	S = "<local>CD_Features.ListHead</local>";
	for ( i = 0; i < List.Length; i++ )
	{
		S $= "\n<local>CD_Features.ListLine|@Name_" $ List[i].Name $ "|" $ (IsOn(List[i].Name) ? "@On" : "@Off") $ "|" $ List[i].Name $ "</local>";
		if ( StagedValue(List[i].Name, Staged) )
		{
			S $= " <local>CD_Features.ListStaged|" $ (Staged == 1 ? "@On" : "@Off") $ "</local>";
		}
	}
	return S $ "\n<local>CD_Features.ListUsage</local>";
}

defaultproperties
{
	List(0)=(Name="scoreboard",Kind=0)
	List(1)=(Name="deathrecap",Kind=0)
	List(2)=(Name="leaderboard",Kind=0)
	List(3)=(Name="badges",Kind=0)
	List(4)=(Name="profilevote",Kind=0)
	List(5)=(Name="replay",Kind=0)
	List(6)=(Name="chattranslate",Kind=2)
	List(7)=(Name="autoupdate",Kind=1)
}
