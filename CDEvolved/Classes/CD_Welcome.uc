//=============================================================================
// CD_Welcome
// The welcome screen a player sees after joining (xUI_Welcome): a picture,
// the server's name and message, the main settings, buttons to the newcomer
// guide and the command list (CD_GuideWeb, opened in the Steam overlay) and a
// language choice (English by default).  The server sends what to show with
// CD_PlayerController.ClientWelcome; the player can tick "don't show again"
// for this server and open it again with !cdwelcome.
// The picture can rotate: with several pictures the client starts each time
// at the next one (or a random one) and, while the screen is open, cross-fades
// to the next one every ImageSeconds.
// Settings: [CDEvolved.CD_Welcome] in KFCDEvolved.ini.
//=============================================================================
class CD_Welcome extends Object
	config( CDEvolved )
	abstract;

var config bool bDisableWelcome; // never show the welcome screen
var config array<string> ImageURLs; // pictures to rotate (http, PNG, 2:1 such as 1024x512); an entry
                                 // without "://" is a file in KFGame/Web/images of this server:
                                 // "x.png" in images/cdevolved/, or "/images/dir/x.png"
                                 // (served by CD_GuideWeb at /cdguide/img/ with Content-Length,
                                 // which the game's picture download needs)
var config string ImageURL;      // one picture, used when ImageURLs is empty; "none" = no picture.
                                 // Both empty: welcome-1.png to welcome-3.png of this server (or the
                                 // KF2 BannerLink when the web server is off)
var config string ImageOrder;    // "next" (default): each time the screen opens, the next picture;
                                 // "random": a random one
var config int ImageSeconds;     // while it is open, change the picture every N seconds
                                 // (0 or missing: 9; a negative number: never)
var config string Title;         // "" = the server name
var config string Text;          // "" = the KF2 ServerMOTD (@nl@ starts a new line)
var config string LinkName;      // an extra button, such as "Discord"
var config string LinkURL;

const IMAGE_ROUTE = "/cdguide/img/";
const DEFAULT_IMAGES = "welcome-1.png|welcome-2.png|welcome-3.png";

/* An entry of ImageURLs as the client reads it: "port:<p>/path" for a file on this server */
static function string ImageEntry(string S, string Port)
{
	S = class'CD_CycleScorer'.static.TrimSpaces(S);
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
		return G != None ? G.BannerLink : "";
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
		default.LinkName, default.LinkURL, bForce, default.ImageOrder ~= "random", default.ImageSeconds == 0 ? 9 : Max(default.ImageSeconds, 0));
}
