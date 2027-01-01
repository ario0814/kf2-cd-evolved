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

/* Japanese and Chinese have no spaces: whether a line may end before character i of S. Korean has
   spaces. A line does not begin with a closing mark or a small kana, nor end with an opening one */
static function bool MayBreak(string S, int i)
{
	local int A, B;

	if (i <= 0 || i >= Len(S))
		return false;
	A = Asc(Mid(S, i - 1, 1));
	B = Asc(Mid(S, i, 1));
	return (IsCJK(A) || IsCJK(B)) && A != 32 && B != 32 && !NotFirst(B) && !NotLast(A);
}

static private function bool IsCJK(int C)
{
	return (C >= 0x2E80 && C <= 0x9FFF) || (C >= 0xFF00 && C <= 0xFFEF);
}

static private function bool NotFirst(int C)
{
	switch (C)
	{
		case 33: case 37: case 41: case 44: case 46: case 58: case 59: case 63: case 93:
		case 0x3001: case 0x3002: case 0x3005: case 0x3009: case 0x300B: case 0x300D: case 0x300F: case 0x3011:
		case 0x3041: case 0x3043: case 0x3045: case 0x3047: case 0x3049: case 0x3063: case 0x3083: case 0x3085: case 0x3087:
		case 0x30A1: case 0x30A3: case 0x30A5: case 0x30A7: case 0x30A9: case 0x30C3: case 0x30E3: case 0x30E5: case 0x30E7:
		case 0x30FB: case 0x30FC: case 0xFF01: case 0xFF05: case 0xFF09: case 0xFF0C: case 0xFF0E: case 0xFF1A: case 0xFF1B: case 0xFF1F:
			return true;
	}
	return false;
}

static private function bool NotLast(int C)
{
	switch (C)
	{
		case 35: case 36: case 40: case 91:
		case 0x3008: case 0x300A: case 0x300C: case 0x300E: case 0x3010: case 0xFF08:
			return true;
	}
	return false;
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
