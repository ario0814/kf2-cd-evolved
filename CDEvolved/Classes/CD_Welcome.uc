//=============================================================================
// CD_Welcome
// The welcome screen a player sees after joining (xUI_Welcome): a picture,
// the server's name and message, the main settings, buttons to the newcomer
// guide and the command list (CD_GuideWeb, opened in the Steam overlay) and a
// language choice (English by default).  The server sends what to show with
// CD_PlayerController.ClientWelcome; the player can tick "don't show again"
// for this server and open it again with !cdwelcome.
// Settings: [CDEvolved.CD_Welcome] in KFCDEvolved.ini.
//=============================================================================
class CD_Welcome extends Object
	config( CDEvolved )
	abstract;

var config bool bDisableWelcome; // never show the welcome screen
var config string ImageURL;      // the picture (http, PNG, 2:1 such as 1024x512); "" = welcome.png in
                                 // KFGame/Web/images/cdevolved/ of this server (or the KF2 BannerLink
                                 // when the web server is off); "none" = no picture
var config string Title;         // "" = the server name
var config string Text;          // "" = the KF2 ServerMOTD (@nl@ starts a new line)
var config string LinkName;      // an extra button, such as "Discord"
var config string LinkURL;

const IMAGE_PATH = "/images/cdevolved/welcome.png";

/* bForce: show it even if the player chose not to see it on this server (!cdwelcome) */
static function Send(CD_PlayerController PC, optional bool bForce)
{
	local WorldInfo WI;
	local KFGameInfo G;
	local WebServer W;
	local string Port, Img, T, M;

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

	Img = default.ImageURL;
	if ( Img ~= "none" )
	{
		Img = "";
	}
	else if ( Img == "" )
	{
		if ( Port != "" )
		{
			Img = "port:" $ Port $ IMAGE_PATH;
		}
		else if ( G != None )
		{
			Img = G.BannerLink;
		}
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
	PC.ClientWelcome(class'CD_GuideWeb'.static.GuideLocation(WI), Img, T, Repl(Repl(M, "@nl@", Chr(10)), "\\n", Chr(10)),
		default.LinkName, default.LinkURL, bForce);
}
