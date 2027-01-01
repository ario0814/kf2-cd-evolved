//=============================================================================
// CD_AdminV2: the WebAdmin v2 (docs/WEBADMIN-V2-SPEC.md)
//=============================================================================
// A single-page app at <WebAdmin>/cde/v2/ (the files of page/webadmin, carried
// in CD_AdminWebFiles by tools/Make-AdminWeb.ps1) and its JSON API at
// <WebAdmin>/cde/v2/api/<name>; the screens that came last are in CD_AdminV2Pages.
// Every CD screen is here: v2 opens no v1 page (xVoteWebApp) any more. What KF2's own
// pages do is in CD_AdminV2Server, and v2 is the first page after the login
// (SetStartPage).
//
// Changes go through the same code as v1 (xVoteWebApp.ApplySettings,
// RunStatusAction, LoadCode...), which runs the chat commands: a change is
// checked, staged until the wave ends, saved and announced in the same way.
//
// The API sends ASCII only, other characters as \uXXXX.  Texts in the
// visitor's language come from the same tables as v1 (CD_WebText, already
// HTML: the page shows them as HTML); the page's own texts are the keys of the
// [CD_AdminV2] section ("V." in CD_WebText).  Values (names, settings, texts of
// the welcome screen) are plain text.
//
// Writes need POST and the header X-CDE, which a page of another site cannot
// send.  KF2 reads at most 4096 bytes of a form, so the page sends the welcome
// screen in parts and writes characters outside ASCII as ~XXXX (Dec).
//=============================================================================
class CD_AdminV2 extends Object
	dependson(CD_CycleScorer, CD_CycleStats, CD_ChatCommander, CD_RoomStandard)
	config( CDEvolved );

var xVoteWebApp App;
var CD_AdminV2Pages Pages;
var CD_AdminV2Server Server;
var config bool bStartPageSet;   // v2 was made the first page once; after that the choice in the settings counts
var array<string> V1Texts;   // texts of the v1 pages ([xVoteWebApp]) the v2 page uses too, sent as "1.<key>"

const ROOT = "/cde/v2";
const HANDLER = "CDEvolved.xVoteWebApp";

/* ---------------------------------------------------------------------------
   Requests
   --------------------------------------------------------------------------- */

function bool Handle(WebAdminQuery q)
{
	local string Sub;

	if ( Left(q.request.URI, Len(ROOT)) != ROOT )
	{
		return false;
	}
	Sub = Mid(q.request.URI, Len(ROOT));
	if ( Sub == "" )
	{
		q.response.Redirect(App.webadmin.Path $ ROOT $ "/");
		return true;
	}
	if ( Sub == "/" || Sub ~= "/index.html" )
	{
		// the first page after the login: who chose the old screens in this browser, or may not open v2, goes there
		if ( UsesOldScreens(q) || !GetServer().Allowed(q, ROOT $ "/") )
		{
			q.response.Redirect(App.webadmin.Path $ "/current");
			return true;
		}
		SendFile(q.response, "index.html", false);
		return true;
	}
	if ( !GetServer().Allowed(q, ROOT $ "/") )
	{
		Forbid(q);
		return true;
	}
	if ( Left(Sub, 5) == "/api/" )
	{
		Api(q, Mid(Sub, 5));
		return true;
	}
	if ( !SendFile(q.response, Mid(Sub, 1), true) )
	{
		q.response.HTTPError(404);
	}
	return true;
}

/* The choice between v2 and the screens before it is the browser's: a cookie set by the page
   (app.js, "old") and taken away by the button on the old screens (cde-i18n.js) */
static function bool UsesOldScreens(WebAdminQuery q)
{
	local int i;

	i = q.cookies.Find('key', "cdeui");
	return i != INDEX_NONE && q.cookies[i].value ~= "old";
}

function Api(WebAdminQuery q, string ApiName)
{
	local CD_Survival CD;
	local bool bPost;

	App.Notices.Length = 0;
	App.NoticeWarn.Length = 0;
	App.PickLanguage(q);
	CD = App.GetCD();
	bPost = q.request.RequestType == Request_POST;
	if ( bPost && q.request.GetHeader("X-CDE", "") == "" && q.request.GetHeader("x-cde", "") == "" )
	{
		Forbid(q);
		return;
	}

	q.response.SendStandardHeaders("application/json; charset=utf-8", false);
	if ( ApiName == "boot" )
	{
		SendBoot(q, CD);
		return;
	}
	if ( GetServer().Handle(q, ApiName, bPost) )
	{
		return;
	}
	if ( !GetServer().MayUse(q, ApiName, bPost) )
	{
		return;
	}
	if ( CD == None )
	{
		q.response.SendText("{\"running\":false}", true);
		return;
	}

	switch ( ApiName )
	{
		case "status":
			if ( GetServer().Has(q, "info") )
			{
				SendStatus(q, CD);
			}
			else
			{
				SendShortStatus(q, CD);
			}
			return;

		case "action":
			if ( bPost )
			{
				App.RunStatusAction(q, CD, q.request.GetVariable("a", ""));
			}
			SendNotes(q);
			return;

		case "settings":
			if ( bPost )
			{
				switch ( q.request.GetVariable("op", "") )
				{
					case "apply":         App.ApplySettings(q, CD); break;
					case "loadcode":      App.LoadCode(q, CD); break;
					case "saveprofile":   App.SaveProfile(q, CD); break;
					case "deleteprofile": App.DeleteProfile(q, CD); break;
					case "applyprofile":  App.RunStatusAction(q, CD, "profile"); break;
				}
				SendNotes(q);
				return;
			}
			SendSettings(q, CD);
			return;

		case "cycles":
			if ( bPost )
			{
				UseCycle(q, CD);
				SendNotes(q);
				return;
			}
			SendCycles(q, CD);
			return;

		case "templates":
			if ( bPost )
			{
				SaveTemplates(q, CD);
				SendNotes(q);
				return;
			}
			SendTemplates(q, CD);
			return;

		case "schedule":
			if ( bPost )
			{
				SaveSchedule(q, CD);
				SendNotes(q);
				return;
			}
			SendSchedule(q, CD);
			return;

		case "welcome":
			if ( bPost )
			{
				SaveWelcome(q);
				SendNotes(q);
				return;
			}
			SendWelcome(q, CD);
			return;
	}
	if ( Pages == None )
	{
		Pages = new class'CD_AdminV2Pages';
	}
	Pages.V2 = self;
	Pages.App = App;
	if ( !Pages.Handle(q, CD, ApiName, bPost) )
	{
		q.response.SendText("{\"error\":\"unknown\"}", true);
	}
}

function CD_AdminV2Server GetServer()
{
	if ( Server == None )
	{
		Server = new class'CD_AdminV2Server';
	}
	Server.V2 = self;
	Server.App = App;
	return Server;
}

/* KF2 loads the WebAdmin's parts from KFWebAdmin.ini. With this one there, v2 (the page after the login) also works
   while the server runs KF2's own game, where nothing else of CD is */
static function Join(WebAdmin W)
{
	if ( W.QueryHandlers.Find(HANDLER) == INDEX_NONE )
	{
		W.QueryHandlers.AddItem(HANDLER);
		W.SaveConfig();
	}
}

/* KF2's HTTPError has no 403: it would close the connection without an answer */
static function Forbid(WebAdminQuery q)
{
	q.response.HTTPResponse("HTTP/1.1 403 Forbidden");
	q.response.SendText("403 Forbidden");
}

/* The page after the login: v2 in place of KF2's "/current", once. A page chosen in the settings stays. */
static function SetStartPage(WebAdmin W)
{
	if ( default.bStartPageSet )
	{
		return;
	}
	if ( W.startpage == "" || W.startpage ~= "/current" || W.startpage ~= "/current/info" )
	{
		W.startpage = ROOT $ "/";
		W.SaveConfig();
	}
	default.bStartPageSet = true;
	StaticSaveConfig();
}

/* The notes of xVoteWebApp (Note) after a change, in the visitor's language. Extra: more members of the answer, from a comma on */
function SendNotes(WebAdminQuery q, optional string Extra)
{
	local string S;
	local int i;

	S = "{\"notes\":[";
	for ( i = 0; i < App.Notices.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"html\":" $ JS(App.Notices[i]) $ ",\"warn\":" $ B(App.NoticeWarn[i] > 0) $ "}";
	}
	q.response.SendText(S $ "]" $ Extra $ "}", true);
}

/* ---------------------------------------------------------------------------
   boot: the language, the page's texts, the links to v1
   --------------------------------------------------------------------------- */

function SendBoot(WebAdminQuery q, CD_Survival CD)
{
	local string S, P, Key, Pre, Shown;
	local int i, L, n;

	P = App.webadmin.Path;
	S = "{\"lang\":" $ JS(App.LangCodes[App.Lang]) $ ",\"chosen\":" $ JS(App.ChosenLang) $ ",\"auto\":" $ JS(App.T("LangAuto")) $ ",\"langs\":[";
	for ( i = 0; i < App.LangCodes.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "[" $ JS(App.LangCodes[i]) $ "," $ JS(App.TextIn(i, "LanguageName")) $ "]";
	}
	S $= "],\"path\":" $ JS(P);
	S $= ",\"running\":" $ B(CD != None) $ ",\"server\":" $ JS((CD != None && CD.WorldInfo.GRI != None) ? CD.WorldInfo.GRI.ServerName : "");
	S $= ",\"stats\":" $ JS(P $ "/cde/stats/") $ ",\"old\":" $ JS(P $ "/current") $ ",\"dict\":" $ JS(class'CD_WebDict'.default.Version)
		$ ",\"can\":" $ GetServer().RightsJSON(q) $ ",\"t\":{";
	q.response.SendText(S, true);

	// the page's texts: the visitor's language, English for a key it does not have
	S = "";
	n = 0;
	L = App.BaseLang;
	for ( i = 0; i < App.LangText[L].Keys.Length; i++ )
	{
		Key = App.LangText[L].Keys[i];
		Pre = Left(Key, 2);
		if ( Pre == "V." )
		{
			Shown = Mid(Key, 2);
		}
		else if ( Pre == "R." || Pre == "L." || Pre == "K." )
		{
			Shown = Key;
		}
		else
		{
			Shown = (InStr(Key, ".") == INDEX_NONE && V1Texts.Find(Key) != INDEX_NONE) ? ("1." $ Key) : "";
		}
		if ( Shown != "" )
		{
			S $= (n > 0 ? "," : "") $ JS(Shown) $ ":" $ JS(App.T(Key));
			n++;
			if ( Len(S) > 2000 )
			{
				q.response.SendText(S, true);
				S = "";
			}
		}
	}
	q.response.SendText(S $ "}}", true);
}

/* ---------------------------------------------------------------------------
   status: the match, the players, the server, checks, features, history
   --------------------------------------------------------------------------- */

/* For an administrator who may not open the status page: what the server browser shows too */
function SendShortStatus(WebAdminQuery q, CD_Survival CD)
{
	q.response.SendText("{\"running\":true,\"denied\":true,\"map\":" $ JS(CD.WorldInfo.GetMapName(true))
		$ ",\"server\":" $ JS(CD.WorldInfo.GRI != None ? CD.WorldInfo.GRI.ServerName : "") $ "}", true);
}

function SendStatus(WebAdminQuery q, CD_Survival CD)
{
	local KFGameReplicationInfo GRI;
	local PlayerReplicationInfo PRI;
	local KFPlayerReplicationInfo KFPRI;
	local CD_CycleScorer.CycleScore Score;
	local array<CD_RoomStandard.ValueChange> Changed;
	local array<string> Reports;
	local string S, StateKey, When, Who, Setting, Before, After;
	local int i, n, Index;
	local byte Staged;
	local bool bFirst;

	GRI = CD.MyKFGRI;
	switch ( CD.GetStateName() )
	{
		case 'PendingMatch': StateKey = "lobby"; break;
		case 'PlayingWave':  StateKey = "wave"; break;
		case 'TraderOpen':   StateKey = "trader"; break;
		case 'MatchEnded':   StateKey = "ended"; break;
		default:             StateKey = Locs(string(CD.GetStateName())); break;
	}

	S = "{\"running\":true,\"map\":" $ JS(CD.WorldInfo.GetMapName(true)) $ ",\"state\":" $ JS(StateKey);
	S $= ",\"server\":" $ JS(CD.WorldInfo.GRI != None ? CD.WorldInfo.GRI.ServerName : "");
	if ( CD.ChatLog != None && GetServer().Has(q, "chat") )
	{
		CD.ChatLog.GetReportTimes(Reports);
	}
	S $= ",\"reports\":[";
	for ( i = 0; i < Reports.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(Reports[i]);
	}
	S $= "]";
	if ( GRI != None )
	{
		S $= ",\"wave\":" $ GRI.WaveNum $ ",\"waves\":" $ (GRI.WaveMax - 1) $ ",\"boss\":" $ B(GRI.WaveNum >= GRI.WaveMax);
		S $= ",\"zedsLeft\":" $ GRI.AIRemaining $ ",\"zedsTotal\":" $ GRI.WaveTotalAICount;
		S $= ",\"traderLeft\":" $ GRI.RemainingTime $ ",\"paused\":" $ B(GRI.bStopCountDown);
	}
	S $= ",\"difficulty\":" $ JS(App.ListItem(App.T("DifficultyNames"), Round(CD.GameDifficulty)));
	S $= ",\"length\":" $ JS(App.ListItem(App.T("LengthNames"), CD.GameLength)) $ ",\"lengthIndex\":" $ CD.GameLength;
	S $= ",\"cycle\":{\"name\":" $ JS(CD.SpawnCycle);
	if ( CD.SpawnCycleCatalog != None )
	{
		Index = CD.SpawnCycleCatalog.FindPresetIndex(CD.SpawnCycle);
		if ( Index != INDEX_NONE && CD.SpawnCycleCatalog.GetPresetScore(Index, Score) && Score.bValid )
		{
			S $= ",\"tier\":" $ JS(Score.Tier) $ ",\"score\":" $ JS(class'CD_CycleScorer'.static.FormatScore(Score.Score));
		}
	}
	S $= "},\"values\":{" $ SettingValue(CD, "MaxMonsters", true) $ SettingValue(CD, "WaveSizeFakes", false) $ SettingValue(CD, "CohortSize", false)
		$ SettingValue(CD, "SpawnPoll", false) $ SettingValue(CD, "SpawnMod", false) $ "}";
	S $= ",\"vote\":" $ JS(App.VoteText(CD)) $ ",\"numPlayers\":" $ CD.NumPlayers $ ",\"maxPlayers\":" $ CD.MaxPlayers;
	S $= ",\"publicStats\":" $ B(class'CD_StatsWeb'.default.bPublicStats);
	q.response.SendText(S, true);

	// players (as on the v1 page: no bots, no WebAdmin chat proxies)
	S = ",\"players\":[";
	bFirst = true;
	foreach CD.GameReplicationInfo.PRIArray(PRI)
	{
		KFPRI = KFPlayerReplicationInfo(PRI);
		if ( KFPRI == None || PRI.bBot || MessagingSpectator(PRI.Owner) != None )
		{
			continue;
		}
		S $= (bFirst ? "" : ",") $ "{\"name\":" $ JS(PRI.PlayerName) $ ",\"spec\":" $ B(PRI.bOnlySpectator);
		if ( KFPRI.CurrentPerkClass != None && !PRI.bOnlySpectator )
		{
			S $= ",\"perk\":" $ JS(KFPRI.CurrentPerkClass.default.PerkName) $ ",\"level\":" $ KFPRI.GetActivePerkLevel();
		}
		S $= ",\"alive\":" $ B(KFPRI.PlayerHealth > 0) $ ",\"hp\":" $ KFPRI.PlayerHealthPercent;
		S $= ",\"kills\":" $ PRI.Kills $ ",\"deaths\":" $ PRI.Deaths $ ",\"dosh\":" $ int(PRI.Score) $ ",\"ping\":" $ (PRI.Ping * 4);
		S $= ",\"id\":" $ JS(class'CD_Survival'.static.ConvertID(KFPRI.UniqueId)) $ "}";
		bFirst = false;
	}
	q.response.SendText(S $ "]", true);

	// the server's numbers, newest first (#49)
	q.response.SendText(",\"perf\":" $ (CD.HealthLog != None ? CD.HealthLog.PerfJSON() : "[]"), true);

	// what was changed in the game for now, and the standard (CD_RoomStandard)
	CD.RoomStandard.Changes(Changed);
	S = ",\"standard\":{\"on\":" $ B(CD.RoomStandard.IsOn()) $ ",\"changes\":[";
	for ( i = 0; i < Changed.Length && CD.RoomStandard.Dedicated(); i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"key\":" $ JS(Changed[i].Key) $ ",\"now\":" $ JS(class'CD_RoomStandard'.static.Shown(Changed[i].Now))
			$ ",\"std\":" $ JS(class'CD_RoomStandard'.static.Shown(Changed[i].Kept)) $ "}";
	}
	q.response.SendText(S $ "]}", true);

	// settings that conflict or will not work (#47)
	S = ",\"checks\":[";
	if ( CD.ConfigCheck != None )
	{
		CD.ConfigCheck.Run();
		for ( i = 0; i < CD.ConfigCheck.Lines.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ "{\"error\":" $ B(CD.ConfigCheck.Lines[i].Level > 0) $ ",\"key\":" $ JS(CD.ConfigCheck.Lines[i].Key)
				$ ",\"args\":" $ JS(CD.ConfigCheck.Lines[i].Args)
				$ ",\"html\":" $ JS(class'CD_ConfigCheck'.static.Fill(App.T("Check" $ CD.ConfigCheck.Lines[i].Key), App.Esc(CD.ConfigCheck.Lines[i].Args))) $ "}";
		}
	}
	q.response.SendText(S $ "]", true);

	// features (CD_Features): on, and the value waiting for the end of the wave
	S = ",\"features\":[";
	if ( CD.Features != None )
	{
		for ( i = 0; i < CD.Features.List.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ "{\"f\":" $ JS(CD.Features.List[i].Name) $ ",\"kind\":" $ CD.Features.List[i].Kind
				$ ",\"name\":" $ JS(App.T("F.Name_" $ CD.Features.List[i].Name)) $ ",\"desc\":" $ JS(App.T("F.Desc_" $ CD.Features.List[i].Name))
				$ ",\"on\":" $ B(CD.Features.IsOn(CD.Features.List[i].Name));
			if ( CD.Features.StagedValue(CD.Features.List[i].Name, Staged) )
			{
				S $= ",\"staged\":" $ B(Staged == 1);
			}
			S $= "}";
		}
	}
	q.response.SendText(S $ "]", true);

	// the latest setting changes (#52)
	S = ",\"history\":[";
	if ( CD.SettingsHistory != None )
	{
		bFirst = true;
		for ( n = 1; n <= Min(20, CD.SettingsHistory.Entries.Length); n++ )
		{
			if ( CD.SettingsHistory.Get(n, When, Who, Setting, Before, After) )
			{
				S $= (bFirst ? "" : ",") $ "{\"n\":" $ n $ ",\"when\":" $ JS(When) $ ",\"who\":" $ JS(Who) $ ",\"setting\":" $ JS(Setting)
					$ ",\"before\":" $ JS(Before) $ ",\"after\":" $ JS(After) $ "}";
				bFirst = false;
			}
		}
	}
	q.response.SendText(S $ "]", true);

	// room profiles (#8)
	S = ",\"profiles\":[";
	if ( CD.ProfileVote != None )
	{
		for ( i = 0; i < CD.ProfileVote.Profiles.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ JS(CD.ProfileVote.Profiles[i].Name);
		}
	}
	q.response.SendText(S $ "]}", true);
}

/* "Name":{"cur":..,"next":..} of one setting, for the cards */
function string SettingValue(CD_Survival CD, string OptionName, bool bFirst)
{
	local int i;

	i = App.FindSetting(CD, OptionName);
	if ( i == INDEX_NONE )
	{
		return "";
	}
	// to look at, not to edit: a table as the value in effect (CD_DynamicSetting.ShownValue)
	return (bFirst ? "" : ",") $ JS(OptionName) $ ":{\"cur\":" $ JS(CD.ShownSetting(OptionName, App.CurrentValue(CD.AllSettings[i]), CD.IsWaveActive() || (CD.CDGRI != None && CD.CDGRI.bMatchIsOver))) $ ",\"next\":" $ JS(App.NextValue(CD.AllSettings[i])) $ "}";
}

/* ---------------------------------------------------------------------------
   settings: every setting, the settings code, the room profiles
   --------------------------------------------------------------------------- */

function SendSettings(WebAdminQuery q, CD_Survival CD)
{
	local StructChatCommand scc;
	local CD_Setting Setting;
	local array<string> Tokens;
	local string S, Hint, OptionName, Choices;
	local bool bList, bWrite;
	local int i, c;

	S = "{\"running\":true,\"wave\":" $ B(CD.IsInState('PlayingWave')) $ ",\"waves\":" $ Max(1, CD.WaveMax - 1);
	S $= ",\"code\":" $ JS(class'CD_SettingsCode'.static.Build(CD.AllSettings)) $ ",\"profiles\":[";
	if ( CD.ProfileVote != None )
	{
		for ( i = 0; i < CD.ProfileVote.Profiles.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ "{\"name\":" $ JS(CD.ProfileVote.Profiles[i].Name) $ ",\"desc\":" $ JS(CD.ProfileVote.Profiles[i].Description) $ "}";
		}
	}
	S $= "],\"profilesOn\":" $ B(CD.ProfileVote != None) $ ",\"settings\":[";
	q.response.SendText(S, true);

	for ( i = 0; i < CD.AllSettings.Length; i++ )
	{
		Setting = CD.AllSettings[i];
		OptionName = Setting.GetOptionName();
		bWrite = Setting.GetChatWriteCommand(scc) && scc.Names.Length > 0;
		Hint = (bWrite && scc.ParamHints.Length > 0) ? scc.ParamHints[0] : "";

		// a fixed list of words (true|false, boss names, modes) or suggestions
		ParseStringIntoArray(Hint, Tokens, "|", true);
		bList = Tokens.Length > 1;
		for ( c = 0; c < Tokens.Length && bList; c++ )
		{
			bList = class'xVoteWebApp'.static.IsWord(Tokens[c]);
		}
		Choices = "";
		for ( c = 0; c < Tokens.Length; c++ )
		{
			if ( bList || (InStr(Tokens[c], " ") == INDEX_NONE && InStr(Tokens[c], "<") == INDEX_NONE && InStr(Tokens[c], ";") == INDEX_NONE
				&& InStr(Tokens[c], "_") == INDEX_NONE && InStr(Tokens[c], "..") == INDEX_NONE) )
			{
				Choices $= (Choices != "" ? "," : "") $ JS(bList ? Locs(Tokens[c]) : Tokens[c]);
			}
		}

		S = (i > 0 ? "," : "") $ "{\"i\":" $ i $ ",\"opt\":" $ JS(OptionName) $ ",\"label\":" $ JS(App.SettingLabel(OptionName))
			$ ",\"help\":" $ JS(App.HelpText(OptionName)) $ ",\"hint\":" $ JS(Hint)
			$ ",\"cur\":" $ JS(App.CurrentValue(Setting)) $ ",\"next\":" $ JS(App.NextValue(Setting)) $ ",\"def\":" $ JS(App.DefaultValue(Setting))
			$ (CD.RoomStandard.Dedicated() ? ",\"std\":" $ JS(CD.RoomStandard.KeptSetting(i)) : "")
			$ ",\"w\":" $ B(bWrite) $ ",\"dyn\":" $ B(CD_DynamicSetting(Setting) != None) $ ",\"list\":" $ B(bList)
			$ ",\"choices\":[" $ Choices $ "]"
			// a check box for each perk, and what this match offers: a change waits for the next map
			$ (Setting == CD.AllowedPerksSetting ? ",\"perks\":\"" $ PerkIdList() $ "\",\"match\":" $ JS(CD.MatchPerks) : "") $ "}";
		q.response.SendText(S, true);
	}
	q.response.SendText("]}", true);
}

function string PerkIdList()
{
	local string S;

	JoinArray(class'CD_Survival'.default.PerkIds, S, ",");
	return S;
}

/* ---------------------------------------------------------------------------
   cycles: every cycle with its score and what this room measured
   --------------------------------------------------------------------------- */

function SendCycles(WebAdminQuery q, CD_Survival CD)
{
	local CD_SpawnCycleCatalog Catalog;
	local CD_CycleScorer.CycleScore Score;
	local CD_CycleStats.CycleStatRec R;
	local array<string> Defs;
	local string S, CycleName, Lens, Next;
	local int i, k, Budget, Scored, Total, Setting;

	Catalog = CD.SpawnCycleCatalog;
	if ( Catalog == None )
	{
		q.response.SendText("{\"running\":true,\"cycles\":[],\"scored\":0,\"total\":0}", true);
		return;
	}

	// a few more scores on each request (the engine stops a script that loops too long);
	// the page asks again until all are scored
	Total = Catalog.SpawnCyclePresetList.Length;
	Budget = class'xVoteWebApp'.const.CYCLE_SCORE_BUDGET;
	for ( i = 0; i < Total; i++ )
	{
		if ( Catalog.IsPresetScored(i) )
		{
			Scored++;
		}
		else if ( Budget > 0 )
		{
			Catalog.GetPresetScore(i, Score);
			Budget--;
			Scored++;
		}
	}
	Setting = App.FindSetting(CD, "SpawnCycle");
	Next = (Setting != INDEX_NONE) ? App.NextValue(CD.AllSettings[Setting]) : CD.SpawnCycle;

	S = "{\"running\":true,\"scored\":" $ Scored $ ",\"total\":" $ Total $ ",\"current\":" $ JS(CD.SpawnCycle) $ ",\"next\":" $ JS(Next);
	S $= ",\"lengthIndex\":" $ CD.GameLength $ ",\"length\":" $ JS(App.ListItem(App.T("LengthNames"), CD.GameLength)) $ ",\"cycles\":[";
	q.response.SendText(S, true);

	for ( i = 0; i < Total; i++ )
	{
		CycleName = Catalog.SpawnCyclePresetList[i].GetName();
		Lens = "";
		Catalog.SpawnCyclePresetList[i].GetShortSpawnCycleDefs(Defs);
		Lens $= (Defs.Length > 0) ? "S" : "";
		Catalog.SpawnCyclePresetList[i].GetNormalSpawnCycleDefs(Defs);
		Lens $= (Defs.Length > 0) ? "M" : "";
		Catalog.SpawnCyclePresetList[i].GetLongSpawnCycleDefs(Defs);
		Lens $= (Defs.Length > 0) ? "L" : "";

		S = (i > 0 ? "," : "") $ "{\"n\":" $ JS(CycleName) $ ",\"len\":" $ JS(Lens) $ ",\"author\":" $ JS(Catalog.SpawnCyclePresetList[i].GetAuthor())
			$ ",\"date\":" $ JS(Catalog.SpawnCyclePresetList[i].GetDate());
		if ( Catalog.IsPresetScored(i) && Catalog.GetPresetScore(i, Score) && Score.bValid )
		{
			S $= ",\"tier\":" $ JS(Score.Tier) $ ",\"score\":" $ JS(class'CD_CycleScorer'.static.FormatScore(Score.Score)) $ ",\"zeds\":" $ Score.TotalZeds
				$ ",\"large\":" $ JS(class'CD_CycleScorer'.static.FormatScore(Score.LargePct)) $ ",\"finalLarge\":" $ JS(class'CD_CycleScorer'.static.FormatScore(Score.FinalLargePct))
				$ ",\"peak\":" $ Score.PeakLarge;
		}
		k = (CD.CycleStats != None) ? CD.CycleStats.Find(CycleName, CD.GameLength) : INDEX_NONE;
		if ( k != INDEX_NONE )
		{
			R = CD.RecordStore.CycleTotals[k];
			S $= ",\"played\":" $ R.Matches;
			if ( R.Matches > 0 )
			{
				S $= ",\"win\":" $ Round(100.f * class'CD_CycleStats'.static.WinRate(R)) $ ",\"deaths\":" $ JS(class'CD_CycleScorer'.static.FormatScore(class'CD_CycleStats'.static.AvgDeaths(R)));
			}
			if ( R.RatingCount > 0 )
			{
				S $= ",\"rating\":" $ JS(class'CD_CycleScorer'.static.FormatScore(class'CD_CycleStats'.static.AvgRating(R))) $ ",\"ratings\":" $ R.RatingCount;
			}
		}
		q.response.SendText(S $ "}", true);
	}
	q.response.SendText("]}", true);
}

function UseCycle(WebAdminQuery q, CD_Survival CD)
{
	local string CycleName, Before;
	local int Setting;

	Setting = App.FindSetting(CD, "SpawnCycle");
	CycleName = q.request.GetVariable("cycle", "");
	if ( Setting == INDEX_NONE || CD.SpawnCycleCatalog == None || CD.SpawnCycleCatalog.FindPresetIndex(CycleName) == INDEX_NONE )
	{
		App.Note(App.T("ActionFailedMsg"), true);
		return;
	}
	Before = App.NextValue(CD.AllSettings[Setting]);
	CD.ChatCommander.RunAsWebAdmin("!cdsc " $ CycleName);
	App.ReportChange(CD.AllSettings[Setting], Before, CycleName);
}

/* ---------------------------------------------------------------------------
   welcome: the CD welcome screen (CD_Welcome), and what its preview needs
   --------------------------------------------------------------------------- */

function SendWelcome(WebAdminQuery q, CD_Survival CD)
{
	local array<string> P;
	local CD_CycleScorer.CycleScore Score;
	local string S, Motd;
	local int i, L, Index;

	S = "{\"running\":true,\"disable\":" $ B(class'CD_Welcome'.default.bDisableWelcome) $ ",\"hide\":" $ JS(class'CD_Welcome'.static.HiddenBlocks());
	S $= ",\"popup\":" $ JS(class'CD_Welcome'.default.KFPopup == "" ? "cd" : Locs(class'CD_Welcome'.default.KFPopup));
	S $= ",\"title\":" $ JS(class'CD_Welcome'.default.Title) $ ",\"text\":" $ JS(class'xVoteWebApp'.static.WelFromIni(class'CD_Welcome'.default.Text));
	S $= ",\"order\":" $ JS(class'CD_Welcome'.default.ImageOrder ~= "random" ? "random" : "next") $ ",\"images\":[";
	for ( i = 0; i < class'CD_Welcome'.default.ImageURLs.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(class'CD_Welcome'.default.ImageURLs[i]);
	}
	if ( class'CD_Welcome'.default.ImageURLs.Length == 0 && class'CD_Welcome'.default.ImageURL != "" )
	{
		S $= JS(class'CD_Welcome'.default.ImageURL);
	}
	S $= "],\"langs\":[";
	for ( i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++ )
	{
		S $= (i > 0 ? "," : "") $ "[" $ JS(class'xUI_Welcome'.default.LangCodes[i]) $ "," $ JS(class'CD_StatsWeb'.static.Decode(class'xUI_Welcome'.default.LangNames[i])) $ "]";
	}
	S $= "],\"local\":[";
	for ( i = 0; i < class'CD_Welcome'.default.LocalTexts.Length; i++ )
	{
		if ( class'CD_Welcome'.static.SplitEntry(class'CD_Welcome'.default.LocalTexts[i], P) )
		{
			S $= (Right(S, 1) == "[" ? "" : ",") $ "{\"lang\":" $ JS(P[0]) $ ",\"title\":" $ JS(P[1]) $ ",\"text\":" $ JS(class'xVoteWebApp'.static.WelFromIni(P[2])) $ "}";
		}
	}
	S $= "],\"sections\":[";
	for ( i = 0; i < class'CD_Welcome'.default.Sections.Length; i++ )
	{
		if ( class'CD_Welcome'.static.SplitEntry(class'CD_Welcome'.default.Sections[i], P) )
		{
			S $= (Right(S, 1) == "[" ? "" : ",") $ "{\"lang\":" $ JS(P[0] == "" ? "all" : P[0]) $ ",\"head\":" $ JS(P[1]) $ ",\"text\":" $ JS(class'xVoteWebApp'.static.WelFromIni(P[2])) $ "}";
		}
	}
	S $= "],\"links\":[";
	for ( i = 0; i < class'CD_Welcome'.default.Links.Length; i++ )
	{
		ParseStringIntoArray(class'CD_Welcome'.default.Links[i], P, "|", false);
		if ( P.Length >= 2 && P[1] != "" )
		{
			S $= (Right(S, 1) == "[" ? "" : ",") $ "{\"name\":" $ JS(P[0]) $ ",\"url\":" $ JS(P[1]) $ "}";
		}
	}
	if ( class'CD_Welcome'.default.Links.Length == 0 && class'CD_Welcome'.default.LinkURL != "" )
	{
		S $= "{\"name\":" $ JS(class'CD_Welcome'.default.LinkName) $ ",\"url\":" $ JS(class'CD_Welcome'.default.LinkURL) $ "}";
	}
	S $= "]";
	q.response.SendText(S, true);

	// the preview: this server's values, as the screen shows them
	Motd = CD.ServerMOTD;
	S = ",\"preview\":{\"server\":" $ JS(CD.WorldInfo.GRI != None ? CD.WorldInfo.GRI.ServerName : "") $ ",\"motd\":" $ JS(class'xVoteWebApp'.static.WelFromIni(Motd));
	S $= ",\"cycle\":" $ JS(CD.SpawnCycle);
	if ( CD.SpawnCycleCatalog != None )
	{
		Index = CD.SpawnCycleCatalog.FindPresetIndex(CD.SpawnCycle);
		if ( Index != INDEX_NONE && CD.SpawnCycleCatalog.GetPresetScore(Index, Score) && Score.bValid )
		{
			S $= ",\"tier\":" $ JS(Score.Tier) $ ",\"score\":" $ JS(class'CD_CycleScorer'.static.FormatScore(Score.Score));
		}
	}
	S $= ",\"values\":{" $ SettingValue(CD, "MaxMonsters", true) $ SettingValue(CD, "WaveSizeFakes", false) $ SettingValue(CD, "CohortSize", false)
		$ SettingValue(CD, "SpawnPoll", false) $ "}";
	S $= ",\"difficulty\":" $ Round(CD.GameDifficulty) $ ",\"length\":" $ CD.GameLength $ ",\"players\":" $ CD.NumPlayers $ ",\"maxPlayers\":" $ CD.MaxPlayers;
	// the difficulty guide, for the players here now
	S $= ",\"mm\":" $ ((CD.MatchFamily == "training" || CD.StageCount() > 0) ? 0 : CD.EffectiveMM()) $ ",\"back\":" $ B(CD.RoomStandard.IsOn()) $ ",\"mmPlayers\":" $ Max(1, CD.NumPlayers) $ ",\"mmFrom\":[";
	for ( i = 0; i < class'CD_MMGuide'.const.LEVELS; i++ )
	{
		S $= (i > 0 ? "," : "") $ class'CD_MMGuide'.static.From(i, CD.NumPlayers);
	}
	S $= "],\"guide\":" $ B(class'CD_GuideWeb'.static.GuideLocation(CD.WorldInfo) != "") $ "}";
	q.response.SendText(S, true);

	// the screen's own texts in each of its languages (the [xUI_Welcome] section, "U." in CD_WebText)
	S = ",\"ui\":{";
	for ( i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++ )
	{
		L = App.FindLang(WebLang(class'xUI_Welcome'.default.LangCodes[i]));
		S $= (i > 0 ? "," : "") $ JS(class'xUI_Welcome'.default.LangCodes[i]) $ ":" $ WelcomeTexts(L == INDEX_NONE ? App.BaseLang : L);
		q.response.SendText(S, true);
		S = "";
	}
	q.response.SendText("}}", true);
}

/* The CD_WebText language of a language of the welcome screen */
static function string WebLang(string Code)
{
	switch ( Code )
	{
		case "ja":    return "JPN";
		case "zh-CN": return "CHN";
		case "zh-TW": return "CHT";
		case "ko":    return "KOR";
		case "ru":    return "RUS";
		case "pt-BR": return "PTB";
		case "fr":    return "FRA";
		case "it":    return "ITA";
		case "de":    return "DEU";
		case "es":    return "ESN";
		case "pl":    return "POL";
	}
	return "INT";
}

/* {"Tagline":html,...}: the "U." texts of one language, English for a key it does not have */
function string WelcomeTexts(int L)
{
	local string S, Key;
	local int i, Base;

	Base = App.BaseLang;
	for ( i = 0; i < App.LangText[Base].Keys.Length; i++ )
	{
		Key = App.LangText[Base].Keys[i];
		if ( Left(Key, 2) == "U." )
		{
			S $= (S != "" ? "," : "") $ JS(Mid(Key, 2)) $ ":" $ JS(App.TextIn(L, Key));
		}
	}
	return "{" $ S $ "}";
}

/* One part of the welcome screen (a form of KF2 holds 4096 bytes): op = base, local, sections, section, links */
function SaveWelcome(WebAdminQuery q)
{
	local array<string> L;
	local string Op, Hide, A, Lang;
	local int i, k, n;

	Op = q.request.GetVariable("op", "");
	switch ( Op )
	{
		case "base":
			class'CD_Welcome'.default.bDisableWelcome = (Arg(q, "disable") == "1");
			if ( Arg(q, "ovw") != "1" )
				Hide = "overview";
			if ( Arg(q, "new") != "1" )
				Hide $= (Hide != "" ? "," : "") $ "newcomer";
			if ( Arg(q, "quick") != "1" )
				Hide $= (Hide != "" ? "," : "") $ "quick";
			if ( Arg(q, "diff") != "1" )
				Hide $= (Hide != "" ? "," : "") $ "difficulty";
			class'CD_Welcome'.default.HideBlocks = Hide;
			A = Locs(Arg(q, "popup", "cd"));
			class'CD_Welcome'.default.KFPopup = (A == "kf2" || A == "off") ? A : "cd";
			class'CD_Welcome'.default.Title = class'xVoteWebApp'.static.WelLine(Arg(q, "title"));
			class'CD_Welcome'.default.Text = class'xVoteWebApp'.static.WelToIni(Arg(q, "text"));
			ParseStringIntoArray(Repl(Arg(q, "img"), Chr(13), ""), L, Chr(10), true);
			class'CD_Welcome'.default.ImageURLs.Length = 0;
			class'CD_Welcome'.default.ImageURL = "";
			for ( i = 0; i < L.Length; i++ )
			{
				A = class'xVoteWebApp'.static.TrimText(class'xVoteWebApp'.static.WelLine(L[i]));
				if ( A ~= "none" && L.Length == 1 )
					class'CD_Welcome'.default.ImageURL = "none";
				else if ( A != "" )
					class'CD_Welcome'.default.ImageURLs.AddItem(A);
			}
			class'CD_Welcome'.default.ImageOrder = (Arg(q, "order") == "random") ? "random" : "next";
			break;

		case "local":
			// the title and message of one language; both empty removes it
			Lang = Arg(q, "lang");
			if ( !IsWelcomeLang(Lang) )
			{
				App.Note(App.T("ActionFailedMsg"), true);
				return;
			}
			for ( i = class'CD_Welcome'.default.LocalTexts.Length - 1; i >= 0; i-- )
			{
				if ( Left(class'CD_Welcome'.default.LocalTexts[i], Len(Lang) + 1) ~= (Lang $ "|") )
				{
					class'CD_Welcome'.default.LocalTexts.Remove(i, 1);
				}
			}
			A = class'xVoteWebApp'.static.WelLine(Arg(q, "title")) $ "|" $ class'xVoteWebApp'.static.WelToIni(Arg(q, "text"));
			if ( A != "|" )
			{
				class'CD_Welcome'.default.LocalTexts.AddItem(Lang $ "|" $ A);
			}
			break;

		case "sections":
			// how many sections there will be; then one "section" for each
			n = Clamp(int(Arg(q, "n", "0")), 0, class'CD_Welcome'.const.MAX_SECTIONS);
			class'CD_Welcome'.default.Sections.Length = n;
			break;

		case "section":
			k = int(Arg(q, "k", "-1"));
			if ( k < 0 || k >= class'CD_Welcome'.default.Sections.Length )
			{
				App.Note(App.T("ActionFailedMsg"), true);
				return;
			}
			Lang = Arg(q, "lang", "all");
			if ( !IsWelcomeLang(Lang) )
				Lang = "all";
			class'CD_Welcome'.default.Sections[k] = Lang $ "|" $ class'xVoteWebApp'.static.WelLine(Arg(q, "head")) $ "|" $ class'xVoteWebApp'.static.WelToIni(Arg(q, "text"));
			break;

		case "links":
			L.Length = 0;
			for ( i = 0; i < class'CD_Welcome'.const.MAX_LINKS; i++ )
			{
				A = class'xVoteWebApp'.static.TrimText(class'xVoteWebApp'.static.WelLine(Arg(q, "u" $ i)));
				if ( A != "" )
				{
					L.AddItem(class'xVoteWebApp'.static.WelLine(Arg(q, "n" $ i)) $ "|" $ A);
				}
			}
			class'CD_Welcome'.default.Links = L;
			// the single link of before is now the first row of Links
			class'CD_Welcome'.default.LinkName = "";
			class'CD_Welcome'.default.LinkURL = "";
			break;

		default:
			return;
	}
	class'CD_Welcome'.static.StaticSaveConfig();
}

static function bool IsWelcomeLang(string Code)
{
	local int i;

	for ( i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++ )
	{
		if ( class'xUI_Welcome'.default.LangCodes[i] == Code )
		{
			return true;
		}
	}
	return false;
}

/* ---------------------------------------------------------------------------
   families and templates (CD_Templates, #61 and #74)
   --------------------------------------------------------------------------- */

function SendTemplates(WebAdminQuery q, CD_Survival CD)
{
	local array<CD_Templates.TemplateDef> L;
	local array<CD_Templates.MixPair> P;
	local string S;
	local int i;

	S = "{\"running\":true,\"family\":" $ JS(class'CD_Templates'.static.NormFamily(CD.ServerFamily)) $ ",\"rawFamily\":" $ JS(CD.ServerFamily)
		$ ",\"def\":" $ JS(Locs(CD.DefaultTemplate)) $ ",\"now\":{\"family\":" $ JS(CD.MatchFamily) $ ",\"template\":" $ JS(CD.MatchTemplate) $ ",\"mix\":" $ JS(CD.MatchMix)
		$ ",\"unused\":" $ (CD.MatchNote != "" ? "true" : "false") $ "},\"sched\":" $ JS(class'CD_Schedule'.static.TemplateNow(CD.WorldInfo)) $ ",\"published\":[";
	for ( i = 0; i < CD.PublishedTemplates.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(Locs(CD.PublishedTemplates[i]));
	}
	S $= "],\"mixes\":[";
	for ( i = 0; i < CD.CustomMixes.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(class'CD_Templates'.static.CanonMix(CD.CustomMixes[i]));
	}
	S $= "],\"templates\":[";
	L = class'CD_Templates'.default.Defs;
	for ( i = 0; i < L.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"id\":" $ JS(L[i].Id) $ ",\"name\":" $ JS(class'CD_Templates'.static.DisplayName(L[i].Id)) $ ",\"family\":" $ JS(L[i].Family)
			$ ",\"rules\":" $ L[i].Ruleset $ ",\"ready\":" $ (L[i].bReady ? "true" : "false") $ ",\"ranked\":" $ (L[i].bRanked ? "true" : "false")
			$ ",\"hidden\":" $ (L[i].bHidden ? "true" : "false") $ "}";
	}
	S $= "],\"pairs\":[";
	P = class'CD_Templates'.default.MixPairs;
	for ( i = 0; i < P.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"mix\":" $ JS(class'CD_Templates'.static.CanonMix(P[i].A $ "+" $ P[i].B)) $ ",\"why\":" $ JS(P[i].Why) $ "}";
	}
	q.response.SendText(S $ "]}", true);
}

/* family, pub (a,b), def and mix (a+b,c+d): all of it, or nothing when a part is refused */
function SaveTemplates(WebAdminQuery q, CD_Survival CD)
{
	local array<string> Pub, Mixes;
	local string Why, WhyArg;

	ParseStringIntoArray(Arg(q, "pub"), Pub, ",", true);
	ParseStringIntoArray(Arg(q, "mix"), Mixes, ",", true);
	if ( !CD.SaveTemplates(Arg(q, "family"), Pub, Arg(q, "def"), Mixes, "WebAdmin", Why, WhyArg) )
	{
		App.Note(class'CD_ConfigCheck'.static.Fill(App.T("V.TplBad_" $ Why), class'xVoteWebApp'.static.Esc(WhyArg)), true);
	}
}

/* ---------------------------------------------------------------------------
   the weekly schedule (CD_Schedule, #76)
   --------------------------------------------------------------------------- */

function SendSchedule(WebAdminQuery q, CD_Survival CD)
{
	local array<CD_Templates.TemplateDef> L;
	local string S, Fam;
	local int i;

	S = "{\"running\":true,\"state\":" $ class'CD_Schedule'.static.JSON(CD) $ ",\"max\":" $ class'CD_Schedule'.const.MAX_RULES $ ",\"rules\":[";
	for ( i = 0; i < class'CD_Schedule'.default.Rules.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"rule\":" $ JS(class'CD_Schedule'.default.Rules[i]) $ ",\"bad\":" $ JS(class'CD_Schedule'.static.RuleProblem(CD, class'CD_Schedule'.default.Rules[i])) $ "}";
	}
	S $= "],\"profiles\":[";
	for ( i = 0; CD.ProfileVote != None && i < CD.ProfileVote.Profiles.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(CD.ProfileVote.Profiles[i].Name);
	}
	// the templates a rule can name: published, and none on a Classic server
	S $= "],\"templates\":[";
	Fam = class'CD_Templates'.static.NormFamily(CD.ServerFamily);
	if ( Fam != "" && Fam != "classic" )
	{
		L = class'CD_Templates'.default.Defs;
		for ( i = 0; i < L.Length; i++ )
		{
			if ( L[i].bReady && !L[i].bHidden && class'CD_Templates'.static.InFamily(L[i], Fam) && CD.IsTemplatePublished(L[i].Id) )
			{
				S $= (Right(S, 1) == "[" ? "" : ",") $ JS(L[i].Id);
			}
		}
	}
	q.response.SendText(S $ "]}", true);
}

/* on, n and r0, r1...: all of it, or nothing when a rule is wrong */
function SaveSchedule(WebAdminQuery q, CD_Survival CD)
{
	local array<string> L;
	local string Why;
	local int i, n;

	n = Clamp(int(Arg(q, "n", "0")), 0, class'CD_Schedule'.const.MAX_RULES);
	for ( i = 0; i < n; i++ )
	{
		L.AddItem(Arg(q, "r" $ i));
	}
	if ( !class'CD_Schedule'.static.SetRules(CD, L, "WebAdmin", i, Why) )
	{
		App.Note(class'CD_ConfigCheck'.static.Fill(App.T("V.SchBad"), i $ "|" $ App.T("V.SchWhy_" $ Why)), true);
		return;
	}
	class'CD_Schedule'.static.SetEnabled(CD, Arg(q, "on") == "1", "WebAdmin");
}

/* ---------------------------------------------------------------------------
   Helpers
   --------------------------------------------------------------------------- */

/* A value the page sent: ~XXXX is the character with that code (hex) */
function string Arg(WebAdminQuery q, string Field, optional string Def)
{
	return Dec(q.request.GetVariable(Field, Def));
}

static function string Dec(string S)
{
	local string R;
	local int p;

	while ( S != "" )
	{
		p = InStr(S, "~");
		if ( p == INDEX_NONE )
		{
			return R $ S;
		}
		R $= Left(S, p) $ Chr(class'xVoteWebApp'.static.HexValue(Mid(S, p + 1, 4)));
		S = Mid(S, p + 5);
	}
	return R;
}

/* Text as a JSON string, ASCII only: other characters, quotes and backslashes as \uXXXX */
static function string JS(coerce string S)
{
	local string R, C;
	local int i, n, A;

	n = Len(S);
	for ( i = 0; i < n; i++ )
	{
		C = Mid(S, i, 1);
		A = Asc(C);
		if ( A >= 32 && A < 127 && A != 34 && A != 92 )
		{
			R $= C;
		}
		else
		{
			R $= "\\u" $ Hex4(A);
		}
	}
	return "\"" $ R $ "\"";
}

static function string Hex4(int V)
{
	local string H;
	local int k;

	for ( k = 0; k < 4; k++ )
	{
		H = Mid("0123456789abcdef", V % 16, 1) $ H;
		V = V / 16;
	}
	return H;
}

static function string B(bool b)
{
	return b ? "true" : "false";
}

/* The page's files (ASCII, %uXXXX in the parts), one part after another */
static function bool SendFile(WebResponse R, string File, bool bCache)
{
	local int i;
	local bool bFound;

	for ( i = 0; i < class'CD_AdminWebFiles'.default.PartFile.Length; i++ )
	{
		if ( class'CD_AdminWebFiles'.default.PartFile[i] != File )
		{
			if ( bFound )
			{
				break;
			}
			continue;
		}
		if ( !bFound )
		{
			R.SendStandardHeaders(class'CD_StatsWeb'.static.ContentType(File), bCache);
			bFound = true;
		}
		R.SendText(class'CD_StatsWeb'.static.Decode(class'CD_AdminWebFiles'.default.PartText[i]), true);
	}
	return bFound;
}

defaultproperties
{
	// what page/webadmin/app.js names in o() and ox()
	V1Texts.Add("AddModeText")
	V1Texts.Add("ChatAutoMute")
	V1Texts.Add("ChatBack")
	V1Texts.Add("ChatBannedTag")
	V1Texts.Add("ChatBtnBan")
	V1Texts.Add("ChatBtnContext")
	V1Texts.Add("ChatBtnKick")
	V1Texts.Add("ChatBtnMute")
	V1Texts.Add("ChatBtnUnban")
	V1Texts.Add("ChatBtnUnmute")
	V1Texts.Add("ChatClear")
	V1Texts.Add("ChatColFlagged")
	V1Texts.Add("ChatColLastSeen")
	V1Texts.Add("ChatColLines")
	V1Texts.Add("ChatColMessage")
	V1Texts.Add("ChatConfirmBan")
	V1Texts.Add("ChatConfirmKick")
	V1Texts.Add("ChatContextOf")
	V1Texts.Add("ChatDisabled")
	V1Texts.Add("ChatEvAutomute")
	V1Texts.Add("ChatEvBan")
	V1Texts.Add("ChatEvKick")
	V1Texts.Add("ChatEvMute")
	V1Texts.Add("ChatEvUnban")
	V1Texts.Add("ChatEvUnmute")
	V1Texts.Add("ChatFindPlaceholder")
	V1Texts.Add("ChatHiddenTip")
	V1Texts.Add("ChatJoined")
	V1Texts.Add("ChatLeft")
	V1Texts.Add("ChatMutedTag")
	V1Texts.Add("ChatNoLines")
	V1Texts.Add("ChatReportOf")
	V1Texts.Add("ChatReportTag")
	V1Texts.Add("ChatReportedTag")
	V1Texts.Add("ChatRulesHead")
	V1Texts.Add("ChatRulesHelp")
	V1Texts.Add("ChatShowAll")
	V1Texts.Add("ChatShowChat")
	V1Texts.Add("ChatShowFlagged")
	V1Texts.Add("ChatShowReports")
	V1Texts.Add("ChatWordsHead")
	V1Texts.Add("ChatWordsHelp")
	V1Texts.Add("ColClass")
	V1Texts.Add("ColCycle")
	V1Texts.Add("ColDeaths")
	V1Texts.Add("ColDifficulty")
	V1Texts.Add("ColDosh")
	V1Texts.Add("ColKills")
	V1Texts.Add("ColMutators")
	V1Texts.Add("ColName")
	V1Texts.Add("ColOptions")
	V1Texts.Add("ColOther")
	V1Texts.Add("ColPerk")
	V1Texts.Add("ColPing")
	V1Texts.Add("ColRank")
	V1Texts.Add("ColScore")
	V1Texts.Add("ColServerName")
	V1Texts.Add("ColShort")
	V1Texts.Add("ColTier")
	V1Texts.Add("ColWaveTime")
	V1Texts.Add("DefaultSettingsText")
	V1Texts.Add("DeleteConfirm")
	V1Texts.Add("DeleteText")
	V1Texts.Add("DifficultyNames")
	V1Texts.Add("DiscordHeading")
	V1Texts.Add("DiscordHelp")
	V1Texts.Add("DiscordOffButton")
	V1Texts.Add("DiscordRankedOnlyText")
	V1Texts.Add("DiscordTestText")
	V1Texts.Add("DiscordUrlLabel")
	V1Texts.Add("EditModeHeading")
	V1Texts.Add("EditText")
	V1Texts.Add("ExportCsvText")
	V1Texts.Add("FastHeading")
	V1Texts.Add("FilterRecordsPlaceholder")
	V1Texts.Add("GameClassHelp")
	V1Texts.Add("GameNameHelp")
	V1Texts.Add("HardHeading")
	V1Texts.Add("LeaderboardIntro")
	V1Texts.Add("LengthNames")
	V1Texts.Add("MapWinPctHelp")
	V1Texts.Add("MapWinPctLabel")
	V1Texts.Add("MenuMapVoteDesc")
	V1Texts.Add("MidGamePctLabel")
	V1Texts.Add("ModesHeading")
	V1Texts.Add("ModesHelp")
	V1Texts.Add("MutatorsHelp")
	V1Texts.Add("NewModeHeading")
	V1Texts.Add("NoRankedText")
	V1Texts.Add("NotFoundHelp")
	V1Texts.Add("NotFoundText")
	V1Texts.Add("OptionsHelp")
	V1Texts.Add("PublicStatsLabel")
	V1Texts.Add("PublicStatsOff")
	V1Texts.Add("PublicStatsOn")
	V1Texts.Add("ServerNameHelp")
	V1Texts.Add("SettingsGroupLabel")
	V1Texts.Add("ShortNameHelp")
	V1Texts.Add("SwitchDelayHelp")
	V1Texts.Add("TrClearKey")
	V1Texts.Add("TrEmailLabel")
	V1Texts.Add("TrEnable")
	V1Texts.Add("TrHead")
	V1Texts.Add("TrHelp")
	V1Texts.Add("TrKeyLabel")
	V1Texts.Add("TrKeySet")
	V1Texts.Add("TrNoKeyText")
	V1Texts.Add("TrOffText")
	V1Texts.Add("TrOnText")
	V1Texts.Add("TrProvider")
	V1Texts.Add("TrRegionLabel")
	V1Texts.Add("VoteSettingsHeading")
	V1Texts.Add("VoteTimeHelp")
}
