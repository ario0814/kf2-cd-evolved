//=============================================================================
// Chat auto-translation (prototype).
//
// When a player chats, the server sends the line to a translation service and
// shows the result only to players whose game language is different, as
// "<name>: [Translated] <text>" in their own chat.  The original line is shown
// to everyone at once as usual; the translation follows a moment later.
// Each player tells the server their game language when they join, so in a
// room of a Japanese, an English and a Korean player, a Japanese line reaches
// the English player in English and the Korean player in Korean.
//
// Off by default.  Set it in KFCDEvolved.ini, [CDEvolved.CD_ChatTranslator]:
//   bEnabled=True
//   Provider=mymemory        mymemory (MyMemory, no key), google (Google Cloud Translation)
//                            or azure (Microsoft Azure Translator)
//   APIKey=...               Google and Azure: the service's key (never shown or logged)
//   Region=                  Azure only: the resource's region (japaneast, westus2, ...);
//                            leave it empty for a global Translator resource
//   ContactEmail=            MyMemory only, optional: an address MyMemory can reach the
//                            server's admin at; raises the free limit from 5,000 to
//                            50,000 characters a day
//   EndpointURL=             "" = the service's own address (for a proxy or a test server)
//   MaxChars=200             longer lines are not translated
//   MaxPerMinute=40          translation requests a minute, the whole server
//   PlayerPerMinute=8        lines a minute one player can have translated
//   TimeoutSeconds=8         a translation later than this is dropped
//
// The WebAdmin chat page (CD chat) changes the same settings while the server runs.
//
// Not translated: chat commands (! or /), lines of a muted player, lines without
// letters, and lines the service returns unchanged (gg, ok, names).  A player
// can turn chat translation off for themself in the CD menu (Settings), or with
// the console command "ChatTranslation off": then they get no translations and
// their own lines are not sent to the service either.
//
// The text sent to the service is the chat line alone: no names, Steam IDs or
// server data.  Each player is told so when they join (or when it is turned on).
//=============================================================================
class CD_ChatTranslator extends Info
	config( CDEvolved );

`include(CD_Log.uci)

var config bool bEnabled;
var config string Provider;
var config string APIKey;
var config string Region;
var config string ContactEmail;
var config string EndpointURL;
var config int MaxChars;
var config int MaxPerMinute;
var config int PlayerPerMinute;
var config int TimeoutSeconds;
// Testing only: also show the sender the translation of their own line
var config bool bTestDeliverToSender;
var config int IniVer;

struct TRJob
{
	var HttpRequestInterface Req;
	var PlayerReplicationInfo From;
	var string Text;
	var string Lang;           // the KF2 language code this request is for (Azure: several, "JPN,KOR")
	var float SentAt;
};

struct TRCount
{
	var PlayerReplicationInfo PRI;
	var float Since;
	var int Count;
};

var array<TRJob> Jobs;
var array<TRCount> Counts;
var array<float> Sent;          // times of the requests in the last minute

var array<string> CacheKey;     // "<lang>|<text>"
var array<string> CacheVal;     // the translation ("" = same as the text)
const CacheSize = 64;

// MyMemory takes at most 500 bytes of text a request
const MyMemoryMaxBytes = 500;

function PostBeginPlay()
{
	super.PostBeginPlay();

	if ( IniVer < 2 )
	{
		if ( !IsGoogle() && !IsAzure() && Locs(Provider) != "mymemory" ) Provider = "mymemory";
		if ( MaxChars <= 0 ) MaxChars = 200;
		if ( MaxPerMinute <= 0 ) MaxPerMinute = 40;
		if ( PlayerPerMinute <= 0 ) PlayerPerMinute = 8;
		if ( TimeoutSeconds <= 0 ) TimeoutSeconds = 8;
		IniVer = 2;
		SaveConfig();
	}

	Apply( false );
}

/* The ini, with the standard on/off: turned on or off in the game it is for now (CD_RoomStandard) */
function SaveKept()
{
	local bool bNow;

	bNow = bEnabled;
	bEnabled = default.bEnabled;
	SaveConfig();
	bEnabled = bNow;
}

/* Start or stop after the settings changed (also at the start of a map).
   bAskPlayers: ask the players in the game for their language, and tell them
   that chat is translated (they were not asked when they joined). */
function Apply( bool bAskPlayers )
{
	local CD_PlayerController CDPC;

	if ( !IsActive() )
	{
		ClearTimer( 'DropLate' );
		Jobs.Length = 0;
		if ( bEnabled )
			LogInternal( "ChatTranslator: Provider=" $ Locs(Provider) $ " needs APIKey; chat translation is off", 'CD' );
		return;
	}

	if ( IsMyMemory() )
		LogInternal( "ChatTranslator: on (MyMemory, " $ ( ContactEmail != "" ? "50,000" : "5,000" ) $ " characters a day)", 'CD' );
	else
		LogInternal( "ChatTranslator: on (" $ ServiceName() $ ( ( IsAzure() && Region != "" ) ? ", " $ Region : "" ) $ ")", 'CD' );
	SetTimer( 1.f, true, 'DropLate' );

	if ( bAskPlayers )
	{
		foreach WorldInfo.AllControllers( class'CD_PlayerController', CDPC )
			CDPC.ClientReportChatLang( ServiceName() );
	}
}

/* The service's name, for the players' notice and WebAdmin */
function string ServiceName()
{
	if ( IsGoogle() )
		return "Google Cloud Translation";
	if ( IsAzure() )
		return "Azure Translator";
	return "MyMemory";
}

function bool IsGoogle()
{
	return Locs( Provider ) == "google";
}

function bool IsAzure()
{
	return Locs( Provider ) == "azure";
}

function bool IsMyMemory()
{
	return !IsGoogle() && !IsAzure();
}

function bool IsActive()
{
	return bEnabled && ( IsMyMemory() || APIKey != "" );
}

/* ---------------------------------------------------------------------------
 * Languages: KF2 code (GetLanguage) <-> the services' codes
 * (Google and MyMemory take the same codes; Azure differs for a few, ProviderTag)
 * ------------------------------------------------------------------------- */

static function string Tag( string Lang )
{
	switch ( Caps(Lang) )
	{
		case "INT": return "en";
		case "JPN": return "ja";
		case "CHN": return "zh-CN";
		case "CHT": return "zh-TW";
		case "KOR": return "ko";
		case "RUS": return "ru";
		case "PTB": return "pt-BR";
		case "DEU": return "de";
		case "FRA": return "fr";
		case "ESN": return "es";
		case "ITA": return "it";
		case "POL": return "pl";
	}
	return "";
}

/* The code the service in use takes for a KF2 language.  Azure writes Chinese
   by script and Brazilian Portuguese as plain "pt". */
function string ProviderTag( string Lang )
{
	local string T;

	T = Tag( Lang );
	if ( IsAzure() )
	{
		switch ( T )
		{
			case "zh-CN": return "zh-Hans";
			case "zh-TW": return "zh-Hant";
			case "pt-BR": return "pt";
		}
	}
	return T;
}

/* The language part of a code: "zh-CN" -> "zh", "EN-US" -> "en" */
static function string BaseOf( string Code )
{
	local int i;

	i = InStr( Code, "-" );
	return Locs( i > 0 ? Left(Code, i) : Code );
}

/* Whether a line detected as Source is already in the language Target.
   Chinese counts as the same only for the same script (zh-CN / zh-TW). */
static function bool SameLang( string Source, string Target )
{
	if ( Source == "" || BaseOf(Source) != BaseOf(Target) )
		return false;
	return BaseOf( Source ) != "zh" || Locs(Source) == Locs(Target);
}

/* ---------------------------------------------------------------------------
 * A chat line (CD_Survival.Broadcast, after it was shown to everyone)
 * ------------------------------------------------------------------------- */

function OnChat( PlayerReplicationInfo From, string Msg )
{
	local array<string> Langs, Missing;
	local CD_PlayerController CDPC;
	local string Lang, Hit;
	local int i;

	if ( !IsActive() || From == None || From.bBot )
		return;
	// A player who turned chat translation off: their lines are not sent
	CDPC = CD_PlayerController( From.Owner );
	if ( CDPC != None && !CDPC.bChatTranslate )
		return;

	Msg = TrimText( Msg );
	if ( Len(Msg) < 2 || Len(Msg) > MaxChars || Left(Msg, 1) == "!" || Left(Msg, 1) == "/" || !HasLetters(Msg) )
		return;
	if ( IsMyMemory() && Utf8Len(Msg) > MyMemoryMaxBytes )
		return;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', CDPC )
	{
		if ( CDPC.PlayerReplicationInfo == None || !CDPC.bChatTranslate || Tag(CDPC.ChatLang) == "" )
			continue;
		if ( CDPC.PlayerReplicationInfo == From && !bTestDeliverToSender )
			continue;
		if ( Langs.Find( Caps(CDPC.ChatLang) ) == INDEX_NONE )
			Langs.AddItem( Caps(CDPC.ChatLang) );
	}
	if ( Langs.Length == 0 )
		return;

	// Translations already made (the same line said again)
	for ( i = 0; i < Langs.Length; i++ )
	{
		Lang = Langs[i];
		if ( FromCache( Lang, Msg, Hit ) )
			Deliver( From, Lang, Msg, Hit );
		else
			Missing.AddItem( Lang );
	}
	if ( Missing.Length == 0 || !TakeTurn( From, IsAzure() ? 1 : Missing.Length ) )
		return;

	// Azure: one request for all the languages.  The others: one a language.
	if ( IsAzure() )
	{
		SendAzure( From, Msg, Missing );
		return;
	}
	for ( i = 0; i < Missing.Length; i++ )
	{
		if ( IsGoogle() )
			SendGoogle( From, Msg, Missing[i] );
		else
			SendMyMemory( From, Msg, Missing[i] );
	}
}

/* Whether Num requests may be sent now: the server's and the player's limits a minute */
function bool TakeTurn( PlayerReplicationInfo From, int Num )
{
	local float Now;
	local int i;

	Now = WorldInfo.RealTimeSeconds;
	while ( Sent.Length > 0 && Now - Sent[0] > 60.f )
		Sent.Remove( 0, 1 );
	if ( Sent.Length + Num > MaxPerMinute )
	{
		`cdlog( "ChatTranslator: server limit a minute reached", true );
		return false;
	}

	i = Counts.Find( 'PRI', From );
	if ( i == INDEX_NONE )
	{
		i = Counts.Length;
		Counts.Add( 1 );
		Counts[i].PRI = From;
		Counts[i].Since = Now;
	}
	if ( Now - Counts[i].Since > 60.f )
	{
		Counts[i].Since = Now;
		Counts[i].Count = 0;
	}
	if ( Counts[i].Count >= PlayerPerMinute )
		return false;

	Counts[i].Count++;
	for ( i = 0; i < Num; i++ )
		Sent.AddItem( Now );
	return true;
}

/* ---------------------------------------------------------------------------
 * Requests
 * ------------------------------------------------------------------------- */

function SendMyMemory( PlayerReplicationInfo From, string Msg, string Lang )
{
	local HttpRequestInterface R;
	local string URL;

	// The service finds the line's language itself (autodetect)
	URL = ( EndpointURL != "" ? EndpointURL : "https://api.mymemory.translated.net/get" )
		$ "?q=" $ UrlEnc( Msg ) $ "&langpair=autodetect%7C" $ Tag( Lang );
	if ( ContactEmail != "" )
		URL $= "&de=" $ UrlEnc( ContactEmail );

	R = class'HttpFactory'.static.CreateRequest();
	if ( R == None )
	{
		LogInternal( "ChatTranslator: this server cannot send HTTP requests", 'CD' );
		return;
	}
	R.SetURL( URL ).SetVerb( "GET" ).SetProcessRequestCompleteDelegate( MyMemoryDone );
	AddJob( R, From, Msg, Lang );
}

function SendGoogle( PlayerReplicationInfo From, string Msg, string Lang )
{
	local HttpRequestInterface R;

	R = class'HttpFactory'.static.CreateRequest();
	if ( R == None )
	{
		LogInternal( "ChatTranslator: this server cannot send HTTP requests", 'CD' );
		return;
	}
	// No source language: Google finds it and returns detectedSourceLanguage
	R.SetURL( EndpointURL != "" ? EndpointURL : "https://translation.googleapis.com/language/translate/v2" )
		.SetVerb( "POST" )
		.SetHeader( "Content-Type", "application/json; charset=utf-8" )
		.SetHeader( "X-goog-api-key", APIKey )
		.SetContentAsString( "{\"q\":[\"" $ JsonEsc(Msg) $ "\"],\"target\":\"" $ Tag(Lang) $ "\",\"format\":\"text\"}" )
		.SetProcessRequestCompleteDelegate( GoogleDone );
	AddJob( R, From, Msg, Lang );
}

function SendAzure( PlayerReplicationInfo From, string Msg, array<string> Langs )
{
	local HttpRequestInterface R;
	local string URL, List;
	local int i;

	// No source language: Azure finds it and returns detectedLanguage.
	// Each "to" adds a language to the same answer.
	URL = ( EndpointURL != "" ? EndpointURL : "https://api.cognitive.microsofttranslator.com/translate" ) $ "?api-version=3.0";
	for ( i = 0; i < Langs.Length; i++ )
	{
		URL $= "&to=" $ ProviderTag( Langs[i] );
		List $= ( i > 0 ? "," : "" ) $ Langs[i];
	}

	R = class'HttpFactory'.static.CreateRequest();
	if ( R == None )
	{
		LogInternal( "ChatTranslator: this server cannot send HTTP requests", 'CD' );
		return;
	}
	R.SetURL( URL )
		.SetVerb( "POST" )
		.SetHeader( "Content-Type", "application/json; charset=UTF-8" )
		.SetHeader( "Ocp-Apim-Subscription-Key", APIKey );
	if ( Region != "" )
		R.SetHeader( "Ocp-Apim-Subscription-Region", Region );
	R.SetContentAsString( "[{\"Text\":\"" $ JsonEsc(Msg) $ "\"}]" )
		.SetProcessRequestCompleteDelegate( AzureDone );
	AddJob( R, From, Msg, List );
}

function AddJob( HttpRequestInterface R, PlayerReplicationInfo From, string Msg, string Lang )
{
	local TRJob J;

	J.Req = R;
	J.From = From;
	J.Text = Msg;
	J.Lang = Lang;
	J.SentAt = WorldInfo.RealTimeSeconds;
	if ( R.ProcessRequest() )
		Jobs.AddItem( J );
	else
		LogInternal( "ChatTranslator: could not send the request", 'CD' );
}

/* Forget requests that took too long: their answer is ignored when it comes */
function DropLate()
{
	local int i;

	for ( i = Jobs.Length - 1; i >= 0; i-- )
	{
		if ( WorldInfo.RealTimeSeconds - Jobs[i].SentAt > TimeoutSeconds )
		{
			LogInternal( "ChatTranslator: no answer in " $ TimeoutSeconds $ "s, dropped", 'CD' );
			Jobs.Remove( i, 1 );
		}
	}
}

/* The job of a request; false when it was dropped or the request failed */
function bool TakeJob( HttpRequestInterface Req, HttpResponseInterface Resp, bool bOK, out TRJob J, out string Body )
{
	local int i;

	for ( i = 0; i < Jobs.Length; i++ )
	{
		if ( Jobs[i].Req == Req )
			break;
	}
	if ( i >= Jobs.Length )
		return false;
	J = Jobs[i];
	Jobs.Remove( i, 1 );

	if ( !bOK || Resp == None )
	{
		LogInternal( "ChatTranslator: request failed", 'CD' );
		return false;
	}
	Body = Resp.GetContentAsString();
	if ( Resp.GetResponseCode() != 200 )
	{
		LogInternal( "ChatTranslator: the service answered " $ Resp.GetResponseCode() $ ": " $ Left( Repl(Body, Chr(10), " "), 300 ), 'CD' );
		return false;
	}
	return true;
}

/* ---------------------------------------------------------------------------
 * Answers
 * ------------------------------------------------------------------------- */

function MyMemoryDone( HttpRequestInterface Req, HttpResponseInterface Resp, bool bOK )
{
	local TRJob J;
	local JsonObject Root, Data, Matches, M;
	local string Body, Status, Text;
	local int i;

	if ( !TakeJob( Req, Resp, bOK, J, Body ) )
		return;

	Root = class'JsonObject'.static.DecodeJson( Body );
	Data = ( Root != None ) ? Root.GetObject( "responseData" ) : None;
	if ( Data == None )
	{
		LogInternal( "ChatTranslator: unreadable answer", 'CD' );
		return;
	}
	Status = NumText( Root.GetStringValue("responseStatus") );
	// The line is already in the target language: MyMemory refuses the pair
	if ( Status != "200" && InStr( Caps(Root.GetStringValue("responseDetails") $ Data.GetStringValue("translatedText")), "DISTINCT LANGUAGES" ) != INDEX_NONE )
	{
		Finish( J, Tag(J.Lang), "" );
		return;
	}
	if ( Status != "200" || InStr( Locs(Root.GetStringValue("quotaFinished")), "true" ) != INDEX_NONE )
	{
		LogInternal( "ChatTranslator: MyMemory answered " $ Status $ ": " $ Left( Root.GetStringValue("responseDetails"), 200 ), 'CD' );
		return;
	}

	// The machine translation of the line itself.  The translation memory's
	// best match can be a stored sentence that only looks like it.
	Matches = Root.GetObject( "matches" );
	if ( Matches != None )
	{
		for ( i = 0; i < Matches.ObjectArray.Length; i++ )
		{
			M = Matches.ObjectArray[i];
			if ( M != None && M.GetStringValue("created-by") == "MT!" )
			{
				Text = M.GetStringValue( "translation" );
				break;
			}
		}
	}
	if ( Text == "" )
		Text = Data.GetStringValue( "translatedText" );
	if ( Left( Caps(Text), 16 ) == "MYMEMORY WARNING" )
	{
		LogInternal( "ChatTranslator: " $ Left( Text, 200 ), 'CD' );
		return;
	}
	Finish( J, Data.GetStringValue("detectedLanguage"), Text );
}

function GoogleDone( HttpRequestInterface Req, HttpResponseInterface Resp, bool bOK )
{
	local TRJob J;
	local JsonObject Root, Data, List;
	local string Body;

	if ( !TakeJob( Req, Resp, bOK, J, Body ) )
		return;

	Root = class'JsonObject'.static.DecodeJson( Body );
	Data = ( Root != None ) ? Root.GetObject( "data" ) : None;
	List = ( Data != None ) ? Data.GetObject( "translations" ) : None;
	if ( List == None || List.ObjectArray.Length == 0 || List.ObjectArray[0] == None )
	{
		LogInternal( "ChatTranslator: no translation in the answer", 'CD' );
		return;
	}
	Finish( J, List.ObjectArray[0].GetStringValue("detectedSourceLanguage"), List.ObjectArray[0].GetStringValue("translatedText") );
}

function AzureDone( HttpRequestInterface Req, HttpResponseInterface Resp, bool bOK )
{
	local TRJob J;
	local JsonObject Root, Item, Det, List, T;
	local array<string> Langs;
	local string Body, Source;
	local int i, k;

	if ( !TakeJob( Req, Resp, bOK, J, Body ) )
		return;

	// The answer is a JSON array (one item a text): put in an object for JsonObject
	Root = class'JsonObject'.static.DecodeJson( "{\"r\":" $ Body $ "}" );
	List = ( Root != None ) ? Root.GetObject( "r" ) : None;
	Item = ( List != None && List.ObjectArray.Length > 0 ) ? List.ObjectArray[0] : None;
	List = ( Item != None ) ? Item.GetObject( "translations" ) : None;
	if ( List == None || List.ObjectArray.Length == 0 )
	{
		LogInternal( "ChatTranslator: no translation in the answer", 'CD' );
		return;
	}
	Det = Item.GetObject( "detectedLanguage" );
	Source = ( Det != None ) ? Det.GetStringValue( "language" ) : "";

	// One translation a language, each named by its "to"
	ParseStringIntoArray( J.Lang, Langs, ",", true );
	for ( i = 0; i < List.ObjectArray.Length; i++ )
	{
		T = List.ObjectArray[i];
		if ( T == None )
			continue;
		for ( k = 0; k < Langs.Length; k++ )
		{
			if ( ProviderTag( Langs[k] ) ~= T.GetStringValue( "to" ) )
			{
				J.Lang = Langs[k];
				Finish( J, Source, T.GetStringValue( "text" ) );
				break;
			}
		}
	}
}

/* Remember the translation and show it (nothing when the line was already in that language) */
function Finish( TRJob J, string Source, string Text )
{
	if ( SameLang( Source, ProviderTag(J.Lang) ) )
		Text = "";
	Text = Unent( TrimText(Text) );
	Store( J.Lang, J.Text, Text );
	Deliver( J.From, J.Lang, J.Text, Text );
}

/* Show a translation to the players of a language (not when it is the line itself) */
function Deliver( PlayerReplicationInfo From, string Lang, string Original, string Text )
{
	local CD_PlayerController CDPC;

	if ( Text == "" || Text ~= Original || From == None || From.bDeleteMe )
		return;

	foreach WorldInfo.AllControllers( class'CD_PlayerController', CDPC )
	{
		if ( CDPC.PlayerReplicationInfo == None || !CDPC.bChatTranslate || !( CDPC.ChatLang ~= Lang ) )
			continue;
		if ( CDPC.PlayerReplicationInfo == From && !bTestDeliverToSender )
			continue;
		CDPC.ClientChatTranslation( From, Text );
	}
}

/* ---------------------------------------------------------------------------
 * Cache and text helpers
 * ------------------------------------------------------------------------- */

function bool FromCache( string Lang, string Msg, out string Text )
{
	local int i;

	i = CacheKey.Find( Lang $ "|" $ Msg );
	if ( i == INDEX_NONE )
		return false;
	Text = CacheVal[i];
	return true;
}

function Store( string Lang, string Msg, string Text )
{
	if ( CacheKey.Length >= CacheSize )
	{
		CacheKey.Remove( 0, 1 );
		CacheVal.Remove( 0, 1 );
	}
	CacheKey.AddItem( Lang $ "|" $ Msg );
	CacheVal.AddItem( Text );
}

/* Spaces and line breaks at the ends removed, control characters made spaces */
static function string TrimText( string S )
{
	local int i;

	for ( i = 1; i < 32; i++ )
		S = Repl( S, Chr(i), " " );
	while ( Left(S, 1) == " " )
		S = Mid( S, 1 );
	while ( Right(S, 1) == " " )
		S = Left( S, Len(S) - 1 );
	return S;
}

/* Whether a line has a letter to translate (not only digits, marks or emoticons) */
static function bool HasLetters( string S )
{
	local int i, C;

	for ( i = 0; i < Len(S); i++ )
	{
		C = Asc( Mid(S, i, 1) );
		if ( (C >= 65 && C <= 90) || (C >= 97 && C <= 122) || C >= 0xC0 )
			return true;
	}
	return false;
}

/* A JSON string's inside: quotes, backslashes and line breaks escaped */
static function string JsonEsc( string S )
{
	S = Repl( S, "\\", "\\\\" );
	S = Repl( S, "\"", "\\\"" );
	S = Repl( S, Chr(13), "" );
	S = Repl( S, Chr(10), "\\n" );
	S = Repl( S, Chr(9), " " );
	return S;
}

/* The few HTML entities a service may put in a translation */
static function string Unent( string S )
{
	S = Repl( S, "&#39;", "'" );
	S = Repl( S, "&#039;", "'" );
	S = Repl( S, "&quot;", "\"" );
	S = Repl( S, "&#34;", "\"" );
	S = Repl( S, "&lt;", "<" );
	S = Repl( S, "&gt;", ">" );
	S = Repl( S, "&amp;", "&" );
	return S;
}

/* A number from JsonObject ("\#200") as plain text ("200") */
static function string NumText( string S )
{
	return ( Left(S, 2) == "\\#" ) ? Mid( S, 2 ) : S;
}

/* One character's code point; a surrogate pair counts as one (I moves past it) */
static function int CodeAt( string S, out int I )
{
	local int C, D;

	C = Asc( Mid(S, I, 1) );
	if ( C >= 0xD800 && C <= 0xDBFF && I + 1 < Len(S) )
	{
		D = Asc( Mid(S, I + 1, 1) );
		if ( D >= 0xDC00 && D <= 0xDFFF )
		{
			I++;
			C = 0x10000 + ( (C - 0xD800) << 10 ) + ( D - 0xDC00 );
		}
	}
	return C;
}

/* The line's length in UTF-8 bytes */
static function int Utf8Len( string S )
{
	local int i, C, N;

	for ( i = 0; i < Len(S); i++ )
	{
		C = CodeAt( S, i );
		N += ( C < 0x80 ) ? 1 : ( C < 0x800 ) ? 2 : ( C < 0x10000 ) ? 3 : 4;
	}
	return N;
}

static function string Hex2( int B )
{
	return "%" $ Mid( "0123456789ABCDEF", (B >> 4) & 15, 1 ) $ Mid( "0123456789ABCDEF", B & 15, 1 );
}

/* Text for a URL query: UTF-8, percent-encoded */
static function string UrlEnc( string S )
{
	local int i, C;
	local string Out;

	for ( i = 0; i < Len(S); i++ )
	{
		C = CodeAt( S, i );
		if ( (C >= 48 && C <= 57) || (C >= 65 && C <= 90) || (C >= 97 && C <= 122) || C == 45 || C == 46 || C == 95 || C == 126 )
			Out $= Chr( C );
		else if ( C < 0x80 )
			Out $= Hex2( C );
		else if ( C < 0x800 )
			Out $= Hex2( 0xC0 | (C >> 6) ) $ Hex2( 0x80 | (C & 0x3F) );
		else if ( C < 0x10000 )
			Out $= Hex2( 0xE0 | (C >> 12) ) $ Hex2( 0x80 | ((C >> 6) & 0x3F) ) $ Hex2( 0x80 | (C & 0x3F) );
		else
			Out $= Hex2( 0xF0 | (C >> 18) ) $ Hex2( 0x80 | ((C >> 12) & 0x3F) ) $ Hex2( 0x80 | ((C >> 6) & 0x3F) ) $ Hex2( 0x80 | (C & 0x3F) );
	}
	return Out;
}

defaultproperties
{
}
