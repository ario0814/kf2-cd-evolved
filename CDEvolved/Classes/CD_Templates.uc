//=============================================================================
// The families and templates of a match (#61, docs/ARCHITECTURE.md 2, 3 and 6).
//
// A server runs one family: classic (the CD as it is), labs or training
// (KFCDEvolved.ini, [CDEvolved.CD_Survival] ServerFamily). A labs or training
// match also has a template (roguelite, chaos, free practice, ...), chosen at
// the start of the match from the map URL (?Template=<id>, which a map-vote
// entry can carry in its Options) or the server's DefaultTemplate, and only
// among the templates the admin has published (PublishedTemplates).
//
// A template that is not built yet is listed (so the admin sees what is
// coming) but not accepted: the match then starts as Classic and says why.
//=============================================================================
class CD_Templates extends Object
	abstract;

struct TemplateDef
{
	var string Id;          // the id in ?Template= and in the ini (lower case)
	var string Family;      // labs | training | any (selftest)
	var int Ruleset;        // the rules version; records of different versions are never compared
	var string ModuleClass; // the CD_Module it spawns, "" for none
	var bool bReady;        // built and accepted
	var bool bRanked;       // has its own ranking (Labs); false: never ranked (Training, Custom Labs, selftest)
	var bool bHidden;       // not listed to players (selftest)
};

var const array<TemplateDef> Defs;

/* classic, labs or training for a value of ServerFamily ("" and unknown values: "") */
static function string NormFamily( string F )
{
	F = Locs( F );
	if ( F == "" || F == "classic" )
	{
		return "classic";
	}
	if ( F == "labs" || F == "training" )
	{
		return F;
	}
	return "";
}

static function bool Find( string Id, out TemplateDef T )
{
	local int i;

	Id = Locs( Id );
	for ( i = 0; i < default.Defs.Length; i++ )
	{
		if ( default.Defs[i].Id == Id )
		{
			T = default.Defs[i];
			return true;
		}
	}
	return false;
}

/* The official name (docs/ARCHITECTURE.md 2, the same in every language): "bossrush" -> "Boss Rush" */
static function string DisplayName( string Id )
{
	switch ( Locs( Id ) )
	{
		case "roguelite":  return "Roguelite";
		case "chaos":      return "Chaos";
		case "bossrush":   return "Boss Rush";
		case "hardcore":   return "Hardcore";
		case "hardcore_x": return "Extreme Hardcore";
		case "casual":     return "Casual";
		case "director":   return "Director";
		case "custom":     return "Custom Labs";
		case "free":       return "Free Practice";
		case "wave":       return "Wave Practice";
		case "cert":       return "Perk Certification";
		case "selftest":   return "Selftest";
	}
	return Id;
}

static function bool InFamily( const out TemplateDef T, string Family )
{
	return T.Family == Family || ( T.Family == "any" && Family != "classic" );
}

/* The templates of a family, in the order of Defs (hidden ones too when bAll) */
static function FamilyTemplates( string Family, out array<TemplateDef> Out, optional bool bAll )
{
	local int i;

	Out.Length = 0;
	for ( i = 0; i < default.Defs.Length; i++ )
	{
		if ( InFamily( default.Defs[i], Family ) && ( bAll || !default.Defs[i].bHidden ) )
		{
			Out.AddItem( default.Defs[i] );
		}
	}
}

defaultproperties
{
	Defs.Add((Id="roguelite",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Roguelite",bReady=true,bRanked=true))
	Defs.Add((Id="chaos",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Chaos",bReady=true,bRanked=true))
	Defs.Add((Id="bossrush",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_BossRush",bReady=true,bRanked=true))
	Defs.Add((Id="hardcore",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Hardcore",bReady=true,bRanked=true))
	Defs.Add((Id="hardcore_x",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Hardcore",bReady=true,bRanked=true))
	Defs.Add((Id="casual",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Casual",bReady=true))
	Defs.Add((Id="director",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Director",bReady=true,bRanked=true))
	Defs.Add((Id="custom",Family="labs",Ruleset=1))
	Defs.Add((Id="free",Family="training",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Training",bReady=true))
	Defs.Add((Id="wave",Family="training",Ruleset=1))
	Defs.Add((Id="wipe",Family="training",Ruleset=1))
	Defs.Add((Id="cert",Family="training",Ruleset=1))
	// changes nothing; counts the module calls (!cdtemplate shows them) to check a labs or training server end to end
	Defs.Add((Id="selftest",Family="any",Ruleset=1,ModuleClass="CDEvolved.CD_Module_SelfTest",bReady=true,bHidden=true))
}
