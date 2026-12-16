//=============================================================================
// CD_SpawnCycleCatalog
//=============================================================================
// SpawnCycle preset/inidata parsing.  This class exposes the highest level
// of abstraction for SpawnCycle handling; it is the main entry point for other
// components trying to manipulate or load SpawnCycles.
//=============================================================================

class CD_SpawnCycleCatalog extends Object
	DependsOn(CD_CycleScorer);

`include(CD_Log.uci)

struct SpawnCycleOverview
{
	var string CycleName, Author, PubDate, FinalLargeRatio, bQP, bAlbino;
};

var private array< class< KFPawn_Monster > > AIClassList;
var array<CD_SpawnCycle_Preset> SpawnCyclePresetList;
var array<SpawnCycleOverview> CycleOverviews;
var private CD_ConsolePrinter CDCP;
var private bool EnableLogging;
var bool bNoShooter;

// Difficulty scores (#25) of the presets at the baseline, same order as
// SpawnCyclePresetList.  Computed on first use (CD_CycleScorer).
var private CD_CycleScorer Scorer;
var private array<CD_CycleScorer.CycleScore> PresetScores;
var private array<byte> PresetScored;

function Initialize( const out array< class< KFPawn_Monster > > NewAIClassList, CD_ConsolePrinter NewCDCP, const bool NewEnableLogging )
{
	AIClassList = NewAIClassList;
	CDCP = NewCDCP;
	EnableLogging = NewEnableLogging;
	InitSpawnCyclePresetList();
}

function SetLogging( bool b )
{
	EnableLogging = b;
}

public function array< class< KFPawn_Monster > > GetAIClassList()
{
	return AIClassList;
}

/*
 * Resolve a SpawnCycle preset name, check that it is defined
 * under the supplied GameLength, and then parse it and copy
 * its wave data into the WaveInfos pass-by-ref parameter.
 *
 * Returns true if successful, false if unsuccessful.  If false
 * the WaveInfos should be ignored.
 */
function bool ParseSquadCyclePreset( const string CycleName, const int GameLength, out array<CD_AIWaveInfo> WaveInfos )
{
	local array<string> CycleDefs;
	local CD_SpawnCycleParser SCParser;

	WaveInfos.Length = 0;

	if ( None == ResolvePreset( CycleName, GameLength, CycleDefs ) )
	{
		`cdlog("Unable to map SpawnCycle="$ CycleName $" to a preset", EnableLogging);
		return false;
	}

	SCParser = new class'CD_SpawnCycleParser';
	SCParser.SetConsolePrinter( CDCP );
	SCParser.SetLogging( EnableLogging );
	
	if ( !SCParser.ParseFullSpawnCycle( CycleDefs, AIClassList, WaveInfos ) )
	{
		`cdlog("Found a preset corresponding to SpawnCycle="$ CycleName $", but failed to parse it", EnableLogging);
		return false;
	}
	
	`cdlog("Located and parsed preset corresponding to SpawnCycle="$ CycleName, EnableLogging);
	return true;
}

/*
 * Convert the supplied list of CycleDefs into WaveInfos, checking
 * that the number of CycleDefs matches the number of non-boss waves
 * on GameRLength.
 *
 * Returns true if successful, false if unsuccessful.  If false
 * the WaveInfos should be ignored.
 */
function bool ParseIniSquadCycle( const array<string> CycleDefs, const int GameLength, out array<CD_AIWaveInfo> WaveInfos )
{
	local int ExpectedWaveCount;
	local CD_SpawnCycleParser SCParser;

	if ( CycleDefs.length == 0 )
	{
		CDCP.Print("WARNING SpawnCycle=ini appears to define no waves"$
		               " (are there any SpawnCycleDefs lines in KFGame.ini?)");
		return false;
	}

	SCParser = new class'CD_SpawnCycleParser';
	SCParser.SetConsolePrinter( CDCP );
	SCParser.SetLogging( EnableLogging );
	
	if ( !SCParser.ParseFullSpawnCycle( CycleDefs, AIClassList, WaveInfos ) )
	{
		return false;
	}
	
	// Number of parsed waves must match the current gamelength
	// (Parsed waves only cover non-boss waves)
	switch( GameLength )
	{
		case GL_Short:  ExpectedWaveCount = 4;  break;
		case GL_Normal: ExpectedWaveCount = 7;  break;
		case GL_Long:   ExpectedWaveCount = 10; break;
	};
	
	if ( WaveInfos.length != ExpectedWaveCount )
	{
		CDCP.Print("WARNING SpawnCycle=ini defines "$ WaveInfos.length $
		               " waves, but there are "$ ExpectedWaveCount $" waves in this GameLength");
		return false;
	}
	
	return true;
}

/*
 * Print recognized SpawnCycle presets -- that is, everything
 * but unmodded or ini -- to the console.
 */
function PrintPresets()
{
	local int i;
	local CD_SpawnCycle_Preset SCPreset;

	CDCP.Print( "Total available SpawnCycle presets: "$ SpawnCyclePresetList.length, false );

	if ( 0 < SpawnCyclePresetList.length )
	{
		CDCP.Print( "Listing format:", false);
		CDCP.Print( "    <SpawnCycle name> by <author> (<accession date>) [SML]", false );
		CDCP.Print( "The SML letters denote supported game lengths (Short/Medium/Long)", false);
		CDCP.Print( "-------------------------------------------------------------------", false );
	}

	for ( i = 0; i < SpawnCyclePresetList.length; i++ )
	{
		SCPreset = SpawnCyclePresetList[i];
		CDCP.Print( "    "$ SCPreset.GetName()$" by "$ SCPreset.GetAuthor() $
		            " ("$ SCPreset.GetDate() $") "$ GetLengthBadgeForPreset( SCPreset ) , false );
	}
}

function string PrintPresetsOnline()
{
	local int i;
	local CD_SpawnCycle_Preset SCPreset;
	local string Result;

	Result = "Total available SpawnCycle presets: "$ SpawnCyclePresetList.length $"\n";

	for ( i = 0; i < SpawnCyclePresetList.length; i++ )
	{
		SCPreset = SpawnCyclePresetList[i];
		Result $= "    "$ SCPreset.GetName()$" by "$ SCPreset.GetAuthor() $
		            " ("$ SCPreset.GetDate() $") "$ GetLengthBadgeForPreset( SCPreset ) $"\n";
	}

	return Result;
}

/*
 * Lookup a CD_SpawnCycle_Preset object corresponding to CycleName,
 * copying its wave definition strings into CycleDefs if found.
 *
 * Returns true if successful.  Returns false otherwise, in which
 * case CycleDefs should be ignored.
 */
function CD_SpawnCycle_Preset ResolvePreset( const string CycleName, const int GameLength, out array<string> CycleDefs )
{
	local CD_SpawnCycle_Preset SCPreset;
	local int i;

	// Avoidable linear search; this is another case where I wish unrealscript
	// had an associative array/hashtable
	for ( i = 0; i < SpawnCyclePresetList.length; i++ )
	{
		if ( CycleName == SpawnCyclePresetList[i].GetName() )
		{
			SCPreset = SpawnCyclePresetList[i];
			break;
		}
	}

	`cdlog("SCPreset: "$ SCPreset, EnableLogging);

	if ( SCPreset == None )
	{
		CDCP.Print("WARNING Not a recognized SpawnCycle value: \""$ CycleName $"\"");
		return None;
	}

	switch( GameLength )
	{
		case GL_Short:  SCPreset.GetShortSpawnCycleDefs( CycleDefs );  break;
		case GL_Normal: SCPreset.GetNormalSpawnCycleDefs( CycleDefs ); break;
		case GL_Long:   SCPreset.GetLongSpawnCycleDefs( CycleDefs );   break;
	};
       	
	if ( 0 == CycleDefs.length )
	{
		CDCP.Print( "WARNING SpawnCycle="$ CycleName $" exists but is not defined for the current GameLength.\n" $
		                "   The following GameLength(s) are supported by SpawnCycle="$ CycleName $":\n" $
		                "   " $ GetSupportedGameLengthString( SCPreset ) );
		return None;
       	}

	return SCPreset;
}

private function InitSpawnCyclePresetList()
{
	if ( 0 == SpawnCyclePresetList.length )
	{
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.albino_heavy');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.basic_light');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.basic_moderate');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.basic_heavy');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.dtf_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_poundemonium');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v3');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v4');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v5');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_pro_v5_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_semi_pro');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nam_semi_pro_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.rd_kta');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.rd_odt');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.rd_sam');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asl_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asl_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asl_v3');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.pubs_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_mig_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_mig_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_mig_v3');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_mig_v4');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_mig_v1_p');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ts_lk313_stg');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doom_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doom_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doom_v2_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doom_v2_short');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.grand_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.bl_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.bl_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.osffi_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doomsday_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.fpp_v1');	
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.pro6');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.pro6_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.pro_short');

		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.mko_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.doom_v2_plus_rmk');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asp_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asp_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asp_v3');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asp_fp_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.asp_fp_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.osffi_v1_ms');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.machine_solo');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.bl_light');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.su_v1_short');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.su_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.poopro_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.dtf_pm');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.dtf_pm_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.dtf_pm_plus_fx');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.who_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.who_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ebr_hh_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nt_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.jhhc_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.jhscc_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.jhscc_v2');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.jhscc_v3');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.baf_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.nbd_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.albino_mig');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.bomb_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_hotpot');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_hotpot_plus');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_hotpot_hell');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_niubi');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_niubi_v1');
		SpawnCyclePresetList.AddItem(new class'CDEvolvedCycles.ge_niubi_v2');
	}
}

/* ------------------------------------------------ custom cycles from the ini (#17) */

/* Adds one wave of a custom cycle, making the cycle when it is new.
   Returns false when the name belongs to a built-in cycle. */
function bool AddCustomWave( string Cycle, string Author, string PubDate, int Length, int Wave, string Def )
{
	local CD_CustomCyclePreset P;
	local int i;

	Cycle = Locs( Cycle );
	if ( Cycle == "" || Def == "" || Cycle ~= "ini" || Cycle ~= "unmodded" )
	{
		return false;
	}
	for ( i = 0; i < SpawnCyclePresetList.Length; i++ )
	{
		if ( SpawnCyclePresetList[i].GetName() ~= Cycle )
		{
			P = CD_CustomCyclePreset( SpawnCyclePresetList[i] );
			if ( P == None )
			{
				return false;
			}
			break;
		}
	}
	if ( P == None )
	{
		P = new class'CD_CustomCyclePreset';
		P.CycleName = Cycle;
		SpawnCyclePresetList.AddItem( P );
	}
	if ( Author != "" ) P.Author = Author;
	if ( PubDate != "" ) P.PubDate = PubDate;
	P.SetWave( Length, Wave, Def );
	// The cycle changed: score it again when asked
	PresetScores.Length = 0;
	PresetScored.Length = 0;
	return true;
}

/* The server's custom cycles from KFCDEvolved.ini ([CDEvolved.CD_CustomCycles]) */
function LoadCustomCycles()
{
	local int i, k, Added;
	local string Author, PubDate;

	for ( i = 0; i < class'CD_CustomCycles'.default.Waves.Length; i++ )
	{
		Author = "";
		PubDate = "";
		for ( k = 0; k < class'CD_CustomCycles'.default.CycleInfos.Length; k++ )
		{
			if ( class'CD_CustomCycles'.default.CycleInfos[k].Cycle ~= class'CD_CustomCycles'.default.Waves[i].Cycle )
			{
				Author = class'CD_CustomCycles'.default.CycleInfos[k].Author;
				PubDate = class'CD_CustomCycles'.default.CycleInfos[k].Date;
			}
		}
		if ( AddCustomWave( class'CD_CustomCycles'.default.Waves[i].Cycle, Author, PubDate,
			class'CD_CustomCycles'.static.LengthIndex( class'CD_CustomCycles'.default.Waves[i].Length ),
			class'CD_CustomCycles'.default.Waves[i].Wave, class'CD_CustomCycles'.default.Waves[i].Def ) )
		{
			Added++;
		}
		else
		{
			`log("Custom cycle wave ignored (empty, or a built-in cycle's name): " $ class'CD_CustomCycles'.default.Waves[i].Cycle, , 'CD');
		}
	}
	if ( Added > 0 )
	{
		`log("Custom cycles: " $ Added $ " wave lines loaded from [CDEvolved.CD_CustomCycles]", , 'CD');
	}
}

/* Every custom cycle, for sending to a client */
function GetCustomCycles( out array<CD_CustomCyclePreset> Out )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < SpawnCyclePresetList.Length; i++ )
	{
		if ( CD_CustomCyclePreset( SpawnCyclePresetList[i] ) != None )
		{
			Out.AddItem( CD_CustomCyclePreset( SpawnCyclePresetList[i] ) );
		}
	}
}

function ClientSetup()
{
	InitSpawnCyclePresetList();
}

/*
 * Return a string in the form
 * "Short (GameLength=0), Medium (GameLength=1), Long (GameLength=2)"
 * denoting game lengths supported by the supplied preset.
 */
private static function string GetSupportedGameLengthString( CD_SpawnCycle_Preset SCPreset )
{
	local array<string> defs;
	local string result;

	result = "";

	SCPreset.GetShortSpawnCycleDefs( defs );
	if ( 0 < defs.length )
	{
		result $= "Short (GameLength=0), ";
	}

	SCPreset.GetNormalSpawnCycleDefs( defs );
	if ( 0 < defs.length )
	{
		result $= "Medium (GameLength=1), ";
	}

	SCPreset.GetLongSpawnCycleDefs( defs );
	if ( 0 < defs.length )
	{
		result $= "Long (GameLength=2), ";
	}

	return Left( result, Len( result ) - 2 );
}

/*
 * Return a string in the form [SML] denoting game lengths
 * supported by the supplied preset.
 */
private static function string GetLengthBadgeForPreset( CD_SpawnCycle_Preset SCPreset )
{
	local string result;
	local array<string> defs;

	result = "[";

	SCPreset.GetShortSpawnCycleDefs( defs );
	result $= ( 0 < defs.length ? "S" : "_" );

	SCPreset.GetNormalSpawnCycleDefs( defs );
	result $= ( 0 < defs.length ? "M" : "_" );

	SCPreset.GetLongSpawnCycleDefs( defs );
	result $= ( 0 < defs.length ? "L" : "_" );

	result $= "]";

	return result;
}

function bool ExistThisCycle(string CycleName, out CD_SpawnCycle_Preset SCP)
{
	local int i;

	for (i=0; i<SpawnCyclePresetList.length; i++)
	{
		if(CycleName == SpawnCyclePresetList[i].GetName())
		{
			SCP = SpawnCyclePresetList[i];
			return true;
		}
	}
	SCP = none;
	return false;
}

/***** Difficulty scores (#25) *****/

function CD_CycleScorer GetScorer()
{
	if (Scorer == None)
	{
		Scorer = new class'CD_CycleScorer';
	}
	return Scorer;
}

/* The waves a preset is scored with: Long, or the Short ones of a Short-only cycle. */
static function bool GetScoringDefs(CD_SpawnCycle_Preset SCPreset, out array<string> Defs)
{
	SCPreset.GetLongSpawnCycleDefs(Defs);
	if (Defs.Length == 0)
	{
		SCPreset.GetShortSpawnCycleDefs(Defs);
	}
	if (Defs.Length == 0)
	{
		SCPreset.GetNormalSpawnCycleDefs(Defs);
	}
	return Defs.Length > 0;
}

function int FindPresetIndex(string CycleName)
{
	local int i;

	for (i = 0; i < SpawnCyclePresetList.Length; i++)
	{
		if (CycleName ~= SpawnCyclePresetList[i].GetName())
		{
			return i;
		}
	}
	return INDEX_NONE;
}

/* Whether GetPresetScore has already scored preset Index (so it is cheap now). */
function bool IsPresetScored(int Index)
{
	return Index >= 0 && Index < PresetScored.Length && PresetScored.Length == SpawnCyclePresetList.Length && PresetScored[Index] != 0;
}

/* Score at the baseline (Long / HoE / WSF 12 / MM 32 / CS 6), cached. */
function bool GetPresetScore(int Index, out CD_CycleScorer.CycleScore Out)
{
	local array<string> Defs;

	if (Index < 0 || Index >= SpawnCyclePresetList.Length)
	{
		return false;
	}
	if (PresetScores.Length != SpawnCyclePresetList.Length)
	{
		PresetScores.Length = 0;
		PresetScores.Length = SpawnCyclePresetList.Length;
		PresetScored.Length = 0;
		PresetScored.Length = SpawnCyclePresetList.Length;
	}
	// One cycle at a time, on first use: scoring every cycle in one script
	// call can pass the engine's loop limit.
	if (PresetScored[Index] == 0)
	{
		PresetScored[Index] = 1;
		if (GetScoringDefs(SpawnCyclePresetList[Index], Defs))
		{
			PresetScores[Index] = GetScorer().ScoreDefs(Defs, GetScorer().GetBaseline());
		}
	}
	Out = PresetScores[Index];
	return Out.bValid;
}

/* Score a preset under another condition (not cached). */
function bool ScorePreset(int Index, CD_CycleScorer.ScoreCondition Cond, out CD_CycleScorer.CycleScore Out)
{
	local array<string> Defs;

	if (Index < 0 || Index >= SpawnCyclePresetList.Length || !GetScoringDefs(SpawnCyclePresetList[Index], Defs))
	{
		return false;
	}
	Out = GetScorer().ScoreDefs(Defs, Cond);
	return Out.bValid;
}

/*
 * A random preset of a Tier (S A B C D) that can be played at GameLength,
 * other than Exclude when there is a choice.  "" when none.
 */
function string PickRandomInTier(string Tier, int GameLength, string Exclude)
{
	local array<string> Names, Defs;
	local CD_CycleScorer.CycleScore S;
	local string Name0;
	local int i;

	for (i = 0; i < SpawnCyclePresetList.Length; i++)
	{
		if (!GetPresetScore(i, S) || !(S.Tier ~= Tier))
		{
			continue;
		}
		switch (GameLength)
		{
			case GL_Short:  SpawnCyclePresetList[i].GetShortSpawnCycleDefs(Defs);  break;
			case GL_Normal: SpawnCyclePresetList[i].GetNormalSpawnCycleDefs(Defs); break;
			default:        SpawnCyclePresetList[i].GetLongSpawnCycleDefs(Defs);   break;
		}
		if (Defs.Length > 0)
		{
			Names.AddItem(SpawnCyclePresetList[i].GetName());
		}
	}
	if (Names.Length > 1)
	{
		Names.RemoveItem(Exclude);
	}
	if (Names.Length == 0)
	{
		return "";
	}
	Name0 = Names[Rand(Names.Length)];
	return Name0;
}

/*
 * One log line per preset and condition, for tools/Check-CycleScores.ps1:
 * CDSCORE|<cond>|<name>|<score>|<tier>|<tags>|<largePct>|<finalLargePct>|<peakLarge>|<totalZeds>
 * Logs presets First .. First+Count-1 and returns where to go on, or -1
 * after the last one (then writes CDSCORE_DONE).
 */
function int DumpScoresToLog(int First, int Count)
{
	local CD_CycleScorer.CycleScore S;
	local CD_CycleScorer.ScoreCondition High;
	local int i, Bad;

	High = GetScorer().GetBaseline();
	High.MM = 48;
	High.CS = 8;
	for (i = First; i < SpawnCyclePresetList.Length && i < First + Count; i++)
	{
		if (GetPresetScore(i, S))
		{
			LogScore("standard", SpawnCyclePresetList[i].GetName(), S);
		}
		else
		{
			LogInternal("CDSCORE_ERROR|" $ SpawnCyclePresetList[i].GetName() $ "|" $ S.Error, 'CD');
		}
		if (ScorePreset(i, High, S))
		{
			LogScore("high", SpawnCyclePresetList[i].GetName(), S);
		}
	}
	if (i < SpawnCyclePresetList.Length)
	{
		return i;
	}
	for (i = 0; i < SpawnCyclePresetList.Length; i++)
	{
		if (!GetPresetScore(i, S))
		{
			Bad++;
		}
	}
	LogInternal("CDSCORE_DONE|" $ SpawnCyclePresetList.Length $ "|" $ Bad, 'CD');
	return INDEX_NONE;
}

private function LogScore(string Cond, string CycleName, const out CD_CycleScorer.CycleScore S)
{
	local string Tags;
	local int i;

	for (i = 0; i < S.Tags.Length; i++)
	{
		Tags $= (i > 0 ? "," : "") $ S.Tags[i];
	}
	LogInternal("CDSCORE|" $ Cond $ "|" $ CycleName $ "|" $ class'CD_CycleScorer'.static.FormatScore(S.Score)
		$ "|" $ S.Tier $ "|" $ Tags $ "|" $ S.LargePct $ "|" $ S.FinalLargePct $ "|" $ S.PeakLarge $ "|" $ S.TotalZeds, 'CD');
}

function ConvertShorterName(out string CycleName)
{
	if(CycleName == "doom_v2_plus_rmk")
	{
		CycleName = "doom_v2_p_rmk";
	}
	else if(CycleName == "nam_semi_pro_v2")
	{
		CycleName = "nam_semi_v2";
	}
}
