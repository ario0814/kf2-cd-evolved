//=============================================================================
// CD_Welcome
// The welcome screen a player sees after joining (xUI_Welcome): a picture,
// the server's name and message, the main settings, buttons to the newcomer
// guide and the command list (CD_GuideWeb, opened in the Steam overlay) and a
// language choice (English by default).  The server sends what to show with
// CD_PlayerController.ClientWelcome; the player can tick "don't show again"
// for this server and open it again with !cdwelcome.
// The picture rotates: each time the player joins, the next one of the list
// (or a random one); "banner" in the list is the screen's own moving waveform.
// KF2's own welcome popup in the lobby (Flash; BannerLink and ServerMOTD) gets
// the same picture and the server's message with a line about !cdwelcome:
// the server leaves its banner empty (ReplicateWelcomeScreen in CD_Survival)
// and the client fills it in and opens it (CD_PlayerController.ShowKFWelcomePopup).
// Settings: [CDEvolved.CD_Welcome] in KFCDEvolved.ini.
//=============================================================================
class CD_Welcome extends Object
	config( CDEvolved )
	abstract;

var config bool bDisableWelcome; // never show the welcome screen
var config array<string> ImageURLs; // pictures to rotate, one per join (http, PNG, 2:1 such as 1024x512);
                                 // an entry without "://" is a file in KFGame/Web/images of this
                                 // server: "x.png" in images/cdevolved/, or "/images/dir/x.png"
                                 // (served by CD_GuideWeb at /cdguide/img/ with Content-Length,
                                 // which the game's picture download needs); "banner" = the
                                 // screen's own moving waveform
var config string ImageURL;      // one picture, used when ImageURLs is empty; "none" = no picture.
                                 // Both empty: welcome-1.png to welcome-3.png of this server and the
                                 // waveform.  With the web server off (also in solo play) the pictures
                                 // cannot be sent: the waveform, or the KF2 BannerLink if the admin
                                 // set one of their own (KF2's stock banner is only its logo)
var config string ImageOrder;    // "next" (default): each join, the next picture; "random": a random one
var config string KFPopup;       // KF2's own welcome popup in the lobby: "cd" (default) with this
                                 // join's picture and the server's message plus a line about
                                 // !cdwelcome; "kf2": as KF2 shows it (BannerLink, ServerMOTD);
                                 // "off": not shown
var config string Title;         // "" = the server name
var config string Text;          // "" = the KF2 ServerMOTD (@nl@ starts a new line)
var config string LinkName;      // an extra button, such as "Discord"
var config string LinkURL;

const IMAGE_ROUTE = "/cdguide/img/";
const DEFAULT_IMAGES = "welcome-1.png|welcome-2.png|welcome-3.png|banner";

/* Whether CD fills in and opens KF2's own welcome popup (else KF2 does as it always does) */
static function bool TakesOverKFPopup()
{
	return !default.bDisableWelcome && !(default.KFPopup ~= "kf2");
}

/* An entry of ImageURLs as the client reads it: "port:<p>/path" for a file on this server */
static function string ImageEntry(string S, string Port)
{
	S = class'CD_CycleScorer'.static.TrimSpaces(S);
	if ( S ~= "banner" )
	{
		return "banner";
	}
	if ( S == "" || S ~= "none" || InStr(S, "://") != INDEX_NONE || InStr(S, "port:") == 0 )
	{
		return S ~= "none" ? "" : S;
	}
	if ( Port == "" )
	{
		return "";
	}
	if ( Left(S, 8) ~= "/images/" )
	{
		return "port:" $ Port $ IMAGE_ROUTE $ Mid(S, 8);
	}
	return "port:" $ Port $ (Left(S, 1) == "/" ? S : IMAGE_ROUTE $ "cdevolved/" $ S);
}

/* The pictures to send, joined with "|" */
static function string ImageList(string Port, KFGameInfo G)
{
	local array<string> L;
	local string S, Out;
	local int i;

	if ( default.ImageURLs.Length > 0 )
	{
		L = default.ImageURLs;
	}
	else if ( default.ImageURL ~= "none" )
	{
		return "";
	}
	else if ( default.ImageURL != "" )
	{
		L.AddItem(default.ImageURL);
	}
	else if ( Port != "" )
	{
		ParseStringIntoArray(DEFAULT_IMAGES, L, "|", true);
	}
	else
	{
		// no web server to send the pictures from
		S = G != None ? G.BannerLink : "";
		return (S == "" || InStr(Locs(S), "tripwirecdn.com") != INDEX_NONE) ? "banner" : S;
	}
	for ( i = 0; i < L.Length; i++ )
	{
		S = ImageEntry(L[i], Port);
		if ( S != "" && InStr(S, "|") == INDEX_NONE )
		{
			Out $= (Out == "" ? "" : "|") $ S;
		}
	}
	return Out;
}

/* bForce: show it even if the player chose not to see it on this server (!cdwelcome) */
static function Send(CD_PlayerController PC, optional bool bForce)
{
	local WorldInfo WI;
	local KFGameInfo G;
	local WebServer W;
	local string Port, T, M;

	if ( PC == None || (default.bDisableWelcome && !bForce) )
	{
		return;
	}
	WI = PC.WorldInfo;
	G = KFGameInfo(WI.Game);
	foreach WI.AllActors(class'WebServer', W)
	{
		Port = string(W.ListenPort);
		break;
	}

	T = default.Title;
	if ( T == "" && WI.GRI != None )
	{
		T = WI.GRI.ServerName;
	}
	M = default.Text;
	if ( M == "" && G != None )
	{
		M = G.ServerMOTD;
	}
	PC.ClientWelcome(class'CD_GuideWeb'.static.GuideLocation(WI), ImageList(Port, G), T, Repl(Repl(M, "@nl@", Chr(10)), "\\n", Chr(10)),
		default.LinkName, default.LinkURL, bForce, default.ImageOrder ~= "random",
		(TakesOverKFPopup() ? (default.KFPopup ~= "off" ? 0 : 1) : -1), G != None ? G.BannerLink : "");
}
