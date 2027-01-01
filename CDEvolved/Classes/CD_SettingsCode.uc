//=============================================================================
// CD_SettingsCode
//=============================================================================
// Settings code (ROADMAP #6): the match settings in one line, so they can be
// shared in Discord or a video description and loaded back with one command.
//
//   cde1/sc=ts_mig_v2/mm=40/sp=0.8/cs=8/wsf=12
//
// - "cde1" is the format version.  A code without it is accepted as well.
// - Each key is the setting's shortest chat command without "!cd"
//   (mm = !cdmm = MaxMonsters), so the keys are the ones players already
//   know from chat.
// - Every dynamic setting and the spawn cycle are always written.  Other
//   settings are written only when they differ from their default, which
//   keeps the code short.
// - Loading a code changes only the settings it lists.  Each one goes
//   through the same chat command handler as typing it, so permissions and
//   the moment a change takes effect are the same as in chat.
//
// Setting values never contain "=" (they use letters, digits and ". , ; * _"),
// and only a table has "/", between its rows. So "/" separates the entries, and
// an entry without "=" after a table is that table's next row.
//=============================================================================

class CD_SettingsCode extends Object
	DependsOn(CD_ChatCommander);

const CODE_VERSION = "cde1";

// The shortest chat command name of a setting, e.g. "!cdmm" of
// ("!cdmaxmonsters", "!cdmm").
static function string ShortestCommand(const out array<string> Names)
{
	local string Best;
	local int i;

	Best = "";
	for (i = 0; i < Names.Length; i++)
	{
		if (Best == "" || Len(Names[i]) < Len(Best))
		{
			Best = Names[i];
		}
	}
	return Best;
}

// Boolean settings store string(bool), which UE3 localizes ("True" on an
// English server, a Japanese word on a Japanese one).  Codes and the settings menu
// always use "true" / "false" so a code works on a server in any language;
// the settings accept those words in every language.
static function string NormalizeValue(string Value)
{
	if (Value ~= "true" || Value ~= string(true))
	{
		return "true";
	}
	if (Value ~= "false" || Value ~= string(false))
	{
		return "false";
	}
	return Value;
}

// "!cdmm" -> "mm"
static function string KeyOfCommand(string Command)
{
	if (Left(Command, 3) ~= "!cd")
	{
		return Locs(Mid(Command, 3));
	}
	return Locs(Command);
}

static function bool ShouldWrite(CD_Setting Setting, string Value)
{
	local CD_BasicSetting Basic;

	Basic = CD_BasicSetting(Setting);
	if (Basic == None)
	{
		return true; // dynamic settings set the difficulty: always written
	}
	if (Setting.GetOptionName() ~= "SpawnCycle")
	{
		return true;
	}
	return !(Value ~= Basic.DefaultSettingIndicator);
}

// Builds the code from the settings as they will be at the next wave
// (the current values when nothing is staged).
static function string Build(const out array<CD_Setting> Settings)
{
	local StructChatCommand scc;
	local string Code, Value;
	local int i;

	Code = CODE_VERSION;
	for (i = 0; i < Settings.Length; i++)
	{
		if (!Settings[i].GetChatWriteCommand(scc))
		{
			continue;
		}
		Value = NormalizeValue(Settings[i].GetStagedIndicator());
		if (Value == "" || !ShouldWrite(Settings[i], Value))
		{
			continue;
		}
		Code $= "/" $ KeyOfCommand(ShortestCommand(scc.Names)) $ "=" $ Locs(Value);
	}
	return Code;
}

// Splits a code into keys and values.  Returns the number of entries that
// could not be read (no "=", an empty key or an empty value).
static function int Parse(string Code, out array<string> Keys, out array<string> Values)
{
	local array<string> Entries;
	local int i, Eq, Bad;
	local string Entry;

	Keys.Length = 0;
	Values.Length = 0;

	ParseStringIntoArray(Code, Entries, "/", true);
	for (i = 0; i < Entries.Length; i++)
	{
		Entry = Entries[i];
		// Trim spaces around entries (codes are often pasted with them).
		while (Left(Entry, 1) == " ") Entry = Mid(Entry, 1);
		while (Right(Entry, 1) == " ") Entry = Left(Entry, Len(Entry) - 1);

		if (Entry == "" || (i == 0 && Entry ~= CODE_VERSION))
		{
			continue;
		}

		Eq = InStr(Entry, "=");
		if (Eq == INDEX_NONE && Values.Length > 0 && Left(Values[Values.Length - 1], 6) == "table;" && InStr(Entry, " ") == INDEX_NONE)
		{
			Values[Values.Length - 1] $= "/" $ Entry; // the next row of a table
			continue;
		}
		if (Eq <= 0 || Eq == Len(Entry) - 1 || InStr(Entry, " ") != INDEX_NONE)
		{
			Bad++;
			continue;
		}

		Keys.AddItem(Locs(Left(Entry, Eq)));
		Values.AddItem(Locs(Mid(Entry, Eq + 1)));
	}
	return Bad;
}

// The registered chat write command for a key ("mm" -> "!cdmm"), or "" when
// no setting uses that key.
/* the chat command that writes the setting named OptionName (#52, restoring from the history) */
static function string WriteCommandForOption(const out array<CD_Setting> Settings, string OptionName)
{
	local StructChatCommand scc;
	local int i;

	for (i = 0; i < Settings.Length; i++)
	{
		if (Settings[i].GetOptionName() ~= OptionName && Settings[i].GetChatWriteCommand(scc) && scc.Names.Length > 0)
		{
			return scc.Names[0];
		}
	}
	return "";
}

static function string FindWriteCommand(const out array<CD_Setting> Settings, string Key)
{
	local StructChatCommand scc;
	local int i, j;

	for (i = 0; i < Settings.Length; i++)
	{
		if (!Settings[i].GetChatWriteCommand(scc))
		{
			continue;
		}
		for (j = 0; j < scc.Names.Length; j++)
		{
			if (KeyOfCommand(scc.Names[j]) == Key)
			{
				return scc.Names[j];
			}
		}
	}
	return "";
}
