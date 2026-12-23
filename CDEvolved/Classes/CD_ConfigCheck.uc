//=============================================================================
// CD_ConfigCheck (ROADMAP #47)
//=============================================================================
// Looks for settings that conflict or will not work as meant: a spawn cycle
// that does not exist or has no version for this game length, a CohortSize
// over MaxMonsters, values far outside the usual range. Runs when the match
// starts and again after the settings change; admins get the problems in
// chat, everyone can ask with !cdcheck, and the WebAdmin CD page lists them.
//
// The texts are in [xVoteWebApp] (CheckXxx keys) so the WebAdmin can show
// them in the visitor's language; chat uses <local>xVoteWebApp.CheckXxx</local>.
//=============================================================================
class CD_ConfigCheck extends Object within CD_Survival;

struct CheckLine
{
	var byte Level;     // 0 a warning, 1 an error (it will not work as set)
	var string Key;     // xVoteWebApp.Check<Key>
	var string Args;    // %1|%2...
};

var array<CheckLine> Lines;
var string LastSeen;    // the problems admins were last told about

function Add(byte Level, string Key, optional string Args)
{
	local CheckLine L;

	L.Level = Level;
	L.Key = Key;
	L.Args = Args;
	Lines.AddItem(L);
}

function Run()
{
	local CD_SpawnCycle_Preset SCP;
	local array<string> Defs;
	local int i;

	Lines.Length = 0;

	if ( SpawnCycle ~= "ini" )
	{
		if ( SpawnCycleDefs.Length == 0 )
		{
			Add(1, "CycleIniEmpty");
		}
	}
	else if ( !(SpawnCycle ~= "unmodded") && SpawnCycleCatalog != None )
	{
		if ( !SpawnCycleCatalog.ExistThisCycle(SpawnCycle, SCP) || SCP == None )
		{
			Add(1, "CycleUnknown", SpawnCycle);
		}
		else
		{
			switch ( GameLength )
			{
				case 0:  SCP.GetShortSpawnCycleDefs(Defs); break;
				case 1:  SCP.GetNormalSpawnCycleDefs(Defs); break;
				default: SCP.GetLongSpawnCycleDefs(Defs);
			}
			if ( Defs.Length == 0 )
			{
				Add(1, "CycleNoLength", SpawnCycle $ "|" $ (GameLength == 0 ? 4 : (GameLength == 1 ? 7 : 10)));
			}
		}
	}
	if ( MaxMonstersInt > 0 && CohortSizeInt > MaxMonstersInt )
	{
		Add(0, "CohortOverMM", CohortSizeInt $ "|" $ MaxMonstersInt);
	}
	if ( MaxMonstersInt > 64 )
	{
		Add(0, "MMHigh", string(MaxMonstersInt));
	}
	if ( SpawnPollFloat > 0.f && SpawnPollFloat < 0.25f )
	{
		Add(0, "PollFast", class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(SpawnPollFloat));
	}
	else if ( SpawnPollFloat > 5.f )
	{
		Add(0, "PollSlow", class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(SpawnPollFloat));
	}
	if ( WaveSizeFakesInt > 32 )
	{
		Add(0, "WSFHigh", string(WaveSizeFakesInt));
	}
	if ( TraderTimeInt > 0 && TraderTimeInt < 15 )
	{
		Add(0, "TraderShort", string(TraderTimeInt));
	}
	if ( ZedSpeedMult > 1.5f )
	{
		Add(0, "ZedSpeedHigh", class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(ZedSpeedMult));
	}
	if ( bDisableBoss && BossCountInt > 1 )
	{
		Add(0, "BossCountIgnored", string(BossCountInt));
	}
	if ( class'CD_Schedule'.default.bEnabled )
	{
		for ( i = 0; i < class'CD_Schedule'.default.Rules.Length; i++ )
		{
			if ( class'CD_Schedule'.static.RuleProblem(Outer, class'CD_Schedule'.default.Rules[i]) != "" )
			{
				Add(1, "SchedRule", string(i + 1));
			}
		}
	}
}

/* the problems as chat lines, one per line, with <local> tags */
function string ChatText()
{
	local string s;
	local int k;

	if ( Lines.Length == 0 )
	{
		return "<local>xVoteWebApp.CheckAllGood</local>";
	}
	s = "<local>xVoteWebApp.CheckHeading|" $ Lines.Length $ "</local>";
	for ( k = 0; k < Lines.Length; k++ )
	{
		s $= "\n" $ (Lines[k].Level > 0 ? "<local>xVoteWebApp.CheckError</local>" : "<local>xVoteWebApp.CheckWarn</local>")
			$ "<local>xVoteWebApp.Check" $ Lines[k].Key $ (Lines[k].Args != "" ? "|" $ Lines[k].Args : "") $ "</local>";
	}
	return s;
}

/* one line in the server's own language, for the log */
static function string Fill(string Text, string Args)
{
	local array<string> A;
	local int k;

	ParseStringIntoArray(Args, A, "|", false);
	for ( k = A.Length - 1; k >= 0; k-- )
	{
		Text = Repl(Text, "%" $ (k + 1), A[k]);
	}
	return Text;
}

/* runs the check; writes new problems to the log and tells the admins in the game */
function Report(bool bTellAdmins)
{
	local string Seen;
	local int k;
	local CD_PlayerController CDPC;

	Run();
	for ( k = 0; k < Lines.Length; k++ )
	{
		Seen $= Lines[k].Key $ "=" $ Lines[k].Args $ ";";
	}
	if ( Seen == LastSeen )
	{
		return;
	}
	LastSeen = Seen;
	for ( k = 0; k < Lines.Length; k++ )
	{
		// the key and values only: the log is not Unicode
		LogInternal("Settings check: " $ (Lines[k].Level > 0 ? "error " : "warning ") $ Lines[k].Key $ (Lines[k].Args != "" ? " (" $ Lines[k].Args $ ")" : ""), 'CD');
	}
	if ( !bTellAdmins || Lines.Length == 0 )
	{
		return;
	}
	foreach WorldInfo.AllControllers(class'CD_PlayerController', CDPC)
	{
		if ( CDPC.PlayerReplicationInfo != None && ( CDPC.PlayerReplicationInfo.bAdmin
			|| (CDPC.GetCDPRI() != None && CDPC.GetCDPRI().AuthorityLevel >= class'CD_ChatCommander'.const.AdminLevel) ) )
		{
			CDPC.LocalizedClientMessage(ChatText());
		}
	}
}
