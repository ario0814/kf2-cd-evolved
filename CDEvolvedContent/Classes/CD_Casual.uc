class CD_Casual extends CD_Survival
	config( CDEvolvedContent );

/* Casual has always had all ten perks */
function bool OffersEveryPerk()
{
	return true;
}

defaultproperties
{
	PlayerControllerClass=class'CDEvolvedContent.CD_PlayerController_Casual'
}