//=============================================================================
// CD_ProfileVote
//=============================================================================
// Room profiles and voting (ROADMAP #8).
//
// The server defines named profiles in KFCDEvolved.ini.  A profile is a
// settings code (#6), so any setting the code can hold can be in a profile:
//
//   [CDEvolved.CD_ProfileVote]
//   Profiles=(Name="easy",Code="cde1/mm=24/cs=4/sp=1.0/wsf=6",Description="Relaxed")
//   VoteSeconds=30
//   MinSettingsAuthLevel=0
//
// Players start a vote with "!cdvote <name>" (or the button in the match
// settings menu) and agree with "!cdyes".  The vote passes when more than half
// of the players (spectators not counted) agree, and fails after VoteSeconds.
// A passed profile is applied through the same chat command handler as the
// settings themselves, so it takes effect when a chat change would.
//
// MinSettingsAuthLevel: players below this authority level cannot change
// settings directly (chat, menu, !cdload) and can only vote for a profile.
// 0, the default, keeps Combined Edition's behaviour: anyone may change them.
//=============================================================================

class CD_ProfileVote extends Info
	config(CDEvolved);

struct ProfileEntry
{
	var string Name;
	var string Code;
	var string Description;
};

var config array<ProfileEntry> Profiles;
var config int VoteSeconds;
var config int MinSettingsAuthLevel;
var config int IniVersion;

var private int ActiveProfile;
var private array<CD_PlayerController> YesVoters;
var private int VoteSerial;   // counts the votes, so clients can tell a new vote

const INI_VERSION = 1;

function PostBeginPlay()
{
	super.PostBeginPlay();

	ActiveProfile = INDEX_NONE;

	// Config values cannot have defaults in defaultproperties in KF2, so the
	// first start writes them, with sample profiles, into KFCDEvolved.ini for
	// server owners to edit.
	if (IniVersion < INI_VERSION)
	{
		VoteSeconds = 30;
		MinSettingsAuthLevel = 0;
		Profiles.Length = 0;
		AddSampleProfile("easy", "cde1/mm=24/cs=4/sp=1.0/wsf=6", "Relaxed practice");
		AddSampleProfile("normal", "cde1/mm=32/cs=6/sp=0.8/wsf=12", "Standard CD");
		AddSampleProfile("hard", "cde1/mm=48/cs=8/sp=0.6/wsf=12", "High pressure");
		IniVersion = INI_VERSION;
		SaveConfig();
	}
}

private function AddSampleProfile(string ProfileName, string Code, string Description)
{
	local ProfileEntry Entry;

	Entry.Name = ProfileName;
	Entry.Code = Code;
	Entry.Description = Description;
	Profiles.AddItem(Entry);
}

private function CD_Survival GetCD()
{
	return CD_Survival(Owner);
}

/* ------------------------------------------------------------------------------------------------
 *	Profiles
 * ------------------------------------------------------------------------------------------------ */

function int FindProfile(string ProfileName)
{
	local int i;

	for (i = 0; i < Profiles.Length; i++)
	{
		if (Profiles[i].Name ~= ProfileName)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

// "easy,normal,hard" (for the menu)
function string GetProfileNames()
{
	local string S;
	local int i;

	for (i = 0; i < Profiles.Length; i++)
	{
		if (S != "")
		{
			S $= ",";
		}
		S $= Profiles[i].Name;
	}
	return S;
}

function string ListProfiles()
{
	local string S;
	local int i;

	if (Profiles.Length == 0)
	{
		return "<local>CD_ProfileVote.NoProfilesMsg</local>";
	}

	S = "<local>CD_ProfileVote.ListMsg</local>";
	for (i = 0; i < Profiles.Length; i++)
	{
		S $= "\n" $ Profiles[i].Name;
		if (Profiles[i].Description != "")
		{
			S $= " - " $ Profiles[i].Description;
		}
	}
	return S $ "\n<local>CD_ProfileVote.ListHintMsg</local>";
}

function string GetCode(int Index)
{
	return Profiles[Index].Code;
}

/* ------------------------------------------------------------------------------------------------
 *	Voting
 * ------------------------------------------------------------------------------------------------ */

private function bool IsVoter(CD_PlayerController CDPC)
{
	return CDPC != None
		&& CDPC.PlayerReplicationInfo != None
		&& !CDPC.PlayerReplicationInfo.bOnlySpectator
		&& !CDPC.PlayerReplicationInfo.bBot;
}

private function int CountVoters()
{
	local CD_PlayerController CDPC;
	local int n;

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		if (IsVoter(CDPC))
		{
			n++;
		}
	}
	return n;
}

// Players who left or became spectators no longer count.
private function int CountYes()
{
	local int i;

	for (i = YesVoters.Length - 1; i >= 0; i--)
	{
		if (!IsVoter(YesVoters[i]))
		{
			YesVoters.Remove(i, 1);
		}
	}
	return YesVoters.Length;
}

private function int VotesNeeded()
{
	return CountVoters() / 2 + 1;
}

private function string Progress()
{
	return " (" $ CountYes() $ "/" $ VotesNeeded() $ ")";
}

// !cdvote <name>: starts a vote for the profile, or agrees with the running
// vote when it is for the same profile.  Returns the chat message.
function string Vote(CD_PlayerController CDPC, string ProfileName)
{
	local int Index;

	if ( CD_Survival(WorldInfo.Game) != None && !CD_Survival(WorldInfo.Game).FeatureOn("profilevote") )
	{
		return "<local>CD_Survival.FeatureOffMsg</local>profilevote";
	}
	if (!IsVoter(CDPC))
	{
		return "<local>CD_ProfileVote.SpectatorMsg</local>";
	}

	Index = FindProfile(ProfileName);
	if (Index == INDEX_NONE)
	{
		return "<local>CD_ProfileVote.UnknownMsg</local>" $ ProfileName $ "\n" $ ListProfiles();
	}

	if (ActiveProfile == INDEX_NONE)
	{
		ActiveProfile = Index;
		VoteSerial++;
		YesVoters.Length = 0;
		YesVoters.AddItem(CDPC);
		SetTimer(float(Max(VoteSeconds, 5)), false, nameof(VoteTimedOut));
		if (CheckPassed(CDPC))
		{
			return "";
		}
		return "<local>CD_ProfileVote.StartedMsg</local>" $ Profiles[Index].Name $ Progress()
			$ "\n<local>CD_ProfileVote.HowToMsg</local>";
	}

	if (ActiveProfile != Index)
	{
		return "<local>CD_ProfileVote.BusyMsg</local>" $ Profiles[ActiveProfile].Name;
	}

	return AddYes(CDPC);
}

// !cdyes: agrees with the running vote.
function string Yes(CD_PlayerController CDPC)
{
	if (ActiveProfile == INDEX_NONE)
	{
		return "<local>CD_ProfileVote.NoVoteMsg</local>";
	}
	if (!IsVoter(CDPC))
	{
		return "<local>CD_ProfileVote.SpectatorMsg</local>";
	}
	return AddYes(CDPC);
}

private function string AddYes(CD_PlayerController CDPC)
{
	if (YesVoters.Find(CDPC) != INDEX_NONE)
	{
		return "<local>CD_ProfileVote.AlreadyVotedMsg</local>" $ Profiles[ActiveProfile].Name $ Progress();
	}

	YesVoters.AddItem(CDPC);
	if (CheckPassed(CDPC))
	{
		return "";
	}
	return "<local>CD_ProfileVote.VoteMsg</local>" $ Profiles[ActiveProfile].Name $ Progress();
}

// Applies the profile when a majority agrees.  The settings are written as
// the server, so a vote also works when MinSettingsAuthLevel keeps the
// voters themselves from changing settings.
private function bool CheckPassed(CD_PlayerController Applier)
{
	local array<string> Keys, Values;
	local string Command, ProfileName;
	local int i;

	if (CountYes() < VotesNeeded())
	{
		return false;
	}

	ProfileName = Profiles[ActiveProfile].Name;
	class'CD_SettingsCode'.static.Parse(Profiles[ActiveProfile].Code, Keys, Values);
	ResetVote();

	GetCD().BroadcastLocalizedEcho("<local>CD_ProfileVote.PassedMsg</local>" $ ProfileName);
	for (i = 0; i < Keys.Length; i++)
	{
		Command = class'CD_SettingsCode'.static.FindWriteCommand(GetCD().AllSettings, Keys[i]);
		if (Command != "")
		{
			GetCD().ChatCommander.RunCDChatCommandIfAuthorized(Applier, Command @ Values[i], true);
		}
	}
	return true;
}

// The running vote, for the HUD panel and the Actions page
function bool GetVoteState(out string Subject, out int Yes, out int Needed, out int SecondsLeft, out int Serial)
{
	if (ActiveProfile == INDEX_NONE)
	{
		return false;
	}
	Subject = Profiles[ActiveProfile].Name;
	Yes = CountYes();
	Needed = VotesNeeded();
	SecondsLeft = int(GetRemainingTimeForTimer(nameof(VoteTimedOut)) + 0.99);
	Serial = VoteSerial;
	return true;
}

function VoteTimedOut()
{
	local string ProfileName;

	if (ActiveProfile == INDEX_NONE)
	{
		return;
	}
	ProfileName = Profiles[ActiveProfile].Name;
	ResetVote();
	GetCD().BroadcastLocalizedEcho("<local>CD_ProfileVote.FailedMsg</local>" $ ProfileName);
}

private function ResetVote()
{
	ClearTimer(nameof(VoteTimedOut));
	ActiveProfile = INDEX_NONE;
	YesVoters.Length = 0;
}

defaultproperties
{
}
