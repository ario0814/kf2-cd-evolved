class CD_GFxHUD_ObjectiveConatiner extends KFGFxHUD_ObjectiveConatiner;

simulated function SetObjectiveContainer(string title, string body)
{
	local GFxObject TextObject;

	SetVisible(true);

	TextObject = CreateObject("Object");
	TextObject.SetString("objectiveTitle", title);
	TextObject.SetBool("HideBonus", true);
	TextObject.SetString("objectiveDesc", body);
	SetObject("localizedText", TextObject);
}

// The game's own SetActive(false) hides the "objectiveNumberMC" child, which
// this movie does not always have yet at startup: it logged Accessed None on
// every map without an objective.  Same behaviour, with the checks.
simulated function SetActive(bool bActive)
{
	local GFxObject NumberMC;

	if ( bActive && GetPC() != None && KFGameReplicationInfo(GetPC().WorldInfo.GRI) != None )
	{
		super.SetActive(true);
		return;
	}
	SetVisible(false);
	CurrentObjectiveInterface = none;
	NumberMC = GetObject("objectiveNumberMC");
	if ( NumberMC != None )
	{
		NumberMC.SetVisible(false);
	}
}
