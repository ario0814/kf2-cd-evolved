//=============================================================================
// CD_StatsWebApp
// The public stats pages at /cdstats (registered by CD_StatsWeb.Register).
// No login: it only answers while bPublicStats is on.
//=============================================================================
class CD_StatsWebApp extends WebApplication;

function Query(WebRequest Request, WebResponse Response)
{
	local CD_Survival CD;

	// the status API (#48) answers only with the right token, public stats on or off
	if ( Request.URI ~= "/api/status" )
	{
		if ( class'CD_StatsWeb'.default.StatusToken == "" || Request.GetVariable("token", "") != class'CD_StatsWeb'.default.StatusToken )
		{
			Response.HTTPError(404);
			return;
		}
		class'CD_StatsWeb'.static.SendStatus(Response, (WorldInfo != None) ? CD_Survival(WorldInfo.Game) : None);
		return;
	}
	if ( !class'CD_StatsWeb'.default.bPublicStats )
	{
		Response.HTTPError(404);
		return;
	}
	CD = (WorldInfo != None) ? CD_Survival(WorldInfo.Game) : None;
	class'CD_StatsWeb'.static.Serve(Response, Request.URI, Path, CD != None && !CD.bShareStats, CD);
}
