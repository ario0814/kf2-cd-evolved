//=============================================================================
// CD_RejoinRestore (ROADMAP #40)
//
// A player whose connection drops gets back, when they rejoin the same match,
// what they had when they left: Dosh, armor, grenades and every weapon with
// its upgrade and ammo.  KF2 on its own gives a rejoining player the starting
// weapons, and the late-join Dosh when they had not died yet.
//
// - Saved in Logout, by Steam ID, while the match is on (lobby and the end of
//   the match are left out).  A player who was dead keeps only their Dosh.
// - Given back in RestartPlayer, on the first spawn after rejoining.  A
//   player who rejoins during a wave spectates until the trader, as in KF2.
// - Health is not saved: a respawned pawn has full health, as for anyone who
//   respawns.  Wave rewards paid while the player was away are not added.
// - The room sees it in chat, with a note when the player left during a wave.
// - Kept for RejoinKeepMinutes (KFCDEvolved.ini, 0: until the map changes).
//   Turned off with the RejoinRestore setting (!cdrejoin).
// - Slot hold: for RejoinHoldMinutes (room setting !cdrejoinhold, 0: off)
//   the player's slot stays theirs.  CD_Survival.PreLogin and AtCapacity
//   count held slots as taken; CD_Survival.UpdateGameSettings lowers the
//   maximum the server browser shows by them.
// - Join queue (bJoinQueue, KFCDEvolved.ini): while slots are held or others
//   wait, a new player joins as a spectator in a queue and becomes a player,
//   first come first served, when a slot opens.  Without a spectator slot the
//   join is refused with a message naming who the slot is held for.
// - !cdhold lists the held slots and the queue; !cdhold clear (admin) lets
//   the held slots go.
//=============================================================================
class CD_RejoinRestore extends Info
	config(CDEvolved)
	DependsOn(CD_Loadout);

struct RejoinEntry
{
	var string Id;                     // UniqueNetId as a string
	var string PlayerName;
	var SavedLoadout CP;
	var bool bHadPawn;                 // alive when they left: weapons are saved
	var bool bMidWave;                 // left while a wave was on
	var int Wave;
	var float LeftAt;                  // WorldInfo.TimeSeconds
	var CD_PlayerController Pending;   // back in the match, waiting for a pawn
	var bool bArriving;                // let in by the slot hold, still connecting
	var bool bHoldReleased;            // !cdhold clear
	var Controller SavedFrom;          // the controller that left (saved once, see SavePlayer)
	var float ArrivingAt;
};

struct QueueEntry
{
	var string Id;
	var string PlayerName;
	var float Since;
	var CD_PlayerController CDPC;      // set once the player has logged in as a spectator
};

var config int RejoinKeepMinutes;
var config bool bJoinQueue;
var config int IniVersion;

var private array<RejoinEntry> Entries;
var private int LastHeld;              // held slots the server browser was last told about
var private array<QueueEntry> Queue;

const INI_VERSION = 3;
const JOIN_OK = 0;
const JOIN_QUEUE = 1;
const JOIN_REFUSE = 2;
const ARRIVE_SECONDS = 60;             // a player let in who has not logged in by then loses the hold

function PostBeginPlay()
{
	super.PostBeginPlay();

	if (IniVersion < INI_VERSION)
	{
		if (IniVersion < 1)
		{
			RejoinKeepMinutes = 15;
		}
		bJoinQueue = true;
		IniVersion = INI_VERSION;
		SaveConfig();
	}
}

private function CD_Survival GetCD()
{
	return CD_Survival(Owner);
}

private function int FindId(string Id)
{
	local int i;

	for (i = 0; i < Entries.Length; i++)
	{
		if (Entries[i].Id == Id)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

private function DropExpired()
{
	local int i;

	if (RejoinKeepMinutes <= 0)
	{
		return;
	}
	for (i = Entries.Length - 1; i >= 0; i--)
	{
		if (Entries[i].Pending == None && WorldInfo.TimeSeconds - Entries[i].LeftAt > RejoinKeepMinutes * 60)
		{
			Entries.Remove(i, 1);
		}
	}
}

/* Called by CD_PlayerController.Destroyed while the pawn still has its
   weapons (KF2 removes the pawn before GameInfo.Logout), and again by
   CD_Survival.Logout for any other way out. */
function SavePlayer(Controller Exiting)
{
	local CD_Survival CD;
	local CD_PlayerController CDPC;
	local PlayerReplicationInfo PRI;
	local KFPawn_Human KFP;
	local RejoinEntry E;
	local string Id;
	local int i;

	CD = GetCD();
	CDPC = CD_PlayerController(Exiting);
	if (CD == None || !CD.bRejoinRestore || CDPC == None)
	{
		return;
	}
	PRI = CDPC.PlayerReplicationInfo;
	if (PRI == None || PRI.bBot || PRI.bOnlySpectator || CD.MyKFGRI == None
		|| !CD.MyKFGRI.bMatchHasBegun || CD.MyKFGRI.bMatchIsOver)
	{
		return;
	}
	Id = class'CD_ChatLog'.static.IdOf(PRI);
	if (Id == "")
	{
		return;
	}

	DropExpired();
	i = FindId(Id);
	if (i != INDEX_NONE)
	{
		if (Entries[i].SavedFrom == Exiting)
		{
			return;     // already saved by Destroyed
		}
		Entries.Remove(i, 1);
	}

	E.Id = Id;
	E.SavedFrom = Exiting;
	E.PlayerName = PRI.PlayerName;
	E.Wave = CD.WaveNum;
	E.bMidWave = CD.MyKFGRI.bWaveIsActive;
	E.LeftAt = WorldInfo.TimeSeconds;
	KFP = KFPawn_Human(CDPC.Pawn);
	if (CD.ActiveModule != None && CD.ActiveModule.OwnLoadout(CDPC, E.CP))
	{
		// left with lent weapons (Training): keep what the player owns
		E.bHadPawn = true;
	}
	else if (KFP != None && KFP.IsAliveAndWell()
		&& !(E.bMidWave && CD.ActiveModule != None && CD.ActiveModule.LeavingIsDeath()))
	{
		class'CD_Loadout'.static.CaptureLoadout(KFP, PRI, E.CP);
		E.bHadPawn = true;
	}
	else
	{
		E.CP.Dosh = PRI.Score;
	}
	Entries.AddItem(E);
	CheckHeldSlots();

	if (CD.HealthLog != None)
	{
		CD.HealthLog.Note("Rejoin saved: " $ E.PlayerName $ " wave " $ E.Wave $ (E.bMidWave ? " (mid-wave)" : "")
			$ " dosh " $ int(E.CP.Dosh) $ " weapons " $ E.CP.Weapons.Length);
	}
}

/* Called by CD_Survival.PostLogin: marks a returning player's saved loadout. */
function PlayerJoined(PlayerController PC)
{
	local CD_Survival CD;
	local CD_PlayerController CDPC;
	local int i;

	CD = GetCD();
	CDPC = CD_PlayerController(PC);
	if (CD == None || !CD.bRejoinRestore || CDPC == None || CDPC.PlayerReplicationInfo == None)
	{
		return;
	}
	DropExpired();
	i = FindId(class'CD_ChatLog'.static.IdOf(CDPC.PlayerReplicationInfo));
	if (i == INDEX_NONE)
	{
		return;
	}
	Entries[i].Pending = CDPC;
	Entries[i].bArriving = false;
	CheckHeldSlots();
	if (CD.HealthLog != None)
	{
		CD.HealthLog.Note("Rejoin back: " $ CDPC.PlayerReplicationInfo.PlayerName);
	}
	// Already spawned (should not happen: PostLogin comes before the spawn).
	RestoreIfPending(CDPC);
}

/* Called by CD_Survival.RestartPlayer after the respawn loadout is given. */
function RestoreIfPending(Controller C)
{
	local CD_Survival CD;
	local CD_PlayerController CDPC;
	local KFPawn_Human KFP;
	local RejoinEntry E;
	local string S;
	local int i;

	CDPC = CD_PlayerController(C);
	if (CDPC == None)
	{
		return;
	}
	for (i = 0; i < Entries.Length; i++)
	{
		if (Entries[i].Pending == CDPC)
		{
			break;
		}
	}
	if (i == Entries.Length)
	{
		return;
	}
	// RestartPlayer can run without a pawn (waiting for the perk, or a wave
	// is on and the player spectates): wait for the call that spawns one.
	KFP = KFPawn_Human(CDPC.Pawn);
	if (KFP == None || CDPC.PlayerReplicationInfo == None)
	{
		return;
	}
	E = Entries[i];
	Entries.Remove(i, 1);

	if (E.bHadPawn)
	{
		class'CD_Loadout'.static.ApplyLoadout(KFP, CDPC.PlayerReplicationInfo, E.CP);
		CDPC.LocalizedClientMessage("<local>CD_RejoinRestore.RestoredMsg</local>" $ int(E.CP.Dosh)
			$ "<local>CD_RejoinRestore.WeaponsText</local>" $ E.CP.Weapons.Length);
	}
	else
	{
		// Dead when they left: the respawn weapons stay, the Dosh comes back.
		CDPC.PlayerReplicationInfo.Score = E.CP.Dosh;
		CDPC.PlayerReplicationInfo.bForceNetUpdate = true;
		CDPC.LocalizedClientMessage("<local>CD_RejoinRestore.DoshOnlyMsg</local>" $ int(E.CP.Dosh));
	}

	CD = GetCD();
	if (CD != None)
	{
		S = CDPC.PlayerReplicationInfo.PlayerName $ "<local>CD_RejoinRestore.TeamMsg</local>";
		if (E.bMidWave)
		{
			S $= "<local>CD_RejoinRestore.MidWaveText</local>";
		}
		CD.BroadcastLocalizedEcho(S);
		if (CD.HealthLog != None)
		{
			CD.HealthLog.Note("Rejoin restored: " $ CDPC.PlayerReplicationInfo.PlayerName $ " dosh " $ int(E.CP.Dosh)
				$ " weapons " $ E.CP.Weapons.Length);
		}
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Slot hold
 * ------------------------------------------------------------------------------------------------ */

private function int HoldMinutes()
{
	return (GetCD() != None) ? GetCD().RejoinHoldMinutesInt : 0;
}

private function bool IsHolding(int i)
{
	if (HoldMinutes() <= 0 || Entries[i].Pending != None || Entries[i].bHoldReleased)
	{
		return false;
	}
	// still held while the player connects, even past the hold time
	if (Entries[i].bArriving && WorldInfo.TimeSeconds - Entries[i].ArrivingAt < ARRIVE_SECONDS)
	{
		return true;
	}
	return WorldInfo.TimeSeconds - Entries[i].LeftAt <= HoldMinutes() * 60;
}

/* Slots held for players who left and have not come back yet. */
function int HeldSlots()
{
	local int i, n;

	if (GetCD() == None || !GetCD().bRejoinRestore)
	{
		return 0;
	}
	for (i = 0; i < Entries.Length; i++)
	{
		if (IsHolding(i))
		{
			n++;
		}
	}
	return n;
}

/* Slots taken as far as the joining player Id is concerned: the player whose
   slot is held gets it, ahead of the queue; anyone else also waits behind
   the queue. */
function int TakenFor(string Id)
{
	local int i;

	if (GetCD() == None || !GetCD().bRejoinRestore)
	{
		return 0;
	}
	i = FindId(Id);
	if (Id != "" && i != INDEX_NONE && IsHolding(i))
	{
		return HeldSlots() - 1;
	}
	return HeldSlots() + QueuedBefore(Id);
}

/* The player whose slot is held is connecting: the slot stays theirs for
   ARRIVE_SECONDS more. */
function bool LetInHeld(string Id)
{
	local int i;

	i = FindId(Id);
	if (Id == "" || i == INDEX_NONE || !IsHolding(i))
	{
		return false;
	}
	if (Entries[i].bArriving)
	{
		return true;
	}
	Entries[i].bArriving = true;
	Entries[i].ArrivingAt = WorldInfo.TimeSeconds;
	if (GetCD() != None && GetCD().HealthLog != None)
	{
		GetCD().HealthLog.Note("Rejoin slot used: " $ Entries[i].PlayerName);
	}
	return true;
}

/* Tells the server browser when the number of held slots changes, and lets
   the queue in when slots open. */
function CheckHeldSlots()
{
	local int n;

	ProcessQueue();
	n = HeldSlots();
	if (n != LastHeld)
	{
		LastHeld = n;
		if (GetCD() != None)
		{
			GetCD().UpdateGameSettings();
		}
	}
	if (n > 0 || Queue.Length > 0)
	{
		SetTimer(5.0, false, nameof(CheckHeldSlots));
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Join queue
 * ------------------------------------------------------------------------------------------------ */

private function int FindQueued(string Id)
{
	local int i;

	for (i = 0; i < Queue.Length; i++)
	{
		if (Queue[i].Id == Id)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

/* Players in the queue other than Id: they count as taking a slot. */
function int QueuedBefore(string Id)
{
	local int i;

	i = FindQueued(Id);
	return (i == INDEX_NONE) ? Queue.Length : i;
}

/* Called by CD_Survival.PreLogin for a player who wants to play. */
function int CheckJoin(string Id, string PlayerName, bool bSpectatorRoom)
{
	local CD_Survival CD;
	local QueueEntry Q;
	local int Held;

	CD = GetCD();
	if (CD == None || Id == "" || !CD.bRejoinRestore)
	{
		return JOIN_OK;
	}
	if (LetInHeld(Id))
	{
		return JOIN_OK;
	}
	Held = HeldSlots();
	if (Held == 0 && Queue.Length == 0)
	{
		return JOIN_OK;
	}
	if (FindQueued(Id) != INDEX_NONE)
	{
		return JOIN_QUEUE;      // came back to the queue
	}
	if (CD.MaxPlayers <= 0 || CD.GetNumPlayers() + Held + Queue.Length < CD.MaxPlayers)
	{
		return JOIN_OK;
	}
	if (!bJoinQueue || !bSpectatorRoom)
	{
		if (CD.HealthLog != None)
		{
			CD.HealthLog.Note("Join refused: " $ Held $ " slot(s) held for rejoin, " $ Queue.Length $ " queued");
		}
		return JOIN_REFUSE;
	}
	Q.Id = Id;
	Q.PlayerName = PlayerName;
	Q.Since = WorldInfo.TimeSeconds;
	Queue.AddItem(Q);
	if (CD.HealthLog != None)
	{
		CD.HealthLog.Note("Join queued: " $ PlayerName $ " #" $ Queue.Length);
	}
	SetTimer(5.0, false, nameof(CheckHeldSlots));
	return JOIN_QUEUE;
}

function bool IsQueued(string Id)
{
	return Id != "" && FindQueued(Id) != INDEX_NONE;
}

/* Called by CD_Survival.PostLogin: a queued player is now a spectator. */
function QueuedLoggedIn(CD_PlayerController CDPC)
{
	local int i;

	i = FindQueued(class'CD_ChatLog'.static.IdOf(CDPC.PlayerReplicationInfo));
	if (i == INDEX_NONE)
	{
		return;
	}
	Queue[i].CDPC = CDPC;
	CDPC.LocalizedClientMessage("<local>CD_RejoinRestore.QueuedMsg</local>" $ (i + 1)
		$ "<local>CD_RejoinRestore.QueuedWaitText</local>" $ HeldNames());
}

/* Called by CD_Survival.Logout: a queued player who leaves is dropped; a
   player who leaves may open a slot for the queue. */
function PlayerLeft(Controller Exiting)
{
	local int i;

	for (i = Queue.Length - 1; i >= 0; i--)
	{
		if (Queue[i].CDPC == Exiting && Queue[i].CDPC != None)
		{
			Queue.Remove(i, 1);
		}
	}
	if (Queue.Length > 0)
	{
		SetTimer(0.5, false, nameof(CheckHeldSlots));
	}
}

/* Turns queued spectators into players while there is room. */
private function ProcessQueue()
{
	local CD_Survival CD;
	local CD_PlayerController CDPC;
	local int i;

	CD = GetCD();
	if (CD == None)
	{
		return;
	}
	for (i = Queue.Length - 1; i >= 0; i--)
	{
		// never logged in after a minute, or gone
		if ((Queue[i].CDPC == None && WorldInfo.TimeSeconds - Queue[i].Since > ARRIVE_SECONDS)
			|| (Queue[i].CDPC != None && (Queue[i].CDPC.bPendingDelete || Queue[i].CDPC.PlayerReplicationInfo == None)))
		{
			Queue.Remove(i, 1);
		}
	}
	while (Queue.Length > 0 && Queue[0].CDPC != None
		&& (CD.MaxPlayers <= 0 || CD.GetNumPlayers() + HeldSlots() < CD.MaxPlayers))
	{
		CDPC = Queue[0].CDPC;
		Queue.Remove(0, 1);
		if (CD.MakeSpectatorPlayer(CDPC))
		{
			CDPC.LocalizedClientMessage("<local>CD_RejoinRestore.QueueTurnMsg</local>");
			CD.BroadcastLocalizedEcho(CDPC.PlayerReplicationInfo.PlayerName $ "<local>CD_RejoinRestore.QueueJoinedMsg</local>");
			if (CD.HealthLog != None)
			{
				CD.HealthLog.Note("Join queue: " $ CDPC.PlayerReplicationInfo.PlayerName $ " now plays");
			}
		}
	}
	for (i = 0; i < Queue.Length; i++)
	{
		if (Queue[i].CDPC != None)
		{
			Queue[i].CDPC.LocalizedClientMessage("<local>CD_RejoinRestore.QueuedMsg</local>" $ (i + 1)
				$ "<local>CD_RejoinRestore.QueuedWaitText</local>" $ HeldNames());
		}
	}
}

/* ------------------------------------------------------------------------------------------------
 *	Text
 * ------------------------------------------------------------------------------------------------ */

/* Names of the players whose slots are held, with the minutes left. */
function string HeldNames()
{
	local string S;
	local int i, Left;

	for (i = 0; i < Entries.Length; i++)
	{
		if (IsHolding(i))
		{
			Left = Max(1, FCeil((HoldMinutes() * 60 - (WorldInfo.TimeSeconds - Entries[i].LeftAt)) / 60.0));
			S $= ((S == "") ? "" : ", ") $ Entries[i].PlayerName $ " (" $ Left $ " min)";
		}
	}
	return (S == "") ? "-" : S;
}

/* The same for the WebAdmin: {"id","name","left" (minutes),"arriving"}, ... */
function string HeldJSON()
{
	local string S;
	local int i;

	if (GetCD() == None || !GetCD().bRejoinRestore)
	{
		return "";
	}
	for (i = 0; i < Entries.Length; i++)
	{
		if (IsHolding(i))
		{
			S $= ((S == "") ? "" : ",") $ "{\"id\":" $ class'CD_AdminV2'.static.JS(Entries[i].Id) $ ",\"name\":" $ class'CD_AdminV2'.static.JS(Entries[i].PlayerName)
				$ ",\"left\":" $ Max(0, FCeil((HoldMinutes() * 60 - (WorldInfo.TimeSeconds - Entries[i].LeftAt)) / 60.0))
				$ ",\"arriving\":" $ (Entries[i].bArriving ? "true" : "false") $ "}";
		}
	}
	return S;
}

/* {"id","name","mins" (waiting)}, ... first in the queue first */
function string QueueJSON()
{
	local string S;
	local int i;

	for (i = 0; i < Queue.Length; i++)
	{
		S $= ((i == 0) ? "" : ",") $ "{\"id\":" $ class'CD_AdminV2'.static.JS(Queue[i].Id) $ ",\"name\":" $ class'CD_AdminV2'.static.JS(Queue[i].PlayerName)
			$ ",\"mins\":" $ (Max(0, int(WorldInfo.TimeSeconds - Queue[i].Since)) / 60) $ "}";
	}
	return S;
}

/* The message a refused player sees in the connection error box.  It is plain
   text in the server's language: the player may not have CD's files yet. */
function string RefusalText()
{
	return Localize("CD_RejoinRestore", "RefusedText", "CDEvolved") $ HeldNames();
}

/* !cdhold */
function string StatusText()
{
	local string S;
	local int i;

	S = "<local>CD_RejoinRestore.HoldListText</local>" $ HeldNames()
		$ " / <local>CD_RejoinRestore.QueueListText</local>";
	if (Queue.Length == 0)
	{
		S $= "-";
	}
	for (i = 0; i < Queue.Length; i++)
	{
		S $= ((i == 0) ? "" : ", ") $ (i + 1) $ ". " $ Queue[i].PlayerName;
	}
	return S $ " / <local>CD_RejoinRestore.HoldMinutesText</local>" $ HoldMinutes();
}

/* !cdhold clear: the held slots are let go; the saved loadouts stay. */
function int ClearHolds()
{
	local int i, n;

	for (i = 0; i < Entries.Length; i++)
	{
		if (IsHolding(i))
		{
			Entries[i].bHoldReleased = true;
			n++;
		}
	}
	CheckHeldSlots();
	return n;
}

defaultproperties
{
}
