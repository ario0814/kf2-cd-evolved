//=============================================================================
// CD_SettingsHistory (ROADMAP #52)
//=============================================================================
// Every change of a CD setting: when, who, the setting, the value before and
// after. Kept in KFCDEvolved.ini ([CDEvolved.CD_SettingsHistory]), the newest
// last, at most MaxEntries (0 means 100). !cdhistory lists the latest,
// !cdrestore <n> puts the value from before change n back, and the WebAdmin
// CD page lists them with a restore button.
//=============================================================================
class CD_SettingsHistory extends Info
	config(CDEvolved);

var config array<string> Entries;   // "time|who|setting|before|after"
var config int MaxEntries;

function int Cap()
{
	return (MaxEntries <= 0) ? 100 : Clamp(MaxEntries, 10, 1000);
}

static function string Clean(string s)
{
	return Repl(Repl(s, "|", "/"), "\n", " ");
}

function Add(string Who, string Setting, string Before, string After)
{
	if ( Before == After )
	{
		return;
	}
	Entries.AddItem(TimeStamp() $ "|" $ Clean(Who) $ "|" $ Clean(Setting) $ "|" $ Clean(Before) $ "|" $ Clean(After));
	if ( Entries.Length > Cap() )
	{
		Entries.Remove(0, Entries.Length - Cap());
	}
	SaveConfig();
}

/* change n, 1 being the newest */
function bool Get(int n, out string When, out string Who, out string Setting, out string Before, out string After)
{
	local array<string> P;

	if ( n < 1 || n > Entries.Length )
	{
		return false;
	}
	ParseStringIntoArray(Entries[Entries.Length - n], P, "|", false);
	if ( P.Length < 5 )
	{
		return false;
	}
	When = P[0];
	Who = P[1];
	Setting = P[2];
	Before = P[3];
	After = P[4];
	return true;
}

/* the latest Count changes as chat lines */
function string ChatText(int Count)
{
	local string s, When, Who, Setting, Before, After;
	local int n;

	if ( Entries.Length == 0 )
	{
		return "<local>xVoteWebApp.HistoryNone</local>";
	}
	s = "<local>xVoteWebApp.HistoryHeading|" $ Entries.Length $ "</local>";
	for ( n = 1; n <= Min(Count, Entries.Length); n++ )
	{
		if ( Get(n, When, Who, Setting, Before, After) )
		{
			s $= "\n#" $ n $ " " $ Mid(When, 5) $ " " $ Who $ ": " $ Setting $ " " $ Before $ " -> " $ After;
		}
	}
	return s;
}
