//=============================================================================
// CD_DeathRecap
//=============================================================================
// Death recap (ROADMAP #3): what hurt a player in the last seconds before
// death. CD_Pawn_Human records each hit on the server; when the player dies,
// Build() groups the hits by source and kind and the text is sent to that
// player (CD_PlayerController.ClientShowDeathRecap). Labels are <local> tags,
// translated on the client.
//=============================================================================

class CD_DeathRecap extends Object;

struct RecapHit
{
	var float Time;
	var int HealthLost;
	var int ArmorLost;
	var string Source; // zed name, player name, or a <local> label
	var string Kind;   // Melee, Ranged, Fire, Bile, Scream, Explosion, Bleed, EMP, Fall, Other
};

// Seconds before death that the recap covers
var const float WindowSeconds;
// Seconds of hits a pawn keeps
var const float KeepSeconds;

/* Who dealt the damage */
static function string SourceOf(Controller InstigatedBy, Controller Victim, Actor DamageCauser)
{
	local Pawn P;
	local string ZedName;

	if ( InstigatedBy != None && InstigatedBy == Victim )
	{
		return "<local>CD_DeathRecap.SourceSelf</local>";
	}

	if ( InstigatedBy != None )
	{
		P = InstigatedBy.Pawn;
	}
	if ( P == None && DamageCauser != None )
	{
		// projectiles (Husk fireballs ...) carry their shooter as Instigator
		P = Pawn(DamageCauser);
		if ( P == None )
		{
			P = DamageCauser.Instigator;
		}
	}

	if ( KFPawn_Monster(P) != None )
	{
		ZedName = class'CD_ZedNameUtils'.static.GetZedNameFromClass( P.Class );
		return ZedName != "" ? ZedName : string( P.Class.Name );
	}

	if ( InstigatedBy != None && InstigatedBy.PlayerReplicationInfo != None && PlayerController(InstigatedBy) != None )
	{
		return InstigatedBy.PlayerReplicationInfo.PlayerName;
	}

	return "<local>CD_DeathRecap.SourceWorld</local>";
}

/* What kind of damage, from the damage type's class name */
static function string KindOf(class<DamageType> DamageType)
{
	local string s;

	if ( DamageType == None )
	{
		return "Other";
	}
	s = Locs( string( DamageType.Name ) );

	if ( InStr(s, "fall") >= 0 )                                                     return "Fall";
	if ( InStr(s, "bleed") >= 0 )                                                    return "Bleed";
	if ( InStr(s, "emp") >= 0 )                                                      return "EMP";
	if ( InStr(s, "puke") >= 0 || InStr(s, "toxic") >= 0 || InStr(s, "bile") >= 0 )  return "Bile";
	if ( InStr(s, "sonic") >= 0 || InStr(s, "scream") >= 0 )                         return "Scream";
	if ( InStr(s, "fire") >= 0 || InStr(s, "burn") >= 0 || InStr(s, "napalm") >= 0 ) return "Fire";
	if ( InStr(s, "explos") >= 0 || InStr(s, "rocket") >= 0 || InStr(s, "grenade") >= 0 ) return "Explosion";
	if ( InStr(s, "ballistic") >= 0 || InStr(s, "projectile") >= 0 || InStr(s, "laser") >= 0
		|| InStr(s, "microwave") >= 0 || InStr(s, "minigun") >= 0 )                  return "Ranged";
	if ( ClassIsChildOf( DamageType, class'KFDT_Bludgeon' ) || ClassIsChildOf( DamageType, class'KFDT_Slashing' )
		|| InStr(s, "melee") >= 0 || InStr(s, "bludgeon") >= 0 || InStr(s, "slash") >= 0 || InStr(s, "piercing") >= 0 || InStr(s, "bump") >= 0 )
	{
		return "Melee";
	}
	return "Other";
}

/* Drop hits older than KeepSeconds */
static function Prune(out array<RecapHit> Hits, float Now)
{
	while ( 0 < Hits.Length && Hits[0].Time < Now - default.KeepSeconds )
	{
		Hits.Remove(0, 1);
	}
}

/*
 * The recap of the hits in the last WindowSeconds, one line per source and
 * kind (most damage first), and a one-line version for chat.
 */
static function string Build(const out array<RecapHit> Hits, float Now, out string ChatLine)
{
	local array<string> Keys, Lines;
	local array<int> HP, AR, Count;
	local int i, j, k, TotalHP, TotalAR, Tmp;
	local string Key, s, Killer, KillerKey;

	for ( i = 0; i < Hits.Length; i++ )
	{
		if ( Hits[i].Time < Now - default.WindowSeconds )
		{
			continue;
		}
		Key = Hits[i].Source $ "|" $ Hits[i].Kind;
		k = Keys.Find(Key);
		if ( k == INDEX_NONE )
		{
			k = Keys.Length;
			Keys.AddItem(Key);
			HP.AddItem(0);
			AR.AddItem(0);
			Count.AddItem(0);
		}
		HP[k] += Hits[i].HealthLost;
		AR[k] += Hits[i].ArmorLost;
		Count[k] += 1;
		TotalHP += Hits[i].HealthLost;
		TotalAR += Hits[i].ArmorLost;
	}

	// most damage first (a handful of groups: a simple selection sort)
	for ( i = 0; i < Keys.Length; i++ )
	{
		for ( j = i + 1; j < Keys.Length; j++ )
		{
			if ( HP[i] + AR[i] < HP[j] + AR[j] )
			{
				s = Keys[i]; Keys[i] = Keys[j]; Keys[j] = s;
				Tmp = HP[i]; HP[i] = HP[j]; HP[j] = Tmp;
				Tmp = AR[i]; AR[i] = AR[j]; AR[j] = Tmp;
				Tmp = Count[i]; Count[i] = Count[j]; Count[j] = Tmp;
			}
		}
	}

	if ( 0 < Hits.Length )
	{
		Killer = Label( Hits[Hits.Length - 1].Source, Hits[Hits.Length - 1].Kind );
		KillerKey = Hits[Hits.Length - 1].Source $ "|" $ Hits[Hits.Length - 1].Kind;
	}
	else
	{
		Killer = "<local>CD_DeathRecap.SourceWorld</local>";
	}

	Lines.AddItem( "<local>CD_DeathRecap.KilledBy</local> " $ Killer );
	Lines.AddItem( "<local>CD_DeathRecap.LastSeconds</local> " $ Damage(TotalHP, TotalAR) );
	// the top groups, and always the killer's group: the killing blow only
	// takes the health that was left, so it can rank low
	for ( i = 0; i < Keys.Length; i++ )
	{
		if ( 6 <= i && Keys[i] != KillerKey )
		{
			continue;
		}
		j = InStr( Keys[i], "|" );
		s = "  " $ Label( Left(Keys[i], j), Mid(Keys[i], j + 1) );
		if ( 1 < Count[i] )
		{
			s $= " x" $ Count[i];
		}
		Lines.AddItem( s $ ": " $ Damage(HP[i], AR[i]) );
	}

	ChatLine = "<local>CD_DeathRecap.KilledBy</local> " $ Killer $ " / <local>CD_DeathRecap.LastSeconds</local> " $ Damage(TotalHP, TotalAR);
	JoinArray( Lines, s, "\n" );
	return s;
}

static function string Label(string Source, string Kind)
{
	return Source $ " (<local>CD_DeathRecap.Kind_" $ Kind $ "</local>)";
}

static function string Damage(int HealthLost, int ArmorLost)
{
	if ( 0 < ArmorLost )
	{
		return "HP " $ HealthLost $ " + <local>CD_DeathRecap.Armor</local> " $ ArmorLost;
	}
	return "HP " $ HealthLost;
}

defaultproperties
{
	WindowSeconds=5.0
	KeepSeconds=10.0
}
