//=============================================================================
// KF2's own panel asks the player controller to call PopulateData again while a
// client waits for the game's info, but the controller has no such function: the
// log fills with warnings and the panel is never asked again. Here the timer
// calls this panel.
//=============================================================================
class CD_GFxWeeklyObjectivesContainer extends KFGFxWeeklyObjectivesContainer;

function bool PopulateData()
{
	if ( KFPC != None && KFPC.WorldInfo.NetMode == NM_Client && KFGameReplicationInfo( KFPC.WorldInfo.GRI ) == None )
	{
		KFPC.SetTimer( 0.5f, false, 'PopulateData', self );
		return false;
	}
	return super.PopulateData();
}
