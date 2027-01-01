//=============================================================================
// CD_ChatCommander
//=============================================================================
// Manages the ChatCommand datastructures; matches incoming !cd... command
// chat strings and dispatches to the appropriate function.
//=============================================================================

class CD_ChatCommander extends Object
	within CD_Survival
	DependsOn(CD_Survival, CD_CycleScorer, CD_RoomStandard)
	config( CDEvolved );

`include(CD_BuildInfo.uci)
`include(CD_Log.uci)

struct StructChatCommand
{
	var array<string> Names; 
	var array<string> ParamHints; 
	var delegate<ChatCommandNullaryImpl> NullaryImpl;
	var delegate<ChatCommandParamsImpl> ParamsImpl;
	var delegate<ChatCommandSenderImpl> SenderImpl;
	var CD_Setting CDSetting;
	var string Description;
	var byte AuthLevel;
	var bool ModifiesConfig;
	var bool bNeedSender;
	var byte ViewKind;   // VIEW_*: who sees the line and the reply
};

// A chat line after ResolveChat: what it is and who sees it.
struct ChatCall
{
	var array<string> Tokens;   // the command and its parameters (a sharing "all" removed)
	var int Index;              // ChatCommands index of the command, or of the one whose usage to show
	var byte Problem;           // CHAT_*
	var bool bPrivate;          // only the sender sees the line and the reply
};

struct ExCmdCombo
{
	var string Key;
	var string Res;
};

var array<StructChatCommand> ChatCommands;
// RunForReply: hand the response back instead of broadcasting it
var private bool bCaptureReply;
var private string CapturedReply;
var config array<ExCmdCombo> ExtraCommands;
var class<CD_ChatCommandPresets> PresetClass;
// the chat line as typed (case kept), for the reason of !cdreport
var transient string RawCommand;
// !cdreport: the last report of each player (Steam ID, WorldInfo.TimeSeconds)
var transient array<string> ReportIDs;
var transient array<float> ReportTimes;

const ReportCooldown = 30.0;

const AdminLevel = 4;

// Who sees a command (ViewKind).  The line typed and the reply go to the
// sender only, unless the player ends a look-up with "all".
const VIEW_PUBLIC = 0;        // everyone (actions the team should know about)
const VIEW_LOOKUP = 1;        // only the sender; "all" shows it to everyone
const VIEW_LOOKUP_BARE = 2;   // like VIEW_LOOKUP without parameters; public with them
const VIEW_SELF = 3;          // only the sender (own menus, reports)

// ChatCall.Problem
const CHAT_NONE = 0;      // not a command: plain chat
const CHAT_OK = 1;
const CHAT_EXTRA = 2;     // a preset or configured reply (ExtraCommands)
const CHAT_UNKNOWN = 3;   // "!cd..." that is no command
const CHAT_USAGE = 4;     // a command with parameters it does not take
const CHAT_DENIED = 5;    // the player's authority level is too low
const CHAT_BARE = 6;      // just "!" or "!cd"


delegate string ChatCommandNullaryImpl();
delegate string ChatCommandParamsImpl( const out array<string> params );
delegate string ChatCommandSenderImpl( const array<string> params, CD_PlayerController CDPC);

// bSkipAuth: run with full authority.  Only for changes the server itself
// decided on, such as a profile that won a vote (CD_ProfileVote).
// Runs a chat command for one player and returns its response instead of
// posting it in chat (the Actions page shows information in the page).
function string RunForReply( CD_PlayerController CDPC, string CommandString )
{
	local string Reply;

	bCaptureReply = true;
	CapturedReply = "";
	RunCDChatCommandIfAuthorized( CDPC, CommandString );
	Reply = CapturedReply;
	bCaptureReply = false;
	CapturedReply = "";
	return Reply;
}

// WebAdmin (xVoteWebApp): runs a setting's chat write command as the server
// admin.  It takes the same path as chat, so the change is staged, applied,
// saved and announced to the players exactly as if typed in chat.
// bForNow: it is not the WebAdmin but something in the game (an admin's restore,
// the schedule), so the server's standard does not change (CD_RoomStandard).
function RunAsWebAdmin( string CommandString, optional bool bForNow )
{
	RunCDChatCommandIfAuthorized( None, CommandString, true, bForNow );
}

// WebAdmin: loads a settings code (#6) as the server admin.  Returns the number
// of settings loaded; Bad counts entries that could not be read.
function int LoadSettingsCodeAsWebAdmin( string Code, out int Bad, optional bool bForNow )
{
	local array<string> Keys, Values;
	local string Command;
	local int i, Loaded;

	Bad = class'CD_SettingsCode'.static.Parse(Code, Keys, Values);
	for (i = 0; i < Keys.Length; i++)
	{
		Command = class'CD_SettingsCode'.static.FindWriteCommand(AllSettings, Keys[i]);
		if (Command == "")
		{
			Bad++;
			continue;
		}
		RunAsWebAdmin(Command @ Values[i], bForNow);
		Loaded++;
	}
	return Loaded;
}

/* The same without a chat line per setting, as Who in the settings history (the schedule, #76) */
function int LoadSettingsCodeQuietly( string Code, string Who, out int Bad )
{
	local int Loaded;

	Outer.SettingByOverride = Who;
	bCaptureReply = true;
	Loaded = LoadSettingsCodeAsWebAdmin( Code, Bad, true );
	bCaptureReply = false;
	CapturedReply = "";
	Outer.SettingByOverride = "";
	return Loaded;
}

function RunCDChatCommandIfAuthorized( Actor Sender, string CommandString, optional bool bSkipAuth, optional bool bForNow )
{
	local CD_PlayerController CDPC;
	local string ResponseMessage;
	local array<string> CommandTokens;
	local name GameStateName;
	local StructChatCommand Cmd;
	local CD_Setting CDSetting;
	local string TempString, HistBefore, StagedBefore, Asked;
	local name EchoType;
	local ChatCall Call;

	local delegate<ChatCommandNullaryImpl> CNDeleg;
	local delegate<ChatCommandParamsImpl> CPDeleg;
	local delegate<ChatCommandSenderImpl> CSDeleg;

	CDPC = CD_PlayerController(Sender);

	// Without a player only the server itself may run commands (the WebAdmin
	// pages, a profile that won a vote).
	if (CDPC == none && !bSkipAuth)
	{
		return;
	}

	ResolveChat( CDPC, CommandString, bSkipAuth, Call );
	CommandTokens = Call.Tokens;
	ResponseMessage = "";
	EchoType = 'CDEcho';

	if ( Call.Problem == CHAT_OK )
	{
		Cmd = ChatCommands[Call.Index];
		CNDeleg = Cmd.NullaryImpl;
		CPDeleg = Cmd.ParamsImpl;
		CSDeleg = Cmd.SenderImpl;
		if ( Cmd.ModifiesConfig )
		{
			CDSetting = CD_Setting( Cmd.CDSetting );
		}
		if ( CDSetting != None )
		{
			StagedBefore = CDSetting.GetStagedIndicator();
			Asked = CommandTokens.Length > 1 ? CommandTokens[1] : "";
		}

		if ( Cmd.bNeedSender )
		{
			if ( CDPC == none )
			{
				return;
			}
			CommandTokens.Remove( 0, 1 );
			ResponseMessage = CSDeleg( CommandTokens, CDPC );
		}
		else if ( Cmd.ParamHints.Length == 0 )
		{
			ResponseMessage = CNDeleg();
		}
		else
		{
			CommandTokens.Remove( 0, 1 );
			ResponseMessage = CPDeleg( CommandTokens );
		}

		if ( Cmd.ModifiesConfig )
		{
			// who changed it, for the settings history (#52); a change staged in a wave is committed later
			if ( CDPC != None && CDPC.PlayerReplicationInfo != None )
			{
				Outer.LastSettingBy = CDPC.PlayerReplicationInfo.PlayerName;
			}
			else if ( Outer.SettingByOverride != "" )
			{
				Outer.LastSettingBy = Outer.SettingByOverride;
			}
			else
			{
				Outer.LastSettingBy = "WebAdmin";
			}
			if ( CDSetting != None )
			{
				RoomStandard.SettingStaged( CDSetting, StagedBefore, Asked, CDPC != None || bForNow );
			}
			GameStateName = Outer.GetStateName();
			if ( GameStateName == 'PendingMatch' || GameStateName == 'MatchEnded' || GameStateName == 'TraderOpen' )
			{
				if ( None != CDSetting )
				{
					HistBefore = CDSetting.GetCurrentIndicator();
					TempString = CDSetting.CommitStagedChanges( WaveNum + 1 );
					if ( TempString != "" )
					{
						Outer.NoteSettingChange( CDSetting.GetOptionName(), HistBefore, CDSetting.GetCurrentIndicator() );
						ResponseMessage = TempString;
						RoomStandard.SettingCommitted( CDSetting );
						RoomStandard.Flush();
						RefleshWebInfo();
					}
				}
			}
		}
	}
	else if ( Call.Problem == CHAT_EXTRA )
	{
		ResponseMessage = GetExtraCommand(CommandTokens[0], EchoType);
	}
	else if ( Call.Problem != CHAT_NONE )
	{
		ResponseMessage = ProblemMessage( Call );
		EchoType = 'UMEcho';
	}

	if ( "" != ResponseMessage )
	{
		if ( bCaptureReply )
		{
			CapturedReply = ResponseMessage;
			return;
		}
		if ( Call.bPrivate && CDPC != None )
		{
			CDPC.LocalizedClientMessage( ResponseMessage, EchoType );
		}
		else
		{
			BroadcastLocalizedEcho( ResponseMessage, EchoType );
		}
		return;
	}
	`cdlog("Discarding unknown or unauthorized command: "$ CommandString, bLogControlledDifficulty);
}

/* The authority level a command needs when it is given a value; 255 when there is none */
function byte WriteLevel( string CmdName )
{
	local int Fit, Named;

	Fit = FindChatCommand( CmdName, 1, Named );
	return Fit != INDEX_NONE ? ChatCommands[Fit].AuthLevel : byte( 255 );
}

// Chat line -> what runs and who sees it.  Run and the chat routing
// (ChatRoute) both use this, so the line is shown exactly as the reply is.
function ResolveChat( CD_PlayerController CDPC, string CommandString, bool bSkipAuth, out ChatCall Call )
{
	local int n, Fit, Named;
	local byte AuthLevel;
	local bool bShare;
	local string T0;

	Call.Tokens.Length = 0;
	Call.Index = INDEX_NONE;
	Call.Problem = CHAT_NONE;
	Call.bPrivate = false;

	ParseStringIntoArray( CommandString, Call.Tokens, " ", true );
	if ( Call.Tokens.Length == 0 )
	{
		return;
	}
	T0 = Call.Tokens[0];
	if ( Left(T0, 1) != "!" )
	{
		if ( HasExtraCommand(T0) )
		{
			Call.Problem = CHAT_EXTRA;
		}
		return;
	}
	if ( T0 == "!" || T0 == "!cd" )
	{
		Call.Problem = CHAT_BARE;
		Call.bPrivate = true;
		return;
	}

	if ( bSkipAuth )
	{
		AuthLevel = 255;
	}
	else
	{
		AuthLevel = 0;
		if ( CDPC != None && CDPC.GetCDPRI() != None )
		{
			AuthLevel = CDPC.GetCDPRI().AuthorityLevel;
		}
	}

	// "!cdinfo full all": a look-up shown to everyone
	n = Call.Tokens.Length - 1;
	if ( n >= 1 && Call.Tokens[n] == "all" )
	{
		Fit = FindChatCommand( T0, n - 1, Named );
		if ( Fit != INDEX_NONE && CanShare(Fit, n - 1) && !SetsAll(T0, n, AuthLevel) )
		{
			bShare = true;
			Call.Tokens.Remove( n, 1 );
			n--;
		}
	}

	Fit = FindChatCommand( T0, n, Named );
	if ( Fit == INDEX_NONE )
	{
		if ( Named != INDEX_NONE )
		{
			Call.Problem = CHAT_USAGE;
			Call.Index = Named;
		}
		else if ( HasExtraCommand(T0) )
		{
			Call.Problem = CHAT_EXTRA;
			return;
		}
		else if ( Left(T0, 3) == "!cd" || Suggest(T0) != "" )
		{
			Call.Problem = CHAT_UNKNOWN;
		}
		else
		{
			return;   // "!!!", "!gg": plain chat
		}
		Call.bPrivate = true;
		return;
	}

	Call.Index = Fit;
	if ( AuthLevel < ChatCommands[Fit].AuthLevel )
	{
		Call.Problem = CHAT_DENIED;
		Call.bPrivate = true;
		return;
	}
	Call.Problem = CHAT_OK;
	Call.bPrivate = !bShare && IsPrivateCall( Fit, n );
}

// 0: plain chat, 1: a command everyone sees, 2: a command only the sender
// sees (CD_Survival.Broadcast shows the typed line to the sender only).
function int ChatRoute( Actor Sender, string CommandString )
{
	local ChatCall Call;

	ResolveChat( CD_PlayerController(Sender), CommandString, false, Call );
	if ( Call.Problem == CHAT_NONE )
	{
		return 0;
	}
	return Call.bPrivate ? 2 : 1;
}

// The command called CmdName that takes ParamCount parameters, or INDEX_NONE.
// Named: a command with that name at all (the one with the most parameters,
// for its usage), or INDEX_NONE.
private function int FindChatCommand( const string CmdName, const int ParamCount, out int Named )
{
	local int i, Hints;

	Named = INDEX_NONE;
	for ( i = 0; i < ChatCommands.Length; i++ )
	{
		if ( ChatCommands[i].Names.Find(CmdName) == INDEX_NONE )
		{
			continue;
		}
		Hints = ChatCommands[i].ParamHints.Length;
		if ( Named == INDEX_NONE || Hints > ChatCommands[Named].ParamHints.Length )
		{
			Named = i;
		}
		// a last hint that ends in "..." takes the rest of the line
		if ( ParamCount <= Hints || (Hints > 0 && Right(ChatCommands[i].ParamHints[Hints - 1], 3) == "...") )
		{
			return i;
		}
	}
	return INDEX_NONE;
}

private function bool IsPrivateCall( int Index, int ParamCount )
{
	switch ( ChatCommands[Index].ViewKind )
	{
		case VIEW_LOOKUP:
			return !Outer.bPublicInfoReplies;
		case VIEW_LOOKUP_BARE:
			return ParamCount == 0 && !Outer.bPublicInfoReplies;
		case VIEW_SELF:
			return true;
	}
	return false;
}

// "all" at the end shares a look-up, unless "all" is a parameter of the
// command itself (!cdrules all).
private function bool CanShare( int Index, int ParamCount )
{
	if ( TakesAll(Index) )
	{
		return false;
	}
	return ChatCommands[Index].ViewKind == VIEW_LOOKUP ||
		(ChatCommands[Index].ViewKind == VIEW_LOOKUP_BARE && ParamCount == 0);
}

private function bool TakesAll( int Index )
{
	local int i;

	for ( i = 0; i < ChatCommands[Index].ParamHints.Length; i++ )
	{
		if ( InStr("|" $ ChatCommands[Index].ParamHints[i] $ "|", "|all|") != INDEX_NONE )
		{
			return true;
		}
	}
	return false;
}

// "!cdboss all", "!cdperks all": a setting's look-up has the same name as the
// command that sets it.  From someone who may set it, "all" is the value.
private function bool SetsAll( const string CmdName, int ParamCount, byte AuthLevel )
{
	local int Index, Named;

	Index = FindChatCommand( CmdName, ParamCount, Named );
	return Index != INDEX_NONE && TakesAll(Index) && AuthLevel >= ChatCommands[Index].AuthLevel;
}

private function string ProblemMessage( const out ChatCall Call )
{
	local string S, Hint;

	switch ( Call.Problem )
	{
		case CHAT_BARE:
			return "<local>CD_ChatCommander.CommandBarHintMsg</local>";
		case CHAT_UNKNOWN:
			S = "<local>CD_ChatCommander.UnknownCommandMsg</local> " $ Call.Tokens[0];
			Hint = Suggest(Call.Tokens[0]);   // a search over every command name: once
			if ( Hint != "" )
			{
				S $= "  <local>CD_ChatCommander.DidYouMeanMsg</local> " $ Hint;
			}
			return S $ "\n<local>CD_ChatCommander.CommandBarHintMsg</local>";
		case CHAT_USAGE:
			return "<local>CD_ChatCommander.UsageMsg</local> " $ UsageOf(Call.Index);
		case CHAT_DENIED:
			return "<local>CD_ChatCommander.AuthorityShortageMsg</local>";
	}
	return "";
}

// "!cdinfo [full|basic|...]  (!cdinformation)"
function string UsageOf( int Index )
{
	local string S;
	local int i;

	S = ChatCommands[Index].Names[0];
	for ( i = 0; i < ChatCommands[Index].ParamHints.Length; i++ )
	{
		S @= "[" $ ChatCommands[Index].ParamHints[i] $ "]";
	}
	for ( i = 1; i < ChatCommands[Index].Names.Length; i++ )
	{
		S $= ", " $ ChatCommands[Index].Names[i];
	}
	return S;
}

// Up to three command names close to a mistyped one: names that start with
// it first, then names one edit away (two for "!cd..." names).
function string Suggest( string Token )
{
	local array<string> Found;
	local int Pass, i, j, Limit;
	local string N;

	Limit = (Left(Token, 3) == "!cd") ? 2 : 1;
	for ( Pass = 0; Pass <= Limit && Found.Length < 3; Pass++ )
	{
		for ( i = 0; i < ChatCommands.Length && Found.Length < 3; i++ )
		{
			for ( j = 0; j < ChatCommands[i].Names.Length && Found.Length < 3; j++ )
			{
				N = ChatCommands[i].Names[j];
				if ( N == Token || Found.Find(N) != INDEX_NONE )
				{
					continue;
				}
				if ( Pass == 0 ? (Len(Token) >= 4 && Left(N, Len(Token)) == Token)
				               : class'CD_ChatText'.static.Distance(Token, N, Pass) == Pass )
				{
					Found.AddItem(N);
				}
			}
		}
	}
	JoinArray( Found, N, ", " );
	return N;
}

function bool HasExtraCommand( string Key )
{
	local int i;

	for ( i = 0; i < PresetClass.default.Commands.Length; i++ )
	{
		if ( PresetClass.default.Commands[i].Key.Find(Key) != INDEX_NONE )
		{
			return true;
		}
	}
	return Left(Key, 3) == "!cd" && ExtraCommands.Find('Key', Mid(Key, 3)) != INDEX_NONE;
}

// Sets ViewKind of the commands named in Names (first names, space separated).
private function SetViewCommands( string Names, byte Kind )
{
	local array<string> List;
	local int i, j;

	ParseStringIntoArray( Names, List, " ", true );
	for ( i = 0; i < ChatCommands.Length; i++ )
	{
		for ( j = 0; j < List.Length; j++ )
		{
			if ( ChatCommands[i].Names[0] == List[j] )
			{
				ChatCommands[i].ViewKind = Kind;
			}
		}
	}
}

function string GetExtraCommand(string Key, out name EchoType)
{
	local int i, j, index;
	local float Chance;

	//	Preset
	for(i=0; i<PresetClass.default.Commands.length; i++)
	{
		if(PresetClass.default.Commands[i].Key.Find(Key) == INDEX_NONE)
			continue;

		Chance = FRand();
		
		for(j=0; j<PresetClass.default.Commands[i].ResList.length; j++)
		{
			if(Chance < PresetClass.default.Commands[i].ResList[j].Chance)
			{
				EchoType = PresetClass.default.Commands[i].ResList[j].Type;
				return PresetClass.default.Commands[i].ResList[j].Res;
			}
			else
			{
				Chance -= PresetClass.default.Commands[i].ResList[j].Chance;
			}
		}
	}

	//	Config
	if(Left(Key, 3) == "!cd")
	{
		index = ExtraCommands.Find('Key', Mid(Key, 3));
		if(index != INDEX_NONE)
		{
			return ExtraCommands[index].Res;
		}
	}

	return "";
}

function SetupChatCommands()
{
	local StructChatCommand scc;
	local int i;

	ChatCommands.Length = 0;

	// Info
	SetupSimpleCommand("!cdversion", "", "Display mod version", GetCDVersionChatString);
	SetupSimpleCommand("!cdlb", "!cdleaderboard", "Display the leaderboard", GetLeaderboardChatString);
	SetupSimpleCommand("!cddiff", "!cddifficulty", "Show the dynamic difficulty: mode, load and the last wave's team margin", GetDifficultyChatString);
	SetupSenderCommand("!cdweekly", "!cdwk", "Show this week's Weekly CD settings and ranking; 'apply' sets them", ShowWeekly, "apply");
	SetupSimpleCommand("!cdpi", "!cdplayerinfo", "Display Players' skills and weapons info", DisplayPlayerInfo);
	SetupParamCommand("!cdinfo", "", "full|basic|dynamic|albino|start|boss", "Display CD config", GetCDInfoChatStringCommand);
	SetupParamCommand("!cdsca", "!cdspawncycleanalyze", "cycle name\nwaveX\nwsfX", "Display Spawn Cycle Analysis", SCACommand);
	SetupParamCommand("!cds", "!cdstats", "acc|dmgd|dmgt|dosh|hs|hsacc|healsg|healsr|larg|hu|shotsf|shotsh", "Display players stats", GetCDStats);
	SetupSenderCommand("!rpwinfo", "", "Display restricions info", LogRPWInfo, "perk|skill|level|weapon");
	SetupSenderCommand("!cdh", "!cdhelp !cdguide", "Open the beginner's guide; cdr explains the ready system, ini the memory settings", DisplayCDHelp, "cdr|ini");
	SetupSenderCommand("!cdal", "!cdauthoritylevel", "Display player's authority level", DisplayAuthorityLevel);
	SetupSenderCommand("!cdbadges", "!cdbadge", "Show your achievement badges", ShowBadges);
	SetupSenderCommand("!cdrate", "", "Rate the cycle of the match that just ended, 1 (bad) to 5 (great)", RateCycle, "1-5");
	SetupSenderCommand("!cdhealth", "", "Show the server health line and write the recent events to the log", ShowHealth, , AdminLevel);
	SetupSenderCommand("!cdcheck", "", "Check the settings for conflicts and values that will not work as set", ConfigCheckCommand);
	SetupSenderCommand("!cdhistory", "", "Show the latest setting changes, who made them and the values before and after", HistoryCommand, "int", AdminLevel);
	SetupSenderCommand("!cdrestore", "", "Put back the value a setting had before change n of !cdhistory", RestoreCommand, "int", AdminLevel);
	SetupSenderCommand("!cdresetrecords", "!cdrr", "Start the rankings, the map and cycle totals or the list of matches again from now; nothing is deleted, undo brings the older ones back", ResetRecordsCommand, "ranking|stats|matches\nyes|undo", AdminLevel);
	SetupSenderCommand("!cdcard", "!cdcd", "Roguelite: show your cards and open the card window again; 1-3 picks one of this trader time's cards", CardCommand, "1|2|3");
	SetupSenderCommand("!cdtrain", "!cdtr", "Training: open the practice window; or call zeds (sc+fp 4 15 = 4 zeds, 15 m away), again, loop (the last practice again and again, with a score), pause, stop, god, ammo, heal, dosh, wave N; scene lists the kept team wipes, scene 1 plays the newest one again; Perk Certification: gunslinger, sharpshooter or swat starts a trial, results lists your bests", TrainCommand, "zeds|again|loop|pause|stop|god|ammo|heal|dosh|wave|scene|gunslinger|sharpshooter|swat|results\nstring\nint");
	SetupSenderCommand("!cdtemplate", "!cdtp", "Show this match's family and template and this server's templates; an admin publishes or hides one, or sets the default, for the next match", TemplateCommand, "publish|unpublish|default|mix|unmix\nroguelite|chaos|bossrush|hardcore|hardcore_x|casual|director|custom|free|wave|wipe|cert|none|chaos+hardcore|chaos+hardcore_x|hardcore+director|hardcore_x+director");
	SetupSenderCommand("!cdschedule", "!cdsch", "Show the server's weekly schedule: the rule of now, the next change and all rules; an admin turns it on or off, or adds or removes a rule", ScheduleCommand, "on|off|add|remove\nmon|tue|wed|thu|fri|sat|sun|all\n20:00\n23:00\nprofile\ntemplate");
	SetupSenderCommand("!cdfeature", "!cdft", "List the CD features and whether each is on; an admin turns one on or off (name on|off)", FeatureCommand, "scoreboard|deathrecap|leaderboard|badges|profilevote|replay|chattranslate|autoupdate\non|off");
	SetupSenderCommand("!cdhold", "", "Show the slots held for players who dropped and the join queue; 'clear' (admin) lets the held slots go", RejoinHoldCommand, "clear");

	// Server Interact
	SetupSimpleCommand("!cdpt", "!cdpausetrader", "Pause TraderTime countdown", PauseTraderTime);
	SetupSimpleCommand("!cdupt", "!cdunpausetrader", "Unpause TraderTime countdown", UnpauseTraderTime);
	SetupSimpleCommand("!cdst", "!cdskiptrader", "Skip trader time without countdown", HandleSkipTrader, AdminLevel);
	SetupSenderCommand("!cdr", "!cdready", "Ready up to begin the wave", ReadyUp);
	SetupSenderCommand("!cdur", "!cdunready", "Cancel your ready state", Unready);
	SetupSenderCommand("!cdahpf", "!cdallhpfakes", "Set HP Fakes for all categories", SetAllHPFakes, "int");
	SetupSenderCommand("!cdsr", "!cdswitchrole", "Switch roles between an active player and a spectator", SwitchRole);
	SetupSenderCommand("!cdfs", "!cdfillspares", "Buy ammo for dropped weapons", FillSparesCommand, "fal");
	SetupSenderCommand("!tdd", "!toggledisabledual", "Toggle if you disable to pickup dual pistols", ToggleDisableDual);
	SetupSenderCommand("!cdmuc", "!cdmaxupgradecount", "Check or change upgrade limit", HandleMaxUpgradeCount, "int");
	SetupSenderCommand("!cdaoc", "!cdantiovercap", "Check or change AntiOverCap", HandleAntiOverCap, "bool");
	SetupSenderCommand("!cdat", "!cdautotrader", "Automatically purchase registered loadout", AutoTraderCommand);
	
	// Client Interact
	SetupSenderCommand("!cdms", "!cdmystats", "Display your detailed stats", OpenPlayerStats);
	SetupSenderCommand("!ot", "!cdot", "Open trader menu", OpenTraderCommand);
	SetupSenderCommand("!cdm", "!cdmenu", "Open your client option menu", OpenClientMenu);
	SetupSenderCommand("!mv", "!cdmv", "Open the map vote menu", OpenMapVote);
	SetupSenderCommand("!mr", "!cdmr", "Open the match result menu", OpenTeamAward);
	SetupSenderCommand("!cdam", "!cdadminmenu", "Open the admin menu", OpenAdminMenu, , AdminLevel);
	SetupSenderCommand("!cdwho", "", "Display participants info", OpenPlayersMenu);
	SetupSenderCommand("!cdrecords", "!cdrec", "Open this server's past matches and rankings", OpenRecordsMenu);
	SetupSenderCommand("!cdrs", "!cdresetsettings", "Reset strange CD settings; show: what differs from the server's standard, back: return to the standard now, save: make the present settings the standard (admin)", ResetSettings, "show|back|save");
	SetupSenderCommand("!cdscp", "!cdspawncyclepreset", "Display Spawn Cycle Presets", OpenCycleMenu);
	SetupSenderCommand("!cdset", "!cdsettings", "Open the match settings menu", OpenMatchSettingsMenu);
	SetupSenderCommand("!cdw", "!cdwelcome !cdwc", "Open the welcome screen (server info, guide and command list)", OpenWelcome);
	SetupSenderCommand("!cdact", "!cdactions", "Open the actions page (buttons for votes, trader and info)", OpenActionsMenu);
	SetupSenderCommand("!cdbar", "!cdcommandbar", "Open the command bar: commands and their parameters are suggested as you type", OpenCommandBar);
	SetupSimpleCommand("!cdcode", "!cdsettingscode", "Show the settings code of the current settings", ShowSettingsCode);
	SetupSenderCommand("!cdload", "!cdloadcode", "Load settings from a settings code", LoadSettingsCode, "settings code");
	SetupSenderCommand("!cdprofile", "!cdpf", "List the room profiles", ListProfiles);
	SetupSenderCommand("!cdvote", "", "Start or join a vote for a room profile", VoteProfile, "profile name");
	SetupSenderCommand("!cdyes", "", "Agree with the running profile vote", VoteYes);
	SetupSenderCommand("!cdretry", "", "Vote to retry the wave after the team is wiped out", VoteRetry);
	SetupSenderCommand("!cdpractice", "!cdpr", "Practice one wave again and again (no number: the wave this cycle wipes on most); 'off' ends it", PracticeCommand, "wave|off", , true);
	SetupSenderCommand("!cdreport", "", "Report a player to the admins; only you see the line, and the report is kept in the chat log", ReportPlayer, "player\nreason...");
	SetupSenderCommand("!cdrules", "", "Show the server rules; 'all' shows them to everyone (admin)", ShowRules, "all");
	SetupSenderCommand("!cdafk", "", "Mark yourself away, or back; away players do not hold up the ready check", ToggleAFK);
	SetupSenderCommand("!cdscore", "!cdtier", "Show the difficulty score and Tier of a spawn cycle", ShowCycleScore, "cycle name|ini");
	
	// Omake
	SetupSenderCommand("!cdsz", "!cdspawnzed", "Spawn brain-dead zed", SpawnZedCommand, "zed code");
	SetupSenderCommand("!cdsa", "!cdspawnai", "Spawn AI zed", SpawnAICommand, "zed code");
	SetupSenderCommand("!cdkz", "!cdkillzeds", "Kill all existing zeds", HandleKillZeds);
	SetupSenderCommand("!cddosh", "", "Get Doshinegun or spawn Dosh Drone for fun", DoshPlayCommand, "drone");

	// Who sees the line and the reply (the rest: everyone)
	SetViewCommands("!cdtemplate !cdversion !cdlb !cddiff !cdpi !cdinfo !cdsca !cds !rpwinfo !cdh !cdal !cdbadges !cdhealth !cdcheck !cdhistory !cdresetrecords !cdfeature !cdcode !cdprofile !cdscore", VIEW_LOOKUP);
	SetViewCommands("!cdweekly !cdhold !cdmuc !cdaoc !cdrules", VIEW_LOOKUP_BARE);
	SetViewCommands("!cdreport !cdrate !cdfs !tdd !cdat !cdms !ot !cdm !mv !mr !cdam !cdwho !cdrecords !cdscp !cdtrain !cdset !cdw !cdact !cdbar", VIEW_SELF);

	// CD settings
	for ( i = 0; i < AllSettings.Length; i++ )
	{
		if ( AllSettings[i].GetChatReadCommand( scc ) )
		{
			scc.ViewKind = VIEW_LOOKUP;
			ChatCommands.AddItem( scc );
		}

		if ( AllSettings[i].GetChatWriteCommand( scc ) )
		{
			scc.ViewKind = VIEW_PUBLIC;
			// Server owners can keep setting changes to authorized players
			// (everyone else votes for a profile instead, #8).
			scc.AuthLevel = Max( scc.AuthLevel, class'CD_ProfileVote'.default.MinSettingsAuthLevel );
			ChatCommands.AddItem( scc );
		}
	}
}

private function SetupCommandBase( int i, const string CmdName, const string SecondName, const string Desc, const byte level, const bool bModCfg)
{
	local array<string> More;
	local int j;

	ChatCommands[i].Names.AddItem(CmdName);
	// SecondName may hold several other names, separated by spaces ("!cdwelcome !cdwc")
	ParseStringIntoArray(SecondName, More, " ", true);
	for (j = 0; j < More.Length; j++)
	{
		ChatCommands[i].Names.AddItem(More[j]);
	}
	ChatCommands[i].Description = Desc;
	ChatCommands[i].AuthLevel = level;
	ChatCommands[i].ModifiesConfig = bModCfg;
}

private function SetupSimpleCommand( const string CmdName, const string SecondName, const string Desc, const delegate<ChatCommandNullaryImpl> Impl, optional const byte level, optional const bool bModCfg )
{
	local int i;

	i = ChatCommands.length;
	ChatCommands.Add(1);
	SetupCommandBase(i, CmdName, SecondName, Desc, level, bModCfg);
	ChatCommands[i].NullaryImpl = Impl;
}

//	ParamHints should be parsed by "\n"
private function SetupParamCommand( const string CmdName, const string SecondName, const string ParamHints, const string Desc, const delegate<ChatCommandParamsImpl> Impl, optional const byte level, optional const bool bModCfg )
{
	local int i;
	local array<string> splitbuf;

	ParseStringIntoArray(ParamHints, splitbuf, "\n", true);
	i = ChatCommands.length;
	ChatCommands.Add(1);
	SetupCommandBase(i, CmdName, SecondName, Desc, level, bModCfg);
	ChatCommands[i].ParamHints = splitbuf;
	ChatCommands[i].ParamsImpl = Impl;
}

private function SetupSenderCommand( const string CmdName, const string SecondName, const string Desc, const delegate<ChatCommandSenderImpl> Impl, optional const string ParamHints, optional const byte level, optional const bool bModCfg)
{
	local int i;
	local array<string> splitbuf;

	ParseStringIntoArray(ParamHints, splitbuf, "\n", true);
	i = ChatCommands.length;
	ChatCommands.Add(1);SetupCommandBase(i, CmdName, SecondName, Desc, level, bModCfg);
	ChatCommands[i].ParamHints = splitbuf;
	ChatCommands[i].SenderImpl = Impl;
	ChatCommands[i].bNeedSender = true;
}

/***** Info and Help *****/
	private function string GetCDInfoChatStringCommand( const out array<string> params)
	{
		if(params.length == 0)
		{
			return GetCDInfoChatString( "brief" );
		}

		return GetCDInfoChatString( params[0] );
	}

	function string GetCDInfoChatString( const string Verbosity )
	{
		local int i;
		local string Result;
		
		if ( Verbosity == "full" )
		{
			Result = "";

			for ( i = 0; i < AllSettings.Length; i++ )
			{
				if ( 0 < i )
				{
					Result $= "\n";
				}
				Result $= AllSettings[i].GetChatLine();
			}
		}
		else if ( Verbosity == "basic" )
		{
			Result = "";

			for ( i = 0; i < BasicSettings.Length; i++ )
			{
				if ( 0 < i )
				{
					Result $= "\n";
				}
				Result $= BasicSettings[i].GetChatLine();
			}
		}
		else if ( Verbosity == "dynamic" )
		{
			Result = "";

			for ( i = 0; i < DynamicSettings.Length; i++ )
			{
				if ( 0 < i )
				{
					Result $= "\n";
				}
				Result $= DynamicSettings[i].GetChatLine();
			}
		}
		else if ( Verbosity == "albino" )
		{
			Result = AlbinoAlphasSetting.GetBriefChatLine() $ "\n" $
					 AlbinoCrawlersSetting.GetBriefChatLine() $ "\n" $
					 AlbinoGorefastsSetting.GetBriefChatLine() $ "\n" $
					 DisableRobotsSetting.GetBriefChatLine();

		}
		else if ( Verbosity == "start" )
		{
			Result = StartingWeaponTierSetting.GetBriefChatLine() $ "\n" $
					 StartwithFullAmmoSetting.GetBriefChatLine() $ "\n" $
					 StartwithFullGrenadeSetting.GetBriefChatLine() $ "\n" $
					 StartwithFullArmorSetting.GetBriefChatLine();
		}
		else if ( Verbosity == "boss" )
		{
			Result = DisableBossSetting.GetBriefChatLine() $ "\n" $
					 BossSetting.GetBriefChatLine() $ "\n" $
					 BossHPFakesSetting.GetBriefChatLine() $ "\n" $
					 BossDifficultySetting.GetBriefChatLine() $ "\n" $
					 DisableBossMinionsSetting.GetBriefChatLine();
		}
		else
		{
			Result = MaxMonstersSetting.GetBriefChatLine() $ "\n" $
					 CohortSizeSetting.GetBriefChatLine() $ "\n" $
					 WaveSizeFakesSetting.GetBriefChatLine() $ "\n";

			if(SpawnModFloat > 0.f)
				Result $= SpawnModSetting.GetBriefChatLine() $ "\n";

			Result $= SpawnPollSetting.GetBriefChatLine() $ "\n" $
					  SpawnCycleSetting.GetBriefChatLine();
		
			// if it's bosswave, include bosshpfakes
			if ( MyKFGRI.IsBossWave() )
			{
				Result = Result $ "\n" $ BossHPFakesSetting.GetBriefChatLine();
			}

			if (ScrakeHPFakesInt != 6 ||
				FleshpoundHPFakesInt != 6 ||
				QuarterpoundHPFakesInt != 6 ||
				TrashHPFakesInt != 6)
			{
				Result $= "\nAllHPFakes!=6";
			}
		}

		return Result;
	}

	private function string SCACommand( const out array<string> params)
	{
		local CD_SpawnCycle_Preset SCP;
		local SpawnCycleAnalysis Analysis;
		local string CycleName, option;
		local int TargetWave, TargetWSF;

		foreach params(option)
		{
			if (Left(option, 4) == "wave")
			{
				TargetWave = Clamp(int(Mid(option, 4)), 0, 11);
			}
			else if (Left(option, 3) == "wsf")
			{
				TargetWSF = Max(int(Mid(option, 3)), 1);
			}
			else if (SpawnCycleCatalog.ExistThisCycle(option, SCP))
			{
				CycleName = option;
			}
		}

		if (CycleName == "")
		{
			CycleName = SpawnCycle;
		}

		if (TargetWSF == 0)
		{
			TargetWSF = Max(1, WaveSizeFakesInt);
		}

		Analysis = SpawnCycleAnalyzer.Analyze(CycleName, TargetWave, TargetWSF, GameLength, GameDifficulty);
		BroadcastAnalysis(Analysis);
		return "";
	}

	public function BroadcastAnalysis(SpawnCycleAnalysis Analysis)
	{
		if (Analysis.bFailed)
		{
			BroadcastLocalizedEcho(Analysis.ErrorMessage);
			return;
		}

		if (Analysis.MediumMessage != "")
			BroadcastCDEcho(Analysis.MediumMessage);

		if (Analysis.LongMessage != "")
			BroadcastCDEcho(Analysis.LongMessage);

		if (Analysis.AdditionalMessage != "")
			BroadcastCDEcho(Analysis.AdditionalMessage);
	}

	private function string DisplayPlayerInfo()
	{
		local array<PlayerInvInfo> PInfo;
		local CD_PlayerController CDPC;
		local Inventory Inv;
		local int i, j, k;
		local bool bHide;
		local string Result;

		//	All players perk, skills and possessed weapons
		foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
		{
			if(CDPC.PlayerReplicationInfo.bOnlySpectator)
				continue;

			PInfo.Add(1);
			i = PInfo.length - 1;
			PInfo[i].PRI = CDPC.PlayerReplicationInfo;
			PInfo[i].Perk = CDPC.GetPerk().GetPerkClass();
			PInfo[i].Skill = "";

			for(j=0; j<10; j+=2)
				PInfo[i].Skill $= (CDPC.GetPerk().PerkSkills[j].bActive) ? "L" : "R";
			
			for(Inv=CDPC.Pawn.InvManager.InventoryChain; Inv!=None; Inv=Inv.Inventory)
			{
				switch(Inv.ItemName)
				{
					case class'KFGameContent.KFWeap_Healer_Syringe'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Berserker'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Commando'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Demolitionist'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_FieldMedic'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Firebug'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Gunslinger'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Sharpshooter'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Support'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_Survivalist'.default.ItemName:
					case class'KFGameContent.KFWeap_Knife_SWAT'.default.ItemName:
					case class'KFGameContent.KFWeap_Pistol_9mm'.default.ItemName:
					case class'KFGameContent.KFWeap_Welder'.default.ItemName:
						bHide = true;
				}

				if(!bHide)
				{
					if(Inv.ItemName != "")
					{
						PInfo[i].Inv.Add(1);
						j = PInfo[i].Inv.length - 1;
						PInfo[i].Inv[j].WeapName = Inv.ItemName;
						PInfo[i].Inv[j].UpgradeCount = KFWeapon(Inv).CurrentWeaponUpgradeIndex;
						PInfo[i].Inv[j].WeapCount = 1;
					}
				}
				else
					bHide = false;
			}
		}

		// All dropped pickup
		for(i=0; i<PickupTracker.WeaponPickupRegistry.length; i++)
		{
			j = PInfo.Find('PRI', PickupTracker.WeaponPickupRegistry[i].OrigOwnerPRI);

			if(j == INDEX_NONE)
				continue;

			k = PInfo[j].Inv.Find('WeapName', PickupTracker.WeaponPickupRegistry[i].KFWClass.default.ItemName);

			if(k == INDEX_NONE)
			{
				if(PickupTracker.WeaponPickupRegistry[i].KFWClass.default.ItemName == "")
					continue;

				PInfo[j].Inv.Add(1);
				k = PInfo[j].Inv.length - 1;
				PInfo[j].Inv[k].WeapName = PickupTracker.WeaponPickupRegistry[i].KFWClass.default.ItemName;
				PInfo[j].Inv[k].UpgradeCount = KFWeapon(PickupTracker.WeaponPickupRegistry[i].KFDP.Inventory).CurrentWeaponUpgradeIndex;
				PInfo[j].Inv[k].WeapCount = 1;
			}

			else
			{
				PInfo[j].Inv[k].UpgradeCount = Max(PInfo[j].Inv[k].UpgradeCount, KFWeapon(PickupTracker.WeaponPickupRegistry[i].KFDP.Inventory).CurrentWeaponUpgradeIndex);
				PInfo[j].Inv[k].WeapCount ++;
			}
		}
		
		//	Compile Message
		for(i=0; i<PInfo.length; i++)
		{
			Result $= "\n\n" $ PInfo[i].PRI.PlayerName @ "|" @  Mid(string(PInfo[i].Perk), 7) @ "|" @ PInfo[i].Skill;

			for(j=0; j<PInfo[i].Inv.length; j++)
			{
				Result $= "\n" $ string(PInfo[i].Inv[j].WeapCount) @ PInfo[i].Inv[j].WeapName;

				if(PInfo[i].Inv[j].UpgradeCount > 0)
					Result $= " (+" $ string(PInfo[i].Inv[j].UpgradeCount) $ ")";
			}
		}

		BroadcastLocalizedEcho("<local>CD_Survival.SeeConsoleString</local>");
		foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
			CDPC.PrintConsole(Result);

		return "";
	}

	private function string GetCDStats( const out array<string> params)
	{
		return StatsSystem.CDStatsCommand(params);
	}

	private function string LogRPWInfo(const array<string> Params, CD_PlayerController CDPC)
	{
		local string Result;
		local int i;

		Result = "";

		if (Params.length == 0 || Params[0] == "perk")
		{
			Result $= "[Perk Restrictions]\n";
			for(i=0; i<AuthorityHandler.PerkRestrictions.length; i++)
			{
				if(AuthorityHandler.PerkRestrictions[i].RequiredLevel > 0)
					Result $= Mid(string(AuthorityHandler.PerkRestrictions[i].Perk), 7) $ ": only available for authorized users.\n";
			}
		}
		if (Params.length == 0 || Params[0] == "skill")
		{
			Result $= "[Banned Skills]\n";
			for(i=0; i<AuthorityHandler.SkillRestrictions.length; i++)
			{
				Result $= Mid(string(AuthorityHandler.SkillRestrictions[i].Perk), 7) $ ": ";
				Result $= CDPC.SkillBanMessage(AuthorityHandler.SkillRestrictions[i].Perk, AuthorityHandler.SkillRestrictions[i].Skill) $ "\n";
			}
		}
		if (Params.length == 0 || Params[0] == "level")
		{
			Result $= "[Level Restrictions]\n";
			Result $= (AuthorityHandler.bRequireLv25) ? "Level 25 is required" : "No restrictions";
		}
		if (Params.length == 0 || Params[0] == "weapon")
		{
			Result $= "\n[Weapon Restrictions]\nAll weapons seen in trader are available.\n " $
					"Max Upgrade Count: " $ string(MaxUpgrade) $ "\n" $
					"Anti Over Cap: " $ string(AuthorityHandler.bAntiOvercap);
		}

		BroadcastRPWEcho(Result);
		return "";
	}

	private function string DisplayCDHelp(const array<string> Params, CD_PlayerController CDPC)
	{
		if(Params.Length > 0 && Params[0] == "ini")
		{
			BroadcastLocalizedEcho("<local>CD_Survival.IniHelpHeader</local>");
			return	"1. Go to the following directory in your documents:\n" $
					"  C:\Documents\My Games\KillingFloor2\KFGame\Config\n" $
					"2. Find the KFEngine file in the Config folder and open it using Notepad\n" $
					"3. Find the following lines in the KFEngine file:\n" $
					"  MaxObjectsNotConsideredByGC=179220\n" $
					"  SizeOfPermanentObjectPool=179220\n" $
					"4. Change the values of these parameters to:\n" $
					"  MaxObjectsNotConsideredByGC=33476\n" $
					"  SizeOfPermanentObjectPool=0\n" $
					"5. Save the KFEngine file and enjoy.";
		}
		else if (Params.Length > 0 && Params[0] == "cdr")
		{
			return "<local>CD_Survival.ReadyHelpHeader</local>";
		}
		else
		{
			// the beginner's guide inside the game; its web version: this server's /cdguide/
			// (or GuideURL), the published pages in a solo game
			CDPC.ClientOpenGuide(class'CD_GuideWeb'.static.GuideLocation(CDPC.WorldInfo));
		}
		return "";
	}

	private function string DisplayAuthorityLevel(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.ShowAuthorityLevel();
		return "";
	}

/***** Open Menu *****/
	private function string OpenTraderCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bTraderIsOpen)
		{
			CDPC.OpenTraderMenu();			
		}
		return "";
	}

	private function string OpenPlayerStats(const array<string> Params, CD_PlayerController CDPC)
	{
		if(WaveNum < 1)
		{
			CDPC.ShowLocalizedPopup("ERROR", "<local>CD_StatsSystem.BeforeStartError</local>");
		}
		else
		{
			ShowMapVote('PlayerStats', CDPC);
		}

		return "";
	}

	private function string OpenClientMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.ClientOption();
		return "";
	}

	private function string OpenMapVote(const array<string> Params, CD_PlayerController CDPC)
	{
		ShowMapVote('MapVote', CDPC);
		return "";
	}

	private function string OpenTeamAward(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bMatchIsOver)
		{
			ShowMapVote('TeamAward', CDPC);
		}
		else
		{
			CDPC.ShowLocalizedPopup("ERROR", "<local>CD_Survival.CurrentlyUnavailableMsg</local>");
		}
		return "";
	}

	private function string OpenAdminMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.AdminMenu();
		return "";
	}

	private function string OpenPlayersMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.OpenPlayersMenu();
		return "";
	}

	private function string OpenRecordsMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.OpenRecordsMenu();
		return "";
	}

	private function string OpenCycleMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.CycleOption();
		return "";
	}

	private function string OpenMatchSettingsMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.MatchSettings();
		return "";
	}

	private function string OpenWelcome(const array<string> Params, CD_PlayerController CDPC)
	{
		class'CD_Welcome'.static.Send(CDPC, true);
		return "";
	}

	private function string OpenActionsMenu(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.Actions();
		return "";
	}

	private function string OpenCommandBar(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.ClientOpenCommandBar("");
		return "";
	}

/***** Wave retry (#1) *****/
	private function string VoteRetry(const array<string> Params, CD_PlayerController CDPC)
	{
		return (WaveRetry != None) ? WaveRetry.Vote(CDPC) : "";
	}

/***** Practice mode (#29) *****/
	private function string PracticeCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local int Wave, Wipes;

		if ( Params.Length == 0 )
		{
			if ( CycleStats == None )
			{
				return "";
			}
			Wave = CycleStats.WeakWave( SpawnCycle, GameLength, Wipes );
			if ( Wave == 0 )
			{
				return "<local>CD_Survival.PracticeNoWeakMsg</local>";
			}
			return "<local>CD_Survival.PracticeWeakMsg</local>" $ Wipes $ "\n" $ SetPracticeWave( Wave );
		}
		if ( Params[0] ~= "off" || Params[0] == "0" )
		{
			return SetPracticeWave( 0 );
		}
		Wave = int( Params[0] );
		if ( Wave <= 0 )
		{
			return "<local>CD_Survival.PracticeRangeMsg</local>" $ (WaveMax - 1);
		}
		return SetPracticeWave( Wave );
	}

/***** Weekly CD (#12) *****/
	private function string ShowWeekly(const array<string> Params, CD_PlayerController CDPC)
	{
		local string Cycle;
		local int MM, WSF;

		if ( Leaderboard == None || !FeatureOn("leaderboard") )
		{
			return "<local>CD_Survival.FeatureOffMsg</local>leaderboard";
		}
		if ( Params.Length > 0 && Params[0] ~= "apply" )
		{
			Leaderboard.WeeklyPreset( Leaderboard.WeekIndex(), Cycle, MM, WSF );
			if ( Cycle == "" )
			{
				return "<local>CD_Leaderboard.NoneText</local>";
			}
			// the same path as typing them, with the same permission checks and messages
			RunCDChatCommandIfAuthorized( CDPC, "!cdsc " $ Cycle );
			RunCDChatCommandIfAuthorized( CDPC, "!cdmm " $ MM );
			RunCDChatCommandIfAuthorized( CDPC, "!cdwsf " $ WSF );
			return "";
		}
		return Leaderboard.WeeklyText();
	}

/***** Achievement badges (#14) *****/
	private function string ShowBadges(const array<string> Params, CD_PlayerController CDPC)
	{
		return (Badges != None && CDPC != None) ? Badges.TotalsText(CDPC.PlayerReplicationInfo) : "";
	}

/***** Cycle rating (#25) *****/
	private function string RateCycle(const array<string> Params, CD_PlayerController CDPC)
	{
		local string Why;

		if (CycleStats == None || CDPC == None || CDPC.PlayerReplicationInfo == None)
		{
			return "";
		}
		Why = CycleStats.Rate(class'OnlineSubsystem'.static.UniqueNetIdToString(CDPC.PlayerReplicationInfo.UniqueId),
			Params.Length > 0 ? int(Params[0]) : 0);
		return (Why != "") ? Why : "<local>CD_CycleStats.RateThanks</local>" $ CycleStats.RatedCycle;
	}

/***** Server health (#24) *****/
	private function string ShowHealth(const array<string> Params, CD_PlayerController CDPC)
	{
		return (HealthLog != None) ? HealthLog.GetSummary() : "";
	}

/***** Settings check (#47) and history (#52) *****/
	private function string ConfigCheckCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if ( ConfigCheck == None )
		{
			return "";
		}
		ConfigCheck.Run();
		return ConfigCheck.ChatText();
	}

	private function string HistoryCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if ( SettingsHistory == None )
		{
			return "";
		}
		return SettingsHistory.ChatText( Params.Length > 0 ? Clamp(int(Params[0]), 1, 20) : 5 );
	}

	/* !cdresetrecords: what counts from when; <kind> yes starts it again from now, <kind> undo takes the last reset back */
	private function string ResetRecordsCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local string Kind, S;
		local int i;

		if ( RecordStore == None )
		{
			return "";
		}
		Kind = Params.Length > 0 ? Locs(Params[0]) : "";
		if ( !RecordStore.IsKind(Kind) )
		{
			S = "<local>CD_RecordStore.Head</local>";
			for ( i = 0; i < 3; i++ )
			{
				Kind = class'CD_RecordStore'.default.Kinds[i];
				S $= "\n " $ Kind $ " - <local>CD_RecordStore.Kind_" $ Kind $ "</local>: " $ (RecordStore.CountsFrom(Kind) != ""
					? "<local>CD_RecordStore.FromText</local> " $ RecordStore.CountsFrom(Kind) $ " (" $ RecordStore.ResetBy(Kind) $ ")"
					: "<local>CD_RecordStore.AllText</local>");
			}
			return S $ "\n!cdresetrecords <ranking|stats|matches> <yes|undo>";
		}
		S = "<local>CD_RecordStore.Kind_" $ Kind $ "</local>: ";
		if ( Params.Length > 1 && Params[1] ~= "yes" )
		{
			RecordStore.StartAgain(Kind, (CDPC != None && CDPC.PlayerReplicationInfo != None) ? CDPC.PlayerReplicationInfo.PlayerName : "WebAdmin");
			RankingChanged();
			return S $ "<local>CD_RecordStore.DoneText</local>\n!cdresetrecords " $ Kind $ " undo";
		}
		if ( Params.Length > 1 && Params[1] ~= "undo" )
		{
			if ( !RecordStore.TakeBack(Kind) )
			{
				return S $ "<local>CD_RecordStore.NoResetText</local>";
			}
			RankingChanged();
			return S $ "<local>CD_RecordStore.UndoneText</local>";
		}
		return S $ "<local>CD_RecordStore.AskText</local>\n!cdresetrecords " $ Kind $ " yes";
	}

	/* The weekly ranking in the header of the map vote is made from the records */
	private function RankingChanged()
	{
		if ( Leaderboard != None )
		{
			Leaderboard.PublishWeekly();
		}
	}

	private function string RestoreCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if ( Params.Length == 0 )
		{
			return "<local>xVoteWebApp.HistoryRestoreUsage</local>";
		}
		return RestoreSetting( int(Params[0]), (CDPC != None && CDPC.PlayerReplicationInfo != None) ? CDPC.PlayerReplicationInfo.PlayerName : "WebAdmin", CDPC != None );
	}

	/* !cdtemplate: this match and the server's templates; !cdtemplate publish|unpublish|default <id> and mix|unmix <a+b> (admin, next match) (#61, #74) */
	private function string CardCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_Module_Roguelite M;

		M = (ActiveModule != None) ? CD_Module_Roguelite(ActiveModule.Part(class'CD_Module_Roguelite')) : None;
		if ( M == None || CDPC == None )
		{
			return "<local>CD_Module_Roguelite.NotRogueliteMsg</local>";
		}
		return M.CardCommand(CDPC, Params.Length > 0 ? Params[0] : "");
	}

	/* !cdtrain (#68): the Free Practice window, or its words */
	private function string TrainCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_Module_Training M;
		local array<string> P;
		local string Line;

		M = (ActiveModule != None) ? CD_Module_Training(ActiveModule.Part(class'CD_Module_Training')) : None;
		if ( M == None || CDPC == None )
		{
			return "<local>CD_Module_Training.NotTrainingMsg</local>";
		}
		P = Params;
		JoinArray(P, Line, " ");
		return M.Command(CDPC, Line);
	}

	private function string TemplateCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if ( Params.Length == 0 || Params[0] ~= "list" || Params[0] ~= "all" )
		{
			return TemplateListText();
		}
		if ( CDPC != None && !CDPC.hasAdminLevel() )
		{
			return "<local>CD_Features.AdminOnlyMsg</local>";
		}
		if ( Params.Length < 2 )
		{
			return "<local>CD_Templates.Usage</local>";
		}
		return SetTemplateState( Params[0], Params[1], (CDPC != None && CDPC.PlayerReplicationInfo != None) ? CDPC.PlayerReplicationInfo.PlayerName : "WebAdmin", CDPC != None );
	}

	/* !cdfeature: the list; !cdfeature <name> on|off (admin): the same switch as the admin menu and WebAdmin (CD_Features) */
	private function string ScheduleCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if ( Params.Length == 0 )
		{
			return class'CD_Schedule'.static.Text( Outer );
		}
		if ( CDPC != None && !CDPC.hasAdminLevel() )
		{
			return "<local>CD_Features.AdminOnlyMsg</local>";
		}
		return class'CD_Schedule'.static.Command( Outer, Params, (CDPC != None && CDPC.PlayerReplicationInfo != None) ? CDPC.PlayerReplicationInfo.PlayerName : "WebAdmin" );
	}
	private function string FeatureCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local bool bOn;

		if ( Features == None )
		{
			return "";
		}
		if ( Params.Length < 2 )
		{
			return Features.ChatText();
		}
		if ( CDPC != None && !CDPC.hasAdminLevel() )
		{
			return "<local>CD_Features.AdminOnlyMsg</local>";
		}
		bOn = Params[1] ~= "on" || Params[1] ~= "true" || Params[1] == "1";
		if ( !bOn && !(Params[1] ~= "off" || Params[1] ~= "false" || Params[1] == "0") )
		{
			return "<local>CD_Features.ListUsage</local>";
		}
		return Features.Set( Params[0], bOn, (CDPC != None && CDPC.PlayerReplicationInfo != None) ? CDPC.PlayerReplicationInfo.PlayerName : "WebAdmin", CDPC != None );
	}

/***** Room profiles and voting (#8) *****/
	/*
	 * !cdscore [cycle|ini]: score and Tier at the baseline (Long / HoE /
	 * WSF 12 / MM 32 / CS 6, same as the web tier list), then the score
	 * with the room's current length, difficulty, WSF, MM and CS.
	 */
	private function string ShowCycleScore(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_CycleScorer Scorer;
		local CD_CycleScorer.CycleScore S, Now;
		local CD_CycleScorer.ScoreCondition Cond;
		local array<string> Defs;
		local string CycleName;
		local int Index;

		CycleName = (Params.Length > 0) ? Params[0] : SpawnCycle;
		Scorer = SpawnCycleCatalog.GetScorer();
		Cond.GameLength = GameLength;
		Cond.Difficulty = Round(GameDifficulty);
		Cond.WSF = (WaveSizeFakesInt > 0) ? WaveSizeFakesInt : Scorer.GetBaseline().WSF;
		Cond.MM = (MaxMonstersInt > 0) ? MaxMonstersInt : Scorer.GetBaseline().MM;
		Cond.CS = (CohortSizeInt > 0) ? CohortSizeInt : Scorer.GetBaseline().CS;

		if (CycleName ~= "ini")
		{
			Defs = SpawnCycleDefs;
			S = Scorer.ScoreDefs(Defs, Scorer.GetBaseline());
			Now = Scorer.ScoreDefs(Defs, Cond);
		}
		else
		{
			Index = SpawnCycleCatalog.FindPresetIndex(CycleName);
			if (Index == INDEX_NONE)
			{
				return "<local>CD_CycleScorer.UnknownCycleMsg</local>" $ CycleName;
			}
			CycleName = SpawnCycleCatalog.SpawnCyclePresetList[Index].GetName();
			SpawnCycleCatalog.GetPresetScore(Index, S);
			SpawnCycleCatalog.ScorePreset(Index, Cond, Now);
		}
		if (!S.bValid)
		{
			return Scorer.Describe(CycleName, S);
		}
		return Scorer.Describe(CycleName, S, true)
			$ "\n<local>CD_CycleScorer.NowLabel</local> (WSF " $ Cond.WSF $ " / MM " $ Cond.MM $ " / CS " $ Cond.CS $ "): "
			$ (Now.bValid ? class'CD_CycleScorer'.static.FormatScore(Now.Score) $ " / Tier " $ Now.Tier : "-");
	}

	private function string ListProfiles(const array<string> Params, CD_PlayerController CDPC)
	{
		return (ProfileVote != None) ? ProfileVote.ListProfiles() : "";
	}

	private function string VoteProfile(const array<string> Params, CD_PlayerController CDPC)
	{
		if (ProfileVote == None)
		{
			return "";
		}
		if (Params.Length == 0)
		{
			return ProfileVote.ListProfiles();
		}
		return ProfileVote.Vote(CDPC, Params[0]);
	}

	private function string VoteYes(const array<string> Params, CD_PlayerController CDPC)
	{
		return (ProfileVote != None) ? ProfileVote.Yes(CDPC) : "";
	}

/***** Settings code (#6) *****/
	private function string ShowSettingsCode()
	{
		return "<local>CD_SettingsCode.CodeMsg</local>" $ class'CD_SettingsCode'.static.Build(AllSettings);
	}

	// Runs every entry of the code as the setting's own chat command, so each
	// one is checked, staged, applied and announced exactly as in chat.
	private function string LoadSettingsCode(const array<string> Params, CD_PlayerController CDPC)
	{
		local array<string> Keys, Values;
		local string Command;
		local int i, Bad, Loaded;

		if (Params.Length == 0)
		{
			return "<local>CD_SettingsCode.UsageMsg</local>";
		}
		// One message instead of one refusal per setting in the code.
		if (CDPC.GetCDPRI().AuthorityLevel < class'CD_ProfileVote'.default.MinSettingsAuthLevel)
		{
			return "<local>CD_ProfileVote.NoDirectChangeMsg</local>";
		}

		Bad = class'CD_SettingsCode'.static.Parse(Params[0], Keys, Values);
		for (i = 0; i < Keys.Length; i++)
		{
			Command = class'CD_SettingsCode'.static.FindWriteCommand(AllSettings, Keys[i]);
			if (Command == "")
			{
				Bad++;
				continue;
			}
			RunCDChatCommandIfAuthorized(CDPC, Command @ Values[i]);
			Loaded++;
		}

		if (Loaded == 0)
		{
			return "<local>CD_SettingsCode.NothingLoadedMsg</local>";
		}
		if (Bad > 0)
		{
			return "<local>CD_SettingsCode.LoadedMsg</local>" $ Loaded @ "<local>CD_SettingsCode.SkippedMsg</local>" $ Bad;
		}
		return "<local>CD_SettingsCode.LoadedMsg</local>" $ Loaded;
	}

/***** Server Interact *****/
	/* !cdrs show | back | save: the server's standard settings (CD_RoomStandard) */
	private function string StandardCommand( string Op, CD_PlayerController CDPC )
	{
		local array<CD_RoomStandard.ValueChange> L;
		local string S, Who;
		local bool bNow;
		local int i, n, Level;

		if ( !RoomStandard.Dedicated() )
		{
			return "<local>CD_RoomStandard.SoloMsg</local>";
		}
		Who = ( CDPC.PlayerReplicationInfo != None ) ? CDPC.PlayerReplicationInfo.PlayerName : "?";
		if ( CDPC.GetCDPRI() != None )
		{
			Level = CDPC.GetCDPRI().AuthorityLevel;
		}
		switch ( Locs( Op ) )
		{
			case "save":
				if ( Level < AdminLevel )
				{
					return "<local>CD_RoomStandard.AdminOnlyMsg</local>";
				}
				n = RoomStandard.KeepAll( Who );
				return n > 0 ? "<local>CD_RoomStandard.SavedMsg|" $ n $ "</local>" : "<local>CD_RoomStandard.SameMsg</local>";

			case "back":
				if ( Level < Max( WriteLevel( "!cdmm" ), class'CD_ProfileVote'.default.MinSettingsAuthLevel ) )
				{
					return "<local>CD_ProfileVote.NoDirectChangeMsg</local>";
				}
				RoomStandard.Changes( L );
				for ( i = 0; i < L.Length; i++ )
				{
					// what only an admin can change, only an admin takes back
					if ( Level < AdminLevel && class'CD_SettingsCode'.static.WriteCommandForOption( AllSettings, L[i].Key ) == "" )
					{
						return "<local>CD_RoomStandard.AdminOnlyMsg</local>";
					}
				}
				bNow = RoomStandard.CommitsNow();
				n = RoomStandard.ReturnToStandard( Who );
				return n > 0 ? "<local>CD_RoomStandard." $ ( bNow ? "BackMsg" : "BackWaveMsg" ) $ "|" $ n $ "</local>" : "<local>CD_RoomStandard.SameMsg</local>";

			case "show":
				RoomStandard.Changes( L );
				if ( L.Length == 0 )
				{
					return "<local>CD_RoomStandard.SameMsg</local>";
				}
				S = "<local>CD_RoomStandard." $ ( RoomStandard.IsOn() ? "ListHead" : "ListHeadOff" ) $ "</local>";
				for ( i = 0; i < L.Length; i++ )
				{
					S $= "\n " $ L[i].Key $ "=" $ class'CD_RoomStandard'.static.Shown( L[i].Now ) $ " (<local>CD_RoomStandard.StandardWord</local> " $ class'CD_RoomStandard'.static.Shown( L[i].Kept ) $ ")";
				}
				return S;
		}
		return "!cdrs show | back | save";
	}

	function string ResetSettings(const array<string> Params, CD_PlayerController CDPC)
	{
		local array<string> PendingCommands;
		local int i;

		if ( Params.Length > 0 )
		{
			return StandardCommand( Params[0], CDPC );
		}

		if(AlbinoAlphasBool			!= DefaultCDSettings.AlbinoAlphas)		PendingCommands.AddItem("!cdaa" @ string(DefaultCDSettings.AlbinoAlphas));
		if(AlbinoCrawlersBool		!= DefaultCDSettings.AlbinoCrawlers)	PendingCommands.AddItem("!cdac" @ string(DefaultCDSettings.AlbinoCrawlers));
		if(AlbinoGorefastsBool		!= DefaultCDSettings.AlbinoGorefasts)	PendingCommands.AddItem("!cdag" @ string(DefaultCDSettings.AlbinoGorefasts));
		if(bDisableRobots			!= DefaultCDSettings.DisableRobots)		PendingCommands.AddItem("!cddr" @ string(DefaultCDSettings.DisableRobots));
		if(bDisableSpawners			!= DefaultCDSettings.DisableSpawners)	PendingCommands.AddItem("!cdds" @ string(DefaultCDSettings.DisableSpawners));
		if(FleshpoundRageSpawnsBool	!= DefaultCDSettings.FPRageSpawns)		PendingCommands.AddItem("!cdfprs" @ string(DefaultCDSettings.FPRageSpawns));
		if(StartingWeaponTierInt	!= DefaultCDSettings.StartingWeapTier)	PendingCommands.AddItem("!cdswt" @ string(DefaultCDSettings.StartingWeapTier));
		if(bStartwithFullAmmo		!= DefaultCDSettings.StartwithFullAmmo)	PendingCommands.AddItem("!cdswfa" @ string(DefaultCDSettings.StartwithFullAmmo));
		if(bStartwithFullArmor		!= DefaultCDSettings.StartwithFullArmor)PendingCommands.AddItem("!cdswfar" @ string(DefaultCDSettings.StartwithFullArmor));
		if(bStartwithFullGrenade	!= DefaultCDSettings.StartwithFullGrenade)PendingCommands.AddItem("!cdswfg" @ string(DefaultCDSettings.StartwithFullGrenade));
		if(FleshpoundHPFakesInt		!= DefaultCDSettings.HPFakes)			PendingCommands.AddItem("!cdfphpf" @ string(DefaultCDSettings.HPFakes));
		if(ScrakeHPFakesInt			!= DefaultCDSettings.HPFakes)			PendingCommands.AddItem("!cdschpf" @ string(DefaultCDSettings.HPFakes));
		if(QuarterpoundHPFakesInt	!= DefaultCDSettings.HPFakes)			PendingCommands.AddItem("!cdqphpf" @ string(DefaultCDSettings.HPFakes));
		if(TrashHPFakesInt			!= DefaultCDSettings.HPFakes)			PendingCommands.AddItem("!cdthpf" @ string(DefaultCDSettings.HPFakes));
		if(ZedsTeleportCloserBool	!= DefaultCDSettings.ZedsTeleportCloser)PendingCommands.AddItem("!cdztc" @ string(DefaultCDSettings.ZedsTeleportCloser));
		
		if(PendingCommands.length > 0)
		{
			for(i=0; i<PendingCommands.length; i++)
			{
				RunCDChatCommandIfAuthorized(CDPC, PendingCommands[i]);
			}
			return "<local>CD_ChatCommander.ResetSettingsMsg</local>";
		}
		return "<local>CD_ChatCommander.ResetNothingMsg</local>";
	}

	function string SetAllHPFakes( const array<string> Params, CD_PlayerController CDPC)
	{
		ChatCommander.RunCDChatCommandIfAuthorized( CDPC, "!cdfphpf " $ params[0] );
		ChatCommander.RunCDChatCommandIfAuthorized( CDPC, "!cdqphpf " $ params[0] );
		ChatCommander.RunCDChatCommandIfAuthorized( CDPC, "!cdschpf " $ params[0] );
		ChatCommander.RunCDChatCommandIfAuthorized( CDPC, "!cdthpf " $ params[0] );
		return "";
	}

	private function string SwitchRole(const array<string> Params, CD_PlayerController CDPC)
	{
		local string result;

		//	Check Server Capacity
		if( AtCapacity(!CDPC.PlayerReplicationInfo.bOnlySpectator, CDPC.PlayerReplicationInfo.UniqueId) )
		{
			BroadCastLocalizedEcho("<local>CD_PlayerController.CapacityErrorMsg</local>", 'RPWEcho');
			return "";
		}

		//	for active players
		if(!CDPC.PlayerReplicationInfo.bOnlySpectator)
		{
			if(CDPC.Pawn != none)
			{
				CDPC.ServerSuicide();
				CDPC.Pawn.Destroy();
			}
		}
	   
		//	for everyone
		if(CDPC.Role == ROLE_Authority)
		{
			//	spectators
			if(!CDPC.PlayerReplicationInfo.bOnlySpectator)
			{
			   if(NumSpectators != MaxSpectators)
				{
				    CDPC.GotoState('Spectating');
				    CDPC.PlayerReplicationInfo.bOnlySpectator = true;
				    CDPC.PlayerReplicationInfo.bIsSpectator = true;
				    CDPC.PlayerReplicationInfo.bOutOfLives = true;
				    -- NumPlayers;
				    ++ NumSpectators;
				    result = CDPC.PlayerReplicationInfo.GetHumanReadableName() @ "<local>CD_PlayerController.BeSpectatorString</local>";
				}
			}

			//	active players
			else
			{
			   CDPC.PlayerReplicationInfo.bOnlySpectator = false;
			   CDPC.PlayerReplicationInfo.bReadyToPlay = CDGRI.bMatchHasBegun;
			   CDPC.GotoState('PlayerWaiting');
			   CDPC.ServerRestartPlayer();
			   CDPC.ServerChangeTeam(0);
			   ++ NumPlayers;
			   -- NumSpectators;
			   result = CDPC.PlayerReplicationInfo.GetHumanReadableName() @ "<local>CD_PlayerController.BePlayerString</local>";
			}

			CDPC.UpdateSpectateURL(CDPC.PlayerReplicationInfo.bOnlySpectator);
		}
		return result;
	}

	private function string HandleSkipTrader()
	{
		if(!MyKFGRI.bTraderIsOpen)
		{
			return "<local>CD_Survival.UnavailableInWaveMsg</local>";
		}
		else
		{
			SkipTrader(1);
			return "<local>CD_Survival.AdminSkipTraderMsg</local>";
		}
	}

	private function string FillSparesCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		CD_BuyAmmo((Params.length==0 ? "" : Params[0]), CDPC);
		return "";
	}

	private function string ToggleDisableDual(const array<string> Params, CD_PlayerController CDPC)
	{
		CDPC.bDisableDual = !CDPC.bDisableDual;
		BroadcastPersonalEcho("DisableDual=" $ string(CDPC.bDisableDual), 'CDEcho', CDPC);
		return "";
	}

	private function string HandleMaxUpgradeCount(const array<string> Params, CD_PlayerController CDPC)
	{
		if(Params.length == 0)
		{
			return "MaxUpgradeCount=" $ string(CDGRI.MaxUpgrade);
		}

		if(CDPC.GetCDPRI().AuthorityLevel < AdminLevel)
		{
			BroadcastLocalizedEcho("<local>CD_Survival.AccessDeniedString</local>MaxUpgradeCount\n" $
								   "MaxUpgradeCount=" $ string(CDGRI.MaxUpgrade), 'UMEcho');
			return "";
		}

		return SetMaxUpgrade(int(Params[0]));
	}

	private function string HandleAntiOverCap(const array<string> Params, CD_PlayerController CDPC)
	{
		if(Params.length == 0)
		{
			return "AntiOvercap=" $ string(AuthorityHandler.bAntiOvercap);
		}

		if(CDPC.GetCDPRI().AuthorityLevel < AdminLevel)
		{
			BroadcastLocalizedEcho("<local>CD_Survival.AccessDeniedString</local>AntiOvercap.\n" $
								   "AntiOvercap=" $ string(AuthorityHandler.bAntiOvercap), 'UMEcho');
			return "";
		}

		SetAntiOvercap(bool(Params[0]));
		return "AntiOvercap=" $ string(AuthorityHandler.bAntiOvercap);
	}

	private function string AutoTraderCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bTraderIsOpen)
		{
			CDPC.DoAutoTrader();
		}
		return "";
	}

/***** Ready System *****/
	private function string ReadyUp(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_PlayerReplicationInfo CDPRI;
		local name GameStateName;
		GameStateName = Outer.GetStateName();	
		CDPRI = CDPC.GetCDPRI();

		if (!bEnableReadySystem)
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReadySystemDisabledMsg</local>");
		}
		else
		{
			if ( GameStateName != 'TraderOpen' )
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadyWaveErrorMsg</local>");
			}
			else if ( !MyKFGRI.bStopCountDown )
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadyNotPausedErrorMsg</local>");
			}
			else if (CDPRI.bOnlySpectator)
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadySpectatorErrorMsg</local>");
			}
			else if (CDPRI.bIsReadyForNextWave)
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadyAlreadyDoneMsg</local>");
			}
			else
			{
				CDPRI.bAFK = false;
				CDPRI.bIsReadyForNextWave = true;
				CDPC.NotifyClientReadyState(true);
				NotifyFHUDReadyState(CDPC);
				BroadCastLocalizedEcho( CDPC.PlayerReplicationInfo.PlayerName $ "<local>CD_Survival.ReadyUpString</local>" );
				if( bAllPlayersAreReady() )
				{
					BroadCastLocalizedEcho( "<local>CD_Survival.AllReadyMsg</local>" );
					UnpauseTraderTime();
				}
			}
		}

		return "";
	}

	private function string Unready(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_PlayerReplicationInfo CDPRI;
		local name GameStateName;
		GameStateName = Outer.GetStateName();

		CDPRI = CDPC.GetCDPRI();

		if (!bEnableReadySystem)
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReadySystemDisabledMsg</local>");
		}
		else
		{
			if ( GameStateName != 'TraderOpen' )
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadyWaveErrorMsg</local>");
			}
			else if (CDPRI.bOnlySpectator)
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadySpectatorErrorMsg</local>");
			}
			else if (!CDPRI.bIsReadyForNextWave)
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.ReadyYetString</local>");
			}
			else if (WorldInfo.NetMode != NM_StandAlone && MyKFGRI.RemainingTime <= 5)
			{
				CDPC.LocalizedClientMessage("<local>CD_Survival.UnreadyTimeErrorMsg</local>");
			}
			else
			{
				CDPRI.bIsReadyForNextWave = false;
				CDPC.NotifyClientReadyState(false);
				NotifyFHUDReadyState(CDPC);
				BroadcastLocalizedEcho( CDPC.PlayerReplicationInfo.PlayerName $ "<local>CD_Survival.UnreadyString</local>" );
				if ( !MyKFGRI.bStopCountDown )
				{
					PauseTraderTime();
					BroadcastLocalizedEcho("<local>CD_Survival.AutoPauseMsg</local>");
				}
			}
		}
		return "";
	}

	function UnreadyAllPlayers()
	{
		local CD_PlayerController CDPC;
		local CD_PlayerReplicationInfo CDPRI;
		
		foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
		{
			if ( CDPC.bIsPlayer && !CDPC.PlayerReplicationInfo.bOnlySpectator && !CDPC.bDemoOwner )
			{
				CDPRI = CDPC.GetCDPRI();
				CDPRI.bIsReadyForNextWave = false;
				CDPC.NotifyClientReadyState(false);
				NotifyFHUDReadyState(CDPC);
			}
		}
	}

	private function bool bAllPlayersAreReady()
	{
		local CD_PlayerController CDPC;
		local CD_PlayerReplicationInfo CDPRI;
	    local int TotalPlayerCount;
	    local int SpectatorCount;
	    local int ReadyCount;
		local int AwayCount;
		
		TotalPlayerCount = 0;
		SpectatorCount = 0;
		ReadyCount = 0;
		
	    foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
		{
	        CDPRI = CDPC.GetCDPRI();

			if ( !CDPC.bIsPlayer || CDPC.bDemoOwner )
			{
				continue;
			}
			else
			{
				TotalPlayerCount++;
			}

			if ( CDPC.PlayerReplicationInfo.bOnlySpectator )
			{
				SpectatorCount++;
			}
			else if ( CDPRI.bIsReadyForNextWave && !CDPC.PlayerReplicationInfo.bOnlySpectator)
			{
				ReadyCount++;
			}
			else if ( CDPRI.bAFK )
			{
				AwayCount++;
			}
	    }
		
		// away players (!cdafk) do not hold up the others, but someone must be ready
	    if (TotalPlayerCount == ReadyCount + SpectatorCount + AwayCount && (ReadyCount > 0 || AwayCount == 0))
		{
			return true;
	    }
		else
		{
			return false;
		}
	}

	private function Mutator GetFHUDCompatController()
	{
		local Mutator M;

		foreach WorldInfo.DynamicActors( class'Mutator', M )
		{
			if ( PathName( M.class ) ~= "FriendlyHUD.FriendlyHUDCDCompatController")
			{
				return M;
			}
		}

		return None;
	}

	private function NotifyFHUDReadyState( CD_PlayerController CDPC )
	{
		local Mutator FHUDCompatController;
		local CD_PlayerReplicationInfo CDPRI;

		FHUDCompatController = GetFHUDCompatController();
		CDPRI = CD_PlayerReplicationInfo(CDPC.PlayerReplicationInfo);
		
		if ( FHUDCompatController == None ) return;

		FHUDCompatController.Mutate("FHUDSetCDStateReady" @ CDPRI.PlayerID @ CDPRI.bIsReadyForNextWave, None);
	}

/***** Moderation (!cdreport, !cdrules, !cdafk) *****/

	// !cdreport <player> <reason>: kept in the chat log (kind R, see CD_ChatLog) for
	// the WebAdmin page "CD Chat", and told to the admins on the server.  The line
	// itself is shown only to the sender (CD_Survival.Broadcast).
	private function string ReportPlayer(const array<string> Params, CD_PlayerController CDPC)
	{
		local PlayerReplicationInfo PRI, Target;
		local CD_PlayerController Admin;
		local array<string> Words;
		local string ID, Part, Reason, Note;
		local int i, Matches;

		if ( Params.Length == 0 )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReportUsageMsg</local>");
			return "";
		}

		// the player: a whole name first, else the one name that holds the text
		Part = Params[0];
		for ( i = 0; i < MyKFGRI.PRIArray.Length; i++ )
		{
			PRI = MyKFGRI.PRIArray[i];
			if ( PRI == None || PRI.bBot || PRI == CDPC.PlayerReplicationInfo )
			{
				continue;
			}
			if ( Locs(PRI.PlayerName) == Part )
			{
				Target = PRI;
				Matches = 1;
				break;
			}
			if ( InStr(Locs(PRI.PlayerName), Part) != INDEX_NONE )
			{
				Target = PRI;
				Matches++;
			}
		}
		if ( Matches == 0 )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReportNotFoundMsg</local>");
			return "";
		}
		if ( Matches > 1 )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReportManyMsg</local>");
			return "";
		}

		ID = class'CD_ChatLog'.static.IdOf(CDPC.PlayerReplicationInfo);
		i = ReportIDs.Find(ID);
		if ( i != INDEX_NONE && WorldInfo.TimeSeconds - ReportTimes[i] < ReportCooldown )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.ReportWaitMsg</local>");
			return "";
		}
		if ( i == INDEX_NONE )
		{
			ReportIDs.AddItem(ID);
			ReportTimes.AddItem(0);
			i = ReportIDs.Length - 1;
		}
		ReportTimes[i] = WorldInfo.TimeSeconds;

		// the reason as it was typed: the line without its first two words
		ParseStringIntoArray(RawCommand != "" ? RawCommand : ("x " $ Part), Words, " ", true);
		for ( i = 2; i < Words.Length; i++ )
		{
			Reason $= ((i > 2) ? " " : "") $ Words[i];
		}
		Reason = Left(Reason, 200);

		if ( ChatLog != None )
		{
			ChatLog.Add("R", ID, CDPC.PlayerReplicationInfo.PlayerName,
				class'CD_ChatLog'.static.IdOf(Target) $ Chr(9) $ Target.PlayerName $ Chr(9) $ Reason);
		}
		if ( HealthLog != None )
		{
			HealthLog.Note("Report: " $ CDPC.PlayerReplicationInfo.PlayerName $ " -> " $ Target.PlayerName);
		}

		Note = "<local>CD_Survival.ReportAdminMsg</local> " $ CDPC.PlayerReplicationInfo.PlayerName $ " -> " $ Target.PlayerName;
		if ( Reason != "" )
		{
			Note $= ": " $ Reason;
		}
		foreach WorldInfo.AllControllers(class'CD_PlayerController', Admin)
		{
			if ( Admin != CDPC && Admin.PlayerReplicationInfo != None &&
			     (Admin.PlayerReplicationInfo.bAdmin || Admin.GetCDPRI().AuthorityLevel >= AdminLevel) )
			{
				Admin.LocalizedClientMessage(Note, 'UMEcho');
			}
		}
		CDPC.LocalizedClientMessage("<local>CD_Survival.ReportSentMsg</local>");
		return "";
	}

	// !cdrules: the rules the admin wrote on the WebAdmin page "CD Chat"
	// (CD_ChatLog.Rules), to the sender; "all" shows them to everyone (admin).
	private function string ShowRules(const array<string> Params, CD_PlayerController CDPC)
	{
		local string S;
		local int i;

		if ( ChatLog == None || ChatLog.Rules.Length == 0 )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.NoRulesMsg</local>");
			return "";
		}
		S = "<local>CD_Survival.RulesHeadMsg</local>";
		for ( i = 0; i < ChatLog.Rules.Length; i++ )
		{
			S $= "\n" $ (i + 1) $ ". " $ class'CD_ChatLog'.static.Dec(ChatLog.Rules[i]);
		}
		if ( Params.Length > 0 && Params[0] == "all" )
		{
			if ( CDPC.GetCDPRI().AuthorityLevel < AdminLevel && !CDPC.PlayerReplicationInfo.bAdmin )
			{
				CDPC.LocalizedClientMessage("<local>CD_ChatCommander.AuthorityShortageMsg</local>", 'UMEcho');
				return "";
			}
			return S;
		}
		CDPC.LocalizedClientMessage(S);
		return "";
	}

	// !cdafk: away, or back.  An away player does not hold up the ready check
	// (bAllPlayersAreReady), and is moved to the spectators when the next wave
	// starts (MoveAwayPlayers); being back puts them in the game again.
	private function string ToggleAFK(const array<string> Params, CD_PlayerController CDPC)
	{
		local CD_PlayerReplicationInfo CDPRI;
		local array<string> NoParams;
		local string S;

		CDPRI = CDPC.GetCDPRI();
		if ( CDPRI.bAFK )
		{
			CDPRI.bAFK = false;
			BroadcastLocalizedEcho(CDPRI.PlayerName $ "<local>CD_Survival.AFKBackString</local>");
			if ( CDPRI.bAFKMoved && CDPRI.bOnlySpectator )
			{
				NoParams.Length = 0;
				S = SwitchRole(NoParams, CDPC);
				if ( S != "" )
				{
					BroadcastLocalizedEcho(S);
				}
			}
			CDPRI.bAFKMoved = false;
			return "";
		}
		if ( CDPRI.bOnlySpectator )
		{
			CDPC.LocalizedClientMessage("<local>CD_Survival.AFKSpectatorMsg</local>");
			return "";
		}
		CDPRI.bAFK = true;
		CDPRI.bAFKMoved = false;
		CDPRI.bIsReadyForNextWave = false;
		CDPC.NotifyClientReadyState(false);
		CDPC.LocalizedClientMessage("<local>CD_Survival.AFKOnMsg</local>");
		BroadcastLocalizedEcho(CDPRI.PlayerName $ "<local>CD_Survival.AFKOnString</local>");
		// the others may all be ready now
		if ( bEnableReadySystem && Outer.GetStateName() == 'TraderOpen' && MyKFGRI.bStopCountDown && bAllPlayersAreReady() )
		{
			BroadCastLocalizedEcho("<local>CD_Survival.AllReadyMsg</local>");
			UnpauseTraderTime();
		}
		return "";
	}

	// At the start of a wave: the away players go to the spectators, while there
	// are spectator places and someone who is not away stays in the game.
	function MoveAwayPlayers()
	{
		local CD_PlayerController CDPC;
		local array<CD_PlayerController> Away;
		local array<string> NoParams;
		local int i, Playing;

		foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
		{
			if ( !CDPC.bIsPlayer || CDPC.bDemoOwner || CDPC.PlayerReplicationInfo == None || CDPC.PlayerReplicationInfo.bOnlySpectator )
			{
				continue;
			}
			Playing++;
			if ( CDPC.GetCDPRI().bAFK )
			{
				Away.AddItem(CDPC);
			}
		}
		if ( Away.Length == 0 || Away.Length >= Playing )
		{
			return;
		}
		for ( i = 0; i < Away.Length; i++ )
		{
			if ( NumSpectators >= MaxSpectators )
			{
				return;
			}
			NoParams.Length = 0;
			SwitchRole(NoParams, Away[i]);
			if ( Away[i].PlayerReplicationInfo.bOnlySpectator )
			{
				Away[i].GetCDPRI().bAFKMoved = true;
				BroadcastLocalizedEcho(Away[i].PlayerReplicationInfo.PlayerName $ "<local>CD_Survival.AFKMovedString</local>");
			}
		}
	}

/***** Omake *****/
	private function string SpawnZedCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bTraderIsOpen)
		{
			CD_SpawnZed(Params[0], CDPC);
			return "";
		}
		else
		{
			return "<local>CD_Survival.UnavailableInWaveMsg</local>";
		}
	}

	private function string SpawnAICommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bTraderIsOpen)
		{
			CD_SpawnAI(Params[0], CDPC);
			return "";
		}
		else
		{
			return "<local>CD_Survival.UnavailableInWaveMsg</local>";
		}
	}

	private function string RejoinHoldCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		local int n;

		if ( RejoinRestorer == None )
		{
			return "";
		}
		if ( Params.Length > 0 && Params[0] ~= "clear" )
		{
			if ( CDPC.GetCDPRI().AuthorityLevel < AdminLevel )
			{
				return "<local>CD_RejoinRestore.AdminOnlyMsg</local>";
			}
			n = RejoinRestorer.ClearHolds();
			return "<local>CD_RejoinRestore.HoldClearedMsg</local>" $ n;
		}
		return RejoinRestorer.StatusText();
	}

	private function string HandleKillZeds(const array<string> Params, CD_PlayerController CDPC)
	{
		if(MyKFGRI.bTraderIsOpen)
		{
			Ext_KillZeds();
		}
		else if(CDPC.GetCDPRI().AuthorityLevel < 1)
		{
			return "<local>CD_Survival.KillZedsAuthorityError</local>";
		}
		else if(MyKFGRI.AIRemaining <= 3)
		{
			if(MyKFGRI.bWaveIsActive)
				EndCurrentWave();
			else
				Ext_KillZeds();
		}
		else
		{
			return "<local>CD_Survival.CurrentlyUnavailableMsg</local>";
		}

		return "";
	}

	private function string DoshPlayCommand(const array<string> Params, CD_PlayerController CDPC)
	{
		if(Params.length > 0 && Params[0] == "drone")
		{
			SpawnDoshDrone(CDPC);
		}
		else
		{
			GetDoshinegun(CDPC);
		}
		return "";
	}

defaultproperties
{
	PresetClass=class'CD_ChatCommandPresets'
}
