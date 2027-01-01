//=============================================================================
// CD_AdminV2Pages: the API of the WebAdmin v2 screens that came from v1
//=============================================================================
// The matches and cleared runs, the ranking, the players, the chat, the map
// vote, and the translation and notices. CD_AdminV2 calls Handle for these
// names; everything said there about texts, ASCII and writes holds here too.
//
// Long lists go out a page at a time: the engine stops a script that loops too
// long, and the game stands still while it answers. No key, token or webhook is
// ever sent back: only whether there is one.
//
// Mutes, kicks and bans run through xVoteWebApp.PlayerAction, so they are in the
// chat log like those of the v1 page.
//=============================================================================
class CD_AdminV2Pages extends Object
	dependson(CD_Leaderboard);

var CD_AdminV2 V2;
var xVoteWebApp App;
var array<string> Lines;   // a word list on its way in, in parts (SaveLines)

const MATCH_ROWS = 50;
const CLEAR_ROWS = 100;
const RANK_ROWS = 50;

/* False: not one of these screens */
function bool Handle(WebAdminQuery q, CD_Survival CD, string ApiName, bool bPost)
{
	switch ( ApiName )
	{
		case "records":
			if ( bPost ) SaveRecords(q, CD); else SendRecords(q, CD);
			break;
		case "ranking":
			if ( bPost ) return false;
			SendRanking(q, CD);
			break;
		case "players":
			if ( bPost ) SavePlayers(q, CD); else SendPlayers(q, CD);
			break;
		case "chat":
			if ( bPost ) SaveChat(q, CD); else SendChat(q, CD);
			break;
		case "mapvote":
			if ( bPost ) SaveMapVote(q); else SendMapVote(q);
			break;
		case "services":
			if ( bPost ) SaveServices(q, CD); else SendServices(q, CD);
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

static function string JS(coerce string S)
{
	return class'CD_AdminV2'.static.JS(S);
}

static function string B(bool bOn)
{
	return bOn ? "true" : "false";
}

function string Who(WebAdminQuery q)
{
	return (q.user != None) ? q.user.getUsername() : "WebAdmin";
}

function CD_ChatLog LogOf(CD_Survival CD)
{
	return (CD.ChatLog != None) ? CD.ChatLog : new class'CD_ChatLog';
}

/* ---------------------------------------------------------------------------
   Matches and cleared runs
   --------------------------------------------------------------------------- */

/* ?view=matches or clears, ?from=<rows already there>. A row is the text of the record itself
   (CD_MatchLog, CD_Survival.CDRecord), its fields split by "|": the page takes it apart. */
function SendRecords(WebAdminQuery q, CD_Survival CD)
{
	local array<int> Rows;
	local string S;
	local int i, From, Total, Setting;
	local bool bClears;

	if ( CD.MatchLog == None || CD.RecordStore == None )
	{
		q.response.SendText("{\"running\":true,\"total\":0,\"from\":0,\"rows\":[],\"marks\":[]}", true);
		return;
	}
	bClears = q.request.GetVariable("view", "") == "clears";
	From = Max(0, int(q.request.GetVariable("from", "0")));
	Total = bClears ? CD.RecordStore.Clears.Length : CD.MatchLog.Count();

	S = "{\"running\":true,\"total\":" $ Total $ ",\"from\":" $ From $ ",\"marks\":[";
	for ( i = 0; i < CD.RecordStore.Kinds.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"kind\":" $ JS(CD.RecordStore.Kinds[i]) $ ",\"from\":" $ JS(CD.RecordStore.CountsFrom(CD.RecordStore.Kinds[i]))
			$ ",\"by\":" $ JS(CD.RecordStore.ResetBy(CD.RecordStore.Kinds[i])) $ "}";
	}
	S $= "]";
	Setting = App.FindSetting(CD, "MatchEndResults");
	if ( Setting != INDEX_NONE )
	{
		S $= ",\"matchEnd\":{\"i\":" $ Setting $ ",\"v\":" $ JS(Locs(App.NextValue(CD.AllSettings[Setting]))) $ "}";
	}
	q.response.SendText(S $ ",\"rows\":[", true);

	if ( bClears )
	{
		for ( i = From; i < Min(Total, From + CLEAR_ROWS); i++ )
		{
			q.response.SendText((i > From ? "," : "") $ JS(CD.RecordStore.ClearText(Total - 1 - i)), true);
		}
	}
	else
	{
		CD.MatchLog.Page(From, MATCH_ROWS, "", Rows);
		for ( i = 0; i < Rows.Length; i++ )
		{
			q.response.SendText((i > 0 ? "," : "") $ MatchRow(CD.MatchLog, Rows[i]), true);
		}
	}
	q.response.SendText("]}", true);
}

/* A match as a JSON array of its fields, decoded; the constants of CD_MatchLog are the indices */
function string MatchRow(CD_MatchLog Log, int Row)
{
	local array<string> F;
	local string S;
	local int i;

	Log.Fields(Row, F);
	for ( i = 0; i < F.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ JS(class'CD_RecordStore'.static.Dec(F[i]));
	}
	return "[" $ S $ "]";
}

/* Count one kind again from now, or take that back: nothing is deleted */
function SaveRecords(WebAdminQuery q, CD_Survival CD)
{
	local string Kind;

	Kind = q.request.GetVariable("kind", "");
	if ( CD.RecordStore == None || !class'CD_RecordStore'.static.IsKind(Kind) )
	{
		return;
	}
	switch ( q.request.GetVariable("op", "") )
	{
		case "again":
			CD.RecordStore.StartAgain(Kind, Who(q));
			App.Note(App.T("R.Kind_" $ Kind) $ ": " $ App.T("V.RecAgainMsg"));
			break;
		case "back":
			if ( CD.RecordStore.TakeBack(Kind) )
			{
				App.Note(App.T("R.Kind_" $ Kind) $ ": " $ App.T("R.UndoneText"));
			}
			else
			{
				App.Note(App.T("R.NoResetText"), true);
			}
			break;
	}
}

/* ---------------------------------------------------------------------------
   Ranking
   --------------------------------------------------------------------------- */

/* The cleared runs that count, ?from=<rows already there>. The page sorts and groups them:
   "key" is what makes two runs comparable (CD_Leaderboard.SameSettings). */
function SendRanking(WebAdminQuery q, CD_Survival CD)
{
	local CD_Leaderboard LB;
	local array<CD_Leaderboard.LBEntry> All;
	local string S;
	local int i, From;

	LB = CD.Leaderboard;
	if ( LB == None )
	{
		q.response.SendText("{\"running\":true,\"off\":true,\"total\":0,\"from\":0,\"rows\":[]}", true);
		return;
	}
	LB.GetEntries(All);
	From = Max(0, int(q.request.GetVariable("from", "0")));
	S = "{\"running\":true,\"ready\":" $ B(CD.RecordStore != None && LB.CacheRead >= CD.RecordStore.Clears.Length) $ ",\"total\":" $ All.Length $ ",\"from\":" $ From;
	S $= ",\"now\":{\"cycle\":" $ JS(CD.RecordCycle()) $ ",\"mm\":" $ LB.CurrentMM() $ ",\"wsf\":" $ LB.CurrentWSF() $ ",\"diff\":" $ int(CD.GameDifficulty)
		$ ",\"len\":" $ CD.GameLength $ ",\"cs\":" $ CD.CohortSizeInt $ ",\"key\":" $ JS(LB.CurrentKey()) $ ",\"board\":" $ JS(LB.CurrentBoard()) $ "},\"rows\":[";
	q.response.SendText(S, true);
	for ( i = From; i < Min(All.Length, From + RANK_ROWS); i++ )
	{
		q.response.SendText((i > From ? "," : "") $ RankRow(All[i]), true);
	}
	q.response.SendText("]}", true);
}

function string RankRow(const out CD_Leaderboard.LBEntry E)
{
	local bool bNew;

	bNew = E.Rule >= class'CD_Leaderboard'.const.RANK_RULE;
	return "{\"rec\":" $ E.Rec $ ",\"when\":" $ JS(E.When) $ ",\"map\":" $ JS(E.Map) $ ",\"cycle\":" $ JS(E.Cycle) $ ",\"mm\":" $ E.MM $ ",\"wsf\":" $ E.WSF
		$ ",\"diff\":" $ E.Diff $ ",\"len\":" $ E.Len $ ",\"cs\":" $ E.CS $ ",\"players\":" $ E.Players $ ",\"deaths\":" $ E.Deaths
		$ ",\"time\":" $ E.WaveTime $ ",\"clock\":" $ JS(class'CD_Leaderboard'.static.FormatTime(E.WaveTime))
		$ ",\"score\":" $ E.Score $ ",\"scoreText\":" $ JS(E.Score >= 0.f ? class'CD_CycleScorer'.static.FormatScore(E.Score) : "") $ ",\"tier\":" $ JS(E.Tier)
		$ ",\"team\":" $ JS(E.Team) $ ",\"off\":" $ JS(E.Off) $ ",\"hpf\":" $ E.HPF $ ",\"mmby\":" $ JS(E.MMBy) $ ",\"board\":" $ JS(E.Board)
		$ ",\"weekly\":" $ E.Weekly $ ",\"retries\":" $ E.Retries $ ",\"rule2\":" $ B(bNew) $ ",\"ranked\":" $ B(class'CD_Leaderboard'.static.IsRanked(E))
		$ ",\"key\":" $ JS(bNew ? class'CD_Leaderboard'.static.EntryKey(E) : "") $ "}";
}

/* ---------------------------------------------------------------------------
   Players
   --------------------------------------------------------------------------- */

function SendPlayers(WebAdminQuery q, CD_Survival CD)
{
	local PlayerController PC;
	local PlayerReplicationInfo PRI;
	local KFPlayerReplicationInfo KFPRI;
	local CD_ChatLog Log;
	local string S, ID;
	local bool bFirst;

	Log = LogOf(CD);
	S = "{\"running\":true,\"state\":" $ JS(string(CD.GetStateName())) $ ",\"max\":" $ CD.MaxPlayers $ ",\"players\":[";
	bFirst = true;
	foreach CD.WorldInfo.AllControllers(class'PlayerController', PC)
	{
		PRI = PC.PlayerReplicationInfo;
		KFPRI = KFPlayerReplicationInfo(PRI);
		if ( KFPRI == None || PRI.bBot || MessagingSpectator(PC) != None )
		{
			continue;
		}
		ID = class'CD_ChatLog'.static.IdOf(PRI);
		S $= (bFirst ? "" : ",") $ "{\"id\":" $ JS(ID) $ ",\"name\":" $ JS(PRI.PlayerName) $ ",\"spec\":" $ B(PRI.bOnlySpectator);
		if ( KFPRI.CurrentPerkClass != None && !PRI.bOnlySpectator )
		{
			S $= ",\"perk\":" $ JS(KFPRI.CurrentPerkClass.default.PerkName) $ ",\"level\":" $ KFPRI.GetActivePerkLevel();
		}
		S $= ",\"alive\":" $ B(KFPRI.PlayerHealth > 0) $ ",\"hp\":" $ KFPRI.PlayerHealthPercent $ ",\"kills\":" $ PRI.Kills $ ",\"deaths\":" $ PRI.Deaths
			$ ",\"dosh\":" $ int(PRI.Score) $ ",\"ping\":" $ (PRI.Ping * 4) $ ",\"ip\":" $ JS(ShortIP(PC.GetPlayerNetworkAddress()))
			$ ",\"mins\":" $ (Max(0, CD.GameReplicationInfo.ElapsedTime - PRI.StartTime) / 60) $ ",\"muted\":" $ B(Log.IsMuted(ID)) $ "}";
		bFirst = false;
	}
	q.response.SendText(S $ "]", true);

	S = ",\"held\":[],\"queue\":[]";
	if ( CD.RejoinRestorer != None )
	{
		S = ",\"held\":[" $ CD.RejoinRestorer.HeldJSON() $ "],\"queue\":[" $ CD.RejoinRestorer.QueueJSON() $ "]";
	}
	S $= ",\"muted\":[" $ (V2.GetServer().Has(q, "mute") ? App.JsIdList(Log.MutedIDs) : "")
		$ "],\"banned\":[" $ (V2.GetServer().Has(q, "unban") ? App.JsIdList(App.BannedIDList()) : "") $ "]}";
	q.response.SendText(S, true);
}

/* "203.0.113.24:7777" -> "203.0.113.x": enough to tell two players apart */
static function string ShortIP(string Address)
{
	local array<string> P;

	if ( InStr(Address, ":") != INDEX_NONE )
	{
		Address = Left(Address, InStr(Address, ":"));
	}
	ParseStringIntoArray(Address, P, ".", false);
	return P.Length == 4 ? (P[0] $ "." $ P[1] $ "." $ P[2] $ ".x") : "";
}

function SavePlayers(WebAdminQuery q, CD_Survival CD)
{
	local string Op;

	Op = q.request.GetVariable("op", "");
	if ( Op == "release" )
	{
		if ( CD.RejoinRestorer != None )
		{
			App.Note(class'xVoteWebApp'.static.Fmt(App.T("V.PlReleased"), "%1", CD.RejoinRestorer.ClearHolds()));
		}
		return;
	}
	if ( Op == "sessionban" || Op == "banip" || Op == "mutevoice" || Op == "unmutevoice" )
	{
		V2.GetServer().KF2PlayerAction(Op, V2.Arg(q, "id"), V2.Arg(q, "name"), Who(q), LogOf(CD));
		return;
	}
	App.PlayerAction(LogOf(CD), Op, V2.Arg(q, "id"), V2.Arg(q, "name"), Who(q), V2.Arg(q, "why"));
}

/* ---------------------------------------------------------------------------
   Chat
   --------------------------------------------------------------------------- */

/* All the lines the log has, or with ?ep=<Epoch>&n=<Added> only what came since:
   [time, kind, id, name, map, text], oldest first (the kinds: CD_ChatLog) */
function SendChat(WebAdminQuery q, CD_Survival CD)
{
	local CD_ChatLog Log;
	local array<string> L, F;
	local string S;
	local int i, n, From, Since;
	local bool bAll;

	Log = LogOf(CD);
	Log.GetLines(L);
	Since = Log.Added - int(q.request.GetVariable("n", "0"));
	bAll = q.request.GetVariable("ep", "") != Log.Epoch() || Since < 0 || Since > L.Length;
	From = bAll ? 0 : (L.Length - Since);

	S = "{\"running\":true,\"ep\":" $ JS(Log.Epoch()) $ ",\"n\":" $ Log.Added $ ",\"all\":" $ B(bAll) $ ",\"off\":" $ B(Log.bDisabled) $ ",\"limit\":" $ Log.Limit();
	S $= ",\"online\":[" $ App.JsIdList(App.OnlineIDs()) $ "],\"muted\":[" $ App.JsIdList(Log.MutedIDs) $ "],\"banned\":[" $ App.JsIdList(App.BannedIDList()) $ "]";
	if ( bAll )
	{
		S $= ",\"automute\":" $ Log.AutoMuteFlags $ ",\"words\":[";
		for ( i = 0; i < Log.FlagWords.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ JS(Log.FlagWords[i]);
		}
		S $= "],\"rules\":[";
		for ( i = 0; i < Log.Rules.Length; i++ )
		{
			S $= (i > 0 ? "," : "") $ JS(class'CD_ChatLog'.static.Dec(Log.Rules[i]));
		}
		S $= "]";
	}
	q.response.SendText(S $ ",\"lines\":[", true);

	S = "";
	for ( i = From; i < L.Length; i++ )
	{
		ParseStringIntoArray(L[i], F, "|", false);
		if ( F.Length < 7 || F[0] != "v1" )
		{
			continue;
		}
		S $= (n > 0 ? "," : "") $ "[\"" $ class'CD_ChatLog'.static.FieldToJs(F[1]) $ "\",\"" $ F[2] $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[3])
			$ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[4]) $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[5]) $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[6]) $ "\"]";
		n++;
		if ( n % 50 == 0 )
		{
			q.response.SendText(S, true);
			S = "";
		}
	}
	q.response.SendText(S $ "]}", true);
}

/* A list comes in parts, a form being at most 4096 bytes: "first" empties it, "last" saves it */
function SaveChat(WebAdminQuery q, CD_Survival CD)
{
	local array<string> F;
	local string S;
	local int i;

	if ( q.request.GetVariable("op", "") == "say" )
	{
		V2.GetServer().Say(q, V2.Arg(q, "text"), LogOf(CD));
		return;
	}
	if ( q.request.GetVariable("first", "") == "1" )
	{
		Lines.Length = 0;
	}
	ParseStringIntoArray(Repl(V2.Arg(q, "lines"), Chr(13), ""), F, Chr(10), true);
	for ( i = 0; i < F.Length; i++ )
	{
		S = class'xVoteWebApp'.static.TrimText(F[i]);
		if ( S != "" )
		{
			Lines.AddItem(S);
		}
	}
	if ( q.request.GetVariable("last", "") != "1" )
	{
		return;
	}
	switch ( q.request.GetVariable("op", "") )
	{
		case "words":
			LogOf(CD).AutoMuteFlags = Clamp(int(q.request.GetVariable("automute", "0")), 0, 99);
			LogOf(CD).SetFlagWords(Lines);
			App.Note(App.T("ChatWordsSaved"));
			break;
		case "rules":
			LogOf(CD).SetRules(Lines);
			App.Note(App.T("ChatRulesSaved"));
			break;
	}
	Lines.Length = 0;
}

/* ---------------------------------------------------------------------------
   Map vote
   --------------------------------------------------------------------------- */

/* The ini's list of game modes, also those left out of the vote for their template (xVotingHandler.FilterGameModes) */
function SendMapVote(WebAdminQuery q)
{
	local xVotingHandler H;
	local string S;
	local int i;

	H = App.xVH;
	if ( H == None )
	{
		q.response.SendText("{\"running\":true,\"off\":true}", true);
		return;
	}
	S = "{\"running\":true,\"time\":" $ H.VoteTime $ ",\"mid\":" $ H.MidGameVotePct $ ",\"win\":" $ H.MapWinPct $ ",\"delay\":" $ H.MapChangeDelay $ ",\"modes\":[";
	for ( i = 0; i < H.AllGameModes.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "{\"name\":" $ JS(H.AllGameModes[i].GameName) $ ",\"short\":" $ JS(H.AllGameModes[i].GameShortName)
			$ ",\"cls\":[" $ ClassList(H.AllGameModes[i].GameClass) $ "],\"mut\":[" $ ClassList(H.AllGameModes[i].Mutators) $ "],\"clsText\":" $ JS(H.AllGameModes[i].GameClass)
			$ ",\"mutText\":" $ JS(H.AllGameModes[i].Mutators) $ ",\"opts\":" $ JS(H.AllGameModes[i].Options) $ ",\"server\":" $ JS(H.AllGameModes[i].ServerName)
			$ ",\"shown\":" $ B(H.FullGameIndex.Find(i) != INDEX_NONE) $ "}";
	}
	q.response.SendText(S $ "]}", true);
}

/* "Package.Class,..." with whether this server can load each: a mode with one it cannot does not start */
function string ClassList(string List)
{
	local array<string> Items;
	local string S;
	local int i;

	ParseStringIntoArray(List, Items, ",", true);
	for ( i = 0; i < Items.Length; i++ )
	{
		S $= (i > 0 ? "," : "") $ "[" $ JS(Items[i]) $ "," $ B(App.ClassExists(Items[i])) $ "]";
	}
	return S;
}

function SaveMapVote(WebAdminQuery q)
{
	local xVotingHandler H;
	local string ModeName, ModeClass;
	local int Line;

	H = App.xVH;
	if ( H == None )
	{
		return;
	}
	Line = int(q.request.GetVariable("line", "-1"));
	switch ( q.request.GetVariable("op", "") )
	{
		case "vote":
			H.VoteTime = Clamp(int(q.request.GetVariable("time", string(H.VoteTime))), 5, 600);
			H.MidGameVotePct = FClamp(float(q.request.GetVariable("mid", string(H.MidGameVotePct))), 0.01, 1.0);
			H.MapWinPct = FClamp(float(q.request.GetVariable("win", string(H.MapWinPct))), 0.01, 1.0);
			H.MapChangeDelay = FClamp(float(q.request.GetVariable("delay", string(H.MapChangeDelay))), 1.0, 60.0);
			H.SaveFullConfig();
			App.Note(App.T("SavedMsg"));
			break;
		case "mode":
			ModeName = V2.Arg(q, "name");
			ModeClass = V2.Arg(q, "cls");
			if ( ModeName == "" || ModeClass == "" )
			{
				App.Note(App.T("GameClassHelp"), true);
				return;
			}
			H.SetMode(Line, ModeName, V2.Arg(q, "short"), ModeClass, V2.Arg(q, "mut"), V2.Arg(q, "opts"), V2.Arg(q, "server"));
			App.Note(App.T("SavedMsg"));
			break;
		case "delete":
			if ( H.RemoveMode(Line) )
			{
				App.Note(App.T("DeletedMsg"));
			}
			break;
	}
}

/* ---------------------------------------------------------------------------
   Translation and notices
   --------------------------------------------------------------------------- */

function SendServices(WebAdminQuery q, CD_Survival CD)
{
	local CD_ChatTranslator TR;
	local CD_Leaderboard LB;
	local string S;

	S = "{\"running\":true";
	TR = CD.ChatTranslator;
	if ( TR != None && V2.GetServer().Has(q, "translate") )
	{
		S $= ",\"tr\":{\"on\":" $ B(TR.bEnabled) $ ",\"active\":" $ B(TR.IsActive()) $ ",\"provider\":" $ JS(TR.IsGoogle() ? "google" : (TR.IsAzure() ? "azure" : "mymemory"))
			$ ",\"service\":" $ JS(TR.ServiceName()) $ ",\"key\":" $ B(TR.APIKey != "") $ ",\"region\":" $ JS(TR.Region) $ ",\"email\":" $ JS(TR.ContactEmail) $ "}";
	}
	LB = CD.Leaderboard;
	if ( LB != None && V2.GetServer().Has(q, "discord") )
	{
		S $= ",\"discord\":{\"on\":" $ B(LB.DiscordWebhookURL != "") $ ",\"url\":" $ JS(class'xVoteWebApp'.static.MaskURL(LB.DiscordWebhookURL))
			$ ",\"ranked\":" $ B(LB.bDiscordRankedOnly) $ "}";
	}
	if ( V2.GetServer().Has(q, "sharing") )
	{
		S $= ",\"publicStats\":" $ B(class'CD_StatsWeb'.default.bPublicStats) $ ",\"statsPath\":" $ JS(class'CD_StatsWeb'.const.PUBLIC_PATH)
			$ ",\"token\":" $ B(class'CD_StatsWeb'.default.StatusToken != "");
	}
	q.response.SendText(S $ "}", true);
}

function SaveServices(WebAdminQuery q, CD_Survival CD)
{
	local string Op, Token;

	Op = q.request.GetVariable("op", "");
	switch ( Op )
	{
		case "translate":
			if ( CD.ChatTranslator != None )
			{
				App.SaveTranslator(q, CD.ChatTranslator);
			}
			break;
		case "clearkey":
			if ( CD.ChatTranslator != None )
			{
				App.ClearTranslatorKey(CD.ChatTranslator);
			}
			break;
		case "discord":
		case "discordoff":
		case "discordtest":
			if ( CD.Leaderboard != None )
			{
				App.SaveDiscord(q, CD.Leaderboard, Op);
			}
			break;
		case "stats":
			App.RunStatusAction(q, CD, q.request.GetVariable("on", "") == "1" ? "publicstats" : "privatestats");
			break;
		case "token":
			// made by the page (the browser's own random numbers); empty turns the status API off
			Token = q.request.GetVariable("token", "");
			if ( Token != "" && Len(Token) < 16 )
			{
				return;
			}
			class'CD_StatsWeb'.static.SetToken(Token);
			App.Note(App.T(Token != "" ? "V.SvTokenSaved" : "V.SvTokenOff"));
			break;
	}
}

defaultproperties
{
}
