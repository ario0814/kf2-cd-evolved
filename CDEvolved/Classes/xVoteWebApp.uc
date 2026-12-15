// CD Evolved pages in the KF2 WebAdmin.
//
//   /current/xCDInfo      CD status: match, cycle, every setting, players, vote
//   /settings/xCDSettings CD settings: edit every setting, settings code (#6)
//   /current/xStatsBoard  CD records: cleared runs
//   /settings/xMapVoter   CD map vote: vote settings and the game modes offered
//
// Setting changes go through the chat commands (CD_ChatCommander.RunAsWebAdmin),
// so they are checked, staged, applied, saved and announced to the players the
// same way as when someone types them in chat.  Strings are in the [xVoteWebApp]
// section of the localization file.

Class xVoteWebApp extends Object implements(IQueryHandler)
	dependson(CD_CycleScorer);

var WebAdmin webadmin;
var string MapVoterURL;
var string StatsBoardURL;
var string CDInfoURL;
var string CDSettingsURL;
var xVotingHandler xVH;

var localized string MenuInfo, MenuInfoDesc, MenuSettings, MenuSettingsDesc;
var localized string MenuRecords, MenuRecordsDesc, MenuMapVote, MenuMapVoteDesc;
var localized string NotRunningText, RefreshText, AutoRefreshText, EditText;
var localized string MatchHeading, MapLabel, StateLabel, WaveLabel, ZedsLeftLabel;
var localized string DifficultyLabel, LengthLabel, CycleLabel, VoteLabel;
var localized string StateLobby, StateWave, StateTrader, StateEnded, BossText;
var localized string DifficultyNames, LengthNames;
var localized string VoteRetryText, VoteProfileText, VoteCountText, NoVoteText;
var localized string SettingsHeading, ColSetting, ColCurrent, ColNext, ColNew, ColHelp, AcceptsText;
var localized string PlayersHeading, ColName, ColPerk, ColLevel, ColPing, ColStatus, ColID;
var localized string StatusAlive, StatusDead, StatusSpectator, NoPlayersText;
var localized string SettingsIntro, ApplyText, UndoText;
var localized string AppliedNowMsg, AppliedNextMsg, RejectedMsg, SpaceMsg, NothingChangedMsg;
var localized string CodeHeading, CodeHelp, CodeCurrentLabel, CodeLoadLabel, LoadText;
var localized string CodeLoadedMsg, CodeSkippedMsg, CodeEmptyMsg;
var localized string RecordsIntro, ColTime, ColMap, ColCycle, ColOther, ColTeam;
var localized string NoRecordsText, DefaultSettingsText;
var localized string VoteSettingsHeading, VoteTimeLabel, VoteTimeHelp, MidGamePctLabel, MidGamePctHelp;
var localized string MapWinPctLabel, MapWinPctHelp, SwitchDelayLabel, SwitchDelayHelp, SaveText, SavedMsg;
var localized string ModesHeading, ModesHelp, ColShort, ColClass, ColMutators, ColOptions, ColServerName;
var localized string DeleteText, AddModeText, CancelText, DeleteConfirm, DeletedMsg;
var localized string EditModeHeading, NewModeHeading;
var localized string GameNameHelp, ShortNameHelp, GameClassHelp, MutatorsHelp, OptionsHelp, ServerNameHelp;

function cleanup()
{
	webadmin = None;
	xVH = None;
}

function init(WebAdmin webapp)
{
	webadmin = webapp;
}

function registerMenuItems(WebAdminMenu menu)
{
	menu.addMenu(CDInfoURL, MenuInfo, self, MenuInfoDesc, -98);
	menu.addMenu(StatsBoardURL, MenuRecords, self, MenuRecordsDesc, -97);
	menu.addMenu(CDSettingsURL, MenuSettings, self, MenuSettingsDesc, -89);
	menu.addMenu(MapVoterURL, MenuMapVote, self, MenuMapVoteDesc, -88);
}

function bool handleQuery(WebAdminQuery q)
{
	switch (q.request.URI)
	{
		case CDInfoURL:
			handleCDInfo(q);
			return true;
		case CDSettingsURL:
			handleCDSettings(q);
			return true;
		case StatsBoardURL:
			handleStatsBoard(q);
			return true;
		case MapVoterURL:
			handleMapVotes(q);
			return true;
	}
	return false;
}

/* ==============================================================================================================================
 *	Page frame and helpers
 * ============================================================================================================================== */

final function IncludeFile(WebAdminQuery q, string file)
{
	local string S;

	if (webadmin.HTMLSubDirectory != "")
	{
		S = webadmin.Path $ "/" $ webadmin.HTMLSubDirectory $ "/" $ file;
		if (q.response.FileExists(S))
		{
			q.response.IncludeUHTM(S);
			return;
		}
	}
	q.response.IncludeUHTM(webadmin.Path $ "/" $ file);
}

// Opens the page the way the WebAdmin's own pages do: header, then the content
// div.  Close it with SendFooter, which also closes the content div before the
// navigation and the footer.
final function SendHeader(WebAdminQuery q, string Title, string Description)
{
	local IQueryHandler handler;

	q.response.Subst("page.title", Title);
	q.response.Subst("page.description", Description);
	foreach webadmin.handlers(handler)
	{
		handler.decoratePage(q);
	}
	q.response.Subst("messages", webadmin.renderMessages(q));
	if (q.session.getString("privilege.log") != "")
	{
		q.response.Subst("privilege.log", webadmin.renderPrivilegeLog(q));
	}
	IncludeFile(q, "header.inc");
	q.response.SendText("<div id=\"content\">");
	q.response.SendText(StyleBlock());
	q.response.SendText("<div class=\"cde\">");
}

final function SendFooter(WebAdminQuery q)
{
	q.response.SendText("</div></div>");
	IncludeFile(q, "navigation.inc");
	IncludeFile(q, "footer.inc");
	q.response.ClearSubst();
}

// One accent colour (the amber of the in-game UI) on the WebAdmin's dark page.
final function string StyleBlock()
{
	local string S;

	S = "<style type=\"text/css\">";
	S $= ".cde{max-width:1180px;color:#ddd;font-size:13px;line-height:1.45}";
	S $= ".cde h3.cde-h{margin:22px 0 8px;padding:0 0 0 9px;border-left:3px solid #e3a33a;color:#eee;font-size:15px;font-weight:600;text-transform:none;background:none}";
	S $= ".cde h3.cde-h:first-child{margin-top:4px}";
	S $= ".cde .cde-tools{float:right;font-size:12px;font-weight:400;color:#aaa}";
	S $= ".cde .cde-tools a{color:#e3a33a;margin-left:12px}";
	S $= ".cde p.cde-p{margin:0 0 10px;color:#aaa}";
	S $= ".cde .cde-cards{display:flex;flex-wrap:wrap;gap:10px}";
	S $= ".cde .cde-card{flex:1 1 150px;background:rgba(0,0,0,.4);border:1px solid #333;padding:8px 12px;min-width:140px}";
	S $= ".cde .cde-card .k{display:block;color:#999;font-size:11px;letter-spacing:.04em}";
	S $= ".cde .cde-card .v{display:block;color:#f2f2f2;font-size:16px;margin-top:2px;word-break:break-word}";
	S $= ".cde table.cde-t{width:100%;border-collapse:collapse;background:rgba(0,0,0,.4);border:1px solid #333}";
	S $= ".cde table.cde-t th{background:#1d1d1d;color:#e3a33a;text-align:left;font-weight:600;padding:6px 8px;border-bottom:1px solid #444;white-space:nowrap}";
	S $= ".cde table.cde-t td{padding:5px 8px;border-bottom:1px solid #262626;vertical-align:top;word-break:break-word}";
	S $= ".cde table.cde-t tr:hover td{background:rgba(227,163,58,.06)}";
	S $= ".cde td.num,.cde th.num{text-align:right;white-space:nowrap}";
	S $= ".cde td.mono{font-family:Consolas,monospace;white-space:nowrap}";
	S $= ".cde td.key{white-space:nowrap;color:#eee}";
	S $= ".cde table.modes td{word-break:break-all}";
	S $= ".cde table.modes .chip{white-space:normal}";
	S $= ".cde td.acts{white-space:nowrap;width:1%}";
	S $= ".cde td.acts .chip,.cde td.acts button{display:block;margin:0 0 4px;text-align:center;width:100%}";
	S $= ".cde .staged{color:#e3a33a}";
	S $= ".cde .muted{color:#777}";
	S $= ".cde .help{color:#9a9a9a;font-size:12px}";
	S $= ".cde .chip{display:inline-block;background:#262626;border:1px solid #3a3a3a;padding:0 6px;margin:1px 3px 1px 0;font-size:12px;white-space:nowrap}";
	S $= ".cde .tier{display:inline-block;min-width:20px;text-align:center;font-weight:700;background:#e3a33a;color:#111;margin-right:6px}";
	S $= ".cde input.cde-in,.cde textarea.cde-in{background:#111;color:#eee;border:1px solid #555;padding:3px 6px;font-size:13px;box-sizing:border-box}";
	S $= ".cde input.cde-in{width:150px}";
	S $= ".cde input.cde-in.wide{width:100%}";
	S $= ".cde textarea.cde-in{width:100%;font-family:Consolas,monospace;resize:vertical}";
	S $= ".cde .changed{border-color:#e3a33a!important;background:#1e1709!important}";
	S $= ".cde button.cde-btn{background:#e3a33a;color:#111;border:0;padding:6px 16px;font-weight:600;cursor:pointer;margin:8px 8px 0 0;font-size:13px}";
	S $= ".cde button.cde-btn.sec{background:#333;color:#ddd}";
	S $= ".cde button.cde-btn.small{padding:2px 10px;margin:0 4px 0 0;font-size:12px}";
	S $= ".cde dl.cde-form{display:grid;grid-template-columns:220px 1fr;gap:8px 16px;margin:0;background:rgba(0,0,0,.4);border:1px solid #333;padding:12px}";
	S $= ".cde dl.cde-form dt{color:#ccc;padding-top:4px;margin:0}";
	S $= ".cde dl.cde-form dd{margin:0}";
	S $= ".cde label.cde-check{color:#aaa;font-size:12px;margin-left:12px}";
	S $= "</style>";
	return S;
}

// HTML text and attribute values.
static final function string Esc(coerce string S)
{
	S = Repl(S, "&", "&amp;");
	S = Repl(S, "<", "&lt;");
	S = Repl(S, ">", "&gt;");
	S = Repl(S, "\"", "&quot;");
	return S;
}

final function CD_Survival GetCD()
{
	if (xVH == None)
	{
		return None;
	}
	return CD_Survival(xVH.WorldInfo.Game);
}

final function SendNotRunning(WebAdminQuery q, string Title)
{
	SendHeader(q, Title, "");
	q.response.SendText("<p class=\"cde-p\">" $ Esc(NotRunningText) $ "</p>");
	SendFooter(q);
}

// Item Index of a comma separated localized list ("Short,Medium,Long").
final function string ListItem(string List, int Index)
{
	local array<string> Items;

	ParseStringIntoArray(List, Items, ",", false);
	if (Index >= 0 && Index < Items.Length)
	{
		return Items[Index];
	}
	return string(Index);
}

final function string Card(string Key, string Value)
{
	return "<div class=\"cde-card\"><span class=\"k\">" $ Esc(Key) $ "</span><span class=\"v\">" $ Value $ "</span></div>";
}

/* ==============================================================================================================================
 *	CD status
 * ============================================================================================================================== */

function handleCDInfo(WebAdminQuery q)
{
	local CD_Survival CD;
	local string S;

	CD = GetCD();
	if (CD == None)
	{
		SendNotRunning(q, MenuInfo);
		return;
	}

	SendHeader(q, MenuInfo, MenuInfoDesc);

	S = "<h3 class=\"cde-h\">" $ Esc(MatchHeading);
	S $= "<span class=\"cde-tools\"><label class=\"cde-check\"><input type=\"checkbox\" id=\"cdeAuto\"/> " $ Esc(AutoRefreshText) $ "</label>";
	S $= "<a href=\"" $ webadmin.Path $ CDInfoURL $ "\">" $ Esc(RefreshText) $ "</a></span></h3>";
	q.response.SendText(S);
	q.response.SendText(MatchCards(CD));

	S = "<h3 class=\"cde-h\">" $ Esc(SettingsHeading);
	S $= "<span class=\"cde-tools\"><a href=\"" $ webadmin.Path $ CDSettingsURL $ "\">" $ Esc(EditText) $ "</a></span></h3>";
	q.response.SendText(S);
	q.response.SendText(SettingsSummary(CD));

	q.response.SendText("<h3 class=\"cde-h\">" $ Esc(PlayersHeading) $ " (" $ CD.NumPlayers $ " / " $ CD.MaxPlayers $ ")</h3>");
	q.response.SendText(PlayerTable(CD));

	S = "<script type=\"text/javascript\">(function(){var c=document.getElementById('cdeAuto');if(!c)return;";
	S $= "try{c.checked=localStorage.getItem('cdeAuto')=='1';}catch(e){}";
	S $= "function t(){if(c.checked)setTimeout(function(){if(c.checked)location.reload();},10000);}";
	S $= "c.onchange=function(){try{localStorage.setItem('cdeAuto',c.checked?'1':'0');}catch(e){}t();};t();})();</script>";
	q.response.SendText(S);

	SendFooter(q);
}

final function string MatchCards(CD_Survival CD)
{
	local KFGameReplicationInfo GRI;
	local string S, StateText, WaveText;
	local name StateName;

	GRI = CD.MyKFGRI;
	StateName = CD.GetStateName();
	switch (StateName)
	{
		case 'PendingMatch': StateText = StateLobby; break;
		case 'PlayingWave':  StateText = StateWave; break;
		case 'TraderOpen':   StateText = StateTrader; break;
		case 'MatchEnded':   StateText = StateEnded; break;
		default:             StateText = string(StateName); break;
	}

	if (GRI == None)
	{
		WaveText = "-";
	}
	else if (GRI.WaveNum >= GRI.WaveMax)
	{
		WaveText = BossText;
	}
	else
	{
		WaveText = GRI.WaveNum $ " / " $ (GRI.WaveMax - 1);
	}

	S = "<div class=\"cde-cards\">";
	S $= Card(MapLabel, Esc(CD.WorldInfo.GetMapName(true)));
	S $= Card(StateLabel, Esc(StateText));
	S $= Card(WaveLabel, Esc(WaveText));
	if (StateName == 'PlayingWave' && GRI != None)
	{
		S $= Card(ZedsLeftLabel, string(GRI.AIRemaining));
	}
	S $= Card(DifficultyLabel, Esc(ListItem(DifficultyNames, Round(CD.GameDifficulty))) $ " / " $ Esc(ListItem(LengthNames, CD.GameLength)));
	S $= Card(CycleLabel, CycleText(CD));
	S $= Card(VoteLabel, VoteText(CD));
	S $= "</div>";
	return S;
}

// The cycle with its Tier and score (Long / Hell on Earth, as in the Tier list).
final function string CycleText(CD_Survival CD)
{
	local CD_CycleScorer.CycleScore Score;
	local int Index;
	local string S;

	S = Esc(CD.SpawnCycle);
	if (CD.SpawnCycleCatalog == None)
	{
		return S;
	}
	Index = CD.SpawnCycleCatalog.FindPresetIndex(CD.SpawnCycle);
	if (Index != INDEX_NONE && CD.SpawnCycleCatalog.GetPresetScore(Index, Score) && Score.bValid)
	{
		S = "<span class=\"tier\">" $ Esc(Score.Tier) $ "</span>" $ S
			$ " <span class=\"muted\">" $ class'CD_CycleScorer'.static.FormatScore(Score.Score) $ "</span>";
	}
	return S;
}

final function string VoteText(CD_Survival CD)
{
	local CD_GameReplicationInfo CDGRI;
	local string S;

	CDGRI = CD_GameReplicationInfo(CD.GameReplicationInfo);
	if (CDGRI == None || CDGRI.VoteInfo.Kind == 0)
	{
		return "<span class=\"muted\">" $ Esc(NoVoteText) $ "</span>";
	}
	S = (CDGRI.VoteInfo.Kind == 1) ? VoteRetryText : VoteProfileText;
	S = Repl(S, "%s", CDGRI.VoteInfo.Subject);
	S $= " " $ Repl(Repl(Repl(VoteCountText, "%y", CDGRI.VoteInfo.Yes), "%n", CDGRI.VoteInfo.Needed), "%t", CDGRI.VoteInfo.SecondsLeft);
	return Esc(S);
}

final function string SettingsSummary(CD_Survival CD)
{
	local string S, Cur, Next;
	local int i;

	S = "<table class=\"cde-t\"><thead><tr><th>" $ Esc(ColSetting) $ "</th><th>" $ Esc(ColCurrent) $ "</th><th>" $ Esc(ColNext) $ "</th></tr></thead><tbody>";
	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		Cur = class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetCurrentIndicator());
		Next = class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetStagedIndicator());
		S $= "<tr><td class=\"key\">" $ Esc(CD.AllSettings[i].GetOptionName()) $ "</td><td>" $ Esc(Cur) $ "</td><td>";
		S $= (Next != Cur) ? "<span class=\"staged\">" $ Esc(Next) $ "</span>" : "<span class=\"muted\">-</span>";
		S $= "</td></tr>";
	}
	S $= "</tbody></table>";
	return S;
}

final function string PlayerTable(CD_Survival CD)
{
	local PlayerReplicationInfo PRI;
	local KFPlayerReplicationInfo KFPRI;
	local string S, Perk, Level, Status;
	local int Rows;

	S = "<table class=\"cde-t\"><thead><tr><th>" $ Esc(ColName) $ "</th><th>" $ Esc(ColPerk) $ "</th><th class=\"num\">" $ Esc(ColLevel);
	S $= "</th><th>" $ Esc(ColStatus) $ "</th><th class=\"num\">" $ Esc(ColPing) $ "</th><th>" $ Esc(ColID) $ "</th></tr></thead><tbody>";

	foreach CD.GameReplicationInfo.PRIArray(PRI)
	{
		KFPRI = KFPlayerReplicationInfo(PRI);
		// Skip bots and the WebAdmin's own chat proxies (MessagingSpectator).
		if (KFPRI == None || PRI.bBot || MessagingSpectator(PRI.Owner) != None)
		{
			continue;
		}

		Perk = "-";
		Level = "-";
		if (KFPRI.CurrentPerkClass != None && !PRI.bOnlySpectator)
		{
			Perk = KFPRI.CurrentPerkClass.default.PerkName;
			Level = string(KFPRI.GetActivePerkLevel());
		}

		if (PRI.bOnlySpectator)
		{
			Status = StatusSpectator;
		}
		else if (CD.IsInState('PlayingWave'))
		{
			Status = (KFPRI.PlayerHealth > 0) ? StatusAlive $ " " $ KFPRI.PlayerHealthPercent $ "%" : StatusDead;
		}
		else
		{
			Status = "-";
		}

		S $= "<tr><td>" $ Esc(PRI.PlayerName) $ "</td><td>" $ Esc(Perk) $ "</td><td class=\"num\">" $ Level $ "</td><td>" $ Esc(Status);
		S $= "</td><td class=\"num\">" $ (PRI.Ping * 4) $ "</td><td class=\"mono\">" $ Esc(class'CD_Survival'.static.ConvertID(KFPRI.UniqueId)) $ "</td></tr>";
		Rows++;
	}
	if (Rows == 0)
	{
		S $= "<tr><td colspan=\"6\" class=\"muted\">" $ Esc(NoPlayersText) $ "</td></tr>";
	}
	S $= "</tbody></table>";
	return S;
}

/* ==============================================================================================================================
 *	CD settings
 * ============================================================================================================================== */

function handleCDSettings(WebAdminQuery q)
{
	local CD_Survival CD;
	local string Action;

	CD = GetCD();
	if (CD == None)
	{
		SendNotRunning(q, MenuSettings);
		return;
	}

	Action = q.request.getVariable("action");
	if (Action == "apply")
	{
		ApplySettings(q, CD);
	}
	else if (Action == "loadcode")
	{
		LoadCode(q, CD);
	}

	SendHeader(q, MenuSettings, MenuSettingsDesc);
	q.response.SendText("<p class=\"cde-p\">" $ Esc(SettingsIntro) $ "</p>");
	q.response.SendText(SettingsForm(CD));
	q.response.SendText(CodeForms(CD));
	SendFooter(q);
}

final function string SettingsForm(CD_Survival CD)
{
	local StructChatCommand scc;
	local string S, Cur, Next, Hint, Help, Choices;
	local array<string> Tokens;
	local int i, c;

	S = "<form method=\"post\" action=\"" $ webadmin.Path $ CDSettingsURL $ "\">";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ Esc(ColSetting) $ "</th><th>" $ Esc(ColCurrent) $ "</th><th>" $ Esc(ColNext);
	S $= "</th><th>" $ Esc(ColNew) $ "</th><th>" $ Esc(ColHelp) $ "</th></tr></thead><tbody>";

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		if (!CD.AllSettings[i].GetChatWriteCommand(scc))
		{
			continue;
		}
		Cur = class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetCurrentIndicator());
		Next = class'CD_SettingsCode'.static.NormalizeValue(CD.AllSettings[i].GetStagedIndicator());
		Hint = (scc.ParamHints.Length > 0) ? scc.ParamHints[0] : "";
		Help = Localize("CD_SettingHelp", CD.AllSettings[i].GetOptionName(), "CDEvolved");
		if (InStr(Help, "?INT?") != INDEX_NONE || InStr(Help, "?JPN?") != INDEX_NONE)
		{
			Help = "";
		}

		// Values the chat help lists one by one (true|false, boss names) become
		// suggestions for the input.
		Choices = "";
		ParseStringIntoArray(Hint, Tokens, "|", true);
		for (c = 0; c < Tokens.Length; c++)
		{
			if (InStr(Tokens[c], " ") == INDEX_NONE && InStr(Tokens[c], "<") == INDEX_NONE && InStr(Tokens[c], ";") == INDEX_NONE)
			{
				Choices $= "<option value=\"" $ Esc(Tokens[c]) $ "\"/>";
			}
		}

		S $= "<tr><td class=\"key\">" $ Esc(CD.AllSettings[i].GetOptionName()) $ "</td><td>" $ Esc(Cur) $ "</td><td>";
		S $= (Next != Cur) ? "<span class=\"staged\">" $ Esc(Next) $ "</span>" : "<span class=\"muted\">-</span>";
		S $= "</td><td><input class=\"cde-in\" type=\"text\" name=\"v" $ i $ "\" value=\"" $ Esc(Next) $ "\"";
		if (Choices != "")
		{
			S $= " list=\"cdel" $ i $ "\"";
		}
		S $= "/><input type=\"hidden\" name=\"o" $ i $ "\" value=\"" $ Esc(Next) $ "\"/>";
		if (Choices != "")
		{
			S $= "<datalist id=\"cdel" $ i $ "\">" $ Choices $ "</datalist>";
		}
		S $= "</td><td class=\"help\">" $ Esc(Help);
		if (Hint != "")
		{
			S $= "<br/><span class=\"muted\">" $ Esc(AcceptsText) $ " " $ Esc(Hint) $ "</span>";
		}
		S $= "</td></tr>";
	}
	S $= "</tbody></table>";
	S $= "<button class=\"cde-btn\" type=\"submit\" name=\"action\" value=\"apply\">" $ Esc(ApplyText) $ "</button>";
	S $= "<button class=\"cde-btn sec\" type=\"reset\">" $ Esc(UndoText) $ "</button>";
	S $= "</form>";

	// Mark the inputs that differ from what the page showed.
	S $= "<script type=\"text/javascript\">(function(){var l=document.querySelectorAll('.cde input.cde-in');";
	S $= "function m(e){if(e.value!=e.defaultValue)e.classList.add('changed');else e.classList.remove('changed');}";
	S $= "for(var i=0;i<l.length;i++){(function(e){e.addEventListener('input',function(){m(e);});})(l[i]);}";
	S $= "var f=document.querySelector('.cde form');if(f)f.addEventListener('reset',function(){setTimeout(function(){for(var i=0;i<l.length;i++)m(l[i]);},0);});})();</script>";
	return S;
}

// Runs the write command of every setting whose input was edited.  Only the
// inputs that differ from the value the page showed are sent, so a change
// someone else made meanwhile is not overwritten by an untouched input.
final function ApplySettings(WebAdminQuery q, CD_Survival CD)
{
	local StructChatCommand scc;
	local string Shown, Wanted, SettingName;
	local int i, Changed;

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		if (!CD.AllSettings[i].GetChatWriteCommand(scc) || scc.Names.Length == 0)
		{
			continue;
		}
		Shown = q.request.getVariable("o" $ i, "");
		Wanted = q.request.getVariable("v" $ i, Shown);
		Wanted = class'CD_SettingsCode'.static.NormalizeValue(Locs(Wanted));
		if (Wanted == "" || Wanted == class'CD_SettingsCode'.static.NormalizeValue(Locs(Shown)))
		{
			continue;
		}

		SettingName = CD.AllSettings[i].GetOptionName();
		if (InStr(Wanted, " ") != INDEX_NONE)
		{
			webadmin.addMessage(q, Repl(SpaceMsg, "%s", SettingName), MT_Warning);
			continue;
		}

		CD.ChatCommander.RunAsWebAdmin(scc.Names[0] @ Wanted);
		Changed++;
		ReportSetting(q, CD.AllSettings[i], Wanted);
	}

	if (Changed == 0)
	{
		webadmin.addMessage(q, NothingChangedMsg);
	}
}

// Says whether a change took effect now, waits for the next wave, or was refused.
final function ReportSetting(WebAdminQuery q, CD_Setting Setting, string Wanted)
{
	local string Cur, Next, Msg;

	Cur = Locs(class'CD_SettingsCode'.static.NormalizeValue(Setting.GetCurrentIndicator()));
	Next = Locs(class'CD_SettingsCode'.static.NormalizeValue(Setting.GetStagedIndicator()));
	Wanted = Locs(Wanted);

	if (Cur == Wanted)
	{
		Msg = AppliedNowMsg;
	}
	else if (Next == Wanted)
	{
		Msg = AppliedNextMsg;
	}
	else
	{
		webadmin.addMessage(q, Repl(Repl(RejectedMsg, "%s", Setting.GetOptionName()), "%v", Wanted), MT_Warning);
		return;
	}
	webadmin.addMessage(q, Repl(Repl(Msg, "%s", Setting.GetOptionName()), "%v", Wanted));
}

final function string CodeForms(CD_Survival CD)
{
	local string S;

	S = "<h3 class=\"cde-h\">" $ Esc(CodeHeading) $ "</h3>";
	S $= "<p class=\"cde-p\">" $ Esc(CodeHelp) $ "</p>";
	S $= "<dl class=\"cde-form\"><dt>" $ Esc(CodeCurrentLabel) $ "</dt><dd>";
	S $= "<textarea class=\"cde-in\" rows=\"2\" readonly=\"readonly\" onclick=\"this.select()\">";
	S $= Esc(class'CD_SettingsCode'.static.Build(CD.AllSettings)) $ "</textarea></dd>";
	S $= "<dt>" $ Esc(CodeLoadLabel) $ "</dt><dd><form method=\"post\" action=\"" $ webadmin.Path $ CDSettingsURL $ "\">";
	S $= "<input class=\"cde-in wide\" type=\"text\" name=\"code\" value=\"\" placeholder=\"cde1/...\"/>";
	S $= "<button class=\"cde-btn\" type=\"submit\" name=\"action\" value=\"loadcode\">" $ Esc(LoadText) $ "</button></form></dd></dl>";
	return S;
}

final function LoadCode(WebAdminQuery q, CD_Survival CD)
{
	local string Code, Msg;
	local int Loaded, Bad;

	Code = q.request.getVariable("code", "");
	if (Code == "")
	{
		return;
	}
	Loaded = CD.ChatCommander.LoadSettingsCodeAsWebAdmin(Code, Bad);
	if (Loaded == 0)
	{
		webadmin.addMessage(q, CodeEmptyMsg, MT_Warning);
		return;
	}
	Msg = Repl(CodeLoadedMsg, "%n", Loaded);
	if (Bad > 0)
	{
		Msg $= Repl(CodeSkippedMsg, "%b", Bad);
	}
	webadmin.addMessage(q, Msg);
}

/* ==============================================================================================================================
 *	CD records
 * ============================================================================================================================== */

// Records are "time|map|cycle|MM|?Key=Value?...?|ID : Perk[ : Name]|...",
// written by CD_Survival.CDRecord when a team clears the last wave.
function handleStatsBoard(WebAdminQuery q)
{
	local CD_Survival CD;
	local array<string> Records, Fields;
	local string S;
	local int i, j, Keep;

	// The live recorder has this map's records; the class defaults only what
	// was in the ini when the server started.
	CD = GetCD();
	if (CD != None && CD.Recorder != None)
	{
		Records = CD.Recorder.CDRecords;
		Keep = CD.Recorder.MaxStrage;
	}
	else
	{
		Records = class'CD_Recorder'.default.CDRecords;
		Keep = class'CD_Recorder'.default.MaxStrage;
	}

	SendHeader(q, MenuRecords, MenuRecordsDesc);
	q.response.SendText("<p class=\"cde-p\">" $ Esc(Repl(RecordsIntro, "%n", Keep)) $ "</p>");

	S = "<table class=\"cde-t\"><thead><tr><th>" $ Esc(ColTime) $ "</th><th>" $ Esc(ColMap) $ "</th><th>" $ Esc(ColCycle);
	S $= "</th><th class=\"num\">MM</th><th>" $ Esc(ColOther) $ "</th><th>" $ Esc(ColTeam) $ "</th></tr></thead><tbody>";
	q.response.SendText(S);

	// Newest first.
	for (i = Records.Length - 1; i >= 0; i--)
	{
		ParseStringIntoArray(Records[i], Fields, "|", true);
		if (Fields.Length < 4)
		{
			continue;
		}
		S = "<tr><td class=\"mono\">" $ Esc(Fields[0]) $ "</td><td class=\"key\">" $ Esc(Fields[1]) $ "</td><td class=\"key\">" $ Esc(Fields[2]);
		S $= "</td><td class=\"num\">" $ Esc(Fields[3]) $ "</td><td>" $ ((Fields.Length > 4) ? SettingChips(Fields[4]) : "") $ "</td><td>";
		for (j = 5; j < Fields.Length; j++)
		{
			S $= TeamMember(Fields[j]);
		}
		S $= "</td></tr>";
		q.response.SendText(S);
	}
	if (Records.Length == 0)
	{
		q.response.SendText("<tr><td colspan=\"6\" class=\"muted\">" $ Esc(NoRecordsText) $ "</td></tr>");
	}
	q.response.SendText("</tbody></table>");
	SendFooter(q);
}

final function string SettingChips(string Settings)
{
	local array<string> Items;
	local string S;
	local int i;

	ParseStringIntoArray(Settings, Items, "?", true);
	for (i = 0; i < Items.Length; i++)
	{
		S $= "<span class=\"chip\">" $ Esc(Items[i]) $ "</span>";
	}
	return (S == "") ? "<span class=\"muted\">" $ Esc(DefaultSettingsText) $ "</span>" : S;
}

// "ID : Perk" or "ID : Perk : Name" -> "Name (Perk)", the ID in the tooltip.
final function string TeamMember(string Entry)
{
	local string ID, Perk, PlayerName;
	local int p;

	p = InStr(Entry, " : ");
	if (p == INDEX_NONE)
	{
		return "<span class=\"chip\">" $ Esc(Entry) $ "</span>";
	}
	ID = Left(Entry, p);
	Perk = Mid(Entry, p + 3);
	p = InStr(Perk, " : ");
	if (p != INDEX_NONE)
	{
		PlayerName = Mid(Perk, p + 3);
		Perk = Left(Perk, p);
	}
	return "<span class=\"chip\" title=\"" $ Esc(ID) $ "\">" $ Esc((PlayerName != "") ? PlayerName : ID) $ " <span class=\"staged\">" $ Esc(Perk) $ "</span></span>";
}

/* ==============================================================================================================================
 *	CD map vote
 * ============================================================================================================================== */

function handleMapVotes(WebAdminQuery q)
{
	local string Action, Mode;
	local int Line;

	if (xVH == None)
	{
		SendNotRunning(q, MenuMapVote);
		return;
	}

	Action = q.request.getVariable("action");
	Line = int(q.request.getVariable("line", "-1"));

	if (Action == "savevote")
	{
		xVH.VoteTime = int(q.request.getVariable("VT", string(xVH.VoteTime)));
		xVH.MidGameVotePct = float(q.request.getVariable("MV", string(xVH.MidGameVotePct)));
		xVH.MapWinPct = float(q.request.getVariable("VP", string(xVH.MapWinPct)));
		xVH.MapChangeDelay = float(q.request.getVariable("SD", string(xVH.MapChangeDelay)));
		xVH.SaveConfig();
		webadmin.addMessage(q, SavedMsg);
	}
	else if (Action == "savemode")
	{
		SaveMode(q, Line);
	}
	else if (Action == "delete" && Line >= 0 && Line < xVH.GameModes.Length)
	{
		xVH.GameModes.Remove(Line, 1);
		xVH.SaveConfig();
		webadmin.addMessage(q, DeletedMsg);
	}

	SendHeader(q, MenuMapVote, MenuMapVoteDesc);
	q.response.SendText(VoteSettingsForm());
	q.response.SendText(ModeTable());

	// ?mode=N edits game mode N, ?mode=new adds one.
	Mode = (Action == "") ? q.request.getVariable("mode", "") : "";
	if (Mode == "new")
	{
		q.response.SendText(ModeForm(-1));
	}
	else if (Mode != "" && int(Mode) >= 0 && int(Mode) < xVH.GameModes.Length)
	{
		q.response.SendText(ModeForm(int(Mode)));
	}
	SendFooter(q);
}

final function string VoteSettingsForm()
{
	local string S;

	S = "<h3 class=\"cde-h\">" $ Esc(VoteSettingsHeading) $ "</h3>";
	S $= "<form method=\"post\" action=\"" $ webadmin.Path $ MapVoterURL $ "\"><dl class=\"cde-form\">";
	S $= FormRow(VoteTimeLabel, "VT", string(xVH.VoteTime), VoteTimeHelp);
	S $= FormRow(MidGamePctLabel, "MV", string(xVH.MidGameVotePct), MidGamePctHelp);
	S $= FormRow(MapWinPctLabel, "VP", string(xVH.MapWinPct), MapWinPctHelp);
	S $= FormRow(SwitchDelayLabel, "SD", string(xVH.MapChangeDelay), SwitchDelayHelp);
	S $= "</dl><button class=\"cde-btn\" type=\"submit\" name=\"action\" value=\"savevote\">" $ Esc(SaveText) $ "</button></form>";
	return S;
}

final function string FormRow(string Label, string Field, string Value, string Help, optional bool bWide)
{
	local string S;

	S = "<dt>" $ Esc(Label) $ "</dt><dd><input class=\"cde-in" $ (bWide ? " wide" : "") $ "\" type=\"text\" name=\"" $ Field $ "\" value=\"" $ Esc(Value) $ "\"/>";
	if (Help != "")
	{
		S $= "<div class=\"help\">" $ Esc(Help) $ "</div>";
	}
	return S $ "</dd>";
}

final function string ModeTable()
{
	local string S;
	local int i;

	S = "<h3 class=\"cde-h\">" $ Esc(ModesHeading) $ "</h3><p class=\"cde-p\">" $ Esc(ModesHelp) $ "</p>";
	S $= "<table class=\"cde-t modes\"><thead><tr><th>" $ Esc(ColName) $ "</th><th>" $ Esc(ColShort) $ "</th><th>" $ Esc(ColClass) $ "</th><th>";
	S $= Esc(ColMutators) $ "</th><th>" $ Esc(ColOptions) $ "</th><th>" $ Esc(ColServerName) $ "</th><th></th></tr></thead><tbody>";
	for (i = 0; i < xVH.GameModes.Length; i++)
	{
		S $= "<tr><td>" $ Esc(xVH.GameModes[i].GameName);
		S $= "</td><td>" $ Esc(xVH.GameModes[i].GameShortName);
		S $= "</td><td>" $ Esc(xVH.GameModes[i].GameClass);
		S $= "</td><td>" $ ListChips(xVH.GameModes[i].Mutators, ",");
		S $= "</td><td>" $ ListChips(xVH.GameModes[i].Options, "?");
		S $= "</td><td>" $ Esc(xVH.GameModes[i].ServerName);
		S $= "</td><td class=\"acts\"><form method=\"post\" action=\"" $ webadmin.Path $ MapVoterURL $ "\" onsubmit=\"return confirm('" $ Esc(DeleteConfirm) $ "');\">";
		S $= "<a class=\"chip\" href=\"" $ webadmin.Path $ MapVoterURL $ "?mode=" $ i $ "\">" $ Esc(EditText) $ "</a>";
		S $= "<input type=\"hidden\" name=\"line\" value=\"" $ i $ "\"/>";
		S $= "<button class=\"cde-btn sec small\" type=\"submit\" name=\"action\" value=\"delete\">" $ Esc(DeleteText) $ "</button></form></td></tr>";
	}
	S $= "</tbody></table>";
	S $= "<form method=\"get\" action=\"" $ webadmin.Path $ MapVoterURL $ "\"><button class=\"cde-btn\" type=\"submit\" name=\"mode\" value=\"new\">" $ Esc(AddModeText) $ "</button></form>";
	return S;
}

final function string ListChips(string List, string Separator)
{
	local array<string> Items;
	local string S;
	local int i;

	ParseStringIntoArray(List, Items, Separator, true);
	for (i = 0; i < Items.Length; i++)
	{
		S $= "<span class=\"chip\">" $ Esc(Items[i]) $ "</span>";
	}
	return (S == "") ? "<span class=\"muted\">-</span>" : S;
}

// Edit form for game mode Line, or a new mode when Line is -1.
final function string ModeForm(int Line)
{
	local string S, GN, GS, GC, MM, OP, SN;

	if (Line >= 0)
	{
		GN = xVH.GameModes[Line].GameName;
		GS = xVH.GameModes[Line].GameShortName;
		GC = xVH.GameModes[Line].GameClass;
		MM = xVH.GameModes[Line].Mutators;
		OP = xVH.GameModes[Line].Options;
		SN = xVH.GameModes[Line].ServerName;
	}
	else
	{
		GN = "CD Long";
		GS = "CD Long";
		GC = "CDEvolved.CD_Survival";
		OP = "Difficulty=3?GameLength=2";
	}

	S = "<h3 class=\"cde-h\" id=\"cdeEdit\">" $ Esc((Line >= 0) ? EditModeHeading : NewModeHeading) $ "</h3>";
	S $= "<form method=\"post\" action=\"" $ webadmin.Path $ MapVoterURL $ "\"><dl class=\"cde-form\">";
	S $= FormRow(ColName, "GN", GN, GameNameHelp, true);
	S $= FormRow(ColShort, "GS", GS, ShortNameHelp, true);
	S $= FormRow(ColClass, "GC", GC, GameClassHelp, true);
	S $= FormRow(ColMutators, "MM", MM, MutatorsHelp, true);
	S $= FormRow(ColOptions, "OP", OP, OptionsHelp, true);
	S $= FormRow(ColServerName, "SN", SN, ServerNameHelp, true);
	S $= "</dl><input type=\"hidden\" name=\"line\" value=\"" $ Line $ "\"/>";
	S $= "<button class=\"cde-btn\" type=\"submit\" name=\"action\" value=\"savemode\">" $ Esc(SaveText) $ "</button>";
	S $= "<a class=\"chip\" href=\"" $ webadmin.Path $ MapVoterURL $ "\">" $ Esc(CancelText) $ "</a></form>";
	S $= "<script type=\"text/javascript\">var e=document.getElementById('cdeEdit');if(e)e.scrollIntoView();</script>";
	return S;
}

// Saves the edit form.  An empty field is saved empty (it used to fall back to
// the game name for every field).  The live handler is changed too, so the
// vote at the end of this match already offers the change.
final function SaveMode(WebAdminQuery q, int Line)
{
	local string GN, GC;

	GN = q.request.getVariable("GN", "");
	GC = q.request.getVariable("GC", "");
	if (GN == "" || GC == "")
	{
		webadmin.addMessage(q, GameClassHelp, MT_Warning);
		return;
	}

	if (Line < 0 || Line >= xVH.GameModes.Length)
	{
		Line = xVH.GameModes.Length;
		xVH.GameModes.Length = Line + 1;
	}
	xVH.GameModes[Line].GameName = GN;
	xVH.GameModes[Line].GameShortName = q.request.getVariable("GS", "");
	xVH.GameModes[Line].GameClass = GC;
	xVH.GameModes[Line].Mutators = q.request.getVariable("MM", "");
	xVH.GameModes[Line].Options = q.request.getVariable("OP", "");
	xVH.GameModes[Line].ServerName = q.request.getVariable("SN", "");
	xVH.SaveConfig();
	webadmin.addMessage(q, SavedMsg);
}

// Served as text/html: the pages use HTML5 elements (datalist) and inline styles.
function bool producesXhtml()
{
	return false;
}

function bool unhandledQuery(WebAdminQuery q);
function decoratePage(WebAdminQuery q);

defaultproperties
{
	MapVoterURL="/settings/xMapVoter"
	StatsBoardURL="/current/xStatsBoard"
	CDInfoURL="/current/xCDInfo"
	CDSettingsURL="/settings/xCDSettings"
}
