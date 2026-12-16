//=============================================================================
// CD_GuideWebApp
// The public guide and command list at /cdguide (registered by CD_GuideWeb.Register).
//=============================================================================
class CD_GuideWebApp extends WebApplication;

function Query(WebRequest Request, WebResponse Response)
{
	// the welcome screen's pictures (/cdguide/img/...) stay available without the guide
	if ( class'CD_GuideWeb'.default.bHideGuide && !(Left(Request.URI, 5) ~= "/img/") )
	{
		Response.HTTPError(404);
		return;
	}
	class'CD_GuideWeb'.static.Serve(Response, Request.URI, Path);
}
