class CD_BasicSetting_SpawnCycle extends CD_BasicSetting
	within CD_Survival;

`include(CD_Log.uci)

var array<string> WriteMessages;
var array<CD_AIWaveInfo> StagedWaveInfos;

protected function string ReadIndicator()
{
	return Outer.SpawnCycle;
}

function KeepIndicator( const string Val )
{
	Outer.default.SpawnCycle = Val;
}

protected function WriteIndicator( const out string Val )
{
	Outer.SpawnCycle = Val;
	Outer.SpawnCycleWaveInfos = StagedWaveInfos;
}

protected function string SanitizeIndicator( const string Raw )
{
	local string Tier, Picked;

	WriteMessages.Length = 0;

	// tier:A = a random preset of that Tier (#25), playable at this game length
	if ( Left( Raw, 5 ) ~= "tier:" )
	{
		Tier = Caps( Mid( Raw, 5 ) );
		if ( SpawnCycleCatalog.GetScorer().TierIndex( Tier ) == INDEX_NONE )
		{
			WriteMessages.AddItem("Unknown tier: " $ Mid( Raw, 5 ) $ " (S, A, B, C or D)");
			return SpawnCycle;
		}
		Picked = SpawnCycleCatalog.PickRandomInTier( Tier, GameLength, SpawnCycle );
		if ( Picked == "" )
		{
			WriteMessages.AddItem("No Tier " $ Tier $ " spawn cycle for this game length");
			return SpawnCycle;
		}
		LoadSpawnCycle( Picked, StagedWaveInfos );
		if ( 0 == StagedWaveInfos.length )
		{
			WriteMessages.AddItem("Setting SpawnCycle=" $ Picked $ " failed!");
			return SpawnCycle;
		}
		WriteMessages.AddItem("SpawnCycle=" $ Picked $ " (random Tier " $ Tier $ ", old: " $ SpawnCycle $ ")");
		return Picked;
	}

	LoadSpawnCycle( Raw, StagedWaveInfos );

	if ( 0 == StagedWaveInfos.length && Raw != "unmodded" )
	{
		// The new SpawnCycle was invalid or could not be loaded (gamelength incompatibility?)
		// Revert to the old SC and warn the user
		WriteMessages.AddItem("Setting SpawnCycle=" $ Raw $ " failed!");
		WriteMessages.AddItem("Kept SpawnCycle=" $ SpawnCycle);
		return SpawnCycle;
	}
	else
	{
		// the new SpawnCycle is either "unmodded" or was successfully loaded
		WriteMessages.AddItem("SpawnCycle="$ Raw $" (old: "$ SpawnCycle $")");
		return Raw;
	}
}

defaultproperties
{
	OptionName="SpawnCycle"
	DefaultSettingIndicator="unmodded"

	ChatCommandNames=("!cdspawncycle","!cdsc")
	ChatWriteParamHints=("ini|name_of_spawn_cycle|tier:S..D|unmodded")
}
