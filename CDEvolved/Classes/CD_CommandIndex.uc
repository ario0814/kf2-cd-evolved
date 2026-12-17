//=============================================================================
// CD_CommandIndex
//=============================================================================
// The chat commands in the client (CD_CommandCatalog, generated from the mod
// source) with their text in the game's language: what the command bar and
// the Commands page suggest and explain.
//=============================================================================

class CD_CommandIndex extends Object;

struct CommandInfo
{
	var string Id;
	var array<string> Names;
	var string Cat;             // info, server, client, fun or settings
	var array<string> Params;   // parameter hints
	var byte Auth;              // authority level it needs
	var byte View;              // CD_ChatCommander.VIEW_*
	var string Option;          // settings
	var string Group;           // settings
	var bool bRead, bWrite;     // settings
	var string Summary;         // one line (a setting: its name)
	var string Details;         // what it does (a setting: its help)
};

var array<CommandInfo> Commands;

function Load()
{
	local class<CD_CommandCatalog> Cat;
	local array<string> Keys, Vals, IntKeys, IntVals;
	local string Lang, K;
	local int i;
	local CommandInfo C;

	Cat = class'CD_CommandCatalog';
	Lang = GetLanguage();
	for (i = 0; i < Cat.default.Texts.Length; i++)
	{
		if (Cat.default.Texts[i].K != "")
		{
			K = Cat.default.Texts[i].K;
			if (Cat.default.Texts[i].L == Lang)
			{
				Keys.AddItem(K);
				Vals.AddItem(Cat.default.Texts[i].T);
			}
			else if (Cat.default.Texts[i].L == "INT")
			{
				IntKeys.AddItem(K);
				IntVals.AddItem(Cat.default.Texts[i].T);
			}
		}
		else if (Cat.default.Texts[i].L == Lang && Vals.Length > 0)
		{
			Vals[Vals.Length - 1] $= Cat.default.Texts[i].T;
		}
		else if (Cat.default.Texts[i].L == "INT" && IntVals.Length > 0)
		{
			IntVals[IntVals.Length - 1] $= Cat.default.Texts[i].T;
		}
	}

	Commands.Length = 0;
	for (i = 0; i < Cat.default.Entries.Length; i++)
	{
		C.Id = Cat.default.Entries[i].Id;
		C.Names.Length = 0;
		ParseStringIntoArray(Cat.default.Entries[i].Names, C.Names, " ", true);
		C.Cat = Cat.default.Entries[i].Cat;
		C.Params.Length = 0;
		if (Cat.default.Entries[i].Params != "")
		{
			ParseStringIntoArray(class'CD_ChatText'.static.Decode(Cat.default.Entries[i].Params), C.Params, "#", true);
		}
		C.Auth = Cat.default.Entries[i].Auth;
		C.View = Cat.default.Entries[i].View;
		C.Option = Cat.default.Entries[i].Option;
		C.Group = Cat.default.Entries[i].Group;
		C.bRead = Cat.default.Entries[i].bRead;
		C.bWrite = Cat.default.Entries[i].bWrite;
		if (C.Cat == "settings")
		{
			C.Summary = LocalizeOr("CD_SettingName", C.Option, "CDEvolvedWeb", C.Option);
			C.Details = LocalizeOr("CD_SettingHelp", C.Option, "CDEvolved", "");
		}
		else
		{
			C.Summary = TextOf("S." $ C.Id, Keys, Vals, IntKeys, IntVals);
			C.Details = TextOf("D." $ C.Id, Keys, Vals, IntKeys, IntVals);
		}
		Commands.AddItem(C);
	}
}

static function string LocalizeOr(string Section, string Key, string Package, string Fallback)
{
	local string S;

	S = Localize(Section, Key, Package);
	if (S == "" || (Left(S, 1) == "?" && Right(S, 1) == "?"))
	{
		return Fallback;
	}
	return S;
}

static function string TextOf(string Key, const out array<string> Keys, const out array<string> Vals,
	const out array<string> IntKeys, const out array<string> IntVals)
{
	local int i;

	i = Keys.Find(Key);
	if (i != INDEX_NONE)
	{
		return class'CD_ChatText'.static.Decode(Vals[i]);
	}
	i = IntKeys.Find(Key);
	return (i == INDEX_NONE) ? "" : class'CD_ChatText'.static.Decode(IntVals[i]);
}

// The command with this name ("!cdinfo" or "cdinfo"), or INDEX_NONE.
function int FindByName(string CmdName)
{
	local int i;

	CmdName = Locs(CmdName);
	if (Left(CmdName, 1) != "!")
	{
		CmdName = "!" $ CmdName;
	}
	for (i = 0; i < Commands.Length; i++)
	{
		if (Commands[i].Names.Find(CmdName) != INDEX_NONE)
		{
			return i;
		}
	}
	return INDEX_NONE;
}

// The name to show and complete: the one that starts with what was typed,
// else the shortest.
function string BestName(int Index, string Typed)
{
	local int i;
	local string Best;

	Best = "";
	Typed = Locs(Typed);
	if (Left(Typed, 1) != "!")
	{
		Typed = "!" $ Typed;
	}
	for (i = 0; i < Commands[Index].Names.Length; i++)
	{
		if (Len(Typed) > 1 && Left(Commands[Index].Names[i], Len(Typed)) == Typed)
		{
			return Commands[Index].Names[i];
		}
		if (Best == "" || Len(Commands[Index].Names[i]) < Len(Best))
		{
			Best = Commands[Index].Names[i];
		}
	}
	return Best;
}

// The commands that fit what was typed, best first: a name that is it, starts
// with it or has it, then its text (searching "spawn" or a word in the
// game's language finds commands too), then names a typo or two away.
function FindMatches(string Typed, out array<int> Found)
{
	local array<int> Scores;
	local int i, j, k, Best, S, d, Close;
	local string Q, N, Low;

	Found.Length = 0;
	Q = Locs(Typed);
	if (Left(Q, 1) == "!")
	{
		Q = Mid(Q, 1);
	}
	for (i = 0; i < Commands.Length; i++)
	{
		Best = 999;
		for (j = 0; j < Commands[i].Names.Length; j++)
		{
			N = Mid(Commands[i].Names[j], 1);
			if (Q == "")
			{
				S = 100;
			}
			else if (N == Q)
			{
				S = 0;
			}
			else if (Left(N, Len(Q)) == Q)
			{
				S = 10 + Len(N) - Len(Q);
			}
			else if (Left(N, 2) == "cd" && Left(Mid(N, 2), Len(Q)) == Q)
			{
				S = 40 + Len(N) - Len(Q);
			}
			else if (InStr(N, Q) != INDEX_NONE)
			{
				S = 80;
			}
			else
			{
				S = 999;
				if (Len(Q) >= 3)
				{
					d = class'CD_ChatText'.static.Distance(Q, N, Len(Q) >= 6 ? 2 : 1);
					if (d <= (Len(Q) >= 6 ? 2 : 1))
					{
						S = 200 + d;
					}
				}
			}
			Best = Min(Best, S);
		}
		if (Best == 999 && Q != "")
		{
			Low = Locs(Commands[i].Summary @ Commands[i].Option);
			if (InStr(Low, Q) != INDEX_NONE)
			{
				Best = 150;
			}
		}
		if (Best == 999)
		{
			continue;
		}
		// keep Found sorted by score, then by the catalog order
		k = 0;
		while (k < Found.Length && Scores[k] <= Best)
		{
			k++;
		}
		Found.InsertItem(k, i);
		Scores.InsertItem(k, Best);
		if (Best < 200)
		{
			Close++;
		}
	}
	// typo matches only when little else fits
	if (Close >= 3)
	{
		while (Found.Length > Close)
		{
			Found.Remove(Found.Length - 1, 1);
		}
	}
}

// The values a parameter can take, when its hint lists them:
// "full|basic|boss", "bool", "1-5", or one plain word ("apply").
// Placeholders ("int", "cycle name", "wave") give none.
static function ChoicesOf(string Hint, out array<string> Out)
{
	local array<string> Parts;
	local int i, Lo, Hi, Dash;

	Out.Length = 0;
	Hint = Locs(Hint);
	if (Hint == "bool")
	{
		Out.AddItem("true");
		Out.AddItem("false");
		return;
	}
	Dash = InStr(Hint, "-");
	if (Dash > 0 && IsNumber(Left(Hint, Dash)) && IsNumber(Mid(Hint, Dash + 1)))
	{
		Lo = int(Left(Hint, Dash));
		Hi = int(Mid(Hint, Dash + 1));
		if (Hi >= Lo && Hi - Lo <= 10)
		{
			for (i = Lo; i <= Hi; i++)
			{
				Out.AddItem(string(i));
			}
		}
		return;
	}
	ParseStringIntoArray(Hint, Parts, "|", true);
	for (i = 0; i < Parts.Length; i++)
	{
		if (IsWord(Parts[i]) && InStr("|int|float|bool|wave|wavex|wsfx|player|", "|" $ Parts[i] $ "|") == INDEX_NONE)
		{
			Out.AddItem(Parts[i]);
		}
	}
}

static function bool IsNumber(string S)
{
	local int i;

	if (S == "")
	{
		return false;
	}
	for (i = 0; i < Len(S); i++)
	{
		if (InStr("0123456789", Mid(S, i, 1)) == INDEX_NONE)
		{
			return false;
		}
	}
	return true;
}

static function bool IsWord(string S)
{
	local int i;

	if (S == "")
	{
		return false;
	}
	for (i = 0; i < Len(S); i++)
	{
		if (InStr("abcdefghijklmnopqrstuvwxyz0123456789_", Mid(S, i, 1)) == INDEX_NONE)
		{
			return false;
		}
	}
	return true;
}

// The parameter hint the Nth parameter fills ("reason..." takes the rest), or "".
function string HintOf(int Index, int Param)
{
	local int n;

	n = Commands[Index].Params.Length;
	if (n == 0 || Param < 0)
	{
		return "";
	}
	if (Param < n)
	{
		return Commands[Index].Params[Param];
	}
	return (Right(Commands[Index].Params[n - 1], 3) == "...") ? Commands[Index].Params[n - 1] : "";
}

// A look-up the player can show to everyone with "all" (CD_ChatCommander.CanShare).
function bool CanShare(int Index, int ParamCount)
{
	local int i;

	for (i = 0; i < Commands[Index].Params.Length; i++)
	{
		if (InStr("|" $ Locs(Commands[Index].Params[i]) $ "|", "|all|") != INDEX_NONE)
		{
			return false;
		}
	}
	return Commands[Index].View == 1 || (Commands[Index].View == 2 && ParamCount == 0);
}

// Only the sender sees the line and the reply (CD_ChatCommander.IsPrivateCall).
function bool IsPrivate(int Index, int ParamCount)
{
	switch (Commands[Index].View)
	{
		case 1: return true;
		case 2: return ParamCount == 0;
		case 3: return true;
	}
	return false;
}
