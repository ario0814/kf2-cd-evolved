//=============================================================================
// CDTheme
// Colour palette of the CD Evolved UI.
// Menus, the scoreboard and the HUD panels take their colours from here, so
// the whole look can be changed in one place. defaultproperties blocks cannot
// read these values, so a few literal copies exist (marked "CDTheme.<Name>").
//=============================================================================
class CDTheme extends Object
	abstract;

var const Color Backdrop;     // window bodies
var const Color Surface;      // panels, list backgrounds
var const Color Sunken;       // inputs, value boxes, recessed areas
var const Color Raised;       // buttons and header bars
var const Color Hover;        // hovered or selected items
var const Color Border;       // hairline outlines
var const Color Accent;       // the single highlight colour
var const Color AccentSoft;   // translucent accent for row highlights
var const Color OnAccent;     // text on an accent fill
var const Color Text;
var const Color TextMuted;
var const Color TextDisabled;
var const Color Positive;
var const Color Negative;

static final function Color WithAlpha(Color C, byte Alpha)
{
	C.A = Alpha;
	return C;
}

defaultproperties
{
	Backdrop=(R=16, G=19, B=24, A=245)
	Surface=(R=25, G=30, B=38, A=225)
	Sunken=(R=10, G=12, B=16, A=220)
	Raised=(R=36, G=43, B=54, A=240)
	Hover=(R=52, G=62, B=78, A=245)
	Border=(R=66, G=76, B=92, A=255)
	Accent=(R=245, G=166, B=35, A=255)
	AccentSoft=(R=245, G=166, B=35, A=70)
	OnAccent=(R=18, G=18, B=18, A=255)
	Text=(R=232, G=235, B=239, A=255)
	TextMuted=(R=150, G=160, B=173, A=255)
	TextDisabled=(R=98, G=106, B=118, A=255)
	Positive=(R=88, G=200, B=120, A=255)
	Negative=(R=230, G=84, B=72, A=255)
}
