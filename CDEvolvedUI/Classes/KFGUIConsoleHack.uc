// Ugly hack to draw ontop of flash UI!
Class KFGUIConsoleHack extends Console;

`include(Build.uci)
`include(Logger.uci)

var KF2GUIController OutputObject;
var Console RealConsole; // the console this hack stands in for

function PostRender_Console(Canvas Canvas)
{
	// After a map change the controller of the old map is gone: give the
	// viewport its own console back instead of drawing through a dead actor.
	if (OutputObject == None || OutputObject.bDeleteMe || OutputObject.bIsInvalid)
	{
		Restore();
		if (RealConsole != None)
			RealConsole.PostRender_Console(Canvas);
		return;
	}
	OutputObject.RenderMenu(Canvas);
}

function Restore()
{
	local GameViewportClient V;

	V = Outer;
	if (V != None && V.ViewportConsole == self && RealConsole != None)
		V.ViewportConsole = RealConsole;
	OutputObject = None;
}
