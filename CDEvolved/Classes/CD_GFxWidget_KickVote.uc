//=============================================================================
// CD_GFxWidget_KickVote
//=============================================================================
// The game's vote widget (kick, skip trader).  Its vote key (F1 by default)
// goes through OnYesPressed; when none of the game's votes is running and a
// CD vote is (wave retry, room profile), the key agrees with the CD vote.
//=============================================================================

class CD_GFxWidget_KickVote extends KFGFxWidget_KickVote;

function OnYesPressed()
{
	local CD_PlayerController CDPC;

	CDPC = CD_PlayerController(GetPC());
	if (!bIsVoteActive && CDPC != None && CDPC.HasCDVoteToAnswer())
	{
		CDPC.CDVoteYes();
		return;
	}
	super.OnYesPressed();
}

defaultproperties
{
}
