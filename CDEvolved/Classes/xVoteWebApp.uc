// CD Evolved pages in the KF2 WebAdmin.
//
//   /current/xCDInfo      CD status: match, admin actions, settings, players (live update)
//   /settings/xCDSettings CD settings: every setting by category, room profiles, settings code
//   /settings/xCDCycles   CD cycles: every spawn cycle with its score and Tier, pick one
//   /current/xStatsBoard  CD records: cleared runs, filter, CSV
//   /settings/xMapVoter   CD map vote: vote settings and the game modes offered
//   /current/xCDChat      CD chat: chat log with Steam IDs, flag words, mute, kick, ban
//   /settings/xCDWelcome  CD welcome screen: texts for each language, sections, links, blocks, pictures
//   /cde/v2/              WebAdmin v2: a single-page app and its JSON API (CD_AdminV2)
//
// Language: a dedicated server only reads INT, so the pages carry the text of
// every language (CD_WebText, generated from the [xVoteWebApp] and
// [CD_SettingHelp] sections by tools/Make-WebText.ps1) and pick one for each
// visitor: their own choice (?lang=, kept in the WebAdmin session), else the
// browser's Accept-Language, else English.  The server sends ASCII only:
// other characters go out as HTML character references, because the WebAdmin
// gives no charset (browsers read it as windows-1252).
//
// Setting changes go through the chat commands (CD_ChatCommander.RunAsWebAdmin),
// so they are checked, staged, applied, saved and announced to the players the
// same way as when someone types them in chat.

Class xVoteWebApp extends Object implements(IQueryHandler)
	dependson(CD_CycleScorer, CD_WebText, CD_Leaderboard);

var WebAdmin webadmin;
var string MapVoterURL;
var string StatsBoardURL;
var string CDInfoURL;
var string CDSettingsURL;
var string CyclesURL;
var string LeaderboardURL;
var string ChatURL;
var string WelcomeURL;
var xVotingHandler xVH;
var CD_AdminV2 V2;      // the WebAdmin v2 (/cde/v2/)

// Text of every language, key -> HTML ready to send.
var array<string> LangCodes;
// one table per language (same order as LangCodes): a look-up scans one language, not all of them
struct LangTable
{
	var array<string> Keys;
	var array<string> Values;
};
var array<LangTable> LangText;
var string CachedStyle, CachedScript;   // the CSS and the common script of a CD page
var int Lang;           // language of the page being served
var int BaseLang;       // INT
var string ChosenLang;  // the visitor's own choice, "" = automatic
var string I18nScript;  // CDEvolved/Web/cde-i18n.js, decoded once
var string ChatScript;  // CDEvolved/Web/cde-chat.js, decoded once

// Results of the action on this request, shown at the top of the page.
var array<string> Notices;
var array<byte> NoticeWarn;

const CYCLE_SCORE_BUDGET = 8;   // cycles scored per request (the engine has a loop limit)

function cleanup()
{
	webadmin = None;
	xVH = None;
	if (V2 != None)
	{
		V2.App = None;
		V2 = None;
	}
}

final function CD_AdminV2 GetV2()
{
	if (V2 == None)
	{
		V2 = new class'CD_AdminV2';
		V2.App = self;
	}
	return V2;
}

function init(WebAdmin webapp)
{
	webadmin = webapp;
}

// The WebAdmin menu is built once for everyone, so it uses the server's
// language; the page script puts the visitor's language on the CD entries.
function registerMenuItems(WebAdminMenu menu)
{
	menu.addMenu("/cde/v2/", ServerText("MenuV2"), self, ServerText("MenuV2Desc"), -99);
	menu.addMenu(CDInfoURL, ServerText("MenuInfo"), self, ServerText("MenuInfoDesc"), -98);
	menu.addMenu(StatsBoardURL, ServerText("MenuRecords"), self, ServerText("MenuRecordsDesc"), -97);
	menu.addMenu(LeaderboardURL, ServerText("MenuLeaderboard"), self, ServerText("MenuLeaderboardDesc"), -96);
	menu.addMenu(ChatURL, ServerText("MenuChat"), self, ServerText("MenuChatDesc"), -95);
	menu.addMenu(CDSettingsURL, ServerText("MenuSettings"), self, ServerText("MenuSettingsDesc"), -90);
	menu.addMenu(CyclesURL, ServerText("MenuCycles"), self, ServerText("MenuCyclesDesc"), -89);
	menu.addMenu(MapVoterURL, ServerText("MenuMapVote"), self, ServerText("MenuMapVoteDesc"), -88);
	menu.addMenu(WelcomeURL, ServerText("MenuWelcome"), self, ServerText("MenuWelcomeDesc"), -87);
}

final function string ServerText(string Key)
{
	return Localize("xVoteWebApp", Key, "CDEvolved");
}

function bool handleQuery(WebAdminQuery q)
{
	switch (q.request.URI)
	{
		case CDInfoURL:
		case CDSettingsURL:
		case CyclesURL:
		case StatsBoardURL:
		case LeaderboardURL:
		case MapVoterURL:
		case ChatURL:
		case WelcomeURL:
			break;
		default:
			return false;
	}

	Notices.Length = 0;
	NoticeWarn.Length = 0;
	PickLanguage(q);

	switch (q.request.URI)
	{
		case CDInfoURL:     handleCDInfo(q); break;
		case CDSettingsURL: handleCDSettings(q); break;
		case CyclesURL:     handleCycles(q); break;
		case StatsBoardURL: handleStatsBoard(q); break;
		case LeaderboardURL: handleLeaderboard(q); break;
		case MapVoterURL:   handleMapVotes(q); break;
		case ChatURL:       handleChat(q); break;
		case WelcomeURL:    handleWelcome(q); break;
	}
	return true;
}

/* ==============================================================================================================================
 *	Language
 * ============================================================================================================================== */

final function LoadText()
{
	local int i, L, LastL, n;
	local string Code, Key;

	LangCodes.Length = 0;
	LangText.Length = 0;
	LastL = INDEX_NONE;
	for (i = 0; i < class'CD_WebText'.default.Entries.Length; i++)
	{
		Code = class'CD_WebText'.default.Entries[i].L;
		Key = class'CD_WebText'.default.Entries[i].K;
		L = LangCodes.Find(Code);
		if (L == INDEX_NONE)
		{
			L = LangCodes.Length;
			LangCodes.AddItem(Code);
			LangText.Length = LangCodes.Length;
		}
		if (Key == "")
		{
			// continues the text before
			if (LastL != INDEX_NONE)
			{
				n = LangText[LastL].Values.Length - 1;
				LangText[LastL].Values[n] = LangText[LastL].Values[n] $ DecodeText(class'CD_WebText'.default.Entries[i].T);
			}
			continue;
		}
		LangText[L].Keys.AddItem(Key);
		LangText[L].Values.AddItem(DecodeText(class'CD_WebText'.default.Entries[i].T));
		LastL = L;
	}
	BaseLang = LangCodes.Find("INT");
	if (BaseLang == INDEX_NONE)
	{
		BaseLang = LangCodes.Length;
		LangCodes.AddItem("INT");
		LangText.Length = LangCodes.Length;
	}
}

// Index in LangText[L] of a key, INDEX_NONE when that language has none; L becomes the language it was found in.
final function int FindText(out int L, string Key)
{
	local int i;

	i = LangText[L].Keys.Find(Key);
	if (i == INDEX_NONE && L != BaseLang)
	{
		L = BaseLang;
		i = LangText[L].Keys.Find(Key);
	}
	return i;
}

final function int FindLang(string Code)
{
	local int i;

	if (Code == "")
	{
		return INDEX_NONE;
	}
	for (i = 0; i < LangCodes.Length; i++)
	{
		if (LangCodes[i] ~= Code)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

final function PickLanguage(WebAdminQuery q)
{
	
	if (LangCodes.Length == 0)
	{
		LoadText();
	}

	StoreLanguage(q, q.request.getVariable("lang", ""));

	ChosenLang = q.session.getString("cde.lang", "");
	Lang = FindLang(ChosenLang);
	if (Lang == INDEX_NONE)
	{
		ChosenLang = "";
		Lang = LangFromHeader(q.request.GetHeader("Accept-Language", ""));
	}
	if (Lang == INDEX_NONE)
	{
		Lang = BaseLang;
	}
}

// The visitor's choice of language: a code we have, or "auto" for the browser's.
final function StoreLanguage(WebAdminQuery q, string Want)
{
	if (Want ~= "auto")
	{
		q.session.removeString("cde.lang");
	}
	else if (FindLang(Want) != INDEX_NONE)
	{
		q.session.putString("cde.lang", LangCodes[FindLang(Want)]);
	}
}

// "ja,en-US;q=0.9,en;q=0.8" -> the first language we have.
final function int LangFromHeader(string Header)
{
	local array<string> Parts;
	local string Tag, Code;
	local int i, L;

	ParseStringIntoArray(Locs(Header), Parts, ",", true);
	for (i = 0; i < Parts.Length; i++)
	{
		Tag = Parts[i];
		if (InStr(Tag, ";") != INDEX_NONE)
		{
			Tag = Left(Tag, InStr(Tag, ";"));
		}
		Tag = Repl(Tag, " ", "");
		if (Left(Tag, 2) == "zh")
		{
			Code = (InStr(Tag, "tw") != INDEX_NONE || InStr(Tag, "hk") != INDEX_NONE || InStr(Tag, "hant") != INDEX_NONE) ? "CHT" : "CHN";
		}
		else
		{
			switch (Left(Tag, 2))
			{
				case "en": Code = "INT"; break;
				case "ja": Code = "JPN"; break;
				case "ko": Code = "KOR"; break;
				case "ru": Code = "RUS"; break;
				case "pt": Code = "PTB"; break;
				case "th": Code = "THA"; break;
				case "de": Code = "DEU"; break;
				case "fr": Code = "FRA"; break;
				case "es": Code = "ESN"; break;
				case "pl": Code = "POL"; break;
				case "it": Code = "ITA"; break;
				default:   Code = ""; break;
			}
		}
		L = FindLang(Code);
		if (L != INDEX_NONE)
		{
			return L;
		}
	}
	return INDEX_NONE;
}

// Text of the visitor's language as HTML; English when it has none.
final function string T(string Key)
{
	return TextIn(Lang, Key);
}

final function string TextIn(int L, string Key)
{
	local int i;

	i = FindText(L, Key);
	if (i != INDEX_NONE)
	{
		return LangText[L].Values[i];
	}
	return Esc(ServerText(Key));
}

final function string HelpText(string OptionName)
{
	local string S;
	local int i, L;

	L = Lang;
	i = FindText(L, "H." $ OptionName);
	if (i != INDEX_NONE)
	{
		return LangText[L].Values[i];
	}
	S = Localize("CD_SettingHelp", OptionName, "CDEvolved");
	return (InStr(S, "?INT?") != INDEX_NONE) ? "" : Esc(S);
}

// Display name of a CD setting in the visitor's language (the option name when there is none).
final function string SettingLabel(string OptionName)
{
	local int i, L;

	L = Lang;
	i = FindText(L, "N." $ OptionName);
	return (i != INDEX_NONE) ? LangText[L].Values[i] : Esc(OptionName);
}

// "%s" etc. in a text replaced by a value (escaped).
static final function string Fmt(string Html, string Tag, coerce string Value)
{
	return Repl(Html, Tag, Esc(Value));
}

// CD_WebText stores characters outside a small safe set as %uXXXX.
static final function string DecodeText(string S)
{
	local string R;
	local int p;

	while (S != "")
	{
		p = InStr(S, "%u");
		if (p == INDEX_NONE)
		{
			return R $ S;
		}
		R $= Left(S, p) $ HtmlChar(HexValue(Mid(S, p + 2, 4)));
		S = Mid(S, p + 6);
	}
	return R;
}

static final function int HexValue(string H)
{
	local int i, V, D;

	for (i = 0; i < Len(H); i++)
	{
		D = InStr("0123456789ABCDEF", Caps(Mid(H, i, 1)));
		if (D < 0)
		{
			return 63; // '?'
		}
		V = V * 16 + D;
	}
	return V;
}

static final function string HtmlChar(int Code)
{
	switch (Code)
	{
		case 34: return "&quot;";
		case 38: return "&amp;";
		case 39: return "&#39;";
		case 60: return "&lt;";
		case 62: return "&gt;";
	}
	if (Code >= 32 && Code < 127)
	{
		return Chr(Code);
	}
	return "&#" $ Code $ ";";
}

// Text from the game (player names, values, cycle names) as HTML: the
// special characters and everything outside ASCII as character references.
static final function string Esc(coerce string S)
{
	local string R, C;
	local int i, n, A;

	n = Len(S);
	for (i = 0; i < n; i++)
	{
		C = Mid(S, i, 1);
		A = Asc(C);
		if (A >= 32 && A < 127 && A != 34 && A != 38 && A != 39 && A != 60 && A != 62)
		{
			R $= C;
		}
		else
		{
			R $= HtmlChar(A);
		}
	}
	return R;
}

// A form value.  The pages are read as windows-1252, so browsers send other
// characters as "&#N;": turned back into the characters here.
final function string Arg(WebAdminQuery q, string Field, optional string Def)
{
	local string S, R, Num;
	local int p, e;

	S = q.request.getVariable(Field, Def);
	while (S != "")
	{
		p = InStr(S, "&#");
		if (p == INDEX_NONE)
		{
			return R $ S;
		}
		e = InStr(Mid(S, p), ";");
		Num = (e > 2) ? Mid(S, p + 2, e - 2) : "";
		if (Num != "" && Len(Num) <= 7 && string(int(Num)) == Num && int(Num) > 0)
		{
			R $= Left(S, p) $ Chr(int(Num));
			S = Mid(S, p + e + 1);
		}
		else
		{
			R $= Left(S, p + 2);
			S = Mid(S, p + 2);
		}
	}
	return R;
}

final function Note(string Html, optional bool bWarn)
{
	Notices.AddItem(Html);
	NoticeWarn.AddItem(bWarn ? 1 : 0);
}

/* ==============================================================================================================================
 *	Page frame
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

// The WebAdmin's header, then the content div with the CD tabs, the language
// menu and the notices.  Close it with SendFooter.
final function SendHeader(WebAdminQuery q, string TitleKey, string DescKey, string PageURL)
{
	local IQueryHandler handler;

	q.response.Subst("page.title", T(TitleKey));
	q.response.Subst("page.description", T(DescKey));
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
	if (CachedStyle == "")
	{
		// neither depends on the page or the language: built once
		CachedStyle = StyleBlock();
		CachedScript = CommonScript();
	}
	q.response.SendText("<div id=\"content\">" $ CachedStyle $ CachedScript $ "<div class=\"cde\">");
	q.response.SendText(TopBar(PageURL) $ NoticeBlock());
}

final function SendFooter(WebAdminQuery q)
{
	q.response.SendText("</div></div>");
	IncludeFile(q, "navigation.inc");
	IncludeFile(q, "footer.inc");
	q.response.ClearSubst();
}

final function SendNotRunning(WebAdminQuery q, string TitleKey, string DescKey, string PageURL)
{
	SendHeader(q, TitleKey, DescKey, PageURL);
	q.response.SendText("<p class=\"cde-p\">" $ T("NotRunningText") $ "</p>");
	SendFooter(q);
}

final function string TopBar(string PageURL)
{
	local string S;

	S = "<div class=\"cde-top\"><div class=\"cde-tabs\">";
	S $= Tab(CDInfoURL, "TabStatus", PageURL);
	S $= Tab(CDSettingsURL, "TabSettings", PageURL);
	S $= Tab(CyclesURL, "TabCycles", PageURL);
	S $= Tab(StatsBoardURL, "TabRecords", PageURL);
	S $= Tab(LeaderboardURL, "TabLeaderboard", PageURL);
	S $= Tab(ChatURL, "TabChat", PageURL);
	S $= Tab(MapVoterURL, "TabMapVote", PageURL);
	S $= Tab(WelcomeURL, "TabWelcome", PageURL);
	S $= "</div></div>";
	return S;
}

final function string Tab(string URL, string Key, string PageURL)
{
	return "<a href=\"" $ webadmin.Path $ URL $ "\"" $ ((URL == PageURL) ? " class=\"on\"" : "") $ ">" $ T(Key) $ "</a>";
}

final function string NoticeBlock()
{
	local string S;
	local int i;

	for (i = 0; i < Notices.Length; i++)
	{
		S $= "<div class=\"cde-note" $ ((NoticeWarn[i] != 0) ? " warn" : "") $ "\">" $ Notices[i] $ "</div>";
	}
	return S;
}

// One accent colour (the amber of the in-game UI) on the WebAdmin's dark page.
final function string StyleBlock()
{
	local string S;

	S = "<style type=\"text/css\">";
	S $= ".cde{max-width:1220px;color:#ddd;font-size:13px;line-height:1.45}";
	S $= ".cde a{color:#e3a33a}";
	S $= ".cde .cde-top{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:8px;border-bottom:1px solid #3a3a3a;margin:0 0 12px}";
	S $= ".cde .cde-tabs{display:flex;flex-wrap:wrap}";
	S $= ".cde .cde-tabs a{color:#bbb;text-decoration:none;padding:7px 14px;border-bottom:2px solid transparent;margin-bottom:-1px;font-weight:600}";
	S $= ".cde .cde-tabs a:hover{color:#fff;background:rgba(255,255,255,.04)}";
	S $= ".cde .cde-tabs a.on{color:#e3a33a;border-bottom-color:#e3a33a}";
	S $= ".cde .cde-lang{color:#999;font-size:12px;padding-bottom:4px}";
	S $= ".cde .cde-lang select{width:auto;margin-left:4px}";
	S $= ".cde .cde-note{margin:0 0 8px;padding:7px 12px;border-left:3px solid #e3a33a;background:rgba(227,163,58,.08);color:#eee}";
	S $= ".cde .cde-note.warn{border-left-color:#d9534f;background:rgba(217,83,79,.1)}";
	S $= ".cde h3.cde-h{margin:20px 0 8px;padding:0 0 0 9px;border-left:3px solid #e3a33a;color:#eee;font-size:15px;font-weight:600;text-transform:none !important;letter-spacing:0;background:none}";
	S $= ".cde .cde-tools{float:right;font-size:12px;font-weight:400;color:#aaa;text-transform:none;letter-spacing:0}";
	S $= ".cde .cde-tools a{margin-left:12px}";
	S $= ".cde p.cde-p{margin:0 0 10px;color:#aaa}";
	S $= ".cde .cde-bar{display:flex;flex-wrap:wrap;align-items:center;gap:8px 14px;margin:0 0 10px}";
	S $= ".cde .cde-cards{display:flex;flex-wrap:wrap;gap:10px}";
	S $= ".cde .cde-card{flex:1 1 150px;background:rgba(0,0,0,.4);border:1px solid #333;padding:8px 12px;min-width:140px}";
	S $= ".cde .cde-card .k{display:block;color:#999;font-size:11px;letter-spacing:.04em}";
	S $= ".cde .cde-card .v{display:block;color:#f2f2f2;font-size:16px;margin-top:2px;word-break:break-word}";
	S $= ".cde .cde-acts{display:flex;flex-wrap:wrap;gap:10px;align-items:stretch}";
	S $= ".cde .cde-act{background:rgba(0,0,0,.4);border:1px solid #333;padding:8px 12px;display:flex;flex-wrap:wrap;align-items:center;gap:6px}";
	S $= ".cde .cde-act .k{color:#999;font-size:12px;margin-right:4px}";
	S $= ".cde table.cde-t{width:100%;border-collapse:collapse;background:rgba(0,0,0,.4);border:1px solid #333}";
	S $= ".cde table.cde-t th{text-transform:none;letter-spacing:0;background:#1d1d1d;color:#e3a33a;text-align:left;font-weight:600;padding:6px 8px;border-bottom:1px solid #444;white-space:nowrap}";
	S $= ".cde table.cde-t th[data-sort]{cursor:pointer}";
	S $= ".cde table.cde-t th[data-dir]{color:#fff;text-decoration:underline}";
	S $= ".cde table.cde-t td{padding:5px 8px;border-bottom:1px solid #262626;vertical-align:top;word-break:break-word}";
	S $= ".cde table.cde-t tr:hover td{background:rgba(227,163,58,.06)}";
	S $= ".cde table.cde-t tr.cath th{background:#262626;color:#eee;border-top:1px solid #3a3a3a;font-size:12px;letter-spacing:.05em}";
	S $= ".cde table.cde-t tr.cur td{background:rgba(227,163,58,.1)}";
	S $= ".cde tr.def{display:none}.cde.showdef tr.def{display:table-row}";
	S $= ".cde td.num,.cde th.num{text-align:right;white-space:nowrap}";
	S $= ".cde td.val{white-space:nowrap}";
	S $= ".cde td.mono{font-family:Consolas,monospace;white-space:nowrap}";
	S $= ".cde td.code{font-family:Consolas,monospace;word-break:break-all;font-size:12px}";
	S $= ".cde td.key{white-space:nowrap;color:#eee}";
	S $= ".cde td.key .opt{margin-left:7px;font-family:Consolas,monospace;font-size:11px;color:#8a8a8a}";
	S $= ".cde td.key .help{white-space:normal;display:block;max-width:420px;margin-top:2px}";
	S $= ".cde table.modes td{word-break:normal}";
	S $= ".cde table.modes .chip{white-space:normal;overflow-wrap:anywhere}";
	S $= ".cde td.acts{white-space:nowrap;width:1%}";
	S $= ".cde td.acts .chip,.cde td.acts button{display:block;margin:0 0 4px;text-align:center;width:100%}";
	S $= ".cde .staged{color:#e3a33a}";
	S $= ".cde .muted{color:#777}";
	S $= ".cde .help{color:#9a9a9a;font-size:12px}";
	S $= ".cde .chip{display:inline-block;background:#262626;border:1px solid #3a3a3a;padding:0 6px;margin:1px 3px 1px 0;font-size:12px;white-space:nowrap;color:#ddd;text-decoration:none}";
	S $= ".cde .chip.bad{border-color:#d9534f;color:#f19a97}";
	S $= ".cde .len{display:inline-block;width:16px;text-align:center;font-size:11px;margin-right:2px;background:#262626;color:#555;border:1px solid #333}";
	S $= ".cde .len.y{color:#eee;border-color:#666}";
	S $= ".cde .tier{display:inline-block;min-width:20px;text-align:center;font-weight:700;background:#e3a33a;color:#111;margin-right:6px}";
	S $= ".cde input.cde-in,.cde textarea.cde-in,.cde select.cde-in{background:#111;color:#eee;border:1px solid #555;padding:3px 6px;font-size:13px;box-sizing:border-box}";
	S $= ".cde input.cde-in,.cde select.cde-in{width:150px}";
	S $= ".cde input.cde-in.wide{width:100%}";
	S $= ".cde input.cde-in.find{width:240px}";
	S $= ".cde textarea.cde-in{width:100%;font-family:Consolas,monospace;resize:vertical}";
	S $= ".cde .changed{border-color:#e3a33a!important;background:#1e1709!important}";
	S $= ".cde button.cde-btn{text-transform:none;white-space:nowrap;letter-spacing:0;background:#e3a33a;color:#111;border:0;padding:6px 16px;font-weight:600;cursor:pointer;margin:8px 8px 0 0;font-size:13px}";
	S $= ".cde button.cde-btn:disabled{background:#333;color:#666;cursor:default}";
	S $= ".cde button.cde-btn.sec{background:#333;color:#ddd}";
	S $= ".cde button.cde-btn.small{padding:2px 10px;margin:0 4px 0 0;font-size:12px}";
	S $= ".cde button.cde-btn.on{outline:1px solid #e3a33a;background:#3a2c12;color:#e3a33a}";
	S $= ".cde dl.cde-form{display:grid;grid-template-columns:220px 1fr;gap:8px 16px;margin:0;background:rgba(0,0,0,.4);border:1px solid #333;padding:12px}";
	S $= ".cde dl.cde-form dt{text-transform:none;letter-spacing:0;font-size:13px;font-weight:400;color:#ccc;padding-top:4px;margin:0}";
	S $= ".cde dl.cde-form dd{margin:0}";
	S $= ".cde label.cde-check{color:#aaa;font-size:12px}";
	S $= ".cde .cde-tools label.cde-check{margin-left:12px}";
	S $= "</style>";
	return S;
}

// Shared page script: language menu, confirmations, copy buttons, sortable tables.
final function string CommonScript()
{
	local string S;

	S = "<script type=\"text/javascript\">";
	S $= "document.addEventListener('submit',function(e){var b=e.submitter,m=(b&&b.getAttribute('data-confirm'))||e.target.getAttribute('data-confirm');";
	S $= "if(m&&!confirm(m))e.preventDefault();},true);";
	S $= "function cdeRows(t){return Array.prototype.slice.call(t.tBodies[0].rows);}";
	S $= "document.addEventListener('click',function(e){if(!e.target.closest)return;";
	S $= "var b=e.target.closest('[data-copy]');if(b){var x=document.getElementById(b.getAttribute('data-copy'));if(!x)return;";
	S $= "var done=function(){var o=b.getAttribute('data-done'),w=b.textContent;if(o){b.textContent=o;setTimeout(function(){b.textContent=w;},1500);}};";
	S $= "if(navigator.clipboard&&window.isSecureContext){navigator.clipboard.writeText(x.value||x.textContent).then(done);}else{x.select();document.execCommand('copy');done();}return;}";
	S $= "var th=e.target.closest('th[data-sort]');if(!th)return;var tb=th.closest('table').tBodies[0],i=Array.prototype.indexOf.call(th.parentNode.children,th),";
	S $= "num=th.hasAttribute('data-num'),dir=th.getAttribute('data-dir')=='a'?'d':'a';";
	S $= "Array.prototype.forEach.call(th.parentNode.children,function(c){c.removeAttribute('data-dir');});th.setAttribute('data-dir',dir);";
	S $= "var r=Array.prototype.slice.call(tb.rows);r.sort(function(a,b){var x=a.cells[i].getAttribute('data-v')||a.cells[i].textContent,y=b.cells[i].getAttribute('data-v')||b.cells[i].textContent;";
	S $= "if(num){x=parseFloat(x)||0;y=parseFloat(y)||0;return dir=='a'?x-y:y-x;}return dir=='a'?x.localeCompare(y):y.localeCompare(x);});";
	S $= "r.forEach(function(x){tb.appendChild(x);});});";
	S $= "</script>";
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

// Item Index of a comma separated list ("Short,Medium,Long").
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

final function string Card(string KeyHtml, string ValueHtml)
{
	return "<div class=\"cde-card\"><span class=\"k\">" $ KeyHtml $ "</span><span class=\"v\">" $ ValueHtml $ "</span></div>";
}

final function string FormStart(string URL, optional string Confirm)
{
	return "<form method=\"post\" action=\"" $ webadmin.Path $ URL $ "\"" $ ((Confirm != "") ? " data-confirm=\"" $ Confirm $ "\"" : "") $ ">";
}

final function string Button(string Action, string LabelHtml, optional string Extra)
{
	return "<button class=\"cde-btn" $ Extra $ "\" type=\"submit\" name=\"action\" value=\"" $ Action $ "\">" $ LabelHtml $ "</button>";
}

final function int FindSetting(CD_Survival CD, string OptionName)
{
	local int i;

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		if (CD.AllSettings[i].GetOptionName() ~= OptionName)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

final function string CurrentValue(CD_Setting Setting)
{
	return class'CD_SettingsCode'.static.NormalizeValue(Setting.GetCurrentIndicator());
}

final function string NextValue(CD_Setting Setting)
{
	return class'CD_SettingsCode'.static.NormalizeValue(Setting.GetStagedIndicator());
}

// The default of a basic setting; dynamic settings have none ("").
final function string DefaultValue(CD_Setting Setting)
{
	local CD_BasicSetting Basic;

	Basic = CD_BasicSetting(Setting);
	return (Basic == None) ? "" : class'CD_SettingsCode'.static.NormalizeValue(Basic.DefaultSettingIndicator);
}

/* ==============================================================================================================================
 *	CD status
 * ============================================================================================================================== */

function handleCDInfo(WebAdminQuery q)
{
	local CD_Survival CD;
	local string S, Action;

	CD = GetCD();
	if (CD == None)
	{
		SendNotRunning(q, "MenuInfo", "MenuInfoDesc", CDInfoURL);
		return;
	}

	Action = Arg(q, "action");
	if (Action != "")
	{
		RunStatusAction(q, CD, Action);
	}

	SendHeader(q, "MenuInfo", "MenuInfoDesc", CDInfoURL);

	S = "<h3 class=\"cde-h\">" $ T("MatchHeading");
	S $= "<span class=\"cde-tools\"><label class=\"cde-check\"><input type=\"checkbox\" id=\"cdeAuto\"/> " $ T("AutoRefreshText") $ "</label>";
	S $= "<a href=\"" $ webadmin.Path $ CDInfoURL $ "\">" $ T("RefreshText") $ "</a></span></h3>";
	q.response.SendText(S);
	q.response.SendText("<div id=\"cdeLive\">" $ MatchCards(CD) $ ActionPanel(CD));
	q.response.SendText(SettingsSummary(CD));
	q.response.SendText(PlayerTable(CD));
	// settings check (#47), the server's numbers (#49) and the setting changes (#52)
	q.response.SendText(FeaturePanel(CD) $ CheckPanel(CD) $ PerfPanel(CD) $ HistoryPanel(CD) $ "</div>");

	// Live update: fetches the page and swaps the live part, every 5 s while
	// the box is ticked, but not while a menu or input in it has the focus.
	S = "<script type=\"text/javascript\">(function(){var c=document.getElementById('cdeAuto'),t=null,root=document.querySelector('.cde');";
	S $= "function init(){var a=document.getElementById('cdeAllSet');if(!a)return;try{a.checked=localStorage.getItem('cdeAllSet')=='1';}catch(e){}";
	S $= "root.classList.toggle('showdef',a.checked);a.onchange=function(){try{localStorage.setItem('cdeAllSet',a.checked?'1':'0');}catch(e){}root.classList.toggle('showdef',a.checked);};}";
	S $= "function busy(){var f=document.activeElement;return f&&f.closest&&f.closest('#cdeLive')&&(f.tagName=='SELECT'||f.tagName=='INPUT');}";
	S $= "function tick(){if(!c.checked)return;if(busy()){t=setTimeout(tick,2000);return;}";
	S $= "fetch(location.pathname,{credentials:'same-origin'}).then(function(r){return r.text();}).then(function(h){";
	S $= "var n=new DOMParser().parseFromString(h,'text/html').getElementById('cdeLive'),o=document.getElementById('cdeLive');if(n&&o){o.innerHTML=n.innerHTML;init();}})";
	S $= ".catch(function(){}).then(function(){t=setTimeout(tick,5000);});}";
	S $= "try{c.checked=localStorage.getItem('cdeAuto')=='1';}catch(e){}";
	S $= "c.onchange=function(){try{localStorage.setItem('cdeAuto',c.checked?'1':'0');}catch(e){}clearTimeout(t);if(c.checked)t=setTimeout(tick,500);};";
	S $= "init();if(c.checked)t=setTimeout(tick,5000);})();</script>";
	q.response.SendText(S);

	SendFooter(q);
}

final function RunStatusAction(WebAdminQuery q, CD_Survival CD, string Action)
{
	local int Index, Bad, Loaded, Setting;
	local string Tier, Before;
	local bool bTrader;

	bTrader = CD.IsInState('TraderOpen') && CD.MyKFGRI != None;
	switch (Action)
	{
		case "pause":
			if (bTrader && !CD.MyKFGRI.bStopCountDown)
			{
				CD.ChatCommander.RunAsWebAdmin("!cdpt");
			}
			if (bTrader && CD.MyKFGRI.bStopCountDown)
				Note(T("TraderPausedMsg"));
			else
				Note(T("ActionFailedMsg"), true);
			break;

		case "resume":
			if (bTrader && CD.MyKFGRI.bStopCountDown)
			{
				CD.ChatCommander.RunAsWebAdmin("!cdupt");
				Note(T("TraderResumedMsg"));
			}
			else
			{
				Note(T("ActionFailedMsg"), true);
			}
			break;

		case "skip":
			if (bTrader)
			{
				CD.ChatCommander.RunAsWebAdmin("!cdst");
				Note(T("TraderSkippedMsg"));
			}
			else
			{
				Note(T("ActionFailedMsg"), true);
			}
			break;

		case "tier":
			Tier = Locs(Arg(q, "tier", ""));
			Setting = FindSetting(CD, "SpawnCycle");
			if (Len(Tier) == 1 && InStr("sabcd", Tier) != INDEX_NONE && Setting != INDEX_NONE)
			{
				Before = NextValue(CD.AllSettings[Setting]);
				CD.ChatCommander.RunAsWebAdmin("!cdsc tier:" $ Tier);
				ReportChange(CD.AllSettings[Setting], Before, "tier:" $ Caps(Tier));
			}
			break;

		case "feature":
			// the same switch as the admin menu's Features page and !cdfeature (CD_Features)
			if (CD.Features != None)
			{
				Before = CD.Features.Set(Arg(q, "f", ""), Arg(q, "on", "0") == "1", "WebAdmin");
				Note(FeatureText(Before), InStr(Before, "UnknownMsg") != INDEX_NONE || InStr(Before, "NeedKeyMsg") != INDEX_NONE);
			}
			break;

		case "restore":
			Before = CD.RestoreSetting(int(Arg(q, "n", "0")), "WebAdmin");
			Note(TagText(Before), InStr(Before, "HistoryRestored") == INDEX_NONE);
			break;

		case "publicstats":
			class'CD_StatsWeb'.static.SetPublic(true);
			Note(T("PublicStatsMsgOn"));
			break;

		case "privatestats":
			class'CD_StatsWeb'.static.SetPublic(false);
			Note(T("PublicStatsMsgOff"));
			break;

		case "profile":
			Index = int(Arg(q, "profile", "-1"));
			if (CD.ProfileVote != None && Index >= 0 && Index < CD.ProfileVote.Profiles.Length)
			{
				Loaded = CD.ChatCommander.LoadSettingsCodeAsWebAdmin(CD.ProfileVote.GetCode(Index), Bad);
				Note(Fmt(Fmt(T("ProfileAppliedMsg"), "%s", CD.ProfileVote.Profiles[Index].Name), "%n", Loaded));
			}
			break;
	}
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
		case 'PendingMatch': StateText = T("StateLobby"); break;
		case 'PlayingWave':  StateText = T("StateWave"); break;
		case 'TraderOpen':   StateText = T("StateTrader"); break;
		case 'MatchEnded':   StateText = T("StateEnded"); break;
		default:             StateText = Esc(StateName); break;
	}

	if (GRI == None)
	{
		WaveText = "-";
	}
	else if (GRI.WaveNum >= GRI.WaveMax)
	{
		WaveText = T("BossText");
	}
	else
	{
		WaveText = GRI.WaveNum $ " / " $ (GRI.WaveMax - 1);
	}

	S = "<div class=\"cde-cards\">";
	S $= Card(T("MapLabel"), Esc(CD.WorldInfo.GetMapName(true)));
	S $= Card(T("StateLabel"), StateText);
	S $= Card(T("WaveLabel"), WaveText);
	if (StateName == 'PlayingWave' && GRI != None)
	{
		S $= Card(T("ZedsLeftLabel"), string(GRI.AIRemaining));
	}
	if (StateName == 'TraderOpen' && GRI != None)
	{
		S $= Card(T("TraderLabel"), Clock(GRI.RemainingTime) $ (GRI.bStopCountDown ? " <span class=\"staged\">" $ T("TraderPausedText") $ "</span>" : ""));
	}
	S $= Card(T("DifficultyLabel"), ListItem(T("DifficultyNames"), Round(CD.GameDifficulty)) $ " / " $ ListItem(T("LengthNames"), CD.GameLength));
	S $= Card(T("CycleLabel"), CycleText(CD));
	S $= Card(T("VoteLabel"), VoteText(CD));
	S $= "</div>";
	return S;
}

static final function string Clock(int Seconds)
{
	local int Sec;

	Seconds = Max(Seconds, 0);
	Sec = Seconds % 60;
	return (Seconds / 60) $ ":" $ ((Sec < 10) ? "0" : "") $ Sec;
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
		return "<span class=\"muted\">" $ T("NoVoteText") $ "</span>";
	}
	S = Fmt(T((CDGRI.VoteInfo.Kind == 1) ? "VoteRetryText" : "VoteProfileText"), "%s", CDGRI.VoteInfo.Subject);
	S $= " " $ Fmt(Fmt(Fmt(T("VoteCountText"), "%y", CDGRI.VoteInfo.Yes), "%n", CDGRI.VoteInfo.Needed), "%t", CDGRI.VoteInfo.SecondsLeft);
	return S;
}

// Trader controls while the trader is open, a random cycle of a Tier, a room profile.
/* "<local>xVoteWebApp.Key|a|b</local>" in the visitor's language */
final function string TagText(string Tag)
{
	local int p;
	local string Key, Args;

	Tag = Repl(Repl(Tag, "<local>", ""), "</local>", "");
	p = InStr(Tag, "|");
	Key = (p == INDEX_NONE) ? Tag : Left(Tag, p);
	Args = (p == INDEX_NONE) ? "" : Mid(Tag, p + 1);
	Key = Mid(Key, InStr(Key, ".") + 1);
	return class'CD_ConfigCheck'.static.Fill(T(Key), Esc(Args));
}

/* A <local>CD_Features.Key|arg</local> message in the page's language; an argument starting with @ is another key */
final function string FeatureText(string Tag)
{
	local array<string> Parts;
	local string S, A;
	local int k;

	ParseStringIntoArray(Repl(Repl(Tag, "<local>", ""), "</local>", ""), Parts, "|", false);
	if (Parts.Length == 0)
	{
		return "";
	}
	S = T("F." $ Mid(Parts[0], InStr(Parts[0], ".") + 1));
	for (k = 1; k < Parts.Length; k++)
	{
		A = Parts[k];
		S = Repl(S, "%" $ k, Left(A, 1) == "@" ? T("F." $ Mid(A, 1)) : Esc(A));
	}
	return S;
}

/* CD Evolved's features, on or off, each with a button that turns it the other way (CD_Features) */
final function string FeaturePanel(CD_Survival CD)
{
	local string S, F, StateText;
	local bool bTarget;
	local byte Staged;
	local int i;

	if (CD.Features == None)
	{
		return "";
	}
	S = "<h3 class=\"cde-h\">" $ T("F.WebTitle") $ "</h3><p class=\"cde-p\">" $ T("F.WebNote") $ "</p>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("F.WebColFeature") $ "</th><th>" $ T("F.WebColWhat") $ "</th><th>" $ T("F.WebColState")
		$ "</th><th></th></tr></thead><tbody>";
	for (i = 0; i < CD.Features.List.Length; i++)
	{
		F = CD.Features.List[i].Name;
		bTarget = CD.Features.IsOn(F);
		StateText = bTarget ? T("F.On") : T("F.Off");
		if (CD.Features.StagedValue(F, Staged))
		{
			bTarget = Staged == 1;
			StateText $= " &rarr; " $ (bTarget ? T("F.On") : T("F.Off")) $ " (" $ T("F.WebStaged") $ ")";
		}
		S $= "<tr><td>" $ T("F.Name_" $ F) $ " <code>" $ F $ "</code></td><td>" $ T("F.Desc_" $ F) $ "</td><td>" $ StateText $ "</td><td>"
			$ FormStart(CDInfoURL) $ "<input type=\"hidden\" name=\"f\" value=\"" $ F $ "\"/><input type=\"hidden\" name=\"on\" value=\"" $ (bTarget ? "0" : "1") $ "\"/>"
			$ Button("feature", bTarget ? T("F.WebTurnOff") : T("F.WebTurnOn"), " small sec") $ "</form></td></tr>";
	}
	return S $ "</tbody></table>";
}

/* settings that conflict or will not work as set (#47) */
final function string CheckPanel(CD_Survival CD)
{
	local string S;
	local int k;

	if (CD.ConfigCheck == None)
	{
		return "";
	}
	CD.ConfigCheck.Run();
	S = "<h3 class=\"cde-h\">" $ T("CheckTitle") $ "</h3>";
	if (CD.ConfigCheck.Lines.Length == 0)
	{
		return S $ "<p class=\"cde-p\">" $ T("CheckAllGood") $ "</p>";
	}
	S $= "<ul class=\"cde-p\">";
	for (k = 0; k < CD.ConfigCheck.Lines.Length; k++)
	{
		S $= "<li>" $ (CD.ConfigCheck.Lines[k].Level > 0 ? "<b>" $ T("CheckError") $ "</b>" : T("CheckWarn"))
			$ class'CD_ConfigCheck'.static.Fill(T("Check" $ CD.ConfigCheck.Lines[k].Key), Esc(CD.ConfigCheck.Lines[k].Args)) $ "</li>";
	}
	return S $ "</ul>";
}

/* the latest setting changes with a restore button each (#52) */
final function string HistoryPanel(CD_Survival CD)
{
	local string S, When, Who, Setting, Before, After;
	local int n;

	if (CD.SettingsHistory == None)
	{
		return "";
	}
	S = "<h3 class=\"cde-h\">" $ T("HistoryTitle") $ "</h3>";
	if (CD.SettingsHistory.Entries.Length == 0)
	{
		return S $ "<p class=\"cde-p\">" $ T("HistoryNone") $ "</p>";
	}
	S $= "<table class=\"cde-t\"><thead><tr><th class=\"num\">#</th><th>" $ T("HistoryColWhen") $ "</th><th>" $ T("HistoryColWho")
		$ "</th><th>" $ T("ColSetting") $ "</th><th>" $ T("HistoryColBefore") $ "</th><th>" $ T("HistoryColAfter") $ "</th><th></th></tr></thead><tbody>";
	for (n = 1; n <= Min(20, CD.SettingsHistory.Entries.Length); n++)
	{
		if (!CD.SettingsHistory.Get(n, When, Who, Setting, Before, After))
		{
			continue;
		}
		S $= "<tr><td class=\"num\">" $ n $ "</td><td>" $ Esc(When) $ "</td><td>" $ Esc(Who) $ "</td><td>" $ Esc(Setting) $ "</td><td>" $ Esc(Before)
			$ "</td><td>" $ Esc(After) $ "</td><td>" $ FormStart(CDInfoURL, T("HistoryRestoreConfirm")) $ "<input type=\"hidden\" name=\"n\" value=\"" $ n $ "\"/>"
			$ Button("restore", T("HistoryRestoreText"), " small sec") $ "</form></td></tr>";
	}
	return S $ "</tbody></table>";
}

/* the server's frame time, actors and zeds over the last minutes (#49, CD_HealthLog) */
final function string PerfPanel(CD_Survival CD)
{
	if (CD.HealthLog == None)
	{
		return "";
	}
	return "<h3 class=\"cde-h\">" $ T("PerfTitle") $ "</h3><p class=\"cde-p\">" $ T("PerfHelp") $ "</p>" $ CD.HealthLog.PerfTableHtml(T("PerfColTime"), T("PerfColFrame"), T("PerfColFrameMax"), T("PerfColZeds"), T("PerfColActors"), T("PerfColPlayers"), T("PerfColPing"));
}

final function string ActionPanel(CD_Survival CD)
{
	local string S;
	local int i;

	S = "<h3 class=\"cde-h\">" $ T("ActionsHeading") $ "</h3><p class=\"cde-p\">" $ T("ActionsHelp") $ "</p><div class=\"cde-acts\">";

	S $= "<div class=\"cde-act\"><span class=\"k\">" $ T("TraderLabel") $ "</span>";
	if (CD.IsInState('TraderOpen') && CD.MyKFGRI != None)
	{
		S $= FormStart(CDInfoURL);
		S $= CD.MyKFGRI.bStopCountDown ? Button("resume", T("ResumeTraderText"), " small") : Button("pause", T("PauseTraderText"), " small");
		S $= Button("skip", T("SkipTraderText"), " small sec") $ "</form>";
	}
	else
	{
		S $= "<span class=\"muted\">" $ T("TraderOnlyText") $ "</span>";
	}
	S $= "</div>";

	S $= "<div class=\"cde-act\">" $ FormStart(CDInfoURL) $ "<span class=\"k\">" $ T("RandomCycleLabel") $ "</span> ";
	S $= "<select class=\"cde-in\" name=\"tier\" style=\"width:auto\">";
	S $= "<option>S</option><option selected=\"selected\">A</option><option>B</option><option>C</option><option>D</option></select> ";
	S $= Button("tier", T("ApplyText"), " small") $ "</form></div>";

	if (CD.ProfileVote != None && CD.ProfileVote.Profiles.Length > 0)
	{
		S $= "<div class=\"cde-act\">" $ FormStart(CDInfoURL) $ "<span class=\"k\">" $ T("ApplyProfileLabel") $ "</span> ";
		S $= "<select class=\"cde-in\" name=\"profile\" style=\"width:auto\">";
		for (i = 0; i < CD.ProfileVote.Profiles.Length; i++)
		{
			S $= "<option value=\"" $ i $ "\">" $ Esc(CD.ProfileVote.Profiles[i].Name) $ "</option>";
		}
		S $= "</select> " $ Button("profile", T("ApplyNowText"), " small") $ "</form></div>";
	}

	S $= "<div class=\"cde-act\">" $ FormStart(CDInfoURL) $ "<span class=\"k\">" $ T("PublicStatsLabel") $ "</span> ";
	if (class'CD_StatsWeb'.default.bPublicStats)
	{
		S $= "<span>" $ Repl(T("PublicStatsOn"), "%s", "<a href=\"" $ class'CD_StatsWeb'.const.PUBLIC_PATH $ "/\" target=\"_blank\">" $ class'CD_StatsWeb'.const.PUBLIC_PATH $ "/</a>") $ "</span> ";
		S $= Button("privatestats", T("PublicStatsHide"), " small sec");
	}
	else
	{
		S $= "<span class=\"muted\">" $ T("PublicStatsOff") $ "</span> " $ Button("publicstats", T("PublicStatsShow"), " small");
	}
	S $= " <a href=\"" $ webadmin.Path $ "/cde/stats/\">" $ T("MenuStats") $ "</a></form></div>";
	S $= "</div>";
	return S;
}

// Settings that differ from the default and changes waiting for the next wave;
// "Show all" shows the rest.  Dynamic settings have no default: always shown.
final function string SettingsSummary(CD_Survival CD)
{
	local string S, Cur, Next, Def;
	local int i, Shown;

	S = "<h3 class=\"cde-h\">" $ T("SettingsHeading");
	S $= "<span class=\"cde-tools\"><label class=\"cde-check\"><input type=\"checkbox\" id=\"cdeAllSet\"/> " $ T("ShowAllText") $ "</label>";
	S $= "<a href=\"" $ webadmin.Path $ CDSettingsURL $ "\">" $ T("EditText") $ "</a></span></h3>";
	S $= "<p class=\"cde-p\">" $ T("SummaryHelp") $ "</p>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("ColSetting") $ "</th><th>" $ T("ColCurrent") $ "</th><th>" $ T("ColNext") $ "</th><th>" $ T("ColDefault") $ "</th></tr></thead><tbody>";
	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		Cur = CurrentValue(CD.AllSettings[i]);
		Next = NextValue(CD.AllSettings[i]);
		Def = DefaultValue(CD.AllSettings[i]);
		if (Def != "" && Cur ~= Def && Next ~= Cur)
		{
			S $= "<tr class=\"def\">";
		}
		else
		{
			S $= "<tr>";
			Shown++;
		}
		S $= "<td class=\"key\">" $ SettingLabel(CD.AllSettings[i].GetOptionName()) $ "<span class=\"opt\">" $ Esc(CD.AllSettings[i].GetOptionName()) $ "</span></td><td class=\"val\">" $ Esc(Cur) $ "</td><td class=\"val\">";
		S $= (Next != Cur) ? "<span class=\"staged\">" $ Esc(Next) $ "</span>" : "<span class=\"muted\">-</span>";
		S $= "</td><td class=\"muted\">" $ ((Def != "") ? Esc(Def) : "-") $ "</td></tr>";
	}
	if (Shown == 0)
	{
		S $= "<tr><td colspan=\"4\" class=\"muted\">" $ T("AllDefaultText") $ "</td></tr>";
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

	S = "<h3 class=\"cde-h\">" $ T("PlayersHeading") $ " (" $ CD.NumPlayers $ " / " $ CD.MaxPlayers $ ")";
	S $= "<span class=\"cde-tools\"><a href=\"" $ webadmin.Path $ "/current/players\">" $ T("ManagePlayersText") $ "</a></span></h3>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("ColName") $ "</th><th>" $ T("ColPerk") $ "</th><th class=\"num\">" $ T("ColLevel");
	S $= "</th><th>" $ T("ColStatus") $ "</th><th class=\"num\">" $ T("ColKills") $ "</th><th class=\"num\">" $ T("ColDeaths");
	S $= "</th><th class=\"num\">" $ T("ColDosh") $ "</th><th class=\"num\">" $ T("ColPing") $ "</th><th>" $ T("ColID") $ "</th></tr></thead><tbody>";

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
			Perk = Esc(KFPRI.CurrentPerkClass.default.PerkName);
			Level = string(KFPRI.GetActivePerkLevel());
		}

		if (PRI.bOnlySpectator)
		{
			Status = T("StatusSpectator");
		}
		else if (CD.IsInState('PlayingWave'))
		{
			Status = (KFPRI.PlayerHealth > 0) ? T("StatusAlive") $ " " $ KFPRI.PlayerHealthPercent $ "%" : "<span class=\"staged\">" $ T("StatusDead") $ "</span>";
		}
		else
		{
			Status = "-";
		}

		S $= "<tr><td>" $ Esc(PRI.PlayerName) $ "</td><td>" $ Perk $ "</td><td class=\"num\">" $ Level $ "</td><td>" $ Status;
		S $= "</td><td class=\"num\">" $ PRI.Kills $ "</td><td class=\"num\">" $ PRI.Deaths $ "</td><td class=\"num\">" $ int(PRI.Score);
		S $= "</td><td class=\"num\">" $ (PRI.Ping * 4) $ "</td><td class=\"mono\">" $ Esc(class'CD_Survival'.static.ConvertID(KFPRI.UniqueId)) $ "</td></tr>";
		Rows++;
	}
	if (Rows == 0)
	{
		S $= "<tr><td colspan=\"9\" class=\"muted\">" $ T("NoPlayersText") $ "</td></tr>";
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
		SendNotRunning(q, "MenuSettings", "MenuSettingsDesc", CDSettingsURL);
		return;
	}

	Action = Arg(q, "action");
	switch (Action)
	{
		case "apply":         ApplySettings(q, CD); break;
		case "loadcode":      LoadCode(q, CD); break;
		case "saveprofile":   SaveProfile(q, CD); break;
		case "applyprofile":  RunStatusAction(q, CD, "profile"); break;
		case "deleteprofile": DeleteProfile(q, CD); break;
	}

	SendHeader(q, "MenuSettings", "MenuSettingsDesc", CDSettingsURL);
	q.response.SendText("<p class=\"cde-p\">" $ T("SettingsIntro") $ "</p>");
	q.response.SendText(SettingsForm(CD));
	q.response.SendText(ProfileSection(CD));
	q.response.SendText(CodeForms(CD));
	SendFooter(q);
}

// 0 spawning, 1 zed health, 2 zed types, 3 boss, 4 players and trader, 5 other
final function int CategoryOf(string OptionName)
{
	switch (Locs(OptionName))
	{
		case "spawncycle": case "maxmonsters": case "cohortsize": case "spawnpoll": case "spawnmod": case "wavesizefakes":
		case "ztspawnmode": case "ztspawnslowdown": case "zedsteleportcloser": case "disablespawners": case "fleshpoundragespawns":
			return 0;
		case "trashhpfakes": case "scrakehpfakes": case "fleshpoundhpfakes": case "quarterpoundhpfakes": case "bosshpfakes":
			return 1;
		case "albinoalphas": case "albinocrawlers": case "albinogorefasts": case "disablerobots":
			return 2;
		case "boss": case "bossdifficulty": case "disableboss": case "disablebossminions":
			return 3;
		case "tradertime": case "autopause": case "enablereadysystem": case "startingweapontier":
		case "startwithfullammo": case "startwithfullarmor": case "startwithfullgrenade": case "countheadshotsperpellet":
		case "sharestats": case "rejoinrestore": case "rejoinholdminutes":
			return 4;
	}
	return 5;
}

final function string CategoryKey(int Category)
{
	switch (Category)
	{
		case 0: return "CatSpawn";
		case 1: return "CatHealth";
		case 2: return "CatZeds";
		case 3: return "CatBoss";
		case 4: return "CatPlayers";
	}
	return "CatOther";
}

final function string SettingsForm(CD_Survival CD)
{
	local StructChatCommand scc;
	local string S, Rows;
	local int i, c;

	S = "<div class=\"cde-bar\"><input class=\"cde-in find\" type=\"search\" id=\"cdeFind\" placeholder=\"" $ T("SearchPlaceholder") $ "\"/>";
	S $= "<label class=\"cde-check\"><input type=\"checkbox\" id=\"cdeNonDef\"/> " $ T("ChangedOnlyText") $ "</label></div>";
	S $= "<form id=\"cdeSetForm\" method=\"post\" action=\"" $ webadmin.Path $ CDSettingsURL $ "\">";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("ColSetting") $ "</th><th>" $ T("ColCurrent") $ "</th><th>" $ T("ColNext");
	S $= "</th><th>" $ T("ColNew") $ "</th><th>" $ T("ColDefault") $ "</th></tr></thead>";

	for (c = 0; c < 6; c++)
	{
		Rows = "";
		for (i = 0; i < CD.AllSettings.Length; i++)
		{
			if (CategoryOf(CD.AllSettings[i].GetOptionName()) == c && CD.AllSettings[i].GetChatWriteCommand(scc))
			{
				Rows $= SettingRow(CD, i, scc);
			}
		}
		if (Rows != "")
		{
			S $= "<tbody class=\"cat\"><tr class=\"cath\"><th colspan=\"5\">" $ T(CategoryKey(c)) $ "</th></tr>" $ Rows $ "</tbody>";
		}
	}
	S $= "</table>";
	S $= Button("apply", T("ApplyText"));
	S $= "<button class=\"cde-btn sec\" type=\"reset\">" $ T("UndoText") $ "</button>";
	S $= "<button class=\"cde-btn sec\" type=\"button\" id=\"cdeAllDef\">" $ T("ResetAllText") $ "</button>";
	S $= "</form>";

	// Changed inputs, default buttons, search and the non-default filter.
	S $= "<script type=\"text/javascript\">(function(){var f=document.getElementById('cdeSetForm');if(!f)return;var ins=f.querySelectorAll('[data-o]');";
	S $= "function mark(e){e.classList.toggle('changed',e.value!=e.getAttribute('data-o'));}";
	S $= "function setDef(b){var i=document.getElementById(b.getAttribute('data-for'));if(i){i.value=b.getAttribute('data-def');mark(i);}}";
	S $= "Array.prototype.forEach.call(ins,function(e){e.addEventListener('input',function(){mark(e);});e.addEventListener('change',function(){mark(e);});});";
	S $= "f.addEventListener('reset',function(){setTimeout(function(){Array.prototype.forEach.call(ins,mark);},0);});";
	S $= "f.addEventListener('click',function(e){var b=e.target.closest&&e.target.closest('[data-def]');if(b)setDef(b);});";
	S $= "document.getElementById('cdeAllDef').onclick=function(){Array.prototype.forEach.call(f.querySelectorAll('[data-def]'),setDef);};";
	S $= "var q=document.getElementById('cdeFind'),nd=document.getElementById('cdeNonDef');";
	S $= "function filt(){var s=(q.value||'').toLowerCase(),only=nd.checked;";
	S $= "Array.prototype.forEach.call(f.querySelectorAll('tr.srow'),function(r){var ok=(!s||r.textContent.toLowerCase().indexOf(s)>=0)&&(!only||!r.hasAttribute('data-isdef')||r.querySelector('.changed'));r.style.display=ok?'':'none';});";
	S $= "Array.prototype.forEach.call(f.querySelectorAll('tbody.cat'),function(b){var v=Array.prototype.some.call(b.querySelectorAll('tr.srow'),function(r){return r.style.display!='none';});b.style.display=v?'':'none';});}";
	S $= "q.addEventListener('input',filt);nd.addEventListener('change',filt);";
	// #7: the table editor of a dynamic setting (waves on rows, players on columns)
	S $= "f.addEventListener('click',function(e){var b=e.target.closest&&e.target.closest('[data-tbl]');if(!b)return;var tr=b.closest('tr'),nx=tr.nextElementSibling;";
	S $= "if(nx&&nx.className=='tblrow'){nx.parentNode.removeChild(nx);return;}var inp=document.getElementById(b.getAttribute('data-tbl')),W=+b.getAttribute('data-w'),P=6,v=inp.value,rows=[];";
	S $= "if(v.toLowerCase().indexOf('table;')==0)rows=v.substr(6).split('/').map(function(r){return r.split(',');});";
	S $= "function cell(w,p){var r=rows[Math.min(w,rows.length-1)];if(!r)return isNaN(parseFloat(v))?'':parseFloat(v);return r[Math.min(p,r.length-1)];}";
	S $= "var h='<td colspan=\"5\"><table class=\"cde-t tbl\"><tr><th></th>';for(var p=0;p<P;p++)h+='<th>'+(p+1)+'P</th>';h+='</tr>';";
	S $= "for(var w=0;w<W;w++){h+='<tr><th>W'+(w+1)+'</th>';for(var p=0;p<P;p++)h+='<td><input type=\"text\" size=\"4\" value=\"'+cell(w,p)+'\"/></td>';h+='</tr>';}";
	S $= "h+='</table></td>';var n=document.createElement('tr');n.className='tblrow';n.innerHTML=h;tr.parentNode.insertBefore(n,tr.nextSibling);";
	S $= "n.addEventListener('input',function(){var out=[];Array.prototype.forEach.call(n.querySelectorAll('table.tbl tr'),function(r,ri){if(!ri)return;";
	S $= "var c=Array.prototype.map.call(r.querySelectorAll('input'),function(x){return x.value.trim();});while(c.length>1&&c[c.length-1]==c[c.length-2])c.pop();out.push(c.join(','));});";
	S $= "while(out.length>1&&out[out.length-1]==out[out.length-2])out.pop();inp.value='table;'+out.join('/');mark(inp);});});";
	S $= "})();</script>";
	return S;
}

final function string SettingRow(CD_Survival CD, int i, StructChatCommand scc)
{
	local CD_Setting Setting;
	local string S, OptionName, Cur, Next, Def, Hint, Choices, Id, Help;
	local bool bList;
	local array<string> Tokens;
	local int c;

	Setting = CD.AllSettings[i];
	OptionName = Setting.GetOptionName();
	Cur = CurrentValue(Setting);
	Next = NextValue(Setting);
	Def = DefaultValue(Setting);
	Hint = (scc.ParamHints.Length > 0) ? scc.ParamHints[0] : "";
	Id = "v" $ i;

	Help = HelpText(OptionName);
	S = "<tr class=\"srow\"" $ ((Def != "" && Next ~= Def) ? " data-isdef=\"1\"" : "") $ "><td class=\"key\" title=\"" $ Esc(Hint) $ "\">" $ SettingLabel(OptionName) $ "<span class=\"opt\">" $ Esc(OptionName) $ "</span>";
	S $= "<span class=\"help\">" $ Help;
	if (Help == "" && Hint != "")
	{
		S $= " <span class=\"muted\">" $ T("AcceptsText") $ " " $ Esc(Hint) $ "</span>";
	}
	S $= "</span></td><td class=\"val\">" $ Esc(Cur) $ "</td><td class=\"val\">";
	S $= (Next != Cur) ? "<span class=\"staged\">" $ Esc(Next) $ "</span>" : "<span class=\"muted\">-</span>";
	S $= "</td><td>";

	ParseStringIntoArray(Hint, Tokens, "|", true);
	bList = Tokens.Length > 1;
	for (c = 0; c < Tokens.Length && bList; c++)
	{
		bList = IsWord(Tokens[c]);
	}
	if (bList)
	{
		// a fixed list (true|false, boss names, modes)
		S $= "<select class=\"cde-in\" name=\"" $ Id $ "\" id=\"" $ Id $ "\" data-o=\"" $ Esc(Next) $ "\">";
		Choices = "";
		for (c = 0; c < Tokens.Length; c++)
		{
			S $= "<option value=\"" $ Esc(Locs(Tokens[c])) $ "\"" $ ((Next ~= Tokens[c]) ? " selected=\"selected\"" : "") $ ">" $ Esc(Locs(Tokens[c])) $ "</option>";
			if (Next ~= Tokens[c])
			{
				Choices = "x";
			}
		}
		if (Choices == "")
		{
			// a value outside the list (set in the ini) stays selectable
			S $= "<option value=\"" $ Esc(Next) $ "\" selected=\"selected\">" $ Esc(Next) $ "</option>";
		}
		S $= "</select>";
	}
	else
	{
		// Values listed one by one (boss names, modes, cycles) are suggestions.
		Choices = "";
		for (c = 0; c < Tokens.Length; c++)
		{
			if (InStr(Tokens[c], " ") == INDEX_NONE && InStr(Tokens[c], "<") == INDEX_NONE && InStr(Tokens[c], ";") == INDEX_NONE
				&& InStr(Tokens[c], "_") == INDEX_NONE && InStr(Tokens[c], "..") == INDEX_NONE)
			{
				Choices $= "<option value=\"" $ Esc(Tokens[c]) $ "\"/>";
			}
		}
		if (OptionName ~= "SpawnCycle")
		{
			Choices $= CycleChoices(CD);
		}
		S $= "<input class=\"cde-in\" type=\"text\" name=\"" $ Id $ "\" id=\"" $ Id $ "\" value=\"" $ Esc(Next) $ "\" data-o=\"" $ Esc(Next) $ "\"";
		S $= (Choices != "") ? " list=\"cdel" $ i $ "\"/><datalist id=\"cdel" $ i $ "\">" $ Choices $ "</datalist>" : "/>";
	}
	if (CD_DynamicSetting(Setting) != None)
	{
		// #7: per wave and player count, written into the value as table;...
		S $= " <button class=\"cde-btn sec small\" type=\"button\" data-tbl=\"" $ Id $ "\" data-w=\"" $ Max(1, CD.WaveMax - 1) $ "\" title=\"" $ T("TableHelp") $ "\">" $ T("TableText") $ "</button>";
	}
	S $= "<input type=\"hidden\" name=\"o" $ i $ "\" value=\"" $ Esc(Next) $ "\"/></td><td>";
	if (Def != "")
	{
		S $= "<button class=\"cde-btn sec small\" type=\"button\" data-for=\"" $ Id $ "\" data-def=\"" $ Esc(Def) $ "\" title=\"" $ T("ResetRowHelp") $ "\">" $ Esc(Def) $ "</button>";
	}
	else
	{
		S $= "<span class=\"muted\">-</span>";
	}
	S $= "</td></tr>";
	return S;
}

// Letters only: one value of a fixed list.
static final function bool IsWord(string S)
{
	local int i, A;

	if (S == "")
	{
		return false;
	}
	for (i = 0; i < Len(S); i++)
	{
		A = Asc(Caps(Mid(S, i, 1)));
		if (A < 65 || A > 90)
		{
			return false;
		}
	}
	return true;
}

// Every preset name and the Tier picks, as suggestions for SpawnCycle.
final function string CycleChoices(CD_Survival CD)
{
	local string S;
	local int i;

	S = "<option value=\"tier:S\"/><option value=\"tier:A\"/><option value=\"tier:B\"/><option value=\"tier:C\"/><option value=\"tier:D\"/>";
	if (CD.SpawnCycleCatalog != None)
	{
		for (i = 0; i < CD.SpawnCycleCatalog.SpawnCyclePresetList.Length; i++)
		{
			S $= "<option value=\"" $ Esc(CD.SpawnCycleCatalog.SpawnCyclePresetList[i].GetName()) $ "\"/>";
		}
	}
	return S;
}

// Runs the write command of every setting whose input was edited.  Only the
// inputs that differ from the value the page showed are sent, so a change
// someone else made meanwhile is not overwritten by an untouched input.
final function ApplySettings(WebAdminQuery q, CD_Survival CD)
{
	local StructChatCommand scc;
	local string Shown, Wanted;
	local int i, Changed;

	for (i = 0; i < CD.AllSettings.Length; i++)
	{
		if (!CD.AllSettings[i].GetChatWriteCommand(scc) || scc.Names.Length == 0)
		{
			continue;
		}
		Shown = Arg(q, "o" $ i, "");
		Wanted = Arg(q, "v" $ i, Shown);
		Wanted = class'CD_SettingsCode'.static.NormalizeValue(Locs(Wanted));
		if (Wanted == "" || Wanted == class'CD_SettingsCode'.static.NormalizeValue(Locs(Shown)))
		{
			continue;
		}

		if (InStr(Wanted, " ") != INDEX_NONE)
		{
			Note(Fmt(T("SpaceMsg"), "%s", CD.AllSettings[i].GetOptionName()), true);
			continue;
		}

		CD.ChatCommander.RunAsWebAdmin(scc.Names[0] @ Wanted);
		Changed++;
		ReportSetting(CD.AllSettings[i], Wanted);
	}

	if (Changed == 0)
	{
		Note(T("NothingChangedMsg"));
	}
}

// Says whether a change took effect now, waits for the next wave, or was refused.
final function ReportSetting(CD_Setting Setting, string Wanted)
{
	local string Cur, Next;

	Cur = Locs(CurrentValue(Setting));
	Next = Locs(NextValue(Setting));
	Wanted = Locs(Wanted);

	if (Cur == Wanted)
	{
		Note(Fmt(Fmt(T("AppliedNowMsg"), "%s", Setting.GetOptionName()), "%v", Wanted));
	}
	else if (Next == Wanted)
	{
		Note(Fmt(Fmt(T("AppliedNextMsg"), "%s", Setting.GetOptionName()), "%v", Wanted));
	}
	else
	{
		Note(Fmt(Fmt(T("RejectedMsg"), "%s", Setting.GetOptionName()), "%v", Wanted), true);
	}
}

// For a command whose result is not known in advance (tier:A picks a cycle).
final function ReportChange(CD_Setting Setting, string Before, string Asked)
{
	local string Cur, Next;

	Cur = CurrentValue(Setting);
	Next = NextValue(Setting);
	if (Next ~= Before && Cur ~= Before)
	{
		Note(Fmt(Fmt(T("RejectedMsg"), "%s", Setting.GetOptionName()), "%v", Asked), true);
	}
	else if (Cur ~= Next)
	{
		Note(Fmt(Fmt(T("AppliedNowMsg"), "%s", Setting.GetOptionName()), "%v", Cur));
	}
	else
	{
		Note(Fmt(Fmt(T("AppliedNextMsg"), "%s", Setting.GetOptionName()), "%v", Next));
	}
}

final function string ProfileSection(CD_Survival CD)
{
	local string S;
	local int i;

	if (CD.ProfileVote == None)
	{
		return "";
	}
	S = "<h3 class=\"cde-h\">" $ T("ProfilesHeading") $ "</h3><p class=\"cde-p\">" $ T("ProfilesHelp") $ "</p>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("ColName") $ "</th><th>" $ T("ColDescription") $ "</th><th>" $ T("ColCode") $ "</th><th></th></tr></thead><tbody>";
	for (i = 0; i < CD.ProfileVote.Profiles.Length; i++)
	{
		S $= "<tr><td class=\"key\">" $ Esc(CD.ProfileVote.Profiles[i].Name) $ "</td><td>" $ Esc(CD.ProfileVote.Profiles[i].Description);
		S $= "</td><td class=\"code\">" $ Esc(CD.ProfileVote.Profiles[i].Code) $ "</td><td class=\"acts\">" $ FormStart(CDSettingsURL, T("ProfileDeleteConfirm"));
		S $= "<input type=\"hidden\" name=\"profile\" value=\"" $ i $ "\"/>";
		S $= "<button class=\"cde-btn small\" type=\"submit\" name=\"action\" value=\"applyprofile\" data-confirm=\"\">" $ T("ApplyNowText") $ "</button>";
		S $= Button("deleteprofile", T("DeleteText"), " sec small") $ "</form></td></tr>";
	}
	if (CD.ProfileVote.Profiles.Length == 0)
	{
		S $= "<tr><td colspan=\"4\" class=\"muted\">" $ T("NoProfilesText") $ "</td></tr>";
	}
	S $= "</tbody></table>";

	S $= FormStart(CDSettingsURL) $ "<dl class=\"cde-form\" style=\"margin-top:10px\"><dt>" $ T("SaveProfileHeading") $ "</dt><dd>";
	S $= "<input class=\"cde-in\" type=\"text\" name=\"pname\" placeholder=\"" $ T("ProfileNameLabel") $ "\"/> ";
	S $= "<input class=\"cde-in\" type=\"text\" name=\"pdesc\" style=\"width:320px\" placeholder=\"" $ T("ColDescription") $ "\"/> ";
	S $= Button("saveprofile", T("SaveText"), " small") $ "</dd></dl></form>";
	return S;
}

// Saves the settings as they will be at the next wave as a named profile
// (replacing one with the same name).
final function SaveProfile(WebAdminQuery q, CD_Survival CD)
{
	local string PName, PDesc;
	local int i;

	if (CD.ProfileVote == None)
	{
		return;
	}
	PName = Arg(q, "pname", "");
	PDesc = Repl(Arg(q, "pdesc", ""), "\"", "'");
	if (PName == "" || InStr(PName, " ") != INDEX_NONE || InStr(PName, "\"") != INDEX_NONE || InStr(PName, ",") != INDEX_NONE)
	{
		Note(T("ProfileNameMsg"), true);
		return;
	}

	i = CD.ProfileVote.FindProfile(PName);
	if (i == INDEX_NONE)
	{
		i = CD.ProfileVote.Profiles.Length;
		CD.ProfileVote.Profiles.Length = i + 1;
		CD.ProfileVote.Profiles[i].Name = PName;
		Note(Fmt(T("ProfileSavedMsg"), "%s", PName));
	}
	else
	{
		Note(Fmt(T("ProfileReplacedMsg"), "%s", CD.ProfileVote.Profiles[i].Name));
	}
	CD.ProfileVote.Profiles[i].Code = class'CD_SettingsCode'.static.Build(CD.AllSettings);
	CD.ProfileVote.Profiles[i].Description = PDesc;
	CD.ProfileVote.SaveConfig();
}

final function DeleteProfile(WebAdminQuery q, CD_Survival CD)
{
	local int i;

	i = int(Arg(q, "profile", "-1"));
	if (CD.ProfileVote == None || i < 0 || i >= CD.ProfileVote.Profiles.Length)
	{
		return;
	}
	Note(Fmt(T("ProfileDeletedMsg"), "%s", CD.ProfileVote.Profiles[i].Name));
	CD.ProfileVote.Profiles.Remove(i, 1);
	CD.ProfileVote.SaveConfig();
}

final function string CodeForms(CD_Survival CD)
{
	local string S;

	S = "<h3 class=\"cde-h\">" $ T("CodeHeading") $ "</h3>";
	S $= "<p class=\"cde-p\">" $ T("CodeHelp") $ "</p>";
	S $= "<dl class=\"cde-form\"><dt>" $ T("CodeCurrentLabel") $ "</dt><dd>";
	S $= "<textarea class=\"cde-in\" id=\"cdeCode\" rows=\"2\" readonly=\"readonly\" onclick=\"this.select()\">";
	S $= Esc(class'CD_SettingsCode'.static.Build(CD.AllSettings)) $ "</textarea>";
	S $= "<button class=\"cde-btn sec small\" type=\"button\" data-copy=\"cdeCode\" data-done=\"" $ T("CopiedText") $ "\" style=\"margin-top:6px\">" $ T("CopyText") $ "</button></dd>";
	S $= "<dt>" $ T("CodeLoadLabel") $ "</dt><dd>" $ FormStart(CDSettingsURL);
	S $= "<input class=\"cde-in wide\" type=\"text\" name=\"code\" value=\"\" placeholder=\"cde1/...\"/>";
	S $= Button("loadcode", T("LoadText")) $ "</form></dd></dl>";
	return S;
}

final function LoadCode(WebAdminQuery q, CD_Survival CD)
{
	local string Code, Msg;
	local int Loaded, Bad;

	Code = Arg(q, "code", "");
	if (Code == "")
	{
		return;
	}
	Loaded = CD.ChatCommander.LoadSettingsCodeAsWebAdmin(Code, Bad);
	if (Loaded == 0)
	{
		Note(T("CodeEmptyMsg"), true);
		return;
	}
	Msg = Fmt(T("CodeLoadedMsg"), "%n", Loaded);
	if (Bad > 0)
	{
		Msg $= Fmt(T("CodeSkippedMsg"), "%b", Bad);
	}
	Note(Msg);
}

/* ==============================================================================================================================
 *	CD cycles
 * ============================================================================================================================== */

function handleCycles(WebAdminQuery q)
{
	local CD_Survival CD;
	local CD_SpawnCycleCatalog Catalog;
	local CD_CycleScorer.CycleScore Score;
	local array<string> Defs;
	local string S, CycleName, Next, Lens, Row;
	local int i, Budget, Scored, Total, Setting;
	local bool bPlay;

	CD = GetCD();
	if (CD == None || CD.SpawnCycleCatalog == None)
	{
		SendNotRunning(q, "MenuCycles", "MenuCyclesDesc", CyclesURL);
		return;
	}
	Catalog = CD.SpawnCycleCatalog;
	Setting = FindSetting(CD, "SpawnCycle");

	if (Arg(q, "action") == "use" && Setting != INDEX_NONE)
	{
		CycleName = Arg(q, "cycle", "");
		if (Catalog.FindPresetIndex(CycleName) != INDEX_NONE)
		{
			Next = NextValue(CD.AllSettings[Setting]);
			CD.ChatCommander.RunAsWebAdmin("!cdsc " $ CycleName);
			ReportChange(CD.AllSettings[Setting], Next, CycleName);
		}
	}

	// Score a few more cycles on each request (the engine stops a script that
	// loops too long); the page reloads itself until all are scored.
	Total = Catalog.SpawnCyclePresetList.Length;
	Budget = CYCLE_SCORE_BUDGET;
	for (i = 0; i < Total; i++)
	{
		if (Catalog.IsPresetScored(i))
		{
			Scored++;
		}
		else if (Budget > 0)
		{
			Catalog.GetPresetScore(i, Score);
			Budget--;
			Scored++;
		}
	}
	if (Scored < Total)
	{
		Note(Fmt(Fmt(T("ScoringText"), "%n", Scored), "%t", Total));
	}

	Next = (Setting != INDEX_NONE) ? NextValue(CD.AllSettings[Setting]) : CD.SpawnCycle;

	SendHeader(q, "MenuCycles", "MenuCyclesDesc", CyclesURL);
	S = "<p class=\"cde-p\">" $ T("CyclesIntro") $ "</p><div class=\"cde-bar\">";
	S $= "<span><button class=\"cde-btn small sec on\" type=\"button\" data-tierf=\"\">" $ T("AllTiersText") $ "</button>";
	S $= "<button class=\"cde-btn small sec\" type=\"button\" data-tierf=\"S\">S</button><button class=\"cde-btn small sec\" type=\"button\" data-tierf=\"A\">A</button>";
	S $= "<button class=\"cde-btn small sec\" type=\"button\" data-tierf=\"B\">B</button><button class=\"cde-btn small sec\" type=\"button\" data-tierf=\"C\">C</button>";
	S $= "<button class=\"cde-btn small sec\" type=\"button\" data-tierf=\"D\">D</button></span>";
	S $= "<input class=\"cde-in find\" type=\"search\" id=\"cdeCFind\" placeholder=\"" $ T("SearchCyclesPlaceholder") $ "\"/>";
	S $= "<label class=\"cde-check\"><input type=\"checkbox\" id=\"cdeCPlay\" checked=\"checked\"/> " $ T("PlayableOnlyText") $ " (" $ ListItem(T("LengthNames"), CD.GameLength) $ ")</label>";
	S $= "<span class=\"muted\">" $ Repl(T("CycleCountText"), "%n", "<span id=\"cdeCCount\">" $ Total $ "</span>") $ "</span></div>";
	S $= "<table class=\"cde-t\" id=\"cdeCycles\"><thead><tr><th data-sort=\"\" data-num=\"\">" $ T("ColTier") $ "</th><th data-sort=\"\">" $ T("ColCycle");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColScore") $ "</th><th>" $ T("ColLengths");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColZeds") $ "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColLarge");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColPeak");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColPlayed") $ "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColWinRate");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColDeathsPerMatch") $ "</th><th data-sort=\"\" data-num=\"\" class=\"num\">" $ T("ColRating");
	S $= "</th><th data-sort=\"\">" $ T("ColAuthor");
	S $= "</th><th data-sort=\"\">" $ T("ColDate") $ "</th><th></th></tr></thead><tbody>";
	q.response.SendText(S);

	for (i = 0; i < Total; i++)
	{
		CycleName = Catalog.SpawnCyclePresetList[i].GetName();
		Lens = "";
		Catalog.SpawnCyclePresetList[i].GetShortSpawnCycleDefs(Defs);
		Lens $= LengthBadge("S", Defs.Length > 0);
		bPlay = (CD.GameLength == 0 && Defs.Length > 0);
		Catalog.SpawnCyclePresetList[i].GetNormalSpawnCycleDefs(Defs);
		Lens $= LengthBadge("M", Defs.Length > 0);
		bPlay = bPlay || (CD.GameLength == 1 && Defs.Length > 0);
		Catalog.SpawnCyclePresetList[i].GetLongSpawnCycleDefs(Defs);
		Lens $= LengthBadge("L", Defs.Length > 0);
		bPlay = bPlay || (CD.GameLength == 2 && Defs.Length > 0);

		if (!(Catalog.IsPresetScored(i) && Catalog.GetPresetScore(i, Score)))
		{
			Score.bValid = false;
		}

		Row = "<tr data-tier=\"" $ (Score.bValid ? Esc(Score.Tier) : "") $ "\" data-play=\"" $ (bPlay ? "1" : "0") $ "\"" $ ((CycleName ~= Next) ? " class=\"cur\"" : "") $ ">";
		if (Score.bValid)
		{
			Row $= "<td data-v=\"" $ TierRank(Score.Tier) $ "\"><span class=\"tier\">" $ Esc(Score.Tier) $ "</span></td><td class=\"key\">" $ Esc(CycleName);
			Row $= "</td><td class=\"num\">" $ class'CD_CycleScorer'.static.FormatScore(Score.Score) $ "</td><td class=\"val\">" $ Lens;
			Row $= "</td><td class=\"num\">" $ Score.TotalZeds $ "</td><td class=\"num\">" $ class'CD_CycleScorer'.static.FormatScore(Score.LargePct);
			Row $= "</td><td class=\"num\">" $ Score.PeakLarge $ "</td>";
		}
		else
		{
			Row $= "<td data-v=\"9\" class=\"muted\">-</td><td class=\"key\">" $ Esc(CycleName) $ "</td><td class=\"num muted\">-</td><td class=\"val\">" $ Lens;
			Row $= "</td><td class=\"num muted\">-</td><td class=\"num muted\">-</td><td class=\"num muted\">-</td>";
		}
		Row $= MeasuredCells(CD, CycleName);
		Row $= "<td>" $ Esc(Catalog.SpawnCyclePresetList[i].GetAuthor()) $ "</td><td class=\"mono\">" $ Esc(Catalog.SpawnCyclePresetList[i].GetDate()) $ "</td><td class=\"acts\">";
		if (CycleName ~= Next)
		{
			Row $= "<span class=\"staged\">" $ T("InUseText") $ "</span>";
		}
		else if (bPlay)
		{
			Row $= FormStart(CyclesURL) $ "<input type=\"hidden\" name=\"cycle\" value=\"" $ Esc(CycleName) $ "\"/>" $ Button("use", T("UseText"), " small") $ "</form>";
		}
		Row $= "</td></tr>";
		q.response.SendText(Row);
	}

	S = "</tbody></table>";
	S $= "<script type=\"text/javascript\">(function(){var t=document.getElementById('cdeCycles');if(!t)return;";
	S $= "var q=document.getElementById('cdeCFind'),p=document.getElementById('cdeCPlay'),c=document.getElementById('cdeCCount'),tier='';";
	S $= "try{if(localStorage.getItem('cdeCPlay')=='0')p.checked=false;}catch(e){}";
	S $= "function filt(){var s=(q.value||'').toLowerCase(),n=0;cdeRows(t).forEach(function(r){var ok=(!s||r.textContent.toLowerCase().indexOf(s)>=0)";
	S $= "&&(!tier||r.getAttribute('data-tier')==tier)&&(!p.checked||r.getAttribute('data-play')=='1');r.style.display=ok?'':'none';if(ok)n++;});if(c)c.textContent=n;}";
	S $= "Array.prototype.forEach.call(document.querySelectorAll('[data-tierf]'),function(b){b.onclick=function(){tier=b.getAttribute('data-tierf');";
	S $= "Array.prototype.forEach.call(document.querySelectorAll('[data-tierf]'),function(x){x.classList.toggle('on',x==b);});filt();};});";
	S $= "q.addEventListener('input',filt);p.addEventListener('change',function(){try{localStorage.setItem('cdeCPlay',p.checked?'1':'0');}catch(e){}filt();});filt();";
	S $= "var h=t.tHead.rows[0].cells[2];h.click();h.click();";
	if (Scored < Total)
	{
		S $= "setTimeout(function(){location.href=location.pathname;},300);";
	}
	S $= "})();</script>";
	q.response.SendText(S);
	SendFooter(q);
}

/* Played, won, deaths per match and rating (#25) for the room's length, "-" with no record */
function string MeasuredCells(CD_Survival CD, string CycleName)
{
	local int k;
	local CD_CycleStats.CycleStatRec R;

	k = (CD.CycleStats != None) ? CD.CycleStats.Find(CycleName, CD.GameLength) : INDEX_NONE;
	if (k == INDEX_NONE || CD.CycleStats.Stats[k].Matches == 0 && CD.CycleStats.Stats[k].RatingCount == 0)
	{
		return "<td class=\"num muted\" data-v=\"-1\">-</td><td class=\"num muted\" data-v=\"-1\">-</td><td class=\"num muted\" data-v=\"-1\">-</td><td class=\"num muted\" data-v=\"-1\">-</td>";
	}
	R = CD.CycleStats.Stats[k];
	return "<td class=\"num\">" $ R.Matches $ "</td><td class=\"num\">" $ (R.Matches > 0 ? Round(100.f * class'CD_CycleStats'.static.WinRate(R)) $ "%" : "-")
		$ "</td><td class=\"num\">" $ (R.Matches > 0 ? class'CD_CycleScorer'.static.FormatScore(class'CD_CycleStats'.static.AvgDeaths(R)) : "-")
		$ "</td><td class=\"num\">" $ (R.RatingCount > 0 ? class'CD_CycleScorer'.static.FormatScore(class'CD_CycleStats'.static.AvgRating(R)) $ " (" $ R.RatingCount $ ")" : "-") $ "</td>";
}

static final function string LengthBadge(string Letter, bool bHas)
{
	return "<span class=\"len" $ (bHas ? " y" : "") $ "\">" $ Letter $ "</span>";
}

// S first when sorting by Tier.
static final function int TierRank(string Tier)
{
	local int i;

	i = InStr("SABCD", Caps(Tier));
	return (i == INDEX_NONE) ? 9 : i;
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
	local string S, Team, Csv;
	local int i, j, Keep, Shown;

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

	SendHeader(q, "MenuRecords", "MenuRecordsDesc", StatsBoardURL);
	q.response.SendText("<p class=\"cde-p\">" $ Fmt(T("RecordsIntro"), "%n", Keep) $ "</p>");

	S = "<div class=\"cde-bar\"><input class=\"cde-in find\" type=\"search\" id=\"cdeRFind\" placeholder=\"" $ T("FilterRecordsPlaceholder") $ "\"/>";
	S $= "<span class=\"muted\"><span id=\"cdeRCount\">" $ Records.Length $ "</span> / " $ Records.Length $ "</span>";
	S $= "<button class=\"cde-btn sec small\" type=\"button\" id=\"cdeCsv\">" $ T("ExportCsvText") $ "</button></div>";
	S $= "<table class=\"cde-t\" id=\"cdeRec\"><thead><tr><th data-sort=\"\">" $ T("ColTime") $ "</th><th data-sort=\"\">" $ T("ColMap") $ "</th><th data-sort=\"\">" $ T("ColCycle");
	S $= "</th><th data-sort=\"\" data-num=\"\" class=\"num\">MM</th><th>" $ T("ColOther") $ "</th><th>" $ T("ColTeam") $ "</th></tr></thead><tbody>";
	q.response.SendText(S);

	// Newest first.
	for (i = Records.Length - 1; i >= 0; i--)
	{
		ParseStringIntoArray(Records[i], Fields, "|", true);
		if (Fields.Length < 4)
		{
			continue;
		}
		Team = "";
		Csv = "";
		for (j = 5; j < Fields.Length; j++)
		{
			if (Left(Fields[j], 1) != "#")
			{
				Team $= TeamMember(Fields[j], Csv);
			}
		}
		S = "<tr><td class=\"mono\">" $ Esc(Fields[0]) $ "</td><td class=\"key\">" $ Esc(Fields[1]) $ "</td><td class=\"key\">" $ Esc(Fields[2]);
		S $= "</td><td class=\"num\">" $ Esc(Fields[3]) $ "</td><td data-csv=\"" $ Esc((Fields.Length > 4) ? Fields[4] : "") $ "\">" $ ((Fields.Length > 4) ? SettingChips(Fields[4]) : "");
		S $= "</td><td data-csv=\"" $ Csv $ "\">" $ Team $ "</td></tr>";
		q.response.SendText(S);
		Shown++;
	}
	if (Shown == 0)
	{
		q.response.SendText("<tr><td colspan=\"6\" class=\"muted\">" $ T("NoRecordsText") $ "</td></tr>");
	}
	q.response.SendText("</tbody></table>");

	// Filter, count and CSV (with a BOM so spreadsheet programs read UTF-8).
	S = "<script type=\"text/javascript\">(function(){var t=document.getElementById('cdeRec'),q=document.getElementById('cdeRFind');if(!t||!q)return;";
	S $= "q.addEventListener('input',function(){var s=q.value.toLowerCase(),n=0;cdeRows(t).forEach(function(r){if(r.cells.length<2)return;";
	S $= "var ok=!s||r.textContent.toLowerCase().indexOf(s)>=0;r.style.display=ok?'':'none';if(ok)n++;});document.getElementById('cdeRCount').textContent=n;});";
	S $= "document.getElementById('cdeCsv').onclick=function(){var rows=[];Array.prototype.forEach.call(t.rows,function(r){if(r.style.display=='none'||r.cells.length<2)return;";
	S $= "rows.push(Array.prototype.map.call(r.cells,function(c){var v=c.hasAttribute('data-csv')?c.getAttribute('data-csv'):c.textContent;";
	S $= "return '\"'+v.trim().split('\"').join('\"\"')+'\"';}).join(','));});";
	S $= "var b=new Blob([String.fromCharCode(65279)+rows.join(String.fromCharCode(13,10))],{type:'text/csv'}),a=document.createElement('a');";
	S $= "a.href=URL.createObjectURL(b);a.download='cd-records.csv';document.body.appendChild(a);a.click();a.remove();};})();</script>";
	q.response.SendText(S);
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
	return (S == "") ? "<span class=\"muted\">" $ T("DefaultSettingsText") $ "</span>" : S;
}

// "ID : Perk" or "ID : Perk : Name" -> "Name Perk", the ID in the tooltip.
// Csv gets "Name (Perk); ..." for the CSV export.
final function string TeamMember(string Entry, out string Csv)
{
	local string ID, Perk, PlayerName;
	local int p;

	p = InStr(Entry, " : ");
	if (p == INDEX_NONE)
	{
		Csv $= ((Csv != "") ? "; " : "") $ Esc(Entry);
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
	if (PlayerName == "")
	{
		PlayerName = ID;
	}
	Csv $= ((Csv != "") ? "; " : "") $ Esc(PlayerName $ " (" $ Perk $ ") " $ ID);
	return "<span class=\"chip\" title=\"" $ Esc(ID) $ "\">" $ Esc(PlayerName) $ " <span class=\"staged\">" $ Esc(Perk) $ "</span></span>";
}

/* ==============================================================================================================================
 *	CD chat: chat log and moderation (ROADMAP #33)
 * ============================================================================================================================== */

// Every chat line, join and leave (CD_ChatLog) with the player's Steam ID, so an
// admin can find out who said what after they left or the map changed.  The page
// script (CDEvolved/Web/cde-chat.js) filters the lines, flags the ones with a word
// of the flag list, sums up each player and shows a line's context; the actions
// (mute, kick, ban, flag words) post back here.
function handleChat(WebAdminQuery q)
{
	local CD_Survival CD;
	local CD_ChatLog ChatLog;
	local CD_ChatTranslator TR;
	local array<string> Lines, F, Words;
	local string Action, ID, PName, Who, S;
	local int i, n;

	CD = GetCD();
	ChatLog = (CD != None) ? CD.ChatLog : None;
	if (ChatLog == None)
	{
		ChatLog = new class'CD_ChatLog';
	}
	TR = (CD != None) ? CD.ChatTranslator : None;

	Action = Arg(q, "action");
	ID = Arg(q, "id");
	PName = Arg(q, "name");
	Who = (q.user != None) ? q.user.getUsername() : "WebAdmin";
	switch (Action)
	{
		case "mute":
		case "unmute":
			if (ID != "")
			{
				ChatLog.SetMuted(ID, Action == "mute");
				ChatLog.Add("A", ID, PName, Action $ " " $ Who);
				Note(Fmt(T(Action == "mute" ? "ChatMutedNote" : "ChatUnmutedNote"), "%s", PName != "" ? PName : ID));
			}
			break;
		case "kick":
			if (KickID(ID))
			{
				ChatLog.Add("A", ID, PName, "kick " $ Who);
				Note(Fmt(T("ChatKickedNote"), "%s", PName != "" ? PName : ID));
			}
			else
			{
				Note(Fmt(T("ChatNotOnline"), "%s", PName != "" ? PName : ID), true);
			}
			break;
		case "ban":
		case "unban":
			if (SetBanned(ID, Action == "ban"))
			{
				ChatLog.Add("A", ID, PName, Action $ " " $ Who);
				Note(Fmt(T(Action == "ban" ? "ChatBannedNote" : "ChatUnbannedNote"), "%s", PName != "" ? PName : ID));
			}
			else
			{
				Note(T("ChatBadId"), true);
			}
			break;
		case "words":
			ParseStringIntoArray(Repl(Arg(q, "words"), Chr(13), ""), F, Chr(10), true);
			for (i = 0; i < F.Length; i++)
			{
				S = TrimText(F[i]);
				if (S != "")
				{
					Words.AddItem(S);
				}
			}
			ChatLog.AutoMuteFlags = Max(0, int(Arg(q, "automute", "0")));
			ChatLog.SetFlagWords(Words);
			Note(T("ChatWordsSaved"));
			break;
		case "rules":
			ParseStringIntoArray(Repl(Arg(q, "rules"), Chr(13), ""), F, Chr(10), true);
			for (i = 0; i < F.Length; i++)
			{
				S = TrimText(F[i]);
				if (S != "")
				{
					Words.AddItem(S);
				}
			}
			ChatLog.SetRules(Words);
			Note(T("ChatRulesSaved"));
			break;
		case "translate":
			if (TR != None)
			{
				SaveTranslator(q, TR);
			}
			break;
		case "trclearkey":
			if (TR != None)
			{
				TR.APIKey = "";
				TR.SaveConfig();
				TR.Apply(false);
				Note(T("TrKeyCleared"));
			}
			break;
	}

	SendHeader(q, "MenuChat", "MenuChatDesc", ChatURL);
	q.response.SendText("<p class=\"cde-p\">" $ Fmt(T("ChatIntro"), "%n", ChatLog.Limit()) $ "</p>");
	if (ChatLog.bDisabled)
	{
		q.response.SendText("<div class=\"cde-note warn\">" $ T("ChatDisabled") $ "</div>");
	}

	S = "<h3 class=\"cde-h\">" $ T("ChatPlayersHead") $ "</h3><div id=\"cdeChatPlayers\"></div>";
	S $= "<h3 class=\"cde-h\" id=\"cdeChatHead\">" $ T("ChatLinesHead") $ "</h3>";
	S $= "<div class=\"cde-bar\"><input class=\"cde-in find\" type=\"search\" id=\"cdeCFind\" placeholder=\"" $ T("ChatFindPlaceholder") $ "\"/>";
	S $= "<select class=\"cde-in\" id=\"cdeCKind\"><option value=\"all\">" $ T("ChatShowAll") $ "</option><option value=\"chat\">" $ T("ChatShowChat");
	S $= "</option><option value=\"flag\">" $ T("ChatShowFlagged") $ "</option><option value=\"report\">" $ T("ChatShowReports") $ "</option></select>";
	S $= "<span id=\"cdeCWho\" style=\"display:none\">" $ T("ChatPlayerFilter") $ " <span class=\"chip\" id=\"cdeCWhoName\"></span>";
	S $= "<button class=\"cde-btn sec small\" type=\"button\" id=\"cdeCWhoClear\">" $ T("ChatClear") $ "</button></span>";
	S $= "<span id=\"cdeCCtx\" style=\"display:none\"><span id=\"cdeCCtxText\"></span> <button class=\"cde-btn sec small\" type=\"button\" id=\"cdeCBack\">" $ T("ChatBack") $ "</button></span>";
	S $= "<span class=\"muted\" id=\"cdeCCount\"></span>";
	S $= "<button class=\"cde-btn sec small\" type=\"button\" id=\"cdeCCsv\">" $ T("ExportCsvText") $ "</button></div>";
	S $= "<table class=\"cde-t chat\" id=\"cdeChat\"><thead><tr><th>" $ T("ColTime") $ "</th><th>" $ T("ColMap") $ "</th><th>" $ T("ColName");
	S $= "</th><th>" $ T("ChatColMessage") $ "</th><th></th></tr></thead><tbody></tbody></table>";
	q.response.SendText(S);

	// flag words
	S = "<h3 class=\"cde-h\">" $ T("ChatWordsHead") $ "</h3>" $ FormStart(ChatURL) $ "<input type=\"hidden\" name=\"action\" value=\"words\"/>";
	S $= "<p class=\"cde-p\">" $ T("ChatWordsHelp") $ "</p><textarea class=\"cde-in\" name=\"words\" rows=\"6\">";
	for (i = 0; i < ChatLog.FlagWords.Length; i++)
	{
		S $= Esc(ChatLog.FlagWords[i]) $ "&#10;";
	}
	S $= "</textarea><div class=\"cde-bar\" style=\"margin-top:8px\"><label>" $ T("ChatAutoMute");
	S $= " <input class=\"cde-in\" style=\"width:70px\" type=\"number\" min=\"0\" max=\"99\" name=\"automute\" value=\"" $ ChatLog.AutoMuteFlags $ "\"/></label></div>";
	S $= "<button class=\"cde-btn\" type=\"submit\">" $ T("SaveText") $ "</button></form>";

	// server rules (!cdrules)
	S $= "<h3 class=\"cde-h\">" $ T("ChatRulesHead") $ "</h3>" $ FormStart(ChatURL) $ "<input type=\"hidden\" name=\"action\" value=\"rules\"/>";
	S $= "<p class=\"cde-p\">" $ T("ChatRulesHelp") $ "</p><textarea class=\"cde-in\" name=\"rules\" rows=\"6\">";
	for (i = 0; i < ChatLog.Rules.Length; i++)
	{
		S $= Esc(class'CD_ChatLog'.static.Dec(ChatLog.Rules[i])) $ "&#10;";
	}
	S $= "</textarea><button class=\"cde-btn\" type=\"submit\">" $ T("SaveText") $ "</button></form>";
	if (TR != None)
	{
		S $= TranslatorForm(TR);
	}
	S $= "<form id=\"cdeCAct\" method=\"post\" action=\"" $ webadmin.Path $ ChatURL $ "\" style=\"display:none\"><input type=\"hidden\" name=\"action\"/><input type=\"hidden\" name=\"id\"/><input type=\"hidden\" name=\"name\"/></form>";
	S $= "<style type=\"text/css\">.cde table.chat tr.flag td{background:rgba(217,83,79,.12)}.cde table.chat tr.ev td{color:#999}";
	S $= ".cde mark{background:#d9534f;color:#fff;padding:0 2px}.cde .chip.on{border-color:#5aa469;color:#9fd8a8}";
	S $= ".cde td.acts2{white-space:nowrap;width:1%}.cde td.acts2 button{margin:0 4px 0 0}#cdeChatPlayers td.acts2{white-space:normal;min-width:170px}#cdeChatPlayers td.acts2 button{margin:2px 4px 2px 0}.cde button.cde-btn.small{padding:3px 10px;font-size:12px;margin:0}";
	S $= ".cde button.cde-btn.danger{background:#d9534f;color:#fff}</style>";
	q.response.SendText(S);

	// the data for the page script
	S = "<script type=\"text/javascript\">window.CDE_CHAT={url:'" $ webadmin.Path $ ChatURL $ "',t:{" $ ChatTexts() $ "},";
	S $= "online:[" $ JsIdList(OnlineIDs()) $ "],muted:[" $ JsIdList(ChatLog.MutedIDs) $ "],banned:[" $ JsIdList(BannedIDList()) $ "],words:[";
	for (i = 0; i < ChatLog.FlagWords.Length; i++)
	{
		S $= ((i > 0) ? "," : "") $ "\"" $ JsStr(ChatLog.FlagWords[i]) $ "\"";
	}
	S $= "],lines:[";
	q.response.SendText(S);
	ChatLog.GetLines(Lines);
	S = "";
	for (i = 0; i < Lines.Length; i++)
	{
		ParseStringIntoArray(Lines[i], F, "|", false);
		if (F.Length < 7 || F[0] != "v1")
		{
			continue;
		}
		S $= ((n > 0) ? "," : "") $ "[\"" $ class'CD_ChatLog'.static.FieldToJs(F[1]) $ "\",\"" $ F[2] $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[3]);
		S $= "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[4]) $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[5]) $ "\",\"" $ class'CD_ChatLog'.static.FieldToJs(F[6]) $ "\"]";
		n++;
		if (n % 50 == 0)
		{
			q.response.SendText(S);
			S = "";
		}
	}
	q.response.SendText(S $ "]};</script>");
	q.response.SendText("<script type=\"text/javascript\" src=\"" $ webadmin.Path $ "/cde/chat.js?v=" $ class'CD_WebDict'.default.Version $ "\"></script>");
	SendFooter(q);
}

final function string ChatTexts()
{
	local string S;

	S = "steam:'" $ JsText(T("ChatSteam")) $ "',none:'" $ JsText(T("ChatNoLines")) $ "',colPlayer:'" $ JsText(T("ColName"));
	S $= "',colLines:'" $ JsText(T("ChatColLines")) $ "',colFlagged:'" $ JsText(T("ChatColFlagged")) $ "',colLast:'" $ JsText(T("ChatColLastSeen"));
	S $= "',colStatus:'" $ JsText(T("ColStatus")) $ "',online:'" $ JsText(T("ChatOnline")) $ "',mutedTag:'" $ JsText(T("ChatMutedTag"));
	S $= "',bannedTag:'" $ JsText(T("ChatBannedTag")) $ "',hiddenTip:'" $ JsText(T("ChatHiddenTip")) $ "',joined:'" $ JsText(T("ChatJoined"));
	S $= "',left:'" $ JsText(T("ChatLeft")) $ "',btnLines:'" $ JsText(T("ChatBtnLines")) $ "',btnContext:'" $ JsText(T("ChatBtnContext"));
	S $= "',btnMute:'" $ JsText(T("ChatBtnMute")) $ "',btnUnmute:'" $ JsText(T("ChatBtnUnmute")) $ "',btnKick:'" $ JsText(T("ChatBtnKick"));
	S $= "',btnBan:'" $ JsText(T("ChatBtnBan")) $ "',btnUnban:'" $ JsText(T("ChatBtnUnban")) $ "',confirmBan:'" $ JsText(T("ChatConfirmBan"));
	S $= "',confirmKick:'" $ JsText(T("ChatConfirmKick")) $ "',contextOf:'" $ JsText(T("ChatContextOf")) $ "',evMute:'" $ JsText(T("ChatEvMute"));
	S $= "',evUnmute:'" $ JsText(T("ChatEvUnmute")) $ "',evAutomute:'" $ JsText(T("ChatEvAutomute")) $ "',evKick:'" $ JsText(T("ChatEvKick"));
	S $= "',evBan:'" $ JsText(T("ChatEvBan")) $ "',evUnban:'" $ JsText(T("ChatEvUnban")) $ "',reportTag:'" $ JsText(T("ChatReportTag"));
	S $= "',reportOf:'" $ JsText(T("ChatReportOf")) $ "',reportedTag:'" $ JsText(T("ChatReportedTag")) $ "'";
	return S;
}

final function array<string> OnlineIDs()
{
	local array<string> IDs;
	local PlayerController PC;
	local string ID;

	if (xVH != None)
	{
		foreach xVH.WorldInfo.AllControllers(class'PlayerController', PC)
		{
			ID = class'CD_ChatLog'.static.IdOf(PC.PlayerReplicationInfo);
			if (ID != "")
			{
				IDs.AddItem(ID);
			}
		}
	}
	return IDs;
}

final function array<string> BannedIDList()
{
	local array<string> IDs;
	local AccessControl AC;
	local UniqueNetId NetId;
	local int i;

	AC = (xVH != None) ? xVH.WorldInfo.Game.AccessControl : None;
	if (AC != None)
	{
		for (i = 0; i < AC.BannedIDs.Length; i++)
		{
			NetId = AC.BannedIDs[i];
			IDs.AddItem(class'OnlineSubsystem'.static.UniqueNetIdToString(NetId));
		}
	}
	return IDs;
}

final function PlayerController OnlinePC(string ID)
{
	local PlayerController PC;

	if (xVH != None && ID != "")
	{
		foreach xVH.WorldInfo.AllControllers(class'PlayerController', PC)
		{
			if (class'CD_ChatLog'.static.IdOf(PC.PlayerReplicationInfo) == ID)
			{
				return PC;
			}
		}
	}
	return None;
}

final function bool KickID(string ID)
{
	local PlayerController PC;
	local AccessControl AC;

	PC = OnlinePC(ID);
	AC = (xVH != None) ? xVH.WorldInfo.Game.AccessControl : None;
	if (PC == None || AC == None)
	{
		return false;
	}
	AC.KickPlayer(PC, AC.DefaultKickReason);
	return true;
}

// The game's own ban list (the WebAdmin's Bans page shows the same list).
final function bool SetBanned(string ID, bool bBan)
{
	local AccessControl AC;
	local UniqueNetId NetId, Each;
	local PlayerController PC;
	local int i;

	AC = (xVH != None) ? xVH.WorldInfo.Game.AccessControl : None;
	if (AC == None || ID == "" || !class'OnlineSubsystem'.static.StringToUniqueNetId(ID, NetId))
	{
		return false;
	}
	for (i = AC.BannedIDs.Length - 1; i >= 0; i--)
	{
		Each = AC.BannedIDs[i];
		if (class'OnlineSubsystem'.static.UniqueNetIdToString(Each) == ID)
		{
			if (bBan)
			{
				break;
			}
			AC.BannedIDs.Remove(i, 1);
		}
	}
	if (bBan && i < 0)
	{
		AC.BannedIDs.AddItem(NetId);
	}
	AC.SaveConfig();
	if (bBan)
	{
		PC = OnlinePC(ID);
		if (PC != None)
		{
			AC.KickPlayer(PC, AC.DefaultKickReason);
		}
	}
	return true;
}

static final function string JsIdList(array<string> IDs)
{
	local string S;
	local int i;

	for (i = 0; i < IDs.Length; i++)
	{
		S $= ((i > 0) ? "," : "") $ "\"" $ JsStr(IDs[i]) $ "\"";
	}
	return S;
}

// Any text as the inside of a JavaScript "..." string, ASCII only.
static final function string JsStr(string S)
{
	local string R, C;
	local int i, A;

	for (i = 0; i < Len(S); i++)
	{
		C = Mid(S, i, 1);
		A = Asc(C);
		if (A == 34 || A == 92)
		{
			R $= "\\" $ C;
		}
		else if (A < 32 || A > 126 || A == 60)
		{
			R $= "\\u" $ class'CD_StatsWeb'.static.HexDigits(A, 4);
		}
		else
		{
			R $= C;
		}
	}
	return R;
}

static final function string TrimText(string S)
{
	while (Left(S, 1) == " " || Left(S, 1) == Chr(9))
	{
		S = Mid(S, 1);
	}
	while (Right(S, 1) == " " || Right(S, 1) == Chr(9))
	{
		S = Left(S, Len(S) - 1);
	}
	return S;
}

// Chat translation (CD_ChatTranslator): on/off, the service and its key.  The key
// is never shown: an empty key field keeps the saved one.
final function string TranslatorForm(CD_ChatTranslator TR)
{
	local string S, StateText;

	if (TR.IsActive())
	{
		StateText = Fmt(T("TrOnText"), "%s", TR.ServiceName());
	}
	else if (TR.bEnabled)
	{
		StateText = Fmt(T("TrNoKeyText"), "%s", TR.ServiceName());
	}
	else
	{
		StateText = T("TrOffText");
	}
	S = "<h3 class=\"cde-h\">" $ T("TrHead") $ "</h3><p class=\"cde-p\">" $ T("TrHelp") $ "</p>";
	S $= "<p class=\"cde-p\">" $ StateText $ "</p>";
	S $= FormStart(ChatURL) $ "<dl class=\"cde-form\">";
	S $= "<dt></dt><dd><label class=\"cde-check\"><input type=\"checkbox\" name=\"tren\" value=\"1\"" $ (TR.bEnabled ? " checked=\"checked\"" : "") $ "/> " $ T("TrEnable") $ "</label></dd>";
	S $= "<dt>" $ T("TrProvider") $ "</dt><dd><select class=\"cde-in\" name=\"trprov\" style=\"width:auto\">";
	S $= TrOption("mymemory", "MyMemory", TR.IsMyMemory()) $ TrOption("google", "Google Cloud Translation", TR.IsGoogle()) $ TrOption("azure", "Azure Translator", TR.IsAzure());
	S $= "</select></dd>";
	S $= "<dt>" $ T("TrKeyLabel") $ "</dt><dd><input class=\"cde-in wide\" type=\"password\" name=\"trkey\" value=\"\" autocomplete=\"off\"";
	S $= (TR.APIKey != "") ? " placeholder=\"" $ T("TrKeySet") $ "\"" : "";
	S $= "/></dd>";
	S $= "<dt>" $ T("TrRegionLabel") $ "</dt><dd><input class=\"cde-in\" type=\"text\" name=\"trregion\" value=\"" $ Esc(TR.Region) $ "\" placeholder=\"japaneast\"/></dd>";
	S $= "<dt>" $ T("TrEmailLabel") $ "</dt><dd><input class=\"cde-in wide\" type=\"email\" name=\"tremail\" value=\"" $ Esc(TR.ContactEmail) $ "\"/></dd>";
	S $= "<dt></dt><dd>" $ Button("translate", T("SaveText"));
	if (TR.APIKey != "")
	{
		S $= " " $ Button("trclearkey", T("TrClearKey"), " sec");
	}
	S $= "</dd></dl></form>";
	return S;
}

final function string TrOption(string Value, string Label, bool bSelected)
{
	return "<option value=\"" $ Value $ "\"" $ (bSelected ? " selected=\"selected\"" : "") $ ">" $ Label $ "</option>";
}

final function SaveTranslator(WebAdminQuery q, CD_ChatTranslator TR)
{
	local string Prov, Key;
	local bool bWasActive;

	bWasActive = TR.IsActive();
	Prov = Locs(Arg(q, "trprov", "mymemory"));
	TR.Provider = (Prov == "google" || Prov == "azure") ? Prov : "mymemory";
	Key = TrimText(Arg(q, "trkey", ""));
	if (Key != "")
	{
		TR.APIKey = Key;
	}
	TR.Region = TrimText(Arg(q, "trregion", ""));
	TR.ContactEmail = TrimText(Arg(q, "tremail", ""));
	TR.bEnabled = (Arg(q, "tren") == "1");
	TR.SaveConfig();
	// Turned on now: the players in the game are asked for their language and told
	TR.Apply(!bWasActive);
	if (TR.bEnabled && !TR.IsActive())
	{
		Note(Fmt(T("TrNoKeyText"), "%s", TR.ServiceName()), true);
	}
	else
	{
		Note(T("TrSaved"));
	}
}

/* ==============================================================================================================================
 *	CD leaderboard (ROADMAP #13)
 * ============================================================================================================================== */

// Rankings from the records of cleared runs (CD_Leaderboard): the hardest
// clears by challenge score, and the fastest clears of each set of settings
// (cycle, MM, WSF, difficulty, length) by wave time.  Below them, the
// Discord notice: off until the server owner sets a webhook here.
function handleLeaderboard(WebAdminQuery q)
{
	local CD_Survival CD;
	local CD_Leaderboard LB;
	local array<CD_Leaderboard.LBEntry> All, L, G;
	local array<string> Groups;
	local string S, Act, URL, Key, Cur, Sel;
	local int i, k, Unranked, NoData;

	CD = GetCD();
	if (CD == None || CD.Leaderboard == None)
	{
		SendNotRunning(q, "MenuLeaderboard", "MenuLeaderboardDesc", LeaderboardURL);
		return;
	}
	LB = CD.Leaderboard;

	Act = Arg(q, "action");
	if (Act == "discord")
	{
		URL = Arg(q, "webhook", "");
		if (URL != "" && !(Left(URL, 8) ~= "https://" || Left(URL, 7) ~= "http://"))
		{
			Note(T("DiscordBadUrlText"), true);
		}
		else
		{
			if (URL != "")
			{
				LB.DiscordWebhookURL = URL;
			}
			LB.bDiscordRankedOnly = (Arg(q, "rankedonly") == "1");
			LB.SaveConfig();
			Note(T(LB.DiscordWebhookURL != "" ? "DiscordSavedText" : "DiscordClearedText"));
		}
	}
	else if (Act == "discordoff")
	{
		LB.DiscordWebhookURL = "";
		LB.SaveConfig();
		Note(T("DiscordClearedText"));
	}
	else if (Act == "discordtest" && LB.DiscordWebhookURL != "")
	{
		LB.PostTest();
		Note(T("DiscordTestSentText"));
	}

	LB.GetEntries(All);
	for (i = 0; i < All.Length; i++)
	{
		if (All[i].Diff < 0)
		{
			NoData++;
		}
		else if (!class'CD_Leaderboard'.static.IsRanked(All[i]))
		{
			Unranked++;
		}
	}

	SendHeader(q, "MenuLeaderboard", "MenuLeaderboardDesc", LeaderboardURL);
	q.response.SendText("<p class=\"cde-p\">" $ T("LeaderboardIntro") $ "</p>");

	// Hardest clears
	LB.HardList(All, L);
	S = "<h3 class=\"cde-h\">" $ T("HardHeading") $ "</h3>";
	S $= "<table class=\"cde-t\" id=\"cdeHard\"><thead><tr><th class=\"num\">" $ T("ColRank") $ "</th>" $ LBHead(true) $ "</tr></thead><tbody>";
	q.response.SendText(S);
	for (i = 0; i < Min(L.Length, 100); i++)
	{
		q.response.SendText("<tr><td class=\"num\">" $ (i + 1) $ "</td>" $ LBRow(L[i], true) $ "</tr>");
	}
	if (L.Length == 0)
	{
		q.response.SendText("<tr><td colspan=\"13\" class=\"muted\">" $ T("NoRankedText") $ "</td></tr>");
	}
	q.response.SendText("</tbody></table>");

	// Fastest clears of each set of settings; the current settings first
	Cur = LBGroupKey(CD.SpawnCycle, CD.MaxMonstersInt, CD.WaveSizeFakesInt, Round(CD.GameDifficulty), CD.GameLength);
	for (i = 0; i < All.Length; i++)
	{
		if (class'CD_Leaderboard'.static.IsRanked(All[i]) && All[i].WaveTime >= 0.f)
		{
			Key = LBGroupKey(All[i].Cycle, All[i].MM, All[i].WSF, All[i].Diff, All[i].Len);
			if (Groups.Find(Key) == INDEX_NONE)
			{
				Groups.AddItem(Key);
			}
		}
	}
	S = "<h3 class=\"cde-h\">" $ T("FastHeading") $ "</h3>";
	if (Groups.Length > 0)
	{
		Sel = (Groups.Find(Cur) != INDEX_NONE) ? Cur : Groups[Groups.Length - 1];
		S $= "<div class=\"cde-bar\"><label class=\"muted\">" $ T("SettingsGroupLabel") $ " <select class=\"cde-in\" id=\"cdeFGroup\" style=\"width:auto\">";
		for (k = Groups.Length - 1; k >= 0; k--)
		{
			LBGroupEntries(LB, All, Groups[k], G);
			S $= "<option value=\"" $ k $ "\"" $ ((Groups[k] == Sel) ? " selected=\"selected\"" : "") $ ">" $ Esc(G[0].Cycle) $ " / MM " $ G[0].MM
				$ " / WSF " $ G[0].WSF $ " / " $ ListItem(T("DifficultyNames"), G[0].Diff) $ " / " $ ListItem(T("LengthNames"), G[0].Len)
				$ " (" $ G.Length $ ")" $ ((Groups[k] == Cur) ? " *" : "") $ "</option>";
		}
		S $= "</select></label></div>";
	}
	S $= "<table class=\"cde-t\" id=\"cdeFast\"><thead><tr><th class=\"num\">" $ T("ColRank") $ "</th>" $ LBHead(false) $ "</tr></thead><tbody>";
	q.response.SendText(S);
	for (k = 0; k < Groups.Length; k++)
	{
		LBGroupEntries(LB, All, Groups[k], G);
		for (i = 0; i < G.Length; i++)
		{
			q.response.SendText("<tr data-g=\"" $ k $ "\"><td class=\"num\">" $ (i + 1) $ "</td>" $ LBRow(G[i], false) $ "</tr>");
		}
	}
	if (Groups.Length == 0)
	{
		q.response.SendText("<tr><td colspan=\"13\" class=\"muted\">" $ T("NoRankedText") $ "</td></tr>");
	}
	S = "</tbody></table>";
	if (Unranked > 0)
	{
		S $= "<p class=\"cde-p muted\">" $ Fmt(T("UnrankedText"), "%n", Unranked) $ "</p>";
	}
	if (NoData > 0)
	{
		S $= "<p class=\"cde-p muted\">" $ Fmt(T("OldRecordsText"), "%n", NoData) $ "</p>";
	}
	S $= "<script type=\"text/javascript\">(function(){var s=document.getElementById('cdeFGroup'),t=document.getElementById('cdeFast');if(!s||!t)return;";
	S $= "function f(){cdeRows(t).forEach(function(r){r.style.display=r.getAttribute('data-g')==s.value?'':'none';});}s.addEventListener('change',f);f();})();</script>";
	q.response.SendText(S);

	// Discord notice
	S = "<h3 class=\"cde-h\">" $ T("DiscordHeading") $ "</h3><p class=\"cde-p\">" $ T("DiscordHelp") $ "</p>";
	S $= "<p class=\"cde-p\">" $ ((LB.DiscordWebhookURL != "") ? Fmt(T("DiscordOnText"), "%s", MaskURL(LB.DiscordWebhookURL)) : T("DiscordOffText")) $ "</p>";
	S $= FormStart(LeaderboardURL) $ "<dl class=\"cde-form\"><dt>" $ T("DiscordUrlLabel") $ "</dt><dd>";
	S $= "<input class=\"cde-in wide\" type=\"url\" name=\"webhook\" value=\"\" autocomplete=\"off\" placeholder=\"https://discord.com/api/webhooks/...\"/></dd>";
	S $= "<dt></dt><dd><label class=\"cde-check\"><input type=\"checkbox\" name=\"rankedonly\" value=\"1\"" $ (LB.bDiscordRankedOnly ? " checked=\"checked\"" : "") $ "/> " $ T("DiscordRankedOnlyText") $ "</label></dd>";
	S $= "<dt></dt><dd>" $ Button("discord", T("SaveText"));
	if (LB.DiscordWebhookURL != "")
	{
		S $= " " $ Button("discordtest", T("DiscordTestText"), " sec") $ " " $ Button("discordoff", T("DiscordOffButton"), " sec");
	}
	S $= "</dd></dl></form>";
	q.response.SendText(S);
	SendFooter(q);
}

final function string LBHead(bool bHard)
{
	local string S;

	if (bHard)
	{
		S = "<th class=\"num\">" $ T("ColScore") $ "</th><th>" $ T("ColTier") $ "</th><th>" $ T("ColCycle") $ "</th><th class=\"num\">MM</th><th class=\"num\">WSF</th>";
		S $= "<th>" $ T("ColDifficulty") $ "</th><th>" $ T("ColLength") $ "</th><th class=\"num\">" $ T("ColWaveTime") $ "</th>";
	}
	else
	{
		S = "<th class=\"num\">" $ T("ColWaveTime") $ "</th><th class=\"num\">" $ T("ColScore") $ "</th><th>" $ T("ColTier") $ "</th><th>" $ T("ColCycle") $ "</th>";
		S $= "<th class=\"num\">MM</th><th class=\"num\">WSF</th><th>" $ T("ColDifficulty") $ "</th><th>" $ T("ColLength") $ "</th>";
	}
	return S $ "<th class=\"num\">" $ T("ColDeaths") $ "</th><th>" $ T("ColTeam") $ "</th><th>" $ T("ColMap") $ "</th><th>" $ T("ColDate") $ "</th>";
}

final function string LBRow(const out CD_Leaderboard.LBEntry E, bool bHard)
{
	local string Time, Score, Tier, Setting, S;

	Time = "<td class=\"num mono\">" $ class'CD_Leaderboard'.static.FormatTime(E.WaveTime) $ "</td>";
	Score = "<td class=\"num\">" $ ((E.Score >= 0.f) ? class'CD_CycleScorer'.static.FormatScore(E.Score) : "-") $ "</td>";
	Tier = "<td>" $ ((E.Tier != "") ? "<span class=\"tier\">" $ Esc(E.Tier) $ "</span>" : "") $ "</td>";
	Setting = "<td class=\"key\">" $ Esc(E.Cycle) $ "</td><td class=\"num\">" $ E.MM $ "</td><td class=\"num\">" $ E.WSF $ "</td><td class=\"val\">"
		$ ((E.Diff >= 0) ? ListItem(T("DifficultyNames"), E.Diff) : "-") $ "</td><td class=\"val\">" $ ListItem(T("LengthNames"), E.Len) $ "</td>";
	S = bHard ? (Score $ Tier $ Setting $ Time) : (Time $ Score $ Tier $ Setting);
	S $= "<td class=\"num\">" $ ((E.Deaths >= 0) ? string(E.Deaths) : "-") $ "</td><td><span class=\"chip\">" $ Repl(Esc(E.Team), ", ", "</span><span class=\"chip\">") $ "</span></td><td class=\"key\">" $ Esc(E.Map);
	return S $ "</td><td class=\"mono\">" $ Esc(E.When) $ "</td>";
}

static final function string LBGroupKey(string Cycle, int MM, int WSF, int Diff, int Length)
{
	return Locs(Cycle) $ "|" $ MM $ "|" $ WSF $ "|" $ Diff $ "|" $ Length;
}

final function LBGroupEntries(CD_Leaderboard LB, const out array<CD_Leaderboard.LBEntry> All, string Key, out array<CD_Leaderboard.LBEntry> Out)
{
	local array<string> P;

	ParseStringIntoArray(Key, P, "|", false);
	LB.FastList(All, P[0], int(P[1]), int(P[2]), int(P[3]), int(P[4]), Out);
}

// The start of a webhook URL: enough to recognise it, not its secret part.
static final function string MaskURL(string URL)
{
	return (Len(URL) > 44) ? Left(URL, 44) $ "..." : URL;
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
		SendNotRunning(q, "MenuMapVote", "MenuMapVoteDesc", MapVoterURL);
		return;
	}

	Action = Arg(q, "action");
	Line = int(Arg(q, "line", "-1"));

	if (Action == "savevote")
	{
		xVH.VoteTime = int(Arg(q, "VT", string(xVH.VoteTime)));
		xVH.MidGameVotePct = float(Arg(q, "MV", string(xVH.MidGameVotePct)));
		xVH.MapWinPct = float(Arg(q, "VP", string(xVH.MapWinPct)));
		xVH.MapChangeDelay = float(Arg(q, "SD", string(xVH.MapChangeDelay)));
		xVH.SaveConfig();
		Note(T("SavedMsg"));
	}
	else if (Action == "savemode")
	{
		SaveMode(q, Line);
	}
	else if (Action == "delete" && Line >= 0 && Line < xVH.GameModes.Length)
	{
		xVH.GameModes.Remove(Line, 1);
		xVH.SaveConfig();
		Note(T("DeletedMsg"));
	}

	SendHeader(q, "MenuMapVote", "MenuMapVoteDesc", MapVoterURL);
	q.response.SendText(VoteSettingsForm());
	q.response.SendText(ModeTable());

	// ?mode=N edits game mode N, ?mode=new adds one.
	Mode = (Action == "") ? Arg(q, "mode", "") : "";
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

	S = "<h3 class=\"cde-h\">" $ T("VoteSettingsHeading") $ "</h3>";
	S $= FormStart(MapVoterURL) $ "<dl class=\"cde-form\">";
	S $= FormRow("VoteTimeLabel", "VT", string(xVH.VoteTime), "VoteTimeHelp");
	S $= FormRow("MidGamePctLabel", "MV", string(xVH.MidGameVotePct), "MidGamePctHelp");
	S $= FormRow("MapWinPctLabel", "VP", string(xVH.MapWinPct), "MapWinPctHelp");
	S $= FormRow("SwitchDelayLabel", "SD", string(xVH.MapChangeDelay), "SwitchDelayHelp");
	S $= "</dl>" $ Button("savevote", T("SaveText")) $ "</form>";
	return S;
}

final function string FormRow(string LabelKey, string Field, string Value, string HelpKey, optional bool bWide)
{
	local string S;

	S = "<dt>" $ T(LabelKey) $ "</dt><dd><input class=\"cde-in" $ (bWide ? " wide" : "") $ "\" type=\"text\" name=\"" $ Field $ "\" value=\"" $ Esc(Value) $ "\"/>";
	if (HelpKey != "")
	{
		S $= "<div class=\"help\">" $ T(HelpKey) $ "</div>";
	}
	return S $ "</dd>";
}

final function string ModeTable()
{
	local string S;
	local int i;

	S = "<h3 class=\"cde-h\">" $ T("ModesHeading") $ "</h3><p class=\"cde-p\">" $ T("ModesHelp") $ "</p>";
	S $= "<table class=\"cde-t modes\"><thead><tr><th>" $ T("ColName") $ "</th><th>" $ T("ColShort") $ "</th><th>" $ T("ColClass") $ "</th><th>";
	S $= T("ColMutators") $ "</th><th>" $ T("ColOptions") $ "</th><th>" $ T("ColServerName") $ "</th><th></th></tr></thead><tbody>";
	for (i = 0; i < xVH.GameModes.Length; i++)
	{
		S $= "<tr><td class=\"val\">" $ Esc(xVH.GameModes[i].GameName);
		S $= "</td><td class=\"val\">" $ Esc(xVH.GameModes[i].GameShortName);
		S $= "</td><td>" $ ClassChips(xVH.GameModes[i].GameClass, ",");
		S $= "</td><td>" $ ClassChips(xVH.GameModes[i].Mutators, ",");
		S $= "</td><td>" $ ListChips(xVH.GameModes[i].Options, "?");
		S $= "</td><td class=\"val\">" $ Esc(xVH.GameModes[i].ServerName);
		S $= "</td><td class=\"acts\">" $ FormStart(MapVoterURL, T("DeleteConfirm"));
		S $= "<a class=\"chip\" href=\"" $ webadmin.Path $ MapVoterURL $ "?mode=" $ i $ "\">" $ T("EditText") $ "</a>";
		S $= "<input type=\"hidden\" name=\"line\" value=\"" $ i $ "\"/>";
		S $= Button("delete", T("DeleteText"), " sec small") $ "</form></td></tr>";
	}
	S $= "</tbody></table>";
	S $= "<form method=\"get\" action=\"" $ webadmin.Path $ MapVoterURL $ "\"><button class=\"cde-btn\" type=\"submit\" name=\"mode\" value=\"new\">" $ T("AddModeText") $ "</button></form>";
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

// Classes ("Package.Class") as chips, marked when the server cannot load them:
// such a mode fails to start.
final function string ClassChips(string List, string Separator)
{
	local array<string> Items;
	local string S;
	local int i;

	ParseStringIntoArray(List, Items, Separator, true);
	for (i = 0; i < Items.Length; i++)
	{
		if (ClassExists(Items[i]))
		{
			S $= "<span class=\"chip\">" $ Esc(Items[i]) $ "</span>";
		}
		else
		{
			S $= "<span class=\"chip bad\" title=\"" $ T("NotFoundHelp") $ "\">" $ Esc(Items[i]) $ " - " $ T("NotFoundText") $ "</span>";
		}
	}
	return (S == "") ? "<span class=\"muted\">-</span>" : S;
}

final function bool ClassExists(string Path)
{
	Path = Repl(Path, " ", "");
	if (InStr(Path, ".") == INDEX_NONE)
	{
		return false;
	}
	return DynamicLoadObject(Path, class'Class', true) != None;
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

	S = "<h3 class=\"cde-h\" id=\"cdeEdit\">" $ T((Line >= 0) ? "EditModeHeading" : "NewModeHeading") $ "</h3>";
	S $= FormStart(MapVoterURL) $ "<dl class=\"cde-form\">";
	S $= FormRow("ColName", "GN", GN, "GameNameHelp", true);
	S $= FormRow("ColShort", "GS", GS, "ShortNameHelp", true);
	S $= FormRow("ColClass", "GC", GC, "GameClassHelp", true);
	S $= FormRow("ColMutators", "MM", MM, "MutatorsHelp", true);
	S $= FormRow("ColOptions", "OP", OP, "OptionsHelp", true);
	S $= FormRow("ColServerName", "SN", SN, "ServerNameHelp", true);
	S $= "</dl><input type=\"hidden\" name=\"line\" value=\"" $ Line $ "\"/>";
	S $= Button("savemode", T("SaveText"));
	S $= "<a class=\"chip\" href=\"" $ webadmin.Path $ MapVoterURL $ "\">" $ T("CancelText") $ "</a></form>";
	S $= "<script type=\"text/javascript\">var e=document.getElementById('cdeEdit');if(e)e.scrollIntoView();</script>";
	return S;
}

// Saves the edit form.  An empty field is saved empty (it used to fall back to
// the game name for every field).  The live handler is changed too, so the
// vote at the end of this match already offers the change.
final function SaveMode(WebAdminQuery q, int Line)
{
	local string GN, GC;

	GN = Arg(q, "GN", "");
	GC = Arg(q, "GC", "");
	if (GN == "" || GC == "")
	{
		Note(T("GameClassHelp"), true);
		return;
	}

	if (Line < 0 || Line >= xVH.GameModes.Length)
	{
		Line = xVH.GameModes.Length;
		xVH.GameModes.Length = Line + 1;
	}
	xVH.GameModes[Line].GameName = GN;
	xVH.GameModes[Line].GameShortName = Arg(q, "GS", "");
	xVH.GameModes[Line].GameClass = GC;
	xVH.GameModes[Line].Mutators = Arg(q, "MM", "");
	xVH.GameModes[Line].Options = Arg(q, "OP", "");
	xVH.GameModes[Line].ServerName = Arg(q, "SN", "");
	xVH.SaveConfig();
	Note(T("SavedMsg"));
}

// Served as text/html: the pages use HTML5 elements (datalist) and inline styles.
function bool producesXhtml()
{
	return false;
}

function bool unhandledQuery(WebAdminQuery q)
{
	if (GetV2().Handle(q))
	{
		return true;
	}
	switch (q.request.URI)
	{
		case "/cde/i18n.js":
			SendI18nScript(q);
			return true;
		case "/cde/chat.js":
			if (ChatScript == "")
			{
				ChatScript = DecodeScript(JoinChunks("CHAT"));
			}
			q.response.SendStandardHeaders("application/javascript", true);
			q.response.SendText(ChatScript, true);
			return true;
		case "/cde/stats":
			class'CD_StatsWeb'.static.Serve(q.response, "", webadmin.Path $ "/cde/stats", false);
			return true;
		case "/cde/lang":
			if (LangCodes.Length == 0)
			{
				LoadText();
			}
			StoreLanguage(q, q.request.getVariable("l", ""));
			q.response.SendStandardHeaders("text/plain");
			q.response.SendText("ok");
			return true;
	}
	// the stats pages inside the WebAdmin: always there for the admins, with the
	// real names (ShareStats only hides them on the public /cdstats pages)
	if (Left(q.request.URI, 11) == "/cde/stats/")
	{
		class'CD_StatsWeb'.static.Serve(q.response, Mid(q.request.URI, 10), webadmin.Path $ "/cde/stats", false, GetCD());
		return true;
	}
	return false;
}

// Every WebAdmin page (the stock ones too) loads cde-i18n.js in its header:
// it translates the page into the visitor's language and shows the language menu.
function decoratePage(WebAdminQuery q)
{
	local string S;
	local int i;

	PickLanguage(q);
	S = webadmin.SkinData;
	// Not on the login page: the script URL needs a login, and asking for it there
	// renews the login form's token, so the login that follows fails ("Invalid form data").
	if (q.user == None)
	{
		q.response.Subst("webadminskins.meta", S);
		return;
	}
	S $= "<script type=\"text/javascript\" src=\"" $ webadmin.Path $ "/cde/i18n.js?l=" $ LangCodes[Lang] $ "&amp;v=" $ class'CD_WebDict'.default.Version $ "\"></script>";
	S $= "<script type=\"text/javascript\">if(window.cdeI18n)cdeI18n.start('" $ LangCodes[Lang] $ "','" $ ChosenLang $ "','" $ JsText(T("LanguageLabel")) $ "','" $ JsText(T("LangAuto")) $ "',[";
	for (i = 0; i < LangCodes.Length; i++)
	{
		S $= ((i > 0) ? "," : "") $ "['" $ LangCodes[i] $ "','" $ JsText(TextIn(i, "LanguageName")) $ "']";
	}
	S $= "],[" $ NavEntry("/cde/v2/", "MenuV2", "MenuV2Desc") $ "," $ NavEntry(CDInfoURL, "MenuInfo", "MenuInfoDesc") $ "," $ NavEntry(StatsBoardURL, "MenuRecords", "MenuRecordsDesc");
	S $= "," $ NavEntry(LeaderboardURL, "MenuLeaderboard", "MenuLeaderboardDesc");
	S $= "," $ NavEntry(ChatURL, "MenuChat", "MenuChatDesc");
	S $= "," $ NavEntry(CDSettingsURL, "MenuSettings", "MenuSettingsDesc") $ "," $ NavEntry(CyclesURL, "MenuCycles", "MenuCyclesDesc");
	S $= "," $ NavEntry(MapVoterURL, "MenuMapVote", "MenuMapVoteDesc") $ "," $ NavEntry(WelcomeURL, "MenuWelcome", "MenuWelcomeDesc");
	S $= "," $ NavEntry("/cde/stats/", "MenuStats", "MenuStatsDesc") $ "]);</script>";
	q.response.Subst("webadminskins.meta", S);
}

// A CD entry of the navigation in the visitor's language, for cdeI18n.start.
final function string NavEntry(string URL, string LabelKey, string DescKey)
{
	return "['" $ webadmin.Path $ URL $ "','" $ JsText(T(LabelKey)) $ "','" $ JsText(T(DescKey)) $ "']";
}

// HTML text inside a '...' string of a page script.
static final function string JsText(string Html)
{
	return Repl(Repl(Html, "\\", "&#92;"), "'", "&#39;");
}

// cde-i18n.js with the dictionary of the language asked for (?l=), cached by the browser.
final function SendI18nScript(WebAdminQuery q)
{
	local int L;

	if (LangCodes.Length == 0)
	{
		LoadText();
	}
	L = FindLang(q.request.getVariable("l", ""));
	if (L == INDEX_NONE)
	{
		L = BaseLang;
	}
	if (I18nScript == "")
	{
		I18nScript = DecodeScript(JoinChunks("JS"));
	}
	q.response.SendStandardHeaders("application/javascript", true);
	q.response.SendText(I18nScript, true);
	q.response.SendText("cdeI18n.load('" $ JoinChunks("KEYS") $ "','" $ JoinChunks(LangCodes[L]) $ "');", true);
}

static final function string JoinChunks(string Part)
{
	local string S;
	local int i;

	for (i = 0; i < class'CD_WebDict'.default.Chunks.Length; i++)
	{
		if (class'CD_WebDict'.default.Chunks[i].L == Part)
		{
			S $= class'CD_WebDict'.default.Chunks[i].S;
		}
	}
	return S;
}

// %uXXXX back to the characters (the page script is ASCII).
static final function string DecodeScript(string S)
{
	local string R;
	local int Pos, p;

	Pos = 0;
	while (true)
	{
		p = InStr(S, "%u",,, Pos);
		if (p == INDEX_NONE)
		{
			return R $ Mid(S, Pos);
		}
		R $= Mid(S, Pos, p - Pos) $ Chr(HexValue(Mid(S, p + 2, 4)));
		Pos = p + 6;
	}
}
/* ==============================================================================================================================
 *	CD welcome screen (CD_Welcome, shown by xUI_Welcome)
 * ============================================================================================================================== */

function handleWelcome(WebAdminQuery q)
{
	local array<string> P, Imgs;
	local string S, Hidden;
	local int i, Rows, Shown;

	if (Arg(q, "action") == "save")
	{
		SaveWelcome(q);
		Note(T("WelSaved"));
	}
	Hidden = class'CD_Welcome'.static.HiddenBlocks();
	SendHeader(q, "MenuWelcome", "MenuWelcomeDesc", WelcomeURL);
	S = "<p class=\"cde-p\">" $ T("WelIntro") $ "</p>" $ FormStart(WelcomeURL) $ "<input type=\"hidden\" name=\"action\" value=\"save\"/>";

	// what the screen shows
	S $= "<h3 class=\"cde-h\">" $ T("WelShowHead") $ "</h3><dl class=\"cde-form\">";
	S $= "<dt></dt><dd>" $ WelCheck("wdisable", class'CD_Welcome'.default.bDisableWelcome, T("WelDisable")) $ "</dd>";
	S $= "<dt>" $ T("WelBlocks") $ "</dt><dd>" $ WelCheck("wovw", InStr(Hidden, ",overview,") == INDEX_NONE, T("WelBlockOverview"));
	S $= "<br/>" $ WelCheck("wnew", InStr(Hidden, ",newcomer,") == INDEX_NONE, T("WelBlockNewcomer"));
	S $= "<br/>" $ WelCheck("wquick", InStr(Hidden, ",quick,") == INDEX_NONE, T("WelBlockQuick")) $ "</dd>";
	S $= "<dt>" $ T("WelPopup") $ "</dt><dd><select class=\"cde-in\" name=\"wpopup\" style=\"width:auto\">";
	S $= TrOption("cd", T("WelPopupCD"), !(class'CD_Welcome'.default.KFPopup ~= "kf2") && !(class'CD_Welcome'.default.KFPopup ~= "off"));
	S $= TrOption("kf2", T("WelPopupKF2"), class'CD_Welcome'.default.KFPopup ~= "kf2");
	S $= TrOption("off", T("WelPopupOff"), class'CD_Welcome'.default.KFPopup ~= "off") $ "</select></dd></dl>";
	q.response.SendText(S);

	// title and message, for everyone and for each language of the screen
	S = "<h3 class=\"cde-h\">" $ T("WelTextHead") $ "</h3><p class=\"cde-p\">" $ T("WelTextHelp") $ "</p><dl class=\"cde-form\">";
	S $= "<dt>" $ T("WelAllLangs") $ "</dt><dd><input class=\"cde-in wide\" type=\"text\" name=\"wtitle\" value=\"" $ Esc(class'CD_Welcome'.default.Title)
		$ "\" placeholder=\"" $ T("WelTitlePh") $ "\"/><br/><textarea class=\"cde-in\" name=\"wtext\" rows=\"4\" placeholder=\"" $ T("WelTextPh") $ "\">"
		$ Esc(WelFromIni(class'CD_Welcome'.default.Text)) $ "</textarea></dd>";
	for (i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++)
	{
		P = WelLocal(class'xUI_Welcome'.default.LangCodes[i]);
		S $= "<dt>" $ WelLangName(i) $ "</dt><dd><input class=\"cde-in wide\" type=\"text\" name=\"wt_" $ i $ "\" value=\"" $ Esc(P[1])
			$ "\" placeholder=\"" $ T("WelTitle") $ "\"/><br/><textarea class=\"cde-in\" name=\"wm_" $ i $ "\" rows=\"3\" placeholder=\"" $ T("WelText") $ "\">"
			$ Esc(WelFromIni(P[2])) $ "</textarea></dd>";
	}
	S $= "</dl>";
	q.response.SendText(S);

	// sections: the rows there are, and empty ones to add more
	S = "<h3 class=\"cde-h\">" $ T("WelSecHead") $ "</h3><p class=\"cde-p\">" $ T("WelSecHelp") $ "</p>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("WelColLang") $ "</th><th>" $ T("WelColHeading") $ "</th><th>" $ T("WelColText")
		$ "</th><th>" $ T("WelColDelete") $ "</th></tr></thead><tbody>";
	Shown = class'CD_Welcome'.default.Sections.Length;
	Rows = Min(Shown + 2, class'CD_Welcome'.const.MAX_SECTIONS);
	for (i = 0; i < Rows; i++)
	{
		if (i >= Shown || !class'CD_Welcome'.static.SplitEntry(class'CD_Welcome'.default.Sections[i], P))
		{
			P.Length = 3;
			P[0] = "all";
			P[1] = "";
			P[2] = "";
		}
		S $= "<tr><td>" $ WelLangSelect("ws_lang_" $ i, P[0]) $ "</td><td><input class=\"cde-in\" type=\"text\" name=\"ws_head_" $ i $ "\" value=\""
			$ Esc(P[1]) $ "\"/></td><td><textarea class=\"cde-in\" name=\"ws_body_" $ i $ "\" rows=\"3\" style=\"min-width:420px\">" $ Esc(WelFromIni(P[2]))
			$ "</textarea></td><td>" $ ((i < Shown) ? "<input type=\"checkbox\" name=\"ws_del_" $ i $ "\" value=\"1\"/>" : "") $ "</td></tr>";
	}
	S $= "</tbody></table><input type=\"hidden\" name=\"wscount\" value=\"" $ Rows $ "\"/>";
	q.response.SendText(S);

	// link buttons
	S = "<h3 class=\"cde-h\">" $ T("WelLinkHead") $ "</h3><p class=\"cde-p\">" $ T("WelLinkHelp") $ "</p>";
	S $= "<table class=\"cde-t\"><thead><tr><th>" $ T("WelColName") $ "</th><th>URL</th></tr></thead><tbody>";
	for (i = 0; i < class'CD_Welcome'.const.MAX_LINKS; i++)
	{
		P.Length = 0;
		if (i < class'CD_Welcome'.default.Links.Length)
		{
			ParseStringIntoArray(class'CD_Welcome'.default.Links[i], P, "|", false);
		}
		else if (i == 0 && class'CD_Welcome'.default.Links.Length == 0 && class'CD_Welcome'.default.LinkURL != "")
		{
			P.AddItem(class'CD_Welcome'.default.LinkName);
			P.AddItem(class'CD_Welcome'.default.LinkURL);
		}
		P.Length = Max(P.Length, 2);
		S $= "<tr><td><input class=\"cde-in\" type=\"text\" name=\"wl_name_" $ i $ "\" value=\"" $ Esc(P[0]) $ "\" placeholder=\"Discord\"/></td>"
			$ "<td><input class=\"cde-in wide\" type=\"text\" name=\"wl_url_" $ i $ "\" value=\"" $ Esc(P[1]) $ "\" placeholder=\"https://\"/></td></tr>";
	}
	S $= "</tbody></table>";
	q.response.SendText(S);

	// pictures
	Imgs = class'CD_Welcome'.default.ImageURLs;
	if (Imgs.Length == 0 && class'CD_Welcome'.default.ImageURL != "")
	{
		Imgs.AddItem(class'CD_Welcome'.default.ImageURL);
	}
	JoinArray(Imgs, S, Chr(10));
	S = "<h3 class=\"cde-h\">" $ T("WelImgHead") $ "</h3><p class=\"cde-p\">" $ T("WelImgHelp") $ "</p><dl class=\"cde-form\"><dt>" $ T("WelImages")
		$ "</dt><dd><textarea class=\"cde-in\" name=\"wimg\" rows=\"4\" placeholder=\"welcome-1.png&#10;welcome-2.png&#10;welcome-3.png&#10;banner\">" $ Esc(S) $ "</textarea></dd>";
	S $= "<dt>" $ T("WelOrder") $ "</dt><dd><select class=\"cde-in\" name=\"word\" style=\"width:auto\">"
		$ TrOption("next", T("WelOrderNext"), !(class'CD_Welcome'.default.ImageOrder ~= "random"))
		$ TrOption("random", T("WelOrderRandom"), class'CD_Welcome'.default.ImageOrder ~= "random") $ "</select></dd></dl>";
	S $= "<p class=\"cde-p\">" $ Button("save", T("SaveText")) $ " <span class=\"muted\">" $ T("WelAfterSave") $ "</span></p></form>";
	q.response.SendText(S);
	SendFooter(q);
}

final function SaveWelcome(WebAdminQuery q)
{
	local array<string> L, Langs;
	local string Hide, A, B, SecLang;
	local int i, n;

	class'CD_Welcome'.default.bDisableWelcome = (Arg(q, "wdisable") == "1");
	if (Arg(q, "wovw") != "1")
		Hide = "overview";
	if (Arg(q, "wnew") != "1")
		Hide $= (Hide != "" ? "," : "") $ "newcomer";
	if (Arg(q, "wquick") != "1")
		Hide $= (Hide != "" ? "," : "") $ "quick";
	class'CD_Welcome'.default.HideBlocks = Hide;
	A = Locs(Arg(q, "wpopup", "cd"));
	class'CD_Welcome'.default.KFPopup = (A == "kf2" || A == "off") ? A : "cd";

	class'CD_Welcome'.default.Title = WelLine(Arg(q, "wtitle"));
	class'CD_Welcome'.default.Text = WelToIni(Arg(q, "wtext"));
	class'CD_Welcome'.default.LocalTexts.Length = 0;
	for (i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++)
	{
		Langs.AddItem(class'xUI_Welcome'.default.LangCodes[i]);
		A = WelLine(Arg(q, "wt_" $ i));
		B = WelToIni(Arg(q, "wm_" $ i));
		if (A != "" || B != "")
		{
			class'CD_Welcome'.default.LocalTexts.AddItem(Langs[i] $ "|" $ A $ "|" $ B);
		}
	}

	L.Length = 0;
	n = Min(int(Arg(q, "wscount", "0")), class'CD_Welcome'.const.MAX_SECTIONS);
	for (i = 0; i < n; i++)
	{
		A = WelLine(Arg(q, "ws_head_" $ i));
		B = WelToIni(Arg(q, "ws_body_" $ i));
		if (Arg(q, "ws_del_" $ i) == "1" || (A == "" && B == ""))
			continue;
		SecLang = Arg(q, "ws_lang_" $ i, "all");
		if (Langs.Find(SecLang) == INDEX_NONE)
			SecLang = "all";
		L.AddItem(SecLang $ "|" $ A $ "|" $ B);
	}
	class'CD_Welcome'.default.Sections = L;

	L.Length = 0;
	for (i = 0; i < class'CD_Welcome'.const.MAX_LINKS; i++)
	{
		A = WelLine(Arg(q, "wl_name_" $ i));
		B = TrimText(WelLine(Arg(q, "wl_url_" $ i)));
		if (B != "")
			L.AddItem(A $ "|" $ B);
	}
	class'CD_Welcome'.default.Links = L;
	// the single link of before is now the first row of Links
	class'CD_Welcome'.default.LinkName = "";
	class'CD_Welcome'.default.LinkURL = "";

	ParseStringIntoArray(Repl(Arg(q, "wimg"), Chr(13), ""), L, Chr(10), true);
	class'CD_Welcome'.default.ImageURLs.Length = 0;
	class'CD_Welcome'.default.ImageURL = "";
	for (i = 0; i < L.Length; i++)
	{
		A = TrimText(WelLine(L[i]));
		if (A ~= "none" && L.Length == 1)
			class'CD_Welcome'.default.ImageURL = "none";
		else if (A != "")
			class'CD_Welcome'.default.ImageURLs.AddItem(A);
	}
	class'CD_Welcome'.default.ImageOrder = (Arg(q, "word") == "random") ? "random" : "next";
	class'CD_Welcome'.static.StaticSaveConfig();
}

/* "lang|title|text" of LocalTexts for a language, or empty parts */
final function array<string> WelLocal(string LangCode)
{
	local array<string> P;
	local int i;

	for (i = 0; i < class'CD_Welcome'.default.LocalTexts.Length; i++)
	{
		if (class'CD_Welcome'.static.SplitEntry(class'CD_Welcome'.default.LocalTexts[i], P) && P[0] ~= LangCode)
			return P;
	}
	P.Length = 3;
	return P;
}

final function string WelLangName(int i)
{
	return Esc(class'CD_StatsWeb'.static.Decode(class'xUI_Welcome'.default.LangNames[i]));
}

final function string WelLangSelect(string Field, string LangCode)
{
	local string S;
	local int i;

	S = "<select class=\"cde-in\" name=\"" $ Field $ "\" style=\"width:auto\">" $ TrOption("all", T("WelLangAll"), LangCode == "" || LangCode ~= "all");
	for (i = 0; i < ArrayCount(class'xUI_Welcome'.default.LangCodes); i++)
	{
		S $= TrOption(class'xUI_Welcome'.default.LangCodes[i], WelLangName(i), LangCode ~= class'xUI_Welcome'.default.LangCodes[i]);
	}
	return S $ "</select>";
}

final function string WelCheck(string Field, bool bOn, string LabelHtml)
{
	return "<label class=\"cde-check\"><input type=\"checkbox\" name=\"" $ Field $ "\" value=\"1\"" $ (bOn ? " checked=\"checked\"" : "") $ "/> " $ LabelHtml $ "</label>";
}

/* One line for the ini: no line breaks, "|" separates the parts */
static final function string WelLine(string S)
{
	return TrimText(Repl(Repl(Repl(S, Chr(13), ""), Chr(10), " "), "|", "/"));
}

/* A text box for the ini: line breaks become @nl@ */
static final function string WelToIni(string S)
{
	return TrimText(Repl(Repl(Repl(S, Chr(13), ""), "|", "/"), Chr(10), "@nl@"));
}

static final function string WelFromIni(string S)
{
	return Repl(Repl(S, "@nl@", Chr(10)), "\\n", Chr(10));
}

defaultproperties
{
	MapVoterURL="/settings/xMapVoter"
	StatsBoardURL="/current/xStatsBoard"
	CDInfoURL="/current/xCDInfo"
	CDSettingsURL="/settings/xCDSettings"
	CyclesURL="/settings/xCDCycles"
	LeaderboardURL="/current/xCDLeaderboard"
	ChatURL="/current/xCDChat"
	WelcomeURL="/settings/xCDWelcome"
}
