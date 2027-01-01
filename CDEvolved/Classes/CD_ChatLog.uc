// Chat log and moderation (ROADMAP #33).
//
// Every chat line, join and leave is kept in KFCDEvolvedChat.ini with the
// player's Steam ID (the newest MaxLines, the oldest is reused), so an admin
// can read back what was said after the player left or the map changed, on
// the WebAdmin page "CD Chat".  Lines with a word of FlagWords are flagged
// there; AutoMuteFlags mutes a player after that many flagged lines.  A muted
// player's chat is not shown to the others (it is still logged, and chat
// commands still work).  Bans go to the game's own list (AccessControl
// BannedIDs), the same list as the WebAdmin's own ban page.
//
// FlagWords: one word or phrase each, case does not matter.  It also matches
// when the letters are split by spaces or symbols ("b a d", "b.a.d").  A word
// that starts with "=" only matches as a whole word ("=ass" does not flag "pass").
//
// A line is "v1|<time>|<kind>|<id>|<name>|<map>|<text>".  In each field
// % | " \ and characters outside printable ASCII are written as %25 %7C %22
// %5C %uXXXX, so the ini stays ASCII.  Kinds: S chat, M chat of a muted
// player (not shown to the others), J joined, Q left, A admin action
// (text "<action> <admin>": mute, unmute, automute, kick, ban, unban), R report
// (!cdreport; the id and name are the reporter's, the text is "<id><TAB><name><TAB>
// <reason>" of the reported player).
//
// Rules: the server rules for !cdrules, one each, written with Enc (edited on
// the same WebAdmin page).

class CD_ChatLog extends Object
	config( CDEvolvedChat );

var config bool bDisabled;
var config int MaxLines;        // lines kept, 0: 2000
var config int AutoMuteFlags;   // flagged lines before a player is muted, 0: off
var config array<string> FlagWords;
var config array<string> MutedIDs;
var config array<string> Rules;     // !cdrules, one rule each, Enc
var config int Next;            // the line reused next once MaxLines are kept
var config array<string> L;

var transient string MapName;
var transient int Added;                // lines since this log was made (the WebAdmin asks for what is new)
var private transient string EpochText;
var private transient array<string> ReportTimes;   // of the newest reports, oldest first (GetReportTimes)
var private transient bool bReportsRead;
var transient array<string> FlagIDs;    // flagged lines per player on this map
var transient array<int> FlagCounts;

// Which log Added counts in: another map has another one.
function string Epoch()
{
	if ( EpochText == "" )
	{
		EpochText = TimeStamp() $ "-" $ Rand(100000);
	}
	return EpochText;
}

function int Limit()
{
	return (MaxLines > 0) ? Clamp(MaxLines, 100, 20000) : 2000;
}

static function string IdOf(PlayerReplicationInfo PRI)
{
	if ( PRI == None || PRI.UniqueId == PRI.default.UniqueId )
	{
		return "";
	}
	return class'OnlineSubsystem'.static.UniqueNetIdToString(PRI.UniqueId);
}

function Add(string Kind, string ID, string PlayerName, string Text)
{
	local string Line;

	if ( bDisabled )
	{
		return;
	}
	Added++;
	if ( Kind == "R" && bReportsRead )
	{
		NoteReport(TimeStamp());
	}
	Line = "v1|" $ Enc(TimeStamp()) $ "|" $ Kind $ "|" $ Enc(ID) $ "|" $ Enc(PlayerName) $ "|" $ Enc(MapName) $ "|" $ Enc(Text);
	if ( L.Length < Limit() )
	{
		L.AddItem(Line);
		Next = 0;
	}
	else
	{
		if ( Next < 0 || Next >= L.Length )
		{
			Next = 0;
		}
		L[Next] = Line;
		Next = (Next + 1) % L.Length;
	}
	SaveConfig();
}

private function NoteReport(string When)
{
	if ( ReportTimes.Length >= 50 )
	{
		ReportTimes.Remove(0, 1);
	}
	ReportTimes.AddItem(When);
}

// When the newest reports came in, oldest first: the WebAdmin's menu counts those not seen yet.
function GetReportTimes(out array<string> Out)
{
	local array<string> All;
	local string S;
	local int i;

	if ( !bReportsRead )
	{
		bReportsRead = true;
		GetLines(All);
		for ( i = 0; i < All.Length; i++ )
		{
			// "v1|<time>|R|..."
			S = Mid(All[i], 3);
			if ( Mid(S, InStr(S, "|"), 3) == "|R|" )
			{
				NoteReport(Dec(Left(S, InStr(S, "|"))));
			}
		}
	}
	Out = ReportTimes;
}

// The lines oldest first.
function GetLines(out array<string> Out)
{
	local int i, n;

	Out.Length = 0;
	n = L.Length;
	if ( n < Limit() || Next <= 0 || Next >= n )
	{
		Out = L;
		return;
	}
	for ( i = 0; i < n; i++ )
	{
		Out.AddItem(L[(Next + i) % n]);
	}
}

// A chat line from a player: logged, and false when the others must not see it.
function bool OnChat(PlayerReplicationInfo PRI, string Msg)
{
	local string ID;
	local int i;

	ID = IdOf(PRI);
	if ( IsMuted(ID) )
	{
		Add("M", ID, PRI.PlayerName, Msg);
		return false;
	}
	Add("S", ID, PRI.PlayerName, Msg);
	if ( AutoMuteFlags > 0 && ID != "" && IsFlagged(Msg) )
	{
		i = FlagIDs.Find(ID);
		if ( i == INDEX_NONE )
		{
			FlagIDs.AddItem(ID);
			FlagCounts.AddItem(0);
			i = FlagIDs.Length - 1;
		}
		FlagCounts[i]++;
		if ( FlagCounts[i] >= AutoMuteFlags )
		{
			SetMuted(ID, true);
			Add("A", ID, PRI.PlayerName, "automute");
		}
	}
	return true;
}

function bool IsMuted(string ID)
{
	return ID != "" && MutedIDs.Find(ID) != INDEX_NONE;
}

function SetMuted(string ID, bool bMute)
{
	if ( ID == "" || bMute == IsMuted(ID) )
	{
		return;
	}
	if ( bMute )
	{
		MutedIDs.AddItem(ID);
	}
	else
	{
		MutedIDs.RemoveItem(ID);
	}
	SaveConfig();
}

function SetRules(array<string> NewRules)
{
	local int i;

	Rules.Length = 0;
	for ( i = 0; i < NewRules.Length; i++ )
	{
		if ( NewRules[i] != "" )
		{
			Rules.AddItem(Enc(NewRules[i]));
		}
	}
	SaveConfig();
}

function SetFlagWords(array<string> Words)
{
	local int i;

	FlagWords.Length = 0;
	for ( i = 0; i < Words.Length; i++ )
	{
		if ( Words[i] != "" && FlagWords.Find(Words[i]) == INDEX_NONE )
		{
			FlagWords.AddItem(Words[i]);
		}
	}
	SaveConfig();
}

/* ------------------------------------------------------------------------------------------------
 *	Flag words (the page does the same in its script)
 * ------------------------------------------------------------------------------------------------ */

function bool IsFlagged(string Msg)
{
	local string Low, Sq, W;
	local int i;

	if ( FlagWords.Length == 0 )
	{
		return false;
	}
	Msg = Locs(Msg);
	Low = " " $ Words(Msg) $ " ";
	Sq = Squash(Msg);
	for ( i = 0; i < FlagWords.Length; i++ )
	{
		W = Locs(FlagWords[i]);
		if ( Left(W, 1) == "=" )
		{
			W = Words(Mid(W, 1));
			if ( W != "" && InStr(Low, " " $ W $ " ") != INDEX_NONE )
			{
				return true;
			}
		}
		else
		{
			W = Squash(W);
			if ( W != "" && InStr(Sq, W) != INDEX_NONE )
			{
				return true;
			}
		}
	}
	return false;
}

// Only the letters and digits (characters outside ASCII are kept).
static function string Squash(string S)
{
	local string R;
	local int i, A;

	for ( i = 0; i < Len(S); i++ )
	{
		A = Asc(Mid(S, i, 1));
		if ( A > 127 || (A >= 48 && A <= 57) || (A >= 97 && A <= 122) )
		{
			R $= Chr(A);
		}
	}
	return R;
}

// Symbols and runs of spaces as one space, so " word " finds whole words.
static function string Words(string S)
{
	local string R;
	local int i, A;
	local bool bSpace;

	for ( i = 0; i < Len(S); i++ )
	{
		A = Asc(Mid(S, i, 1));
		if ( A > 127 || (A >= 48 && A <= 57) || (A >= 97 && A <= 122) )
		{
			R $= Chr(A);
			bSpace = false;
		}
		else if ( !bSpace && R != "" )
		{
			R $= " ";
			bSpace = true;
		}
	}
	if ( bSpace )
	{
		R = Left(R, Len(R) - 1);
	}
	return R;
}

/* ------------------------------------------------------------------------------------------------
 *	Storage
 * ------------------------------------------------------------------------------------------------ */

static function string Enc(string S)
{
	local string R, C;
	local int i, A;

	for ( i = 0; i < Len(S); i++ )
	{
		C = Mid(S, i, 1);
		A = Asc(C);
		if ( A == 37 )       R $= "%25";
		else if ( A == 124 ) R $= "%7C";
		else if ( A == 34 )  R $= "%22";
		else if ( A == 92 )  R $= "%5C";
		else if ( A < 32 || A > 126 ) R $= "%u" $ class'CD_StatsWeb'.static.HexDigits(A, 4);
		else R $= C;
	}
	return R;
}

// A stored field as the text of a JavaScript string (ASCII, safe inside <script>).
static function string FieldToJs(string F)
{
	// every replacement below needs one of these four characters
	if ( InStr(F, "%") == INDEX_NONE && InStr(F, "\\") == INDEX_NONE && InStr(F, "\"") == INDEX_NONE && InStr(F, "<") == INDEX_NONE )
	{
		return F;
	}
	F = Repl(F, "\\", "\\\\");
	F = Repl(F, "\"", "\\\"");   // only in a hand-edited ini
	F = Repl(F, "%u", "\\u");
	F = Repl(F, "%22", "\\\"");
	F = Repl(F, "%5C", "\\\\");
	F = Repl(F, "%7C", "|");
	F = Repl(F, "%25", "%");
	F = Repl(F, "<", "\\u003c");
	return F;
}

static function string Dec(string F)
{
	local string R;
	local int p;

	F = Repl(F, "%22", "\"");
	F = Repl(F, "%5C", "\\");
	F = Repl(F, "%7C", "|");
	while ( F != "" )
	{
		p = InStr(F, "%u");
		if ( p == INDEX_NONE )
		{
			R $= F;
			break;
		}
		R $= Left(F, p) $ Chr(class'xVoteWebApp'.static.HexValue(Mid(F, p + 2, 4)));
		F = Mid(F, p + 6);
	}
	return Repl(R, "%25", "%");
}
