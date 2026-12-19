class CD_GFxHUD_ChatBoxWidget extends KFGFxHUD_ChatBoxWidget;

/* #59: put S in the chat box's text input (its CLIK TextInput, "ChatInputField") with the caret at the end */
static function SetInputText(GFxObject Input, string S)
{
	local GFxObject TF;
	local array<ASValue> Args;
	local ASValue V;

	Input.SetString("text", S);
	TF = Input.GetObject("textField");
	if (TF != None)
	{
		V.Type = AS_Number;
		V.n = Len(S);
		Args.AddItem(V);
		Args.AddItem(V);
		TF.Invoke("setSelection", Args);
	}
}

function AddChatMessage(string NewMessage, string HexVal)
{
	if( Left(NewMessage, 1) == " " )
		NewMessage = Mid(NewMessage, 1);

	super.AddChatMessage(NewMessage, HexVal);
}