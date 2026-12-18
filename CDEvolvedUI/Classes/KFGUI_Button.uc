Class KFGUI_Button extends KFGUI_Clickable;

`include(Build.uci)
`include(Logger.uci)


var() Canvas.CanvasIcon OverlayTexture;
var() string ButtonText, GamepadButtonName;
// the text scale that fits the button, kept until the text, the size, the start scale or the font changes (EvolvedStyle.RenderButton)
var transient string FitText;
var transient float FitW, FitH, FitStart, FitTS, FitXL, FitYL;
var transient Font FitFont;
var() color TextColor;
var() Canvas.FontRenderInfo TextFontInfo;
var() byte FontScale, ExtravDir;
var bool bIsHighlighted;
var bool bSelected; // current tab / page; drawn as selected rather than disabled

var() bool bUseTexture;
var() int ButtonStyle;

function DrawMenu()
{
	Owner.CurrentStyle.RenderButton(Self);
}

function bool GetUsingGamepad()
{
	return Owner.bUsingGamepad && GamepadButtonName != "";
}

function HandleMouseClick(bool bRight)
{
	if (bRight)
		OnClickRight(Self);
	else OnClickLeft(Self);
}

Delegate OnClickLeft(KFGUI_Button Sender);
Delegate OnClickRight(KFGUI_Button Sender);

Delegate bool DrawOverride(Canvas C, KFGUI_Button B)
{
	return false;
}

defaultproperties
{
	ButtonText="Button!"
	TextColor=(R=232, G=235, B=239, A=255) // CDTheme.Text
	TextFontInfo=(bClipText=true, bEnableShadow=true)
	FontScale=1
}