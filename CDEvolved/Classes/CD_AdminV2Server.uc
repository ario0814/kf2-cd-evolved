//=============================================================================
// CD_AdminV2Server: the API of the WebAdmin v2 screens that replace KF2's own
//=============================================================================
// Changing the map and the game, the console, passwords, bans, IP rules, KF2's
// settings, map lists, server actors and administrators. CD_AdminV2 calls Handle
// for these names before it looks for a CD match, so they work in any game mode.
//
// Each part asks for the right to the page it replaces (PagesOf, Allowed), so an
// administrator who may not open /policy/bans may not do it here either; the CD
// screens (CD_AdminV2, CD_AdminV2Pages) ask here too (MayUse). The work is KF2's
// own code where it can be called, and the same steps where KF2 has them inside
// its page.
//
// KF2 has its texts in English only. They go out as they are, and the page puts
// them into the visitor's language with the dictionary of KF2's pages
// (/cde/i18n.js, [WebAdminText]).
//
// A password never goes out: only whether there is one. What the console prints
// is searched for both passwords first.
//=============================================================================
class CD_AdminV2Server extends Object
	dependson(WebAdminUtils, DataStoreCache, WebAdminSettings, OnlineSubsystem);

var CD_AdminV2 V2;
var xVoteWebApp App;

var string NextURL;          // where ChangeNow goes
var string NewAdminPassword; // set here since the map began: KF2's console still tells the old one
var string NewGamePassword;
var bool bNext;              // a difficulty or a length is saved for the next map: these two
var float NextDifficulty;
var int NextLength;
var BanImporter Importer;
var array<string> Lines;     // a list on its way in, in parts (TakeLines)
var array<string> Rights;    // the names PagesOf knows

const BAN_ROWS = 100;
const CONSOLE_CHARS = 60000;
const ACCOUNTS_CLASS = "WebAdmin.MultiWebAdminAuth";

/* False: not one of these screens */
function bool Handle(WebAdminQuery q, string ApiName, bool bPost)
{
	switch ( ApiName )
	{
		case "change":
			if ( !May(q, "/current/change", bPost) ) return true;
			if ( bPost ) SaveChange(q); else SendChange(q);
			break;
		case "console":
			if ( !May(q, "/console", bPost) ) return true;
			if ( !bPost ) return false;
			RunConsole(q);
			return true;
		case "access":
			if ( bPost )
			{
				SaveAccess(q);
				return true;
			}
			SendAccess(q);
			break;
		case "kf2set":
			if ( bPost ) SaveSettings(q); else SendSettings(q);
			break;
		case "kf2welcome":
			if ( !May(q, "/settings/welcome", bPost) ) return true;
			if ( bPost ) SaveWelcome(q); else SendWelcome(q);
			break;
		case "maplist":
			if ( !May(q, "/settings/maplist", bPost) ) return true;
			if ( bPost ) SaveMapList(q); else SendMapList(q);
			break;
		case "actors":
			if ( !May(q, "/settings/serveractors", bPost) ) return true;
			if ( bPost ) SaveActors(q); else SendActors(q);
			break;
		case "admins":
			if ( !May(q, "/multiadmin", bPost) ) return true;
			if ( bPost ) SaveAdmins(q); else SendAdmins(q);
			break;
		default:
			return false;
	}
	if ( bPost )
	{
		V2.SendNotes(q);
	}
	return true;
}

/* ---------------------------------------------------------------------------
   Rights, and KF2's own page handlers
   --------------------------------------------------------------------------- */

/* Pages: one address or several with a space between, all of them needed. "" is allowed to nobody */
function bool Allowed(WebAdminQuery q, string Pages)
{
	local array<string> L;
	local int i;

	ParseStringIntoArray(Pages, L, " ", true);
	for ( i = 0; i < L.Length; i++ )
	{
		if ( q.user == None || !q.user.canPerform(App.webadmin.getAuthURL(L[i])) )
		{
			return false;
		}
	}
	return L.Length > 0;
}

/* Allowed; when not, the answer says so */
function bool May(WebAdminQuery q, string Pages, bool bPost)
{
	if ( Allowed(q, Pages) )
	{
		return true;
	}
	if ( bPost )
	{
		App.Note(class'QHCurrent'.default.msgNotAllowed, true);
		V2.SendNotes(q);
	}
	else
	{
		q.response.SendText("{\"denied\":true}", true);
	}
	return false;
}

/* The pages an administrator must be allowed to open to use a part of v2: KF2's page with
   the same function, and the old CD page. The page's menu and buttons go by the same names (RightsJSON). */
function string PagesOf(string Right)
{
	switch ( Right )
	{
		// KF2's
		case "change":     return "/current/change";
		case "console":    return "/console";
		case "passwords":  return "/policy/passwords";
		case "bans":       return "/policy/bans";
		case "session":    return "/policy/session";
		case "ip":         return "/policy/ip";
		case "general":    return "/settings/general";
		case "gametypes":  return "/settings/gametypes";
		case "mutators":   return "/settings/mutators";
		case "welcome":    return "/settings/welcome";
		case "maplist":    return "/settings/maplist";
		case "actors":     return "/settings/serveractors";
		case "webadmin":   return "/webadmin";
		case "admins":     return "/multiadmin";
		// CD's
		case "info":       return App.CDInfoURL;
		case "cdset":      return App.CDSettingsURL;
		case "setnow":     return App.CDInfoURL @ App.CDSettingsURL;   // changes a setting from the dashboard
		case "cycles":     return App.CyclesURL;
		case "tier":       return App.CDInfoURL @ App.CyclesURL;
		case "mapvote":    return App.MapVoterURL;
		case "cdwelcome":  return App.WelcomeURL;
		case "records":    return App.StatsBoardURL;
		case "ranking":    return App.LeaderboardURL;
		case "newranking": return App.StatsBoardURL @ App.LeaderboardURL;
		case "statspage":  return "/cde/stats/";
		case "players":    return "/current/players";
		case "release":    return "/current/players /current/players#kick";
		case "kick":       return "/current/players /current/players#kick" @ App.ChatURL;
		case "ban":        return "/current/players /current/players#banid" @ App.ChatURL;
		case "unban":      return "/policy/bans" @ App.ChatURL;
		case "sessionban":  return "/current/players /current/players#sessionban";
		case "banip":       return "/current/players /current/players#banip";
		case "mutevoice":   return "/current/players /current/players#mutevoice";
		case "unmutevoice": return "/current/players /current/players#unmutevoice";
		case "mute":       return App.ChatURL;
		case "chat":       return "/current/chat" @ App.ChatURL;
		case "translate":  return App.ChatURL;
		case "discord":    return App.LeaderboardURL;
		case "sharing":    return App.CDInfoURL;
		// the screens before v2
		case "old":        return "/current";
	}
	return "";
}

function bool Has(WebAdminQuery q, string Right)
{
	return Allowed(q, PagesOf(Right));
}

/* The right a request to one of CD's screens needs, "" when there is no such request */
static function string RightFor(string ApiName, bool bPost, string Op, string Action, string Kind)
{
	switch ( ApiName )
	{
		case "action":
			switch ( Action )
			{
				case "pause":
				case "resume":
				case "skip":
					return "info";
				case "tier":
					return "tier";
				case "feature":
				case "restore":
				case "stdback":
				case "stdsave":
				case "profile":
					return "setnow";
			}
			return "";
		case "settings":
		case "templates":
		case "schedule":
			return "cdset";
		case "cycles":
		case "mapvote":
			return ApiName;
		case "welcome":
			return "cdwelcome";
		case "records":
			return (bPost && Kind ~= "ranking") ? "newranking" : "records";
		case "ranking":
			return "ranking";
		case "chat":
			return "chat";
		case "players":
			if ( !bPost )
			{
				return "players";
			}
			switch ( Op )
			{
				case "release":
				case "kick":
				case "ban":
				case "unban":
				case "mute":
				case "sessionban":
				case "banip":
				case "mutevoice":
				case "unmutevoice":
					return Op;
				case "unmute":
					return "mute";
			}
			return "";
		case "services":
			switch ( Op )
			{
				case "translate":
				case "clearkey":
					return "translate";
				case "discord":
				case "discordoff":
				case "discordtest":
					return "discord";
				case "stats":
				case "token":
					return "sharing";
			}
			return "";
	}
	return "";
}

/* One of CD's screens: may this administrator do what the request asks? When not, the answer says so */
function bool MayUse(WebAdminQuery q, string ApiName, bool bPost)
{
	if ( !bPost && (ApiName == "status" || ApiName == "services") )
	{
		return true;   // these leave out the parts that are not allowed
	}
	return May(q, PagesOf(RightFor(ApiName, bPost, q.request.GetVariable("op", ""), q.request.GetVariable("a", ""), q.request.GetVariable("kind", ""))), bPost);
}

/* What KF2's players page does to one who is on the server and the CD chat page had not:
   sessionban, banip, mutevoice, unmutevoice (QHCurrent.handleCurrentPlayersAction, which finds the player by a key of its own) */
function KF2PlayerAction(string Op, string ID, string PlayerName, string Who, CD_ChatLog ChatLog)
{
	local PlayerController PC, Other;
	local AccessControl AC;
	local KFAccessControl KFAC;
	local class<QHCurrent> Txt;
	local string IP;

	Txt = class'QHCurrent';
	PC = App.OnlinePC(ID);
	if ( PC == None )
	{
		App.Note(class'xVoteWebApp'.static.Fmt(App.T("ChatNotOnline"), "%s", PlayerName != "" ? PlayerName : ID), true);
		return;
	}
	PlayerName = PC.PlayerReplicationInfo.PlayerName;
	AC = PC.WorldInfo.Game.AccessControl;
	switch ( Op )
	{
		case "mutevoice":
		case "unmutevoice":
			foreach PC.WorldInfo.AllControllers(class'PlayerController', Other)
			{
				if ( Op == "mutevoice" )
				{
					Other.ServerMutePlayer(PC.PlayerReplicationInfo.UniqueId);
				}
				else
				{
					Other.ServerUnMutePlayer(PC.PlayerReplicationInfo.UniqueId);
				}
			}
			App.Note(Esc(Repl(Op == "mutevoice" ? Txt.default.msgVoiceMuted : Txt.default.msgVoiceUnmuted, "%s", PlayerName)));
			return;

		case "sessionban":
			KFAC = KFAccessControl(AC);
			if ( KFAC == None )
			{
				App.Note(Esc(Txt.default.msgSessionBanNoROAC), true);
				return;
			}
			if ( AC.IsAdmin(PC) )
			{
				App.Note(Esc(Repl(Txt.default.msgCantBanAdmin, "%s", PlayerName)), true);
				return;
			}
			KFAC.KickSessionBanPlayer(PC, PC.PlayerReplicationInfo.UniqueId, "Engine.AccessControl.KickAndSessionBan");
			App.Note(Esc(Repl(Txt.default.msgSessionBanned, "%s", PlayerName)));
			break;

		case "banip":
			IP = class'WebAdminUtils'.static.extractIp(PC.GetPlayerNetworkAddress());
			if ( IP == "" || AC.IsAdmin(PC) )
			{
				App.Note(Esc(Repl(Txt.default.msgCantKickAdmin, "%s", PlayerName)), true);
				return;
			}
			AC.IPPolicies.AddItem("DENY," $ IP);
			AC.SaveConfig();
			AC.KickPlayer(PC, "Engine.AccessControl.KickAndPermaBan");
			App.Note(Esc(Repl(Txt.default.msgPlayerRemoved, "%s", PlayerName)));
			break;

		default:
			return;
	}
	App.xVH.WorldInfo.Game.ExileServerUsingKickBan();   // KF2 does this after every kick and ban of its page
	if ( ChatLog != None )
	{
		ChatLog.Add("A", ID, PlayerName, "ban " $ Who);
	}
}

/* A line to everyone on the server, as KF2's chat page sends it */
function Say(WebAdminQuery q, string Msg, CD_ChatLog ChatLog)
{
	local QHCurrent Cur;

	Msg = Left(TrimText(Msg), 400);
	Cur = CurrentPages();
	if ( Msg == "" || Cur == None || q.user.getPC() == None )
	{
		return;
	}
	Cur.BroadcastMessage(q.user.getPC(), INDEX_NONE, Msg, 'Say');
	if ( ChatLog != None )
	{
		ChatLog.Add("S", "", q.user.getUsername(), Msg);
	}
}

/* What this administrator may use, for the menu and the buttons of the page */
function string RightsJSON(WebAdminQuery q)
{
	local QHCurrent Cur;
	local string S;
	local int i;

	Cur = CurrentPages();
	for ( i = 0; i < Rights.Length; i++ )
	{
		S $= (i > 0 ? "," : "{") $ "\"" $ Rights[i] $ "\":"
			$ B(Has(q, Rights[i]) && (Rights[i] != "console" || (Cur != None && Cur.bConsoleEnabled)));
	}
	return S $ "}";
}

function QHCurrent CurrentPages()
{
	local IQueryHandler H;
	local Object O;

	foreach App.webadmin.handlers(H)
	{
		O = H;
		if ( QHCurrent(O) != None )
		{
			return QHCurrent(O);
		}
	}
	return None;
}

function QHDefaults DefaultPages()
{
	local IQueryHandler H;
	local Object O;

	foreach App.webadmin.handlers(H)
	{
		O = H;
		if ( QHDefaults(O) != None )
		{
			return QHDefaults(O);
		}
	}
	return None;
}

function QHMultiAdmin AdminPages()
{
	local IQueryHandler H;
	local Object O;

	foreach App.webadmin.handlers(H)
	{
		O = H;
		if ( QHMultiAdmin(O) != None )
		{
			return QHMultiAdmin(O);
		}
	}
	return None;
}

static function string JS(coerce string S)
{
	return class'CD_AdminV2'.static.JS(S);
}

static function string B(bool bOn)
{
	return bOn ? "true" : "false";
}

static function string Esc(coerce string S)
{
	return class'WebAdminUtils'.static.HTMLEscape(S);
}

static function string TrimText(coerce string S)
{
	return class'WebAdminUtils'.static.Trim(S);
}

static function string ListJSON(const out array<string> L)
{
	local string S;
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(L[i]);
	}
	return "[" $ S $ "]";
}

/* A list in parts: "first" begins it, "list" has the lines (a line feed between two), "last" ends it.
   True once all of it is in Lines. */
function bool TakeLines(WebAdminQuery q)
{
	local array<string> Part;
	local string S;
	local int i;

	if ( q.request.GetVariable("first", "") == "1" )
	{
		Lines.Length = 0;
	}
	ParseStringIntoArray(Repl(V2.Arg(q, "list"), Chr(13), ""), Part, Chr(10), true);
	for ( i = 0; i < Part.Length; i++ )
	{
		S = TrimText(Part[i]);
		if ( S != "" )
		{
			Lines.AddItem(S);
		}
	}
	return q.request.GetVariable("last", "") == "1";
}

/* ---------------------------------------------------------------------------
   Changing the map and the game
   --------------------------------------------------------------------------- */

/* Options that stay on the server's command line and are never shown or taken from the page */
function array<string> HiddenOptions()
{
	local QHCurrent Cur;
	local array<string> L;

	Cur = CurrentPages();
	if ( Cur != None )
	{
		L = Cur.denyUrlOptions;
	}
	if ( L.Find("GamePassword") == INDEX_NONE ) L.AddItem("GamePassword");
	if ( L.Find("AdminPassword") == INDEX_NONE ) L.AddItem("AdminPassword");
	return L;
}

static function bool HasName(const out array<string> L, string S)
{
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		if ( L[i] ~= S )
		{
			return true;
		}
	}
	return false;
}

/* "?a=1?b=2" without the options of L */
static function string WithoutOptions(string Options, const out array<string> L)
{
	local array<string> Parts;
	local string R, S;
	local int i, p;

	ParseStringIntoArray(Options, Parts, "?", true);
	for ( i = 0; i < Parts.Length; i++ )
	{
		S = TrimText(Parts[i]);
		p = InStr(S, "=");
		if ( S != "" && !HasName(L, p == INDEX_NONE ? S : Left(S, p)) )
		{
			R $= "?" $ S;
		}
	}
	return R;
}

/* The options the server runs with, from the "?" on */
function string ServerOptions()
{
	local string S;
	local int p;

	S = App.webadmin.WorldInfo.GetLocalURL();
	p = InStr(S, "?");
	return (p == INDEX_NONE) ? "" : Mid(S, p);
}

function AddOwnOptions(out array<string> L)
{
	L.AddItem("mutator");
	L.AddItem("game");
	L.AddItem("team");
	L.AddItem("name");
	L.AddItem("class");
	L.AddItem("character");
	L.AddItem("listen");
}

function string GameClassName()
{
	local class C;

	C = App.webadmin.WorldInfo.Game.Class;
	return C.GetPackageName() $ "." $ C.Name;
}

/* Every map KF2 knows of, and those of the map lists (maps from the Workshop that KF2's list lacks) */
function array<string> AllMaps()
{
	local DataStoreCache Cache;
	local array<string> R;
	local string S;
	local int i, j, p;

	Cache = App.webadmin.dataStoreCache;
	Cache.loadMaps();
	for ( i = 0; i < Cache.maps.Length; i++ )
	{
		R.AddItem(Cache.maps[i].data.MapName);
	}
	for ( i = 0; i < class'KFGameInfo'.default.GameMapCycles.Length; i++ )
	{
		for ( j = 0; j < class'KFGameInfo'.default.GameMapCycles[i].Maps.Length; j++ )
		{
			S = class'KFGameInfo'.default.GameMapCycles[i].Maps[j];
			p = InStr(S, "?");
			if ( p != INDEX_NONE )
			{
				S = Left(S, p);
			}
			if ( S != "" && !HasName(R, S) )
			{
				R.AddItem(S);
			}
		}
	}
	return R;
}

function string GameTypesJSON()
{
	local DataStoreCache Cache;
	local string S;
	local int i;

	Cache = App.webadmin.dataStoreCache;
	Cache.loadGameTypes();
	S = "[";
	for ( i = 0; i < Cache.gametypes.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"c\":" $ JS(Cache.gametypes[i].data.ClassName) $ ",\"n\":" $ JS(Cache.gametypes[i].FriendlyName)
			$ ",\"d\":" $ JS(Cache.gametypes[i].Description) $ ",\"p\":" $ JS(Cache.gametypes[i].data.MapPrefix) $ "}";
	}
	return S $ "]";
}

function SendChange(WebAdminQuery q)
{
	local DataStoreCache Cache;
	local array<string> Hidden, Drop, Now, Maps;
	local string S, Options;
	local int i;

	Cache = App.webadmin.dataStoreCache;
	Options = ServerOptions();
	Hidden = HiddenOptions();
	Drop = Hidden;
	AddOwnOptions(Drop);
	ParseStringIntoArray(App.webadmin.WorldInfo.Game.ParseOption(Options, "mutator"), Now, ",", true);
	Maps = AllMaps();

	q.response.SendText("{\"game\":" $ JS(GameClassName()) $ ",\"cd\":\"CDEvolved.CD_Survival\",\"map\":" $ JS(App.webadmin.WorldInfo.GetPackageName())
		$ ",\"opts\":" $ JS(WithoutOptions(Options, Drop)) $ ",\"deny\":" $ ListJSON(Hidden) $ ",\"now\":" $ ListJSON(Now), true);
	q.response.SendText(",\"games\":" $ GameTypesJSON() $ ",\"maps\":" $ ListJSON(Maps) $ ",\"muts\":[", true);
	Cache.loadMutators();
	for ( i = 0; i < Cache.mutators.Length; i++ )
	{
		S = Cache.mutators[i].FriendlyName;
		q.response.SendText((i > 0 ? "," : "") $ "{\"c\":" $ JS(Cache.mutators[i].ClassName) $ ",\"n\":" $ JS(S == "" ? Cache.mutators[i].ClassName : S)
			$ ",\"d\":" $ JS(Cache.mutators[i].Description) $ ",\"g\":" $ JS(Cache.mutators[i].data.GroupNames.Length > 0 ? Cache.mutators[i].data.GroupNames[0] : "") $ "}", true);
	}
	q.response.SendText("]}", true);
}

function SaveChange(WebAdminQuery q)
{
	local array<string> Hidden, Drop;
	local string MapName, GameName, Muts, URL, Options, V;
	local int i;

	MapName = TrimText(V2.Arg(q, "map"));
	GameName = TrimText(V2.Arg(q, "game"));
	Muts = Repl(V2.Arg(q, "muts"), " ", "");
	if ( MapName == "" || InStr(MapName, "?") != INDEX_NONE || InStr(MapName, " ") != INDEX_NONE || InStr(MapName, "/") != INDEX_NONE )
	{
		App.Note(class'xVoteWebApp'.static.Fmt(App.T("V.KcBadMap"), "%1", Esc(MapName)), true);
		return;
	}
	if ( InStr(GameName, "?") != INDEX_NONE || class<GameInfo>(DynamicLoadObject(GameName, class'Class', true)) == None )
	{
		App.Note(class'xVoteWebApp'.static.Fmt(App.T("V.KcBadGame"), "%1", Esc(GameName)), true);
		return;
	}
	if ( InStr(Muts, "?") != INDEX_NONE )
	{
		Muts = "";
	}

	Hidden = HiddenOptions();
	Drop = Hidden;
	AddOwnOptions(Drop);
	URL = MapName $ "?game=" $ GameName;
	if ( Muts != "" )
	{
		URL $= "?mutator=" $ Muts;
	}
	URL $= WithoutOptions(V2.Arg(q, "opts"), Drop);

	// what the page never shows goes on as it was
	Options = ServerOptions();
	for ( i = 0; i < Hidden.Length; i++ )
	{
		if ( App.webadmin.WorldInfo.Game.HasOption(Options, Hidden[i]) )
		{
			V = App.webadmin.WorldInfo.Game.ParseOption(Options, Hidden[i]);
			URL $= "?" $ Hidden[i] $ (V == "" ? "" : ("=" $ V));
		}
	}
	if ( App.webadmin.WorldInfo.NetMode == NM_ListenServer )
	{
		URL $= "?listen";
	}
	NextURL = URL;
	App.Note(class'QHCurrent'.default.msgChangingGame);
	App.webadmin.WebServer.SetTimer(0.5, false, 'ChangeNow', self);
}

/* After the answer has gone out */
function ChangeNow()
{
	if ( NextURL != "" )
	{
		App.webadmin.WorldInfo.ServerTravel(NextURL, true);
	}
}

/* ---------------------------------------------------------------------------
   Console
   --------------------------------------------------------------------------- */

/* A password as KF2's console tells it; only to know whether there is one, and to keep it out of the answers */
function string Secret(string PropName)
{
	return App.webadmin.WorldInfo.Game.ConsoleCommand("get engine.accesscontrol " $ PropName, false);
}

static function string Without(string S, string Word)
{
	return (TrimText(Word) == "") ? S : Repl(S, TrimText(Word), "***");
}

/* On KF2's list of commands that are turned off; and never one that asks for a password, whatever the list says */
static function bool Denied(QHCurrent Cur, string Low)
{
	local string S;
	local int i;

	for ( i = 0; i < Cur.denyConsoleCommands.Length; i++ )
	{
		S = Locs(TrimText(Cur.denyConsoleCommands[i]));
		if ( S != "" && InStr(Low, S $ " ") == 0 )
		{
			return true;
		}
	}
	return Left(Low, 3) == "get" && (InStr(Low, "password") != INDEX_NONE || InStr(Low, "accesscontrol") != INDEX_NONE);
}

function RunConsole(WebAdminQuery q)
{
	local QHCurrent Cur;
	local array<string> Parts;
	local string Cmd, Out, Low;
	local bool bDone, bDenied;
	local int i;

	Cur = CurrentPages();
	Cmd = TrimText(V2.Arg(q, "cmd"));
	if ( Cur == None || !Cur.bConsoleEnabled || Cmd == "" )
	{
		q.response.SendText("{\"notes\":[],\"out\":\"\",\"denied\":true}", true);
		return;
	}
	Low = Locs(Cmd) $ " ";
	// "a | b" is two commands
	ParseStringIntoArray(Locs(Cmd), Parts, "|", true);
	for ( i = 0; i < Parts.Length; i++ )
	{
		bDenied = bDenied || Denied(Cur, TrimText(Parts[i]) $ " ");
	}
	if ( bDenied )
	{
		q.response.SendText("{\"notes\":[],\"out\":" $ JS(class'QHCurrent'.default.msgExecDisabled) $ ",\"denied\":true}", true);
		return;
	}
	// as on KF2's page: these commands take the server off the ranked list
	for ( i = 0; i < Cur.consoleCommandsToGetServerExiled.Length; i++ )
	{
		if ( InStr(Low, Locs(Cur.consoleCommandsToGetServerExiled[i]) $ " ") >= 0 )
		{
			App.webadmin.WorldInfo.Game.ExileServerUsingKickBan();
			break;
		}
	}
	if ( Cur.bAdminConsoleCommandsHack && Cur.adminCmdHandler != None )
	{
		bDone = Cur.adminCmdHandler.execute(Cmd, Out, q.user.getPC());
	}
	if ( !bDone )
	{
		Out = App.webadmin.WorldInfo.Game.ConsoleCommand(Cmd, false);
	}
	Out = Without(Without(Without(Without(Out, Secret("adminpassword")), Secret("gamepassword")), NewAdminPassword), NewGamePassword);
	if ( Len(Out) > CONSOLE_CHARS )
	{
		Out = Left(Out, CONSOLE_CHARS) $ "...";
	}
	q.response.SendText("{\"notes\":[],\"out\":" $ JS(Out) $ "}", true);
}

/* ---------------------------------------------------------------------------
   Passwords, bans, IP rules
   --------------------------------------------------------------------------- */

static function string IdText(UniqueNetId Id)
{
	return class'OnlineSubsystem'.static.UniqueNetIdToString(Id);
}

/* A Steam ID of 17 digits, or KF2's own form (0x...) */
static function bool ReadId(string S, out UniqueNetId Id)
{
	local OnlineSubsystem Steam;
	local UniqueNetId Empty;

	S = Repl(S, " ", "");
	Id = Empty;
	if ( S == "" )
	{
		return false;
	}
	if ( Left(S, 2) ~= "0x" )
	{
		class'OnlineSubsystem'.static.StringToUniqueNetId(S, Id);
	}
	else
	{
		Steam = class'GameEngine'.static.GetOnlineSubsystem();
		if ( Steam == None || Len(S) != 17 )
		{
			return false;
		}
		Steam.Int64ToUniqueNetId(S, Id);
	}
	return Id != Empty;
}

static function int FindId(const out array<UniqueNetId> L, UniqueNetId Id)
{
	local int i;

	for ( i = 0; i < L.Length; i++ )
	{
		if ( L[i] == Id )
		{
			return i;
		}
	}
	return INDEX_NONE;
}

function string PersonJSON(UniqueNetId Id, OnlineSubsystem Steam)
{
	local string S;

	S = "{\"id\":" $ JS(IdText(Id));
	if ( Steam != None )
	{
		S $= ",\"steam\":" $ JS(Steam.UniqueNetIdToInt64(Id)) $ ",\"name\":" $ JS(Steam.UniqueNetIdToPlayerName(Id));
	}
	return S $ "}";
}

/* ?from=<bans already there>: only the next part of the bans */
function SendAccess(WebAdminQuery q)
{
	local AccessControl AC;
	local KFAccessControl KFAC;
	local OnlineSubsystem Steam;
	local string S, From;
	local int i, n;

	AC = App.webadmin.WorldInfo.Game.AccessControl;
	KFAC = KFAccessControl(AC);
	Steam = class'GameEngine'.static.GetOnlineSubsystem();
	From = q.request.GetVariable("from", "");
	S = "{\"server\":" $ JS(App.webadmin.WorldInfo.GRI != None ? App.webadmin.WorldInfo.GRI.ServerName : "");
	if ( From == "" )
	{
		if ( Allowed(q, "/policy/passwords") )
		{
			// the admin password cannot be read. Without separate accounts it is the one this administrator came in with
			S $= ",\"pw\":{\"game\":" $ B(AC.RequiresPassword()) $ ",\"admin\":" $ ((NewAdminPassword != "" || AdminPages() == None) ? "true" : "null") $ "}";
		}
		if ( Allowed(q, "/policy/ip") )
		{
			S $= ",\"ip\":" $ ListJSON(AC.IPPolicies);
		}
		if ( KFAC != None && Allowed(q, "/policy/session") )
		{
			S $= ",\"session\":[";
			for ( i = 0; i < KFAC.SessionBannedIDs.Length; i++ )
			{
				S $= (i > 0 ? "," : "") $ PersonJSON(KFAC.SessionBannedIDs[i], Steam);
			}
			S $= "]";
		}
	}
	if ( Allowed(q, "/policy/bans") )
	{
		n = Max(0, int(From));
		S $= ",\"total\":" $ AC.BannedIDs.Length $ ",\"from\":" $ n $ ",\"bans\":[";
		q.response.SendText(S, true);
		for ( i = n; i < Min(AC.BannedIDs.Length, n + BAN_ROWS); i++ )
		{
			q.response.SendText((i > n ? "," : "") $ PersonJSON(AC.BannedIDs[i], Steam), true);
		}
		S = "]";
	}
	q.response.SendText(S $ "}", true);
}

/* The IP mask as KF2 stores it, or "" */
static function string ReadMask(string S)
{
	local array<string> P;
	local int i;

	S = Repl(S, " ", "");
	ParseStringIntoArray(S, P, ".", false);
	// without a * KF2 compares the whole address, so a short one would never fit
	if ( P.Length < 1 || P.Length > 4 || (P.Length < 4 && InStr(S, "*") == INDEX_NONE) )
	{
		return "";
	}
	for ( i = 0; i < P.Length; i++ )
	{
		if ( P[i] != "*" && (P[i] != string(int(P[i])) || int(P[i]) > 255 || int(P[i]) < 0) )
		{
			return "";
		}
	}
	return S;
}

function SaveAccess(WebAdminQuery q)
{
	local QHDefaults Txt;
	local AccessControl AC;
	local KFAccessControl KFAC;
	local array<string> P;
	local UniqueNetId Id;
	local string Op, S, Extra, Was;
	local int i, n;

	AC = App.webadmin.WorldInfo.Game.AccessControl;
	KFAC = KFAccessControl(AC);
	Txt = DefaultPages();
	Op = q.request.GetVariable("op", "");
	switch ( Op )
	{
		case "gamepw":
			if ( !May(q, "/policy/passwords", true) ) return;
			NewGamePassword = V2.Arg(q, "pw");
			AC.SetGamePassword(NewGamePassword);
			AC.SaveConfig();
			App.Note(Txt.msgGamePWSaved);
			break;

		case "adminpw":
			if ( !May(q, "/policy/passwords", true) ) return;
			S = V2.Arg(q, "pw");
			if ( TrimText(S) == "" )
			{
				App.Note(Txt.msgAdminPWEmpty, true);
				break;
			}
			NewAdminPassword = S;
			AC.SetAdminPassword(S);
			AC.SaveConfig();
			App.Note(Txt.msgAdminPWSaved);
			break;

		case "ip":   // a rule in place of "was", or a new one
			if ( !May(q, "/policy/ip", true) ) return;
			S = ReadMask(V2.Arg(q, "mask"));
			if ( S == "" )
			{
				App.Note(Repl(Txt.msgNoValidIpMask, "%s", Esc(V2.Arg(q, "mask"))), true);
				break;
			}
			S = (q.request.GetVariable("policy", "") == "ACCEPT" ? "ACCEPT," : "DENY,") $ S;
			Was = V2.Arg(q, "was");
			i = (Was == "") ? INDEX_NONE : AC.IPPolicies.Find(Was);
			if ( i == INDEX_NONE )
			{
				AC.IPPolicies.AddItem(S);
				App.Note(Txt.msgAddedPolicy @ Esc(S));
			}
			else
			{
				AC.IPPolicies[i] = S;
				App.Note(TrimText(Txt.msdUpdatedPolicy) @ Esc(S));
			}
			AC.SaveConfig();
			break;

		case "ipdel":
			if ( !May(q, "/policy/ip", true) ) return;
			i = AC.IPPolicies.Find(V2.Arg(q, "was"));
			if ( i != INDEX_NONE )
			{
				S = AC.IPPolicies[i];
				AC.IPPolicies.Remove(i, 1);
				AC.SaveConfig();
				App.Note(Txt.msgRemovedPolicy @ Esc(S));
			}
			break;

		case "ban":   // one or several, a comma between two
			if ( !May(q, "/policy/bans", true) ) return;
			ParseStringIntoArray(V2.Arg(q, "ids"), P, ",", true);
			for ( i = 0; i < P.Length; i++ )
			{
				if ( !ReadId(P[i], Id) )
				{
					App.Note(Repl(Txt.msgNoValidId, "%s", Esc(P[i])), true);
				}
				else if ( FindId(AC.BannedIDs, Id) == INDEX_NONE )
				{
					AC.BannedIDs.AddItem(Id);
					n++;
				}
			}
			if ( n > 0 )
			{
				AC.SaveConfig();
			}
			Extra = ",\"added\":" $ n;
			if ( q.request.GetVariable("quiet", "") == "" )
			{
				App.Note(Repl(Txt.msgBansImported, "%i", string(n)));
			}
			break;

		case "unban":
			if ( !May(q, "/policy/bans", true) ) return;
			i = ReadId(V2.Arg(q, "id"), Id) ? FindId(AC.BannedIDs, Id) : INDEX_NONE;
			if ( i != INDEX_NONE )
			{
				AC.BannedIDs.Remove(i, 1);
				AC.SaveConfig();
				App.Note(class'xVoteWebApp'.static.Fmt(App.T("V.KbUnbanned"), "%1", IdText(Id)));
			}
			break;

		case "unsession":
			if ( !May(q, "/policy/session", true) ) return;
			if ( KFAC == None )
			{
				App.Note(Txt.msgSessionBansNoROAC, true);
				break;
			}
			i = ReadId(V2.Arg(q, "id"), Id) ? FindId(KFAC.SessionBannedIDs, Id) : INDEX_NONE;
			if ( i != INDEX_NONE )
			{
				KFAC.SessionBannedIDs.Remove(i, 1);
				App.Note(Repl(Txt.msgRemovedSessionBan, "%1", IdText(Id)));
			}
			break;

		case "import":   // from an address: the server fetches it; "importing" asks how far it is
			if ( !May(q, "/policy/bans", true) ) return;
			Importer = new class'BanImporter';
			Importer.importFrom(TrimText(V2.Arg(q, "url")));
			Extra = ",\"busy\":true";
			break;

		case "importing":
			if ( !May(q, "/policy/bans", true) ) return;
			Extra = ",\"busy\":" $ B(Importer != None && !Importer.isFinished());
			if ( Importer != None && Importer.status == IS_ERROR )
			{
				App.Note(Esc(Importer.errorMessage), true);
				Importer = None;
			}
			else if ( Importer != None && Importer.status == IS_DONE )
			{
				n = Importer.applyBansTo(AC, class'GameEngine'.static.GetOnlineSubsystem());
				AC.SaveConfig();
				App.Note(Repl(Txt.msgBansImported, "%i", string(n)));
				Importer = None;
			}
			break;
	}
	V2.SendNotes(q, Extra);
}

/* ---------------------------------------------------------------------------
   KF2's settings: general, game types, mutators, the WebAdmin itself
   --------------------------------------------------------------------------- */

/* The settings object of ?kind= (and ?c=, a class), and the KF2 page it belongs to; None when there is none or no right to it */
function WebAdminSettings FindSettings(WebAdminQuery q, out string Page)
{
	local QHDefaults Pages;
	local class<WebAdminSettings> Cls;
	local class<GameInfo> GI;
	local CD_SystemSettings Sys;
	local string Kind, C;

	Pages = DefaultPages();
	Kind = q.request.GetVariable("kind", "");
	C = V2.Arg(q, "c");
	switch ( Kind )
	{
		case "general":
			Page = "/settings/general";
			if ( !Allowed(q, Page) || Pages == None ) return None;
			Cls = class<WebAdminSettings>(DynamicLoadObject(Pages.GeneralSettingsClass, class'Class'));
			return (Cls != None) ? Pages.getSettingsInstance(Cls) : None;

		case "gametypes":
			if ( C == "" ) C = GameClassName();
			Page = "/settings/gametypes/" $ C;
			if ( !Allowed(q, "/settings/gametypes") || !Allowed(q, Page) || Pages == None ) return None;
			GI = class<GameInfo>(DynamicLoadObject(C, class'Class', true));
			if ( GI == None ) return None;
			Cls = Pages.getSettingsClassFqn(C, true);
			if ( Cls != None ) return Pages.getSettingsInstance(Cls);
			if ( Pages.settingsMagic == None )
			{
				Pages.settingsMagic = new class'SettingsMagic';
			}
			return Pages.settingsMagic.find(GI);

		case "mutators":
			Page = "/settings/mutators/" $ C;
			if ( C == "" || !Allowed(q, "/settings/mutators") || !Allowed(q, Page) || Pages == None ) return None;
			if ( class<Mutator>(DynamicLoadObject(C, class'Class', true)) == None ) return None;
			Cls = Pages.getSettingsClassFqn(C, true);
			return (Cls != None) ? Pages.getSettingsInstance(Cls) : None;

		case "webadmin":
			Page = "/webadmin";
			if ( !Allowed(q, Page) ) return None;
			Sys = new class'CD_SystemSettings';
			Sys.Begin(App.webadmin);
			return Sys;
	}
	return None;
}

/* Whether this administrator may see and change a group of settings (KF2 can close single groups) */
function bool GroupAllowed(WebAdminQuery q, WebAdminSettings Settings, string Page, string GroupId)
{
	local ISettingsPrivileges P;

	P = q.user.getSettingsPrivileges();
	if ( P == None || string(int(GroupId)) == GroupId )
	{
		return true;
	}
	P.setBasePrivilegeUri(App.webadmin.getAuthURL(Page));
	return P.hasSettingsGroupAccess(Settings.Class, GroupId);
}

function SendSettings(WebAdminQuery q)
{
	local QHDefaults Pages;
	local DataStoreCache Cache;
	local WebAdminSettings Settings;
	local string Page, Kind, S, V;
	local bool bFirst;
	local int i;

	Pages = DefaultPages();
	Cache = App.webadmin.dataStoreCache;
	Kind = q.request.GetVariable("kind", "");
	Settings = FindSettings(q, Page);
	if ( Page == "" || !Allowed(q, Page) )
	{
		q.response.SendText("{\"denied\":true}", true);
		return;
	}
	S = "{\"kind\":" $ JS(Kind) $ ",\"game\":" $ JS(GameClassName());
	if ( Kind == "gametypes" )
	{
		S $= ",\"list\":" $ GameTypesJSON();
	}
	else if ( Kind == "mutators" && Pages != None )
	{
		S $= ",\"list\":[";
		Cache.loadMutators();
		bFirst = true;
		for ( i = 0; i < Cache.mutators.Length; i++ )
		{
			if ( Pages.HasSettings(Cache.mutators[i].ClassName) && Allowed(q, "/settings/mutators/" $ Cache.mutators[i].ClassName) )
			{
				S $= (bFirst ? "" : ",") $ "{\"c\":" $ JS(Cache.mutators[i].ClassName) $ ",\"n\":" $ JS(Cache.mutators[i].FriendlyName) $ "}";
				bFirst = false;
			}
		}
		S $= "]";
	}
	if ( Settings == None )
	{
		q.response.SendText(S $ "}", true);
		return;
	}
	// a class that draws its own page: only KF2's page can show it
	if ( IAdvWebAdminSettings(Settings) != None )
	{
		q.response.SendText(S $ ",\"own\":true}", true);
		return;
	}
	if ( Kind != "webadmin" && Pages != None )
	{
		Settings.setCurrentGameInfo(App.webadmin.WorldInfo.Game);
		Pages.getSettingsRenderer().ensureSettingValues(Settings);
		if ( Kind == "general" && bNext )
		{
			V = string(NextDifficulty);
			Settings.SetPropertyFromStringByName('GameDifficulty', V);
			V = string(NextLength);
			Settings.SetPropertyFromStringByName('GameLength', V);
		}
	}
	S $= ",\"live\":" $ B(Kind == "general" || (KFGameInfoSettings(Settings) != None && KFGameInfoSettings(Settings).gameinfo != None)) $ ",\"groups\":[";
	q.response.SendText(S, true);
	SendGroups(q, Settings, Page);
	q.response.SendText("]}", true);
}

function SendGroups(WebAdminQuery q, WebAdminSettings Settings, string Page)
{
	local array<SettingsGroupSpec> Groups;
	local string S;
	local int g, i, n, Shown;

	Groups = Settings.settingGroups();
	if ( Groups.Length == 0 )
	{
		Groups.Length = 1;
		Groups[0].groupId = "0";
		Groups[0].pMax = MaxInt;
		Groups[0].lMax = MaxInt;
	}
	for ( g = 0; g < Groups.Length; g++ )
	{
		if ( !GroupAllowed(q, Settings, Page, Groups[g].groupId) )
		{
			continue;
		}
		S = "";
		n = 0;
		for ( i = 0; i < Settings.LocalizedSettingsMappings.Length; i++ )
		{
			if ( Settings.LocalizedSettingsMappings[i].Id >= Groups[g].lMin && Settings.LocalizedSettingsMappings[i].Id < Groups[g].lMax && Settings.LocalizedSettingsMappings[i].Name != '' )
			{
				S $= (n++ > 0 ? "," : "") $ ChoiceJSON(Settings, Settings.LocalizedSettingsMappings[i].Id);
			}
		}
		for ( i = 0; i < Settings.PropertyMappings.Length; i++ )
		{
			if ( Settings.PropertyMappings[i].Id >= Groups[g].pMin && Settings.PropertyMappings[i].Id < Groups[g].pMax && Settings.PropertyMappings[i].Name != '' )
			{
				S $= (n++ > 0 ? "," : "") $ PropertyJSON(Settings, i);
			}
		}
		if ( n > 0 )
		{
			q.response.SendText((Shown++ > 0 ? "," : "") $ "{\"id\":" $ JS(Groups[g].groupId) $ ",\"n\":" $ JS(Groups[g].DisplayName) $ ",\"s\":[" $ S $ "]}", true);
		}
	}
}

/* The start of a setting: its key, KF2's name for it and its explanation */
function string SettingHead(WebAdminSettings Settings, string PropName, string Label)
{
	return "{\"k\":" $ JS(PropName) $ ",\"n\":" $ JS(Label) $ ",\"tip\":"
		$ JS(Localize(((CD_SystemSettings(Settings) != None) ? "WebAdminSystemSettings" : string(Settings.Class.Name)) $ " Tooltips", PropName,
			(CD_SystemSettings(Settings) != None) ? "WebAdmin" : string(Settings.Class.GetPackageName())));
}

/* One of KF2's "localized settings": a choice from a list */
function string ChoiceJSON(WebAdminSettings Settings, int Id)
{
	local array<IdToStringMapping> Values;
	local string S;
	local int i, V;

	Settings.GetStringSettingValue(Id, V);
	Settings.GetStringSettingValueNames(Id, Values);
	S = SettingHead(Settings, string(Settings.GetStringSettingName(Id)), Settings.GetStringSettingColumnHeader(Id)) $ ",\"type\":\"sel\",\"v\":" $ JS(V) $ ",\"o\":[";
	for ( i = 0; i < Values.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "[" $ JS(Values[i].Id) $ "," $ JS(Values[i].Name) $ "]";
	}
	return S $ "]}";
}

function string PropertyJSON(WebAdminSettings Settings, int Index)
{
	local EPropertyValueMappingType MapType;
	local ESettingsDataType DataType;
	local array<SettingsData> Pre;
	local string S, V, Item;
	local float F, Lo, Hi, Step;
	local byte bInt;
	local int i, j, Id, N;

	Id = Settings.PropertyMappings[Index].Id;
	DataType = Settings.GetPropertyType(Id);
	Settings.GetPropertyMappingType(Id, MapType);
	S = SettingHead(Settings, string(Settings.GetPropertyName(Id)), Settings.GetPropertyColumnHeader(Id));
	V = Settings.GetPropertyAsString(Id);

	if ( MapType == PVMT_IdMapped )
	{
		Settings.GetIntProperty(Id, N);
		S $= ",\"type\":\"sel\",\"v\":" $ JS(N) $ ",\"o\":[";
		for ( i = 0; i < Settings.PropertyMappings[Index].ValueMappings.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ "[" $ JS(Settings.PropertyMappings[Index].ValueMappings[i].Id) $ "," $ JS(Settings.PropertyMappings[Index].ValueMappings[i].Name) $ "]";
		}
		return S $ "]}";
	}
	if ( MapType == PVMT_PredefinedValues )
	{
		Pre = Settings.PropertyMappings[Index].PredefinedValues;
		S $= ",\"type\":\"sel\",\"v\":" $ JS(V) $ ",\"o\":[";
		for ( i = 0; i < Pre.Length; i++ )
		{
			switch ( Pre[i].Type )
			{
				case SDT_Int32:
				case SDT_Int64:
					Item = string(Settings.GetSettingsDataInt(Pre[i]));
					break;
				case SDT_Float:
				case SDT_Double:
					Item = string(Settings.GetFloatPredefinedValues(Id, i));
					break;
				default:
					Item = Settings.GetStringPredefinedValues(Id, i);
			}
			V = Item;
			for ( j = 0; j < Settings.PropertyMappings[Index].ValueMappings.Length; j++ )
			{
				if ( Settings.PropertyMappings[Index].ValueMappings[j].Id == i && Settings.PropertyMappings[Index].ValueMappings[j].Name != '' )
				{
					V = string(Settings.PropertyMappings[Index].ValueMappings[j].Name);
				}
			}
			S $= (i > 0 ? "," : "") $ "[" $ JS(Item) $ "," $ JS(V) $ "]";
		}
		return S $ "]}";
	}
	if ( DataType == SDT_String )
	{
		return S $ ",\"type\":" $ (Settings.PropertyMappings[Index].MaxVal > 256 ? "\"area\"" : "\"text\"") $ ",\"v\":" $ JS(V) $ ",\"len\":" $ int(Settings.PropertyMappings[Index].MaxVal) $ "}";
	}
	if ( MapType == PVMT_Ranged )
	{
		Settings.GetRangedPropertyValue(Id, F);
		Settings.GetPropertyRange(Id, Lo, Hi, Step, bInt);
		V = (bInt == 1) ? string(int(F)) : string(F);
	}
	else
	{
		Lo = Settings.PropertyMappings[Index].MinVal;
		Hi = Settings.PropertyMappings[Index].MaxVal;
		Step = Settings.PropertyMappings[Index].RangeIncrement;
		bInt = (DataType == SDT_Int32 || DataType == SDT_Int64) ? 1 : 0;
	}
	S $= ",\"type\":\"num\",\"v\":" $ JS(V) $ ",\"int\":" $ B(bInt == 1);
	if ( Hi > Lo )
	{
		S $= ",\"min\":" $ Lo $ ",\"max\":" $ Hi $ ",\"step\":" $ Step;
	}
	return S $ "}";
}

/* The settings that came as "s.<name>", as KF2 does it (QHDefaults.applySettings), but text as ~XXXX and only in groups this administrator may change */
function int TakeSettings(WebAdminQuery q, WebAdminSettings Settings, string Page)
{
	local array<SettingsGroupSpec> Groups;
	local string PropName, V;
	local int i, g, n, Id;
	local bool bMay;

	Groups = Settings.settingGroups();
	for ( i = 0; i < Settings.LocalizedSettingsMappings.Length; i++ )
	{
		Id = Settings.LocalizedSettingsMappings[i].Id;
		PropName = string(Settings.GetStringSettingName(Id));
		if ( q.request.GetVariableCount("s." $ PropName) > 0 )
		{
			bMay = Groups.Length == 0;
			for ( g = 0; g < Groups.Length; g++ )
			{
				bMay = bMay || (Id >= Groups[g].lMin && Id < Groups[g].lMax && GroupAllowed(q, Settings, Page, Groups[g].groupId));
			}
			if ( bMay )
			{
				Settings.SetStringSettingValue(Id, int(V2.Arg(q, "s." $ PropName)), false);
				n++;
			}
		}
	}
	for ( i = 0; i < Settings.PropertyMappings.Length; i++ )
	{
		Id = Settings.PropertyMappings[i].Id;
		PropName = string(Settings.GetPropertyName(Id));
		if ( q.request.GetVariableCount("s." $ PropName) > 0 )
		{
			bMay = Groups.Length == 0;
			for ( g = 0; g < Groups.Length; g++ )
			{
				bMay = bMay || (Id >= Groups[g].pMin && Id < Groups[g].pMax && GroupAllowed(q, Settings, Page, Groups[g].groupId));
			}
			if ( bMay )
			{
				V = V2.Arg(q, "s." $ PropName);
				Settings.SetPropertyFromStringByName(Settings.GetPropertyName(Id), V);
				n++;
			}
		}
	}
	return n;
}

function SaveSettings(WebAdminQuery q)
{
	local QHDefaults Pages;
	local WebAdminSettings Settings;
	local WebAdminSystemSettings Stock;
	local IQueryHandler H;
	local Object O;
	local KFGameInfo KFGI;
	local string Page, Kind;
	local bool bLive;

	Pages = DefaultPages();
	Kind = q.request.GetVariable("kind", "");
	Settings = FindSettings(q, Page);
	if ( Page == "" || !Allowed(q, Page) )
	{
		App.Note(class'QHCurrent'.default.msgNotAllowed, true);
		return;
	}
	if ( Settings == None || IAdvWebAdminSettings(Settings) != None )
	{
		App.Note(class'QHDefaults'.default.msgCantLoadSettings, true);
		return;
	}
	if ( Kind == "webadmin" )
	{
		TakeSettings(q, Settings, Page);
		Settings.saveSettings();
		// KF2's own page keeps the values it read once: let it read them again
		foreach App.webadmin.handlers(H)
		{
			O = H;
			Stock = WebAdminSystemSettings(O);
			if ( Stock != None )
			{
				Stock.settingsRenderer = None;
			}
		}
		App.Note(class'QHDefaults'.default.msgSettingsSaved);
		if ( AdminPages() == None && AccountsNext() && !HasAccounts() )
		{
			App.Note(App.T("V.KdDefault"), true);
		}
		return;
	}

	bLive = q.request.GetVariable("live", "") == "1";
	KFGI = KFGameInfo(App.webadmin.WorldInfo.Game);
	// KF2 does not change the difficulty or the length of a match that is running
	if ( Kind == "general" && KFGI != None && GroupAllowed(q, Settings, Page, "Game")
		&& (q.request.GetVariableCount("s.GameDifficulty") > 0 || q.request.GetVariableCount("s.GameLength") > 0) )
	{
		if ( !bNext )
		{
			NextDifficulty = KFGI.GameDifficulty;
			NextLength = KFGI.GameLength;
		}
		if ( q.request.GetVariableCount("s.GameDifficulty") > 0 )
		{
			NextDifficulty = float(V2.Arg(q, "s.GameDifficulty"));
		}
		if ( q.request.GetVariableCount("s.GameLength") > 0 )
		{
			NextLength = int(V2.Arg(q, "s.GameLength"));
		}
		bNext = NextDifficulty != KFGI.GameDifficulty || NextLength != KFGI.GameLength;
		bLive = bLive && !bNext;
	}
	Settings.setCurrentGameInfo(KFGI);
	if ( !bLive )
	{
		Settings.setCurrentGameInfo(None);
	}
	TakeSettings(q, Settings, Page);
	Pages.getSettingsRenderer().ensureSettingValues(Settings);
	Settings.saveSettings();
	KeepStandard();
	KeepNext();
	App.Note(class'QHDefaults'.default.msgSettingsSaved);
	if ( !bLive )
	{
		App.Note(App.T("V.KsNextMap"));
	}
}

/* KF2 saves the running game with everything it has now, also CD's settings from the start URL and the ones changed
   for now. Only the standard belongs in the file */
function KeepStandard()
{
	local CD_Survival CD;

	CD = App.GetCD();
	if ( CD != None && CD.RoomStandard != None )
	{
		CD.RoomStandard.Save();
	}
}

/* Saving the running game writes its own difficulty and length over the ones saved for the next map: write those again */
function KeepNext()
{
	if ( bNext )
	{
		class'KFGameInfo'.default.GameLength = NextLength;
		class'KFGameInfo'.static.StaticSaveConfig();
		class'GameInfo'.default.GameDifficulty = NextDifficulty;
		class'GameInfo'.static.StaticSaveConfig();
	}
}

/* ---------------------------------------------------------------------------
   KF2's welcome texts (the lobby popup, and CD's welcome screen when it has no text of its own)
   --------------------------------------------------------------------------- */

function SendWelcome(WebAdminQuery q)
{
	local class<KFGameInfo> G;

	G = class'KFGameInfo';
	q.response.SendText("{\"banner\":" $ JS(G.default.BannerLink) $ ",\"motto\":" $ JS(Repl(G.default.ClanMotto, "@nl@", Chr(10)))
		$ ",\"mottoColor\":" $ JS(class'WebAdminUtils'.static.ColorToHTMLColor(G.default.ClanMottoColor))
		$ ",\"motd\":" $ JS(Repl(G.default.ServerMOTD, "@nl@", Chr(10))) $ ",\"motdColor\":" $ JS(class'WebAdminUtils'.static.ColorToHTMLColor(G.default.ServerMOTDColor))
		$ ",\"link\":" $ JS(G.default.WebSiteLink) $ ",\"linkColor\":" $ JS(class'WebAdminUtils'.static.ColorToHTMLColor(G.default.WebLinkColor)) $ "}", true);
}

function string OneLine(WebAdminQuery q, string Field)
{
	return Repl(Repl(V2.Arg(q, Field), Chr(13), ""), Chr(10), "@nl@");
}

function SaveWelcome(WebAdminQuery q)
{
	local KFGameInfo KFGI;

	class'KFGameInfo'.default.BannerLink = TrimText(V2.Arg(q, "banner"));
	class'KFGameInfo'.default.ClanMotto = OneLine(q, "motto");
	class'KFGameInfo'.default.ClanMottoColor = class'WebAdminUtils'.static.HTMLColorToColor(V2.Arg(q, "mottoColor"));
	class'KFGameInfo'.default.ServerMOTD = OneLine(q, "motd");
	class'KFGameInfo'.default.ServerMOTDColor = class'WebAdminUtils'.static.HTMLColorToColor(V2.Arg(q, "motdColor"));
	class'KFGameInfo'.default.WebSiteLink = TrimText(V2.Arg(q, "link"));
	class'KFGameInfo'.default.WebLinkColor = class'WebAdminUtils'.static.HTMLColorToColor(V2.Arg(q, "linkColor"));
	class'KFGameInfo'.static.StaticSaveConfig();

	KFGI = KFGameInfo(App.webadmin.WorldInfo.Game);
	if ( KFGI != None )
	{
		KFGI.BannerLink = class'KFGameInfo'.default.BannerLink;
		KFGI.ClanMotto = class'KFGameInfo'.default.ClanMotto;
		KFGI.ClanMottoColor = class'KFGameInfo'.default.ClanMottoColor;
		KFGI.ServerMOTD = class'KFGameInfo'.default.ServerMOTD;
		KFGI.ServerMOTDColor = class'KFGameInfo'.default.ServerMOTDColor;
		KFGI.WebSiteLink = class'KFGameInfo'.default.WebSiteLink;
		KFGI.WebLinkColor = class'KFGameInfo'.default.WebLinkColor;
		KFGI.SaveConfig();
		KeepStandard();
		KeepNext();
	}
	App.Note(class'QHDefaults'.default.msgSettingsSaved);
}

/* ---------------------------------------------------------------------------
   Map lists
   --------------------------------------------------------------------------- */

function SendMapList(WebAdminQuery q)
{
	local array<string> Maps;
	local int i;

	Maps = AllMaps();
	q.response.SendText("{\"active\":" $ class'KFGameInfo'.default.ActiveMapCycle $ ",\"games\":" $ GameTypesJSON() $ ",\"maps\":" $ ListJSON(Maps) $ ",\"lists\":[", true);
	for ( i = 0; i < class'KFGameInfo'.default.GameMapCycles.Length; i++ )
	{
		Maps = class'KFGameInfo'.default.GameMapCycles[i].Maps;
		q.response.SendText((i > 0 ? "," : "") $ ListJSON(Maps), true);
	}
	q.response.SendText("]}", true);
}

/* The lists of the class are the ones saved; the running game has a copy */
function StoreMapLists()
{
	local KFGameInfo KFGI;

	class'KFGameInfo'.static.StaticSaveConfig();
	KFGI = KFGameInfo(App.webadmin.WorldInfo.Game);
	if ( KFGI != None )
	{
		KFGI.GameMapCycles = class'KFGameInfo'.default.GameMapCycles;
		KFGI.ActiveMapCycle = class'KFGameInfo'.default.ActiveMapCycle;
	}
}

function SaveMapList(WebAdminQuery q)
{
	local GameMapCycle Cycle;
	local int i, n;

	n = class'KFGameInfo'.default.GameMapCycles.Length;
	i = int(q.request.GetVariable("i", "-1"));
	switch ( q.request.GetVariable("op", "") )
	{
		case "save":   // i = -1: a new list
			if ( !TakeLines(q) )
			{
				return;
			}
			if ( Lines.Length == 0 )
			{
				App.Note(App.T("V.KmEmpty"), true);
				return;
			}
			if ( i < 0 || i >= n )
			{
				i = n;
			}
			Cycle.Maps = Lines;
			class'KFGameInfo'.default.GameMapCycles[i] = Cycle;
			StoreMapLists();
			App.Note(class'QHDefaults'.default.msgMapCycleSaved);
			return;

		case "use":
			if ( i >= 0 && i < n )
			{
				class'KFGameInfo'.default.ActiveMapCycle = i;
				StoreMapLists();
				App.Note(Repl(class'QHDefaults'.default.msgMapCycleActivated, "%i", string(i + 1)));
			}
			return;

		case "delete":
			if ( i >= 0 && i < n && n > 1 )
			{
				class'KFGameInfo'.default.GameMapCycles.Remove(i, 1);
				// the list in use keeps being the one in use
				if ( class'KFGameInfo'.default.ActiveMapCycle > i )
				{
					class'KFGameInfo'.default.ActiveMapCycle--;
				}
				else if ( class'KFGameInfo'.default.ActiveMapCycle == i )
				{
					class'KFGameInfo'.default.ActiveMapCycle = 0;
				}
				StoreMapLists();
				App.Note(class'QHDefaults'.default.msgMapCycleDeleted);
			}
			return;
	}
}

/* ---------------------------------------------------------------------------
   Server actors
   --------------------------------------------------------------------------- */

const WEB_SERVER = "IpDrv.WebServer";

function SendActors(WebAdminQuery q)
{
	local array<string> L;

	L = class'KFGameEngine'.default.ServerActors;
	q.response.SendText("{\"web\":" $ JS(WEB_SERVER) $ ",\"list\":" $ ListJSON(L) $ "}", true);
}

function SaveActors(WebAdminQuery q)
{
	local GameEngine Engine;

	if ( !TakeLines(q) )
	{
		return;
	}
	if ( !HasName(Lines, WEB_SERVER) )
	{
		Lines.AddItem(WEB_SERVER);   // without it there is no WebAdmin any more
	}
	class'KFGameEngine'.default.ServerActors = Lines;
	class'KFGameEngine'.static.StaticSaveConfig();
	Engine = GameEngine(FindObject("Transient.GameEngine_0", class'KFGameEngine'));
	if ( Engine != None )
	{
		Engine.ServerActors = Lines;
		App.Note(class'QHDefaults'.default.msgServerActorsSaved);
	}
	else
	{
		App.Note(class'QHDefaults'.default.msgServerActorsSavedWarn, true);
	}
}

/* ---------------------------------------------------------------------------
   Administrators (only with KF2's MultiWebAdminAuth)
   --------------------------------------------------------------------------- */

function SendAdmins(WebAdminQuery q)
{
	local QHMultiAdmin Pages;
	local MultiAdminData D;
	local string S, N;
	local bool bFirst;
	local int i;

	Pages = AdminPages();
	if ( Pages == None || Pages.authModule == None )
	{
		q.response.SendText("{\"multi\":false,\"next\":" $ B(AccountsNext()) $ ",\"have\":" $ B(HasAccounts()) $ ",\"may\":" $ B(Allowed(q, "/webadmin")) $ "}", true);
		return;
	}
	q.response.SendText("{\"multi\":true,\"me\":" $ JS(q.user.getUserid()) $ ",\"admins\":[", true);
	bFirst = true;
	for ( i = 0; i < Pages.authModule.records.Length; i++ )
	{
		N = Pages.authModule.records[i].name;
		if ( !Pages.canEditAdmin(N, q.user) )
		{
			continue;
		}
		D = Pages.authModule.getRecord(N);
		if ( D == None )
		{
			continue;
		}
		q.response.SendText((bFirst ? "" : ",") $ "{\"id\":" $ JS(N) $ ",\"name\":" $ JS(D.DisplayName) $ ",\"on\":" $ B(D.bEnabled)
			$ ",\"only\":" $ B(D.Order == AllowDeny) $ ",\"allow\":" $ ListJSON(D.Allow) $ ",\"deny\":" $ ListJSON(D.Deny)
			$ ",\"del\":" $ B(Pages.canDeleteAdmin(N, q.user)) $ "}", true);
		bFirst = false;
	}
	// the pages that can be named in a rule
	S = "],\"pages\":[";
	bFirst = true;
	for ( i = 0; i < App.webadmin.menu.menu.Length; i++ )
	{
		if ( App.webadmin.menu.menu[i].title != "" && App.webadmin.menu.menu[i].path != "/logout" )
		{
			S $= (bFirst ? "" : ",") $ "[" $ JS(App.webadmin.menu.menu[i].path) $ "," $ JS(App.webadmin.menu.menu[i].title) $ "]";
			bFirst = false;
		}
	}
	q.response.SendText(S $ "]}", true);
}

/* Separate accounts are chosen, and come with the next map */
function bool AccountsNext()
{
	return App.webadmin.AuthenticationClass ~= ACCOUNTS_CLASS;
}

/* Is there an account in KFMultiAdmin.ini? */
function bool HasAccounts()
{
	local array<string> Names;

	GetPerObjectConfigSections(class'MultiAdminData', Names);
	return Names.Length > 0;
}

/* An account that may open everything; nothing stays of an older one with this name */
static function MultiAdminData NewAccount(string N)
{
	local MultiAdminData D;

	D = new(None, N) class'MultiAdminData';
	D.DisplayName = "";
	D.bEnabled = true;
	D.Order = DenyAllow;
	D.Allow.Length = 0;
	D.Deny.Length = 0;
	D.clearAuthCache();
	return D;
}

/* From one admin password to an account for everyone, with the first account. KF2 makes one by itself when there
   is none, and gives it the password "Admin", because the console does not tell it the admin password */
function StartAccounts(WebAdminQuery q)
{
	local MultiAdminData D;
	local HashLib Hash;
	local string N, S;

	N = TrimText(V2.Arg(q, "id"));
	S = V2.Arg(q, "pw");
	if ( !Allowed(q, "/webadmin") )
	{
		App.Note(class'QHCurrent'.default.msgNotAllowed, true);
		return;
	}
	if ( !GoodAdminName(N) || S == "" )
	{
		App.Note(App.T("V.KaBadName"), true);
		return;
	}
	D = NewAccount(N);
	Hash = new class'Sha1HashLib';
	D.setPassword(Hash.getHash(S $ D.Name));
	D.SaveConfig();
	App.webadmin.AuthenticationClass = ACCOUNTS_CLASS;
	App.webadmin.SaveConfig();
	App.Note(Repl(App.T("V.KdStarted"), "%1", "<b>" $ D.Name $ "</b>"));
}

/* Letters, digits, - and _: the name is the head of a section in KFMultiAdmin.ini */
static function bool GoodAdminName(string S)
{
	local string C;
	local int i;

	for ( i = 0; i < Len(S); i++ )
	{
		C = Caps(Mid(S, i, 1));
		if ( !((C >= "A" && C <= "Z" && Asc(C) < 128) || (C >= "0" && C <= "9") || C == "_" || C == "-") )
		{
			return false;
		}
	}
	return Len(S) > 0 && Len(S) <= 32;
}

function SaveAdmins(WebAdminQuery q)
{
	local QHMultiAdmin Pages;
	local MultiWebAdminAuth Auth;
	local MultiAdminData D;
	local array<string> P;
	local string N, S;
	local int i;

	Pages = AdminPages();
	if ( Pages == None || Pages.authModule == None )
	{
		if ( q.request.GetVariable("op", "") == "start" )
		{
			StartAccounts(q);
		}
		return;
	}
	Auth = Pages.authModule;
	N = TrimText(V2.Arg(q, "id"));
	S = V2.Arg(q, "pw");
	switch ( q.request.GetVariable("op", "") )
	{
		case "create":
			if ( !GoodAdminName(N) || S == "" )
			{
				App.Note(App.T("V.KaBadName"), true);
				return;
			}
			for ( i = 0; i < Auth.records.Length; i++ )
			{
				if ( Auth.records[i].name ~= N )
				{
					App.Note(Repl(Pages.msgDupName, "%s", Esc(N)), true);
					return;
				}
			}
			D = NewAccount(N);
			D.setPassword(Auth.getPasswordHash(D, S));
			D.SaveConfig();
			for ( i = 0; i < Auth.records.Length; i++ )
			{
				if ( Caps(Auth.records[i].name) > Caps(N) )
				{
					break;
				}
			}
			Auth.records.Insert(i, 1);
			Auth.records[i].name = string(D.Name);
			Auth.records[i].data = D;
			App.Note(Repl(Pages.msgCreatedAdmin, "%s", Esc(string(D.Name))));
			// the engine has its own spelling of a name it already knows ("info" is "Info"), and the login wants that one
			if ( string(D.Name) != N )
			{
				App.Note(Repl(App.T("V.KaNameNow"), "%1", "<b>" $ D.Name $ "</b>"), true);
			}
			return;

		case "delete":
			if ( Auth.records.Length <= 1 )
			{
				App.Note(Pages.msgCantRemoveLast, true);
			}
			else if ( !Pages.canDeleteAdmin(N, q.user) )
			{
				App.Note(Repl(Pages.msgCantDelete, "%s", Esc(N)), true);
			}
			else if ( Auth.removeAdminRecord(N) )
			{
				App.Note(Repl(Pages.msgRemovedAdmin, "%s", Esc(N)));
			}
			else
			{
				App.Note(Repl(Pages.msgUnableToRemove, "%s", Esc(N)), true);
			}
			return;

		case "save":
			D = Auth.getRecord(N);
			if ( D == None || !Pages.canEditAdmin(N, q.user) )
			{
				App.Note(class'QHCurrent'.default.msgNotAllowed, true);
				return;
			}
			if ( S != "" )
			{
				D.setPassword(Auth.getPasswordHash(D, S));
			}
			D.DisplayName = TrimText(V2.Arg(q, "name"));
			if ( q.request.GetVariable("on", "") == "1" )
			{
				D.bEnabled = true;
			}
			else if ( q.user.getUserid() ~= N )
			{
				App.Note(Pages.msgCannotDisableSelf, true);
			}
			else
			{
				D.bEnabled = false;
			}
			D.Order = (q.request.GetVariable("only", "") == "1") ? AllowDeny : DenyAllow;
			TakeRules(V2.Arg(q, "allow"), P);
			D.Allow = P;
			TakeRules(V2.Arg(q, "deny"), P);
			D.Deny = P;
			D.SaveConfig();
			D.clearAuthCache();
			App.Note(Pages.msgSavedAdmin);
			return;
	}
}

static function TakeRules(string S, out array<string> L)
{
	local array<string> P;
	local int i;

	L.Length = 0;
	ParseStringIntoArray(Repl(S, Chr(13), ""), P, Chr(10), true);
	for ( i = 0; i < P.Length; i++ )
	{
		S = TrimText(P[i]);
		if ( S != "" )
		{
			L.AddItem(S);
		}
	}
}

defaultproperties
{
	Rights.Add("change")
	Rights.Add("console")
	Rights.Add("passwords")
	Rights.Add("bans")
	Rights.Add("session")
	Rights.Add("ip")
	Rights.Add("general")
	Rights.Add("gametypes")
	Rights.Add("mutators")
	Rights.Add("welcome")
	Rights.Add("maplist")
	Rights.Add("actors")
	Rights.Add("webadmin")
	Rights.Add("admins")
	Rights.Add("info")
	Rights.Add("cdset")
	Rights.Add("setnow")
	Rights.Add("cycles")
	Rights.Add("tier")
	Rights.Add("mapvote")
	Rights.Add("cdwelcome")
	Rights.Add("records")
	Rights.Add("ranking")
	Rights.Add("newranking")
	Rights.Add("statspage")
	Rights.Add("players")
	Rights.Add("release")
	Rights.Add("kick")
	Rights.Add("ban")
	Rights.Add("unban")
	Rights.Add("sessionban")
	Rights.Add("banip")
	Rights.Add("mutevoice")
	Rights.Add("unmutevoice")
	Rights.Add("mute")
	Rights.Add("chat")
	Rights.Add("translate")
	Rights.Add("discord")
	Rights.Add("sharing")
	Rights.Add("old")
}
