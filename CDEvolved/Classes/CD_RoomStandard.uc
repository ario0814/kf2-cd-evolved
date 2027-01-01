//=============================================================================
// CD_RoomStandard
//=============================================================================
// The server's standard settings, and what players changed for now.
//
// The standard is what KFCDEvolved.ini says: what the admin wrote there and what
// was changed in the WebAdmin. A change made in the game (a chat command, the CD
// menu, a vote, the schedule) is in force but is not written to the ini, so a
// server that restarts or crashes begins with the standard by itself. When
// everyone has left, the settings go back to it (CheckEmpty).
//
// How the two are kept apart: the variables of the running game hold the present
// values, the class defaults (default.X) hold the standard, and the ini is only
// written from the defaults (Save). KF2 saves the running game itself now and then,
// which writes the present values into the ini and into the class defaults too: the
// standard is therefore also kept here (SettingFile, GameKept), and Save puts it
// back first. On a map change the changes go along: they are
// written to KFCDEvolvedRoom.ini with a number that is also put in the map URL
// (Pack), and only a map that was opened with that number takes them (Begin). A
// restarted server has no such number.
//
// KFCDEvolvedRoom.ini also has a copy of the standard (Kept). It is only read when
// KFCDEvolved.ini was lost and made anew: then the copy goes back into it, instead
// of the built-in defaults becoming the standard.
//
// A setting given in the start URL (?MaxMonsters=32) is the standard of that run
// only: it goes into neither file.
//
// All of this is for dedicated servers. Playing alone, a change is saved as before.
//=============================================================================
class CD_RoomStandard extends Object
	within CD_Survival
	config( CDEvolvedRoom );

`include(CD_Log.uci)

const EMPTY_SECONDS = 60;     // nobody here for this long: they are not coming back in a moment
const RESULT_SECONDS = 15;    // the end of a match writes its records first
const ARRIVE_SECONDS = 180;   // after a map change: time for the players to load it
const RESET_BY = "Empty server";
const SWITCH_NAME = "StandardWhenEmpty";

struct ValueChange
{
	var string Key;
	var string Now;
	var string Kept;
};

// what else can be changed in the game and is kept in an ini, beside AllSettings:
var const array<string> GameKeys;     // variables of CD_Survival
var const array<string> SharedKeys;   // of CD_AuthorityHandler, CD_ChatTranslator, xVotingHandler

var config array<string> Kept;        // "Key=Value": the copy of the standard
var config int Token;                 // of the map change under way, 0: none
var config string CarryClass;
var config array<string> Along;       // "Key=Value": the changes that go along

var array<string> SettingKept;        // the standard of AllSettings[i], as its indicator
var array<string> SettingFile;        // the same as the files have it
var array<string> GameKept;           // the standard of GameKeys[i]
var array<byte> SettingInURL;         // 1: the start URL gives it
var array<string> Arriving;
var bool bVisited;                    // somebody has been here since the last return to the standard
var bool bCarried;
var float EmptySince, EndedSince;
var bool bUnsaved;                    // the standard changed: Flush writes it

/* ------------------------------------------------------------------ on or off */

function bool Dedicated()
{
	return Outer.WorldInfo.NetMode == NM_DedicatedServer;
}

/* In-game changes are for now only */
function bool IsOn()
{
	return Dedicated() && Outer.bStandardWhenEmpty;
}

/* UTestMode and CD_Casual have a section of their own in the ini; the copy is for the main game */
private function bool IsMain()
{
	return Outer.Class == class'CD_Survival';
}

/* ------------------------------------------------------------------ the start of a map */

/* Before the start URL's values are taken: what the ini has for them */
function ReadFile( string Options )
{
	local int i;

	for ( i = 0; i < AllSettings.Length; i++ )
	{
		SettingInURL[i] = byte( HasOption( Options, AllSettings[i].GetOptionName() ) );
		SettingFile[i] = AllSettings[i].GetCurrentIndicator();
	}
	for ( i = 0; i < GameKeys.Length; i++ )
	{
		GameKept[i] = NowOf( GameKeys[i] );
	}
}

/* After the settings are read from the ini and the URL, before anything uses them */
function Begin( string Options )
{
	local int i;

	SettingKept.Length = 0;
	for ( i = 0; i < AllSettings.Length; i++ )
	{
		SettingKept.AddItem( AllSettings[i].GetCurrentIndicator() );
		if ( SettingInURL[i] == 0 )
		{
			SettingFile[i] = SettingKept[i];
		}
		else if ( SettingFile[i] == "" )
		{
			SettingFile[i] = AllSettings[i].GetDefaultIndicator();
		}
	}
	if ( !Dedicated() )
	{
		return;
	}
	if ( bFreshIni )
	{
		if ( IsMain() && Kept.Length > 0 )
		{
			LogInternal( "KFCDEvolved.ini was lost: the standard settings are put back from KFCDEvolvedRoom.ini", 'CD' );
			TakeAll( Kept, false, true );
		}
		else
		{
			LogInternal( "A new KFCDEvolved.ini and no copy of the standard settings for this game: starting with the built-in ones", 'CD' );
		}
		// until everything is back the ini counts as new, so a crash here does not make the defaults the standard
		Outer.default.INIVer = 0;
	}
	if ( Token != 0 && ParseOption( Options, "CDRoom" ) == string( Token ) && CarryClass == PathName( Outer.Class ) )
	{
		Arriving = Along;
	}
	bCarried = Arriving.Length > 0;
	if ( Token != 0 || Along.Length > 0 )
	{
		Token = 0;
		Along.Length = 0;
		SaveConfig();
	}
	if ( bCarried )
	{
		TakeAll( Arriving, false, false );
	}
	else if ( IsOn() )
	{
		// what the schedule had set is gone too
		class'CD_Schedule'.static.ApplyAgain();
	}
}

/* The same for the values of the helpers, which are spawned later */
function BeginShared()
{
	if ( !Dedicated() )
	{
		return;
	}
	if ( bFreshIni )
	{
		if ( IsMain() && Kept.Length > 0 )
		{
			TakeAll( Kept, true, true );
		}
		Outer.default.INIVer = Outer.INIVer;
		Save();
	}
	if ( bCarried )
	{
		TakeAll( Arriving, true, false );
		LogInternal( "The settings changed in the game go on in this map: " $ ChangesText(), 'CD' );
	}
	Arriving.Length = 0;
	WriteCopy();
}

private function TakeAll( const out array<string> L, bool bShared, bool bKeep )
{
	local string K, V, Before;
	local int i, n, p;

	for ( i = 0; i < L.Length; i++ )
	{
		p = InStr( L[i], "=" );
		if ( p <= 0 )
		{
			continue;
		}
		K = Left( L[i], p );
		V = Mid( L[i], p + 1 );
		if ( bShared )
		{
			if ( SharedKeys.Find( K ) != INDEX_NONE )
			{
				Put( K, V );
				if ( bKeep )
				{
					KeepExtra( K );
				}
			}
			continue;
		}
		n = IndexOf( K );
		if ( n != INDEX_NONE )
		{
			Before = AllSettings[n].GetCurrentIndicator();
			if ( bKeep && SettingInURL[n] != 0 )
			{
				// the URL's value stays for this run, the file gets its own back
				SettingFile[n] = V;
				AllSettings[n].KeepIndicator( V );
				continue;
			}
			PutSetting( n, V, true );
			if ( !( AllSettings[n].GetCurrentIndicator() ~= V ) )
			{
				// a value it cannot read becomes the built-in default: better none than that
				LogInternal( "KFCDEvolvedRoom.ini: " $ K $ "=" $ V $ " cannot be read and is left out", 'CD' );
				PutSetting( n, Before, true );
			}
			else if ( bKeep )
			{
				KeepSetting( n, AllSettings[n].GetCurrentIndicator() );
			}
		}
		else if ( GameKeys.Find( K ) != INDEX_NONE )
		{
			Put( K, V );
			if ( bKeep )
			{
				KeepExtra( K );
			}
		}
	}
}

/* ------------------------------------------------------------------ a map change */

/* The URL of the next map, with the number of what goes along */
function string Pack( string URL )
{
	local array<ValueChange> L;
	local int i;

	if ( !Dedicated() )
	{
		return URL;
	}
	if ( IsOn() && IsDeserted() )
	{
		ReturnToStandard( RESET_BY );
	}
	Changes( L );
	Token = 0;
	Along.Length = 0;
	if ( L.Length > 0 )
	{
		Token = Rand( 1000000000 ) + 1;
		CarryClass = PathName( Outer.Class );
		for ( i = 0; i < L.Length; i++ )
		{
			Along.AddItem( L[i].Key $ "=" $ L[i].Now );
		}
		SaveConfig();
	}
	// choosing the next map, KF2 saved the running game as it is now (KFGameInfo.GetNextMap)
	Save();
	return URL $ "?CDRoom=" $ Token;
}

/* ------------------------------------------------------------------ nobody here */

private function bool SomebodyHere()
{
	local CD_PlayerController CDPC;

	foreach Outer.WorldInfo.AllControllers( class'CD_PlayerController', CDPC )
	{
		return true;
	}
	return NumPlayers + NumTravellingPlayers > 0;
}

/* Everyone has left, and none of them has a slot waiting (RejoinHoldMinutes) */
private function bool IsDeserted()
{
	return bVisited && EmptySince > 0 && !SomebodyHere() && Outer.WorldInfo.TimeSeconds - EmptySince >= EMPTY_SECONDS
		&& ( RejoinRestorer == None || RejoinRestorer.HeldSlots() == 0 );
}

/* Every second */
function CheckEmpty()
{
	local float T;

	if ( !Dedicated() )
	{
		return;
	}
	T = Outer.WorldInfo.TimeSeconds;
	if ( !Outer.IsInState( 'MatchEnded' ) )
	{
		EndedSince = 0;
	}
	else if ( EndedSince == 0 )
	{
		EndedSince = T;
	}

	if ( SomebodyHere() )
	{
		bVisited = true;
		EmptySince = 0;
		return;
	}
	if ( EmptySince == 0 )
	{
		EmptySince = FMax( T, 0.01 );
	}
	// everyone is still loading the map, or did not come along
	if ( !bVisited && bCarried && T >= ARRIVE_SECONDS )
	{
		bVisited = true;
	}
	if ( !IsOn() || !IsDeserted() )
	{
		return;
	}
	// a match everyone left is ended first (CD_Survival.CheckAbandoned)
	if ( MyKFGRI != None && MyKFGRI.bMatchHasBegun && ( EndedSince == 0 || T - EndedSince < RESULT_SECONDS ) )
	{
		return;
	}
	bVisited = false;
	bCarried = false;
	if ( ReturnToStandard( RESET_BY ) > 0 )
	{
		class'CD_Schedule'.static.ApplyAgain();
	}
}

/* Puts the standard back; how many values changed. During a wave the settings wait for its end, as every change does. */
function int ReturnToStandard( string Who )
{
	local array<ValueChange> L;
	local string Before;
	local int i, n;
	local bool bNow, bShared;

	Changes( L );
	if ( L.Length == 0 )
	{
		return 0;
	}
	LogInternal( "Back to the standard settings (" $ Who $ "): " $ ChangesText(), 'CD' );
	bNow = CommitsNow();
	LastSettingBy = Who;
	for ( i = 0; i < L.Length; i++ )
	{
		n = IndexOf( L[i].Key );
		if ( n != INDEX_NONE )
		{
			Before = AllSettings[n].GetCurrentIndicator();
			PutSetting( n, L[i].Kept, bNow );
			if ( bNow )
			{
				NoteSettingChange( L[i].Key, Before, AllSettings[n].GetCurrentIndicator() );
			}
		}
		else
		{
			Put( L[i].Key, L[i].Kept );
			if ( SettingsHistory != None )
			{
				SettingsHistory.Add( Who, L[i].Key, Shown( L[i].Now ), Shown( L[i].Kept ) );
			}
			bShared = bShared || SharedKeys.Find( L[i].Key ) != INDEX_NONE;
		}
	}
	if ( HealthLog != None )
	{
		HealthLog.Note( "Standard settings: " $ L.Length $ " put back by " $ Who );
	}
	if ( bShared )
	{
		ResynchSettings();
	}
	RefleshWebInfo();
	return L.Length;
}

function bool CommitsNow()
{
	local name S;

	S = Outer.GetStateName();
	return S == 'PendingMatch' || S == 'MatchEnded' || S == 'TraderOpen';
}

/* Makes the present values the standard (an admin); how many */
function int KeepAll( string Who )
{
	local array<ValueChange> L;
	local int i, n;

	Changes( L );
	for ( i = 0; i < L.Length; i++ )
	{
		n = IndexOf( L[i].Key );
		if ( n != INDEX_NONE )
		{
			KeepSetting( n, L[i].Now );
		}
		else
		{
			KeepExtra( L[i].Key );
		}
		if ( SettingsHistory != None )
		{
			SettingsHistory.Add( Who, "Standard." $ L[i].Key, Shown( L[i].Kept ), Shown( L[i].Now ) );
		}
	}
	if ( L.Length > 0 )
	{
		LogInternal( "New standard settings by " $ Who $ ": " $ L.Length, 'CD' );
		Save();
		WriteCopy();
	}
	return L.Length;
}

/* ------------------------------------------------------------------ a change was made */

/* A setting's command ran. Asked: the value it was given; Before: what was to come until then.
   From the WebAdmin it is the new standard at once, also when it waits for the end of a wave. */
function SettingStaged( CD_Setting S, string Before, string Asked, bool bInGame )
{
	local string V;
	local int i;

	i = IndexOf( S.GetOptionName() );
	if ( i == INDEX_NONE || !IsOn() || ( bInGame && S.GetOptionName() != SWITCH_NAME ) )
	{
		return;
	}
	V = S.GetStagedIndicator();
	// a value it could not read changes nothing
	if ( V == Before && !( V ~= Asked ) )
	{
		return;
	}
	KeepSetting( i, V );
	Save();
	WriteCopy();
}

/* A setting has its new value. Without the return to the standard every change is saved. Then: Flush */
function SettingCommitted( CD_Setting S )
{
	local int i;

	i = IndexOf( S.GetOptionName() );
	if ( i != INDEX_NONE && ( !IsOn() || S.GetOptionName() == SWITCH_NAME ) )
	{
		KeepSetting( i, S.GetCurrentIndicator() );
		bUnsaved = true;
	}
}

function Flush()
{
	if ( bUnsaved )
	{
		bUnsaved = false;
		Save();
		WriteCopy();
	}
}

/* One of GameKeys or SharedKeys has a new value */
function ExtraChanged( string Key, bool bInGame )
{
	if ( bInGame && IsOn() )
	{
		return;
	}
	KeepExtra( Key );
	if ( GameKeys.Find( Key ) != INDEX_NONE )
	{
		Save();
	}
	WriteCopy();
}

/* The WebAdmin turned a feature on or off: only that one, whatever else is off for now */
function KeepFeature( string F, bool bOn )
{
	local int i;

	i = IndexOf( "DisabledFeatures" );
	if ( i != INDEX_NONE && IsOn() )
	{
		KeepSetting( i, class'CD_Features'.static.Edit( SettingKept[i], F, !bOn ) );
		Save();
		WriteCopy();
	}
}

/* ------------------------------------------------------------------ the values */

/* What differs from the standard now (a setting that waits for the end of a wave: its next value) */
function Changes( out array<ValueChange> L )
{
	local int i;

	L.Length = 0;
	for ( i = 0; i < AllSettings.Length && i < SettingKept.Length; i++ )
	{
		AddChange( L, AllSettings[i].GetOptionName(), AllSettings[i].GetStagedIndicator(), SettingKept[i] );
	}
	for ( i = 0; i < GameKeys.Length; i++ )
	{
		AddChange( L, GameKeys[i], NowOf( GameKeys[i] ), KeptOf( GameKeys[i] ) );
	}
	for ( i = 0; i < SharedKeys.Length; i++ )
	{
		AddChange( L, SharedKeys[i], NowOf( SharedKeys[i] ), KeptOf( SharedKeys[i] ) );
	}
}

private function AddChange( out array<ValueChange> L, string Key, string Now, string Std )
{
	local ValueChange C;

	if ( Now != Std )
	{
		C.Key = Key;
		C.Now = Now;
		C.Kept = Std;
		L.AddItem( C );
	}
}

/* The standard of a setting, as its indicator */
function string KeptSetting( int i )
{
	return ( i >= 0 && i < SettingKept.Length ) ? SettingKept[i] : "";
}

/* "MaxMonsters 48 (standard: table;...), ..." for the log */
function string ChangesText()
{
	local array<ValueChange> L;
	local string S;
	local int i;

	Changes( L );
	for ( i = 0; i < L.Length; i++ )
	{
		S $= ( i > 0 ? ", " : "" ) $ L[i].Key $ " " $ Shown( L[i].Now ) $ " (standard: " $ Shown( L[i].Kept ) $ ")";
	}
	return S;
}

/* A value as people read it: classes without their package */
static function string Shown( string V )
{
	return V == "" ? "none" : Repl( Repl( V, "KFGameContent.", "" ), "KFGame.", "" );
}

private function int IndexOf( string OptionName )
{
	local int i;

	for ( i = 0; i < AllSettings.Length; i++ )
	{
		if ( AllSettings[i].GetOptionName() ~= OptionName )
		{
			return i;
		}
	}
	return INDEX_NONE;
}

private function PutSetting( int i, string V, bool bNow )
{
	local string Msg;

	AllSettings[i].StageIndicator( V, Msg, true );
	if ( bNow )
	{
		AllSettings[i].CommitStagedChanges( WaveNum + 1, true );
	}
}

private function KeepSetting( int i, string V )
{
	SettingKept[i] = V;
	SettingFile[i] = V;
	AllSettings[i].KeepIndicator( V );
}

private function string Yes( bool b )
{
	return b ? "true" : "false";
}

private function string Joined( array<string> L )
{
	local string S;

	JoinArray( L, S, "," );
	return S;
}

/* The present value of one of GameKeys or SharedKeys */
private function string NowOf( string Key )
{
	switch ( Key )
	{
		case "MaxUpgrade":                  return string( Outer.MaxUpgrade );
		case "EnabledFeatures":             return Outer.EnabledFeatures;
		case "ServerFamily":                return Outer.ServerFamily;
		case "DefaultTemplate":             return Outer.DefaultTemplate;
		case "PublishedTemplates":          return Joined( Outer.PublishedTemplates );
		case "CustomMixes":                 return Joined( Outer.CustomMixes );
		case "DisableCDRecordOnline":       return Yes( Outer.bDisableCDRecordOnline );
		case "DisableCustomPostGameMenu":   return Yes( Outer.bDisableCustomPostGameMenu );
		case "ChatTranslation":             return ChatTranslator != None ? Yes( ChatTranslator.bEnabled ) : "";
		case "DisableCustomStarts":         return xMut != None ? Yes( xMut.DisableCustomStarts ) : "";
	}
	if ( AuthorityHandler == None )
	{
		return "";
	}
	switch ( Key )
	{
		case "RequireLv25":                 return Yes( AuthorityHandler.bRequireLv25 );
		case "AntiOvercap":                 return Yes( AuthorityHandler.bAntiOvercap );
		case "PerkRestrictions":            return PerksText( AuthorityHandler.PerkRestrictions );
		case "SkillRestrictions":           return SkillsText( AuthorityHandler.SkillRestrictions );
		case "WeaponRestrictions":          return WeaponsText( AuthorityHandler.WeaponRestrictions );
	}
	return "";
}

/* The same of the standard */
private function string KeptOf( string Key )
{
	local int i;

	i = GameKeys.Find( Key );
	if ( i != INDEX_NONE )
	{
		return GameKept[i];
	}
	switch ( Key )
	{
		case "ChatTranslation":             return ChatTranslator != None ? Yes( ChatTranslator.default.bEnabled ) : "";
		case "DisableCustomStarts":         return xMut != None ? Yes( xMut.default.DisableCustomStarts ) : "";
	}
	if ( AuthorityHandler == None )
	{
		return "";
	}
	switch ( Key )
	{
		case "RequireLv25":                 return Yes( AuthorityHandler.default.bRequireLv25 );
		case "AntiOvercap":                 return Yes( AuthorityHandler.default.bAntiOvercap );
		case "PerkRestrictions":            return PerksText( AuthorityHandler.default.PerkRestrictions );
		case "SkillRestrictions":           return SkillsText( AuthorityHandler.default.SkillRestrictions );
		case "WeaponRestrictions":          return WeaponsText( AuthorityHandler.default.WeaponRestrictions );
	}
	return "";
}

/* The present value of Key becomes the standard; the helpers' own ini parts are saved here, the game's by Save */
private function KeepExtra( string Key )
{
	local int i;

	i = GameKeys.Find( Key );
	if ( i != INDEX_NONE )
	{
		GameKept[i] = NowOf( Key );
		return;
	}
	switch ( Key )
	{
		case "ChatTranslation":
			if ( ChatTranslator != None )
			{
				ChatTranslator.default.bEnabled = ChatTranslator.bEnabled;
				ChatTranslator.SaveKept();
			}
			return;

		case "DisableCustomStarts":
			if ( xMut != None )
			{
				xMut.default.DisableCustomStarts = xMut.DisableCustomStarts;
				xMut.SaveFullConfig();
			}
			return;
	}
	if ( AuthorityHandler == None )
	{
		return;
	}
	switch ( Key )
	{
		case "RequireLv25":        AuthorityHandler.default.bRequireLv25 = AuthorityHandler.bRequireLv25; break;
		case "AntiOvercap":        AuthorityHandler.default.bAntiOvercap = AuthorityHandler.bAntiOvercap; break;
		case "PerkRestrictions":   AuthorityHandler.default.PerkRestrictions = AuthorityHandler.PerkRestrictions; break;
		case "SkillRestrictions":  AuthorityHandler.default.SkillRestrictions = AuthorityHandler.SkillRestrictions; break;
		case "WeaponRestrictions": AuthorityHandler.default.WeaponRestrictions = AuthorityHandler.WeaponRestrictions; break;
	}
	AuthorityHandler.SaveKept();
}

/* Key gets the value V for now */
private function Put( string Key, string V )
{
	local array<string> L;
	local bool bWasActive;

	switch ( Key )
	{
		case "MaxUpgrade":
			Outer.MaxUpgrade = Max( 0, int( V ) );
			if ( CDGRI != None )
			{
				CDGRI.MaxUpgrade = Outer.MaxUpgrade;
			}
			return;
		case "EnabledFeatures":             Outer.EnabledFeatures = V; return;
		case "ServerFamily":                Outer.ServerFamily = V; return;
		case "DefaultTemplate":             Outer.DefaultTemplate = V; return;
		case "DisableCDRecordOnline":       Outer.bDisableCDRecordOnline = V == "true"; return;
		case "DisableCustomPostGameMenu":   Outer.bDisableCustomPostGameMenu = V == "true"; return;
		case "PublishedTemplates":
			ParseStringIntoArray( V, L, ",", true );
			Outer.PublishedTemplates = L;
			return;
		case "CustomMixes":
			ParseStringIntoArray( V, L, ",", true );
			Outer.CustomMixes = L;
			return;
		case "ChatTranslation":
			if ( ChatTranslator != None && ChatTranslator.bEnabled != ( V == "true" ) )
			{
				bWasActive = ChatTranslator.IsActive();
				ChatTranslator.bEnabled = V == "true";
				ChatTranslator.Apply( !bWasActive );
			}
			return;
		case "DisableCustomStarts":
			if ( xMut != None )
			{
				xMut.DisableCustomStarts = V == "true";
			}
			return;
	}
	if ( AuthorityHandler == None )
	{
		return;
	}
	switch ( Key )
	{
		case "RequireLv25":        AuthorityHandler.bRequireLv25 = V == "true"; return;
		case "AntiOvercap":        AuthorityHandler.bAntiOvercap = V == "true"; return;
		case "PerkRestrictions":   ReadPerks( V ); return;
		case "SkillRestrictions":  ReadSkills( V ); return;
		case "WeaponRestrictions": ReadWeapons( V ); return;
	}
}

/* The restrictions as text: "class:level,..." */
private function string PerksText( array<CD_PerkInfo> L )
{
	local string S;
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		if ( L[i].Perk != None )
		{
			S $= ( S != "" ? "," : "" ) $ PathName( L[i].Perk ) $ ":" $ L[i].RequiredLevel;
		}
	}
	return S;
}

private function ReadPerks( string V )
{
	local array<string> L, P;
	local CD_PerkInfo Info;
	local int i;

	AuthorityHandler.PerkRestrictions.Length = 0;
	ParseStringIntoArray( V, L, ",", true );
	for ( i = 0; i < L.Length; i++ )
	{
		ParseStringIntoArray( L[i], P, ":", false );
		if ( P.Length == 2 )
		{
			Info.Perk = class<KFPerk>( DynamicLoadObject( P[0], class'Class' ) );
			Info.RequiredLevel = int( P[1] );
			if ( Info.Perk != None )
			{
				AuthorityHandler.PerkRestrictions.AddItem( Info );
			}
		}
	}
}

/* "class:skill,..." */
private function string SkillsText( array<CD_SkillInfo> L )
{
	local string S;
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		if ( L[i].Perk != None )
		{
			S $= ( S != "" ? "," : "" ) $ PathName( L[i].Perk ) $ ":" $ L[i].Skill;
		}
	}
	return S;
}

private function ReadSkills( string V )
{
	local array<string> L, P;
	local CD_SkillInfo Info;
	local int i;

	AuthorityHandler.SkillRestrictions.Length = 0;
	ParseStringIntoArray( V, L, ",", true );
	for ( i = 0; i < L.Length; i++ )
	{
		ParseStringIntoArray( L[i], P, ":", false );
		if ( P.Length == 2 )
		{
			Info.Perk = class<KFPerk>( DynamicLoadObject( P[0], class'Class' ) );
			Info.Skill = int( P[1] );
			if ( Info.Perk != None )
			{
				AuthorityHandler.SkillRestrictions.AddItem( Info );
			}
		}
	}
}

/* "class:level:only for the boss:not in the trader,..." */
private function string WeaponsText( array<CD_WeaponInfo> L )
{
	local string S;
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		if ( L[i].WeapDef != None )
		{
			S $= ( S != "" ? "," : "" ) $ PathName( L[i].WeapDef ) $ ":" $ L[i].RequiredLevel $ ":" $ ( L[i].bOnlyForBoss ? "1" : "0" ) $ ":" $ ( L[i].bNotInTrader ? "1" : "0" );
		}
	}
	return S;
}

private function ReadWeapons( string V )
{
	local array<string> L, P;
	local CD_WeaponInfo Info;
	local int i;

	AuthorityHandler.WeaponRestrictions.Length = 0;
	ParseStringIntoArray( V, L, ",", true );
	for ( i = 0; i < L.Length; i++ )
	{
		ParseStringIntoArray( L[i], P, ":", false );
		if ( P.Length == 4 )
		{
			Info.WeapDef = class<KFWeaponDefinition>( DynamicLoadObject( P[0], class'Class' ) );
			Info.RequiredLevel = int( P[1] );
			Info.bOnlyForBoss = P[2] == "1";
			Info.bNotInTrader = P[3] == "1";
			if ( Info.WeapDef != None )
			{
				AuthorityHandler.WeaponRestrictions.AddItem( Info );
			}
		}
	}
}

/* ------------------------------------------------------------------ the files */

/* KFCDEvolved.ini. On a dedicated server the standard (the class defaults), never the present values */
function Save()
{
	if ( Dedicated() )
	{
		PutDefaults();
		Outer.Class.static.StaticSaveConfig();
	}
	else
	{
		Outer.SaveConfig();
	}
}

/* The class defaults are the standard again, whatever KF2 put there */
private function PutDefaults()
{
	local array<string> L;
	local int i;

	for ( i = 0; i < AllSettings.Length && i < SettingFile.Length; i++ )
	{
		AllSettings[i].KeepIndicator( SettingFile[i] );
	}
	for ( i = 0; i < GameKept.Length; i++ )
	{
		switch ( GameKeys[i] )
		{
			case "MaxUpgrade":                  Outer.default.MaxUpgrade = int( GameKept[i] ); break;
			case "EnabledFeatures":             Outer.default.EnabledFeatures = GameKept[i]; break;
			case "ServerFamily":                Outer.default.ServerFamily = GameKept[i]; break;
			case "DefaultTemplate":             Outer.default.DefaultTemplate = GameKept[i]; break;
			case "DisableCDRecordOnline":       Outer.default.bDisableCDRecordOnline = GameKept[i] == "true"; break;
			case "DisableCustomPostGameMenu":   Outer.default.bDisableCustomPostGameMenu = GameKept[i] == "true"; break;
			case "PublishedTemplates":
				L.Length = 0;
				ParseStringIntoArray( GameKept[i], L, ",", true );
				Outer.default.PublishedTemplates = L;
				break;
			case "CustomMixes":
				L.Length = 0;
				ParseStringIntoArray( GameKept[i], L, ",", true );
				Outer.default.CustomMixes = L;
				break;
		}
	}
}

/* The copy of the standard in KFCDEvolvedRoom.ini */
private function WriteCopy()
{
	local array<string> L;
	local int i;
	local bool bSame;

	if ( !Dedicated() || !IsMain() || AuthorityHandler == None || ChatTranslator == None || xMut == None )
	{
		return;
	}
	for ( i = 0; i < AllSettings.Length; i++ )
	{
		L.AddItem( AllSettings[i].GetOptionName() $ "=" $ SettingFile[i] );
	}
	for ( i = 0; i < GameKeys.Length; i++ )
	{
		L.AddItem( GameKeys[i] $ "=" $ KeptOf( GameKeys[i] ) );
	}
	for ( i = 0; i < SharedKeys.Length; i++ )
	{
		L.AddItem( SharedKeys[i] $ "=" $ KeptOf( SharedKeys[i] ) );
	}
	bSame = L.Length == Kept.Length;
	for ( i = 0; i < L.Length && bSame; i++ )
	{
		bSame = L[i] == Kept[i];
	}
	if ( !bSame )
	{
		Kept = L;
		SaveConfig();
	}
}

defaultproperties
{
	GameKeys=("MaxUpgrade","EnabledFeatures","ServerFamily","DefaultTemplate","PublishedTemplates","CustomMixes","DisableCDRecordOnline","DisableCustomPostGameMenu")
	SharedKeys=("RequireLv25","AntiOvercap","PerkRestrictions","SkillRestrictions","WeaponRestrictions","ChatTranslation","DisableCustomStarts")
}
