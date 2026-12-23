//=============================================================================
// CD_WaveRetry
//=============================================================================
// Wave retry (ROADMAP #1).
//
// At the start of every wave each player's Dosh, weapons (with upgrade level
// and ammo), grenades and armor are saved.  When the team is wiped out, the
// players can retry the same wave instead of ending the match: the zeds are
// removed, the trader opens again, and everyone respawns with what they had
// when the wave started.
//
//   [CDEvolved.CD_WaveRetry]
//   RetryMode=1        ; 0 = off (vanilla: the match ends), 1 = vote, 2 = automatic
//   VoteSeconds=20     ; how long "!cdretry" is accepted after a wipe
//
// With RetryMode=1, "!cdretry" by more than half of the players (spectators
// not counted) starts the retry; when nobody agrees in time the match ends as
// usual.  A match that used a retry is marked as such in its record.
//=============================================================================

class CD_WaveRetry extends Info
	config(CDEvolved)
	DependsOn(KFGameInfo_Survival, CD_Loadout);

struct PlayerCheckpoint
{
	var CD_PlayerController CDPC;
	var SavedLoadout Saved;
	var bool bRestorePending;
};

var config int RetryMode;
var config int VoteSeconds;
var config int IniVersion;

var private array<PlayerCheckpoint> Checkpoints;
var private int CheckpointWave;   // the wave the checkpoints were taken for
var private bool bOffering;       // the team is wiped out and a retry can be voted for
var private bool bDeclined;       // the offer ran out: let the match end
var private array<CD_PlayerController> YesVoters;
var int RetryCount;               // retries used in this match
var int VoteSerial;               // counts the retry votes, so clients can tell a new vote

const INI_VERSION = 1;
const RETRY_OFF = 0;
const RETRY_VOTE = 1;
const RETRY_AUTO = 2;

function PostBeginPlay()
{
	super.PostBeginPlay();

	// Config values cannot have defaults in defaultproperties in KF2: the
	// first start writes them into KFCDEvolved.ini for server owners to edit.
	if (IniVersion < INI_VERSION)
	{
		RetryMode = RETRY_VOTE;
		VoteSeconds = 20;
		IniVersion = INI_VERSION;
		SaveConfig();
	}
}

private function CD_Survival GetCD()
{
	return CD_Survival(Owner);
}

// The mode in effect: a template with its own number of retries (Casual) always votes
private function int Mode()
{
	return RetriesAllowed() >= 0 ? RETRY_VOTE : RetryMode;
}

// The template's retries for the whole match; -1: no limit
private function int RetriesAllowed()
{
	return GetCD().ActiveModule != None ? GetCD().ActiveModule.RetryLimit() : -1;
}

/* ------------------------------------------------------------------------------------------------
 *	Checkpoint
 * ------------------------------------------------------------------------------------------------ */

// Called by CD_Survival.StartWave before the wave begins.
function TakeCheckpoint(int WaveToStart)
{
	local CD_PlayerController CDPC;
	local PlayerCheckpoint CP;
	local KFPawn_Human KFP;

	Checkpoints.Length = 0;
	CheckpointWave = WaveToStart;
	// A new wave closes any offer that was still open (e.g. after SetWave).
	ClearTimer(nameof(OfferTimedOut));
	ClearTimer(nameof(StartRetry));
	bOffering = false;
	bDeclined = false;
	YesVoters.Length = 0;

	if (Mode() == RETRY_OFF)
	{
		return;
	}

	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		KFP = KFPawn_Human(CDPC.Pawn);
		if (KFP == None || !KFP.IsAliveAndWell() || CDPC.PlayerReplicationInfo == None)
		{
			continue;
		}
		class'CD_Loadout'.static.CaptureLoadout(KFP, CDPC.PlayerReplicationInfo, CP.Saved);
		CP.CDPC = CDPC;
		CP.bRestorePending = false;
		Checkpoints.AddItem(CP);
	}
}

// Called by CD_Survival.RestartPlayer: gives a player who respawns for a
// retry what they had when the wave started.
function RestoreIfPending(Controller C)
{
	local CD_PlayerController CDPC;
	local KFPawn_Human KFP;
	local int i;

	CDPC = CD_PlayerController(C);
	if (CDPC == None)
	{
		return;
	}
	for (i = 0; i < Checkpoints.Length; i++)
	{
		if (Checkpoints[i].CDPC == CDPC && Checkpoints[i].bRestorePending)
		{
			break;
		}
	}
	if (i == Checkpoints.Length)
	{
		return;
	}

	// RestartPlayer can run once without a pawn (waiting for the perk): keep
	// the checkpoint for the call that spawns one.
	KFP = KFPawn_Human(CDPC.Pawn);
	if (KFP == None)
	{
		return;
	}
	Checkpoints[i].bRestorePending = false;
	class'CD_Loadout'.static.ApplyLoadout(KFP, CDPC.PlayerReplicationInfo, Checkpoints[i].Saved);
}

/* ------------------------------------------------------------------------------------------------
 *	Team wipe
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

// Called by CD_Survival.WaveEnded on a team wipe.  Returns true when the
// retry takes over; false lets the match end as usual.
function bool IsOffering()
{
	return bOffering;
}

function bool HandleTeamWipe(optional bool bForceAuto)
{
	if (bOffering)
	{
		return true;   // already waiting for votes
	}
	// a template without retries (Roguelite): the wipe ends the run
	if (GetCD().ActiveModule != None && !GetCD().ActiveModule.AllowsRetry())
	{
		return false;
	}
	if (RetriesAllowed() >= 0 && RetryCount >= RetriesAllowed())
	{
		GetCD().BroadcastLocalizedEcho("<local>CD_Module_Casual.NoneLeftMsg</local>");
		return false;
	}
	// bForceAuto: practice mode (#29) always retries, whatever RetryMode says
	if ((!bForceAuto && (Mode() == RETRY_OFF || bDeclined)) || Checkpoints.Length == 0
		|| CheckpointWave != GetCD().WaveNum || CountVoters() == 0)
	{
		return false;
	}

	bOffering = true;
	YesVoters.Length = 0;

	if (Mode() == RETRY_AUTO || bForceAuto)
	{
		GetCD().BroadcastLocalizedEcho("<local>CD_WaveRetry.AutoMsg</local>");
		SetTimer(3.f, false, nameof(StartRetry));
	}
	else
	{
		VoteSerial++;
		GetCD().BroadcastLocalizedEcho("<local>CD_WaveRetry.OfferMsg</local>\n<local>CD_WaveRetry.TimeLeftMsg</local>" $ Max(VoteSeconds, 5));
		SetTimer(float(Max(VoteSeconds, 5)), false, nameof(OfferTimedOut));
	}
	return true;
}

// !cdretry
function string Vote(CD_PlayerController CDPC)
{
	if (Mode() == RETRY_OFF)
	{
		return "<local>CD_WaveRetry.DisabledMsg</local>";
	}
	if (!bOffering || Mode() != RETRY_VOTE)
	{
		return "<local>CD_WaveRetry.NoRetryMsg</local>";
	}
	if (!IsVoter(CDPC))
	{
		return "<local>CD_WaveRetry.SpectatorMsg</local>";
	}
	if (YesVoters.Find(CDPC) == INDEX_NONE)
	{
		YesVoters.AddItem(CDPC);
	}
	if (CountYes() >= VotesNeeded())
	{
		StartRetry();
		return "";
	}
	return "<local>CD_WaveRetry.VoteMsg</local>" $ CountYes() $ "/" $ VotesNeeded();
}

// The running retry vote, for the HUD panel and the Actions page
function bool GetVoteState(out string Subject, out int Yes, out int Needed, out int SecondsLeft, out int Serial)
{
	if (!bOffering || Mode() != RETRY_VOTE)
	{
		return false;
	}
	Subject = string(CheckpointWave);
	Yes = CountYes();
	Needed = VotesNeeded();
	SecondsLeft = int(GetRemainingTimeForTimer(nameof(OfferTimedOut)) + 0.99);
	Serial = VoteSerial;
	return true;
}

function OfferTimedOut()
{
	if (!bOffering)
	{
		return;
	}
	bOffering = false;
	bDeclined = true;
	YesVoters.Length = 0;
	GetCD().BroadcastLocalizedEcho("<local>CD_WaveRetry.FailedMsg</local>");
	// Now ends the match the usual way.
	GetCD().WaveEnded(WEC_TeamWipedOut);
}

function StartRetry()
{
	local int i;

	if (!bOffering)
	{
		return;
	}
	ClearTimer(nameof(OfferTimedOut));
	YesVoters.Length = 0;
	RetryCount++;

	for (i = 0; i < Checkpoints.Length; i++)
	{
		Checkpoints[i].bRestorePending = true;
	}

	GetCD().BroadcastLocalizedEcho("<local>CD_WaveRetry.PassedMsg</local>" $ CheckpointWave
		$ "<local>CD_WaveRetry.AttemptMsg</local>" $ RetryCount);
	// bOffering stays true until the game has left the wave: removing the
	// zeds checks for the wave end again, which must not offer a new retry.
	GetCD().BeginWaveRetry(CheckpointWave);
	bOffering = false;
}

defaultproperties
{
}
