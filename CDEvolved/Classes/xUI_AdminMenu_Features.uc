//=============================================================================
// xUI_AdminMenu_Features
//=============================================================================
// The admin menu's Features page: one tick box per CD Evolved feature that can
// be turned off or on (CD_Features). A tick sends the change to the server,
// which answers with the state of every feature; a change that waits for the
// end of the wave is shown as such. !cdfeature and the WebAdmin CD Status page
// change the same switches.
//=============================================================================

class xUI_AdminMenu_Features extends KFGUI_MultiComponent
	within xUI_AdminMenu;

`include(CD_Log.uci)

var array<string> Names;          // in the server's order (CD_Features.Features)
var array<KFGUI_CheckBox> Boxes;
var array<byte> Staged;           // 1: the change waits for the end of the wave
var bool bReceived;

public function InitMenu()
{
	Super.InitMenu();
	GetCDPC().GetFeatures();
}

/* "name:on:staged,..." from the server */
public function SetState( string StateList )
{
	local array<string> Items, Parts;
	local KFGUI_CheckBox CB;
	local int i, k;

	ParseStringIntoArray( StateList, Items, ",", true );
	for ( i = 0; i < Items.Length; i++ )
	{
		ParseStringIntoArray( Items[i], Parts, ":", false );
		if ( Parts.Length < 3 )
		{
			continue;
		}
		k = Names.Find( Parts[0] );
		if ( k == INDEX_NONE )
		{
			CB = new(self) class'KFGUI_CheckBox';
			CB.ID = name( "Feature_" $ Parts[0] );
			CB.XPosition = 0.05;
			CB.YPosition = 0.04 + Names.Length * 0.085;
			CB.ToolTip = Localize( "CD_Features", "Desc_" $ Parts[0], "CDEvolved" );
			CB.OnCheckChange = ToggleCheckBox;
			AddComponent( CB );
			Names.AddItem( Parts[0] );
			Boxes.AddItem( CB );
			Staged.AddItem( 0 );
			k = Names.Length - 1;
		}
		Boxes[k].bChecked = Parts[1] == "1";
		Staged[k] = Parts[2] == "1" ? 1 : 0;
	}
	bReceived = true;
}

public function DrawMenu()
{
	local int i;
	local string Title;

	Super.DrawMenu();
	if ( !bReceived )
	{
		return;
	}
	for ( i = 0; i < Boxes.Length; i++ )
	{
		Title = Localize( "CD_Features", "Name_" $ Names[i], "CDEvolved" );
		if ( Staged[i] != 0 )
		{
			// the box shows the value it will have after the wave
			Title $= "  " $ Localize( "CD_Features", "MenuStaged", "CDEvolved" );
		}
		DrawBoxDescription( Title, Boxes[i], 0.62, bVisible );
	}
}

protected function ToggleCheckBox( KFGUI_CheckBox Sender )
{
	local int k;

	k = Boxes.Find( Sender );
	if ( k == INDEX_NONE )
	{
		`cdlog( "Unknown feature box: " $ Sender.ID );
		return;
	}
	GetCDPC().SetFeature( Names[k], Sender.bChecked );
}

defaultproperties
{
	ID="AdminMenu_Features"
}
