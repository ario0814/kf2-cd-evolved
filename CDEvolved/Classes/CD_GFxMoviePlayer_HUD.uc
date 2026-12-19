class CD_GFxMoviePlayer_HUD extends KFGFxMoviePlayer_HUD;

var bool bChatOpen;   // #59: the chat box takes the keys

function OpenChatBox()
{
	super.OpenChatBox();
	bChatOpen = (HudChatBox != None);
	if (CD_PlayerController(GetPC()) != None)
	{
		CD_PlayerController(GetPC()).ChatHistoryPos = -1;
	}
}

function Callback_ChatBoxClosed()
{
	bChatOpen = false;
	super.Callback_ChatBoxClosed();
}

function bool ShowObjectiveContainer(string title, string body)
{
	local CD_GFxHUD_ObjectiveConatiner CDOC;

	if(WaveInfoWidget.ObjectiveContainer != none)
	{
		CDOC = CD_GFxHUD_ObjectiveConatiner(WaveInfoWidget.ObjectiveContainer);
		if(CDOC != none)
		{
			CDOC.SetObjectiveContainer(title, body);
			return true;
		}
	}

	return false;
}

defaultproperties
{
	WidgetBindings(0)=(WidgetName="ObjectiveContainer",WidgetClass=class'CD_GFxHUD_ObjectiveConatiner')
	WidgetBindings(11)=(WidgetName="ChatBoxWidget",WidgetClass=class'CD_GFxHUD_ChatBoxWidget')
	// F1 (the game's vote key) also agrees with CD's own votes
	WidgetBindings(15)=(WidgetName="KickVoteWidget",WidgetClass=class'CD_GFxWidget_KickVote')
}