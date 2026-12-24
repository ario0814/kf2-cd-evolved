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

/* Custom Labs (#74): what two templates do together. Why "": approved; else the reason (MixWhy_<Why>) it is refused.
   A pair that is not listed is refused as untested. */
struct MixPair
{
	var string A, B;
	var string Why;
};
var const array<MixPair> MixPairs;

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
		case "wipe":       return "Wipe Retry";
		case "cert":       return "Perk Certification";
		case "selftest":   return "Selftest";
	}
	return Id;
}

/* "Hardcore, chaos" -> "chaos+hardcore": lower case, in the order of Defs; unknown names stay, at the end */
static function string CanonMix( string Mix )
{
	local array<string> Ids;
	local string S;
	local int i, k;

	Mix = Repl( Repl( Locs( Mix ), " ", "" ), ",", "+" );
	ParseStringIntoArray( Mix, Ids, "+", true );
	for ( k = 0; k < default.Defs.Length; k++ )
	{
		for ( i = 0; i < Ids.Length; i++ )
		{
			if ( Ids[i] == default.Defs[k].Id )
			{
				S $= ( S != "" ? "+" : "" ) $ Ids[i];
				Ids[i] = "";
			}
		}
	}
	for ( i = 0; i < Ids.Length; i++ )
	{
		if ( Ids[i] != "" )
		{
			S $= ( S != "" ? "+" : "" ) $ Ids[i];
		}
	}
	return S;
}

/* Why a mix (from CanonMix) is refused, "" when every pair of its parts is approved */
static function string MixProblem( string Mix )
{
	local TemplateDef T;
	local array<string> Ids;
	local string Why;
	local int i, k, n;

	ParseStringIntoArray( Mix, Ids, "+", true );
	if ( Ids.Length < 2 )
	{
		return "<local>CD_Templates.MixFew</local>";
	}
	for ( i = 0; i < Ids.Length; i++ )
	{
		if ( !Find( Ids[i], T ) || T.Family != "labs" || !T.bReady || T.Id == "custom" )
		{
			return "<local>CD_Templates.MixPart|" $ Ids[i] $ "</local>";
		}
	}
	for ( i = 0; i < Ids.Length; i++ )
	{
		for ( k = i + 1; k < Ids.Length; k++ )
		{
			Why = "untested";
			if ( Ids[i] == Ids[k] )
			{
				Why = "same";
			}
			else if ( Ids[i] == "bossrush" || Ids[k] == "bossrush" )
			{
				Why = "boss";
			}
			for ( n = 0; n < default.MixPairs.Length; n++ )
			{
				if ( ( default.MixPairs[n].A == Ids[i] && default.MixPairs[n].B == Ids[k] )
					|| ( default.MixPairs[n].A == Ids[k] && default.MixPairs[n].B == Ids[i] ) )
				{
					Why = default.MixPairs[n].Why;
				}
			}
			if ( Why != "" )
			{
				return "<local>CD_Templates.MixBad|" $ DisplayName( Ids[i] ) $ "|" $ DisplayName( Ids[k] ) $ "|@MixWhy_" $ Why $ "</local>";
			}
		}
	}
	return "";
}

/* "chaos+hardcore" -> "Chaos + Hardcore" */
static function string MixName( string Mix )
{
	local array<string> Ids;
	local string S;
	local int i;

	ParseStringIntoArray( Mix, Ids, "+", true );
	for ( i = 0; i < Ids.Length; i++ )
	{
		S $= ( i > 0 ? " + " : "" ) $ DisplayName( Ids[i] );
	}
	return S;
}

/* The approved pairs, for the admin's list */
static function string ApprovedMixes()
{
	local string S;
	local int i;

	for ( i = 0; i < default.MixPairs.Length; i++ )
	{
		if ( default.MixPairs[i].Why == "" )
		{
			S $= ( S != "" ? ", " : "" ) $ default.MixPairs[i].A $ "+" $ default.MixPairs[i].B;
		}
	}
	return S;
}

/* The name of a match's template: "Roguelite v1", "Custom Labs (Chaos + Hardcore) v1" */
static function string MatchName( string Id, string Mix, int Rules )
{
	return DisplayName( Id ) $ ( Mix != "" ? " (" $ MixName( Mix ) $ ")" : "" ) $ " v" $ Rules;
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
	Defs.Add((Id="custom",Family="labs",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Custom",bReady=true))
	Defs.Add((Id="free",Family="training",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Training",bReady=true))
	Defs.Add((Id="wave",Family="training",Ruleset=1))
	Defs.Add((Id="wipe",Family="training",Ruleset=1))
	Defs.Add((Id="cert",Family="training",Ruleset=1,ModuleClass="CDEvolved.CD_Module_Cert",bReady=true))
	// changes nothing; counts the module calls (!cdtemplate shows them) to check a labs or training server end to end
	Defs.Add((Id="selftest",Family="any",Ruleset=1,ModuleClass="CDEvolved.CD_Module_SelfTest",bReady=true,bHidden=true))

	// approved: no value is changed by both (the bounty's Dosh goes through the Hardcore Dosh rule once)
	MixPairs.Add((A="chaos",B="hardcore"))
	MixPairs.Add((A="chaos",B="hardcore_x"))
	MixPairs.Add((A="hardcore",B="director"))
	MixPairs.Add((A="hardcore_x",B="director"))
	// refused; roguelite+chaos is the goal of docs/LABS-RULES.md 8.2, opened last with its own ruleset
	MixPairs.Add((A="roguelite",B="chaos",Why="tune"))
	MixPairs.Add((A="roguelite",B="hardcore",Why="mode"))
	MixPairs.Add((A="roguelite",B="hardcore_x",Why="mode"))
	MixPairs.Add((A="roguelite",B="director",Why="mode"))
	MixPairs.Add((A="casual",B="director",Why="mode"))
	MixPairs.Add((A="chaos",B="director",Why="spawn"))
	MixPairs.Add((A="roguelite",B="casual",Why="life"))
	MixPairs.Add((A="hardcore",B="casual",Why="life"))
	MixPairs.Add((A="hardcore_x",B="casual",Why="life"))
	MixPairs.Add((A="hardcore",B="hardcore_x",Why="same"))
}
