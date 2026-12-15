//=============================================================================
// CD_Badges (ROADMAP #14)
//=============================================================================
// Achievement badges, checked for every player at the end of a match from the
// server's own records (CD_DetailStats, the player's shot counts, the cycle
// Tier).  Badges earned in the match are announced in chat and written to the
// match JSON; each player's totals are kept in KFCDEvolved.ini
// ([CDEvolved.CD_Badges] BadgeTotals) and shown with !cdbadges or the Badges
// button on the actions page.
//
// Badges that need a cleared match (survivor, iron wall, HoE, S tier, MVP)
// are only given on a victory, so they cannot be earned by giving up early.
//=============================================================================

class CD_Badges extends Info
	dependson( CD_DetailStats, CD_CycleScorer )
	config( CDEvolved );

const BADGE_COUNT = 9;

struct BadgeRecord
{
	var string ID;       // Steam ID
	var string Name;     // last known player name
	var string Counts;   // BADGE_COUNT numbers separated by commas, BadgeIds order
};

var config array<BadgeRecord> BadgeTotals;
var config int MaxRecords;      // 0 = 500

/** Ids, also the localization keys (Badge_<id>) and the JSON names. */
var const string BadgeIds[BADGE_COUNT];

struct EarnedRec
{
	var string ID;
	var string Name;
	var array<int> Badges;  // indices into BadgeIds
};
var array<EarnedRec> Earned; // this match

var CD_Survival CD;

function PostBeginPlay()
{
	Super.PostBeginPlay();
	CD = CD_Survival(Owner);
}

/** Checks every player and stores the result.  Call once, at the end of the match. */
function Evaluate( bool bVictory )
{
	local CD_DetailStats DS;
	local array<CD_DetailStats.ContribResult> R;
	local int i, k, Deaths, Large, ZT, Heal, Taken, Best, Waves;
	local float BestTotal;
	local KFPlayerController KFPC;
	local EarnedRec E;
	local bool bHoE, bSTier, bTeam;
	local CD_CycleScorer.CycleScore S;
	local int Index;

	Earned.Length = 0;
	if ( CD == None || CD.DetailStats == None )
	{
		return;
	}
	DS = CD.DetailStats;
	Waves = CD.WaveNum;

	bHoE = (CD.GameDifficulty >= 3);
	Index = CD.SpawnCycleCatalog.FindPresetIndex( CD.SpawnCycle );
	bSTier = (Index != INDEX_NONE && CD.SpawnCycleCatalog.GetPresetScore( Index, S ) && S.Tier == "S");

	// MVP: the best total contribution, with 2 or more players compared
	Best = INDEX_NONE;
	DS.ComputeContribution( -1, R );
	for ( i = 0; i < R.Length; i++ )
	{
		if ( !R[i].bSolo && R[i].Total >= 0 && (Best == INDEX_NONE || R[i].Total > BestTotal) )
		{
			Best = R[i].P;
			BestTotal = R[i].Total;
		}
	}
	bTeam = (R.Length >= 2);

	for ( i = 0; i < DS.Players.Length; i++ )
	{
		KFPC = KFPlayerController( DS.Players[i].C );
		if ( KFPC == None || KFPC.PlayerReplicationInfo == None || KFPC.PlayerReplicationInfo.bOnlySpectator )
		{
			continue;
		}

		Deaths = DS.Players[i].Deaths.Length;
		Large = 0;
		for ( k = 0; k < DS.Players[i].Larges.Length; k++ )
		{
			Large += DS.Players[i].Larges[k].Kills;
		}
		ZT = DS.Players[i].Cur.ZTExt;
		Heal = DS.Players[i].Cur.Heal;
		Taken = DS.Players[i].Cur.Taken;
		for ( k = 0; k < DS.Players[i].Contrib.Length; k++ )
		{
			ZT += DS.Players[i].Contrib[k].ZTExt;
			Heal += DS.Players[i].Contrib[k].Heal;
			Taken += DS.Players[i].Contrib[k].Taken;
		}

		E.ID = DS.Players[i].SteamID;
		E.Name = KFPC.PlayerReplicationInfo.PlayerName;
		E.Badges.Length = 0;

		if ( bVictory && Deaths == 0 )                    E.Badges.AddItem(0); // survivor
		if ( Large >= 10 )                                E.Badges.AddItem(1); // large hunter
		if ( ZT >= 10 )                                   E.Badges.AddItem(2); // ZED time master
		if ( Heal >= 1000 )                               E.Badges.AddItem(3); // field medic
		if ( bVictory && bTeam && Best == i )             E.Badges.AddItem(4); // MVP
		if ( KFPC.ShotsHit >= 200 && KFPC.ShotsHitHeadshot * 100 >= KFPC.ShotsHit * 60 )
		                                                  E.Badges.AddItem(5); // sharpshooter
		if ( bVictory && Waves >= 4 && Taken < 100 )      E.Badges.AddItem(6); // iron wall
		if ( bVictory && bHoE )                           E.Badges.AddItem(7); // Hell on Earth clear
		if ( bVictory && bSTier )                         E.Badges.AddItem(8); // S tier clear

		if ( E.Badges.Length > 0 )
		{
			Earned.AddItem( E );
			AddToRecord( E );
		}
	}

	if ( Earned.Length > 0 )
	{
		SaveConfig();
	}
	`log( "Badges: " $ Earned.Length $ " players earned badges", true, 'CD' );
}

function AddToRecord( const out EarnedRec E )
{
	local int i, k, Cap;
	local array<string> Parts;
	local BadgeRecord Rec;
	local string Joined;

	if ( E.ID == "" )
	{
		return;
	}
	i = BadgeTotals.Find( 'ID', E.ID );
	if ( i == INDEX_NONE )
	{
		Rec.ID = E.ID;
		Rec.Counts = "";
		BadgeTotals.AddItem( Rec );
		i = BadgeTotals.Length - 1;
	}
	BadgeTotals[i].Name = E.Name;
	ParseStringIntoArray( BadgeTotals[i].Counts, Parts, ",", false );
	Parts.Length = BADGE_COUNT;
	for ( k = 0; k < E.Badges.Length; k++ )
	{
		Parts[E.Badges[k]] = string( int(Parts[E.Badges[k]]) + 1 );
	}
	for ( k = 0; k < BADGE_COUNT; k++ )
	{
		if ( Parts[k] == "" )
		{
			Parts[k] = "0";
		}
	}
	JoinArray( Parts, Joined, "," );
	BadgeTotals[i].Counts = Joined;

	// keep the list bounded: the most recently updated stay
	if ( i != BadgeTotals.Length - 1 )
	{
		Rec = BadgeTotals[i];
		BadgeTotals.Remove( i, 1 );
		BadgeTotals.AddItem( Rec );
	}
	Cap = (MaxRecords <= 0) ? 500 : MaxRecords;
	if ( BadgeTotals.Length > Cap )
	{
		BadgeTotals.Remove( 0, BadgeTotals.Length - Cap );
	}
}

static function string BadgeName( int i )
{
	return "<local>CD_Badges.Badge_" $ default.BadgeIds[i] $ "</local>";
}

/** One chat line per player who earned something this match. */
function string AnnounceText()
{
	local int i, k;
	local array<string> Lines, Names;
	local string s;

	for ( i = 0; i < Earned.Length; i++ )
	{
		Names.Length = 0;
		for ( k = 0; k < Earned[i].Badges.Length; k++ )
		{
			Names.AddItem( BadgeName(Earned[i].Badges[k]) );
		}
		JoinArray( Names, s, ", " );
		Lines.AddItem( Earned[i].Name $ ": " $ s );
	}
	if ( Lines.Length == 0 )
	{
		return "";
	}
	JoinArray( Lines, s, "\n" );
	return "<local>CD_Badges.EarnedHeader</local>\n" $ s;
}

/** The badges a player earned in this match, as a JSON array of ids. */
function string JSONFor( string SteamID )
{
	local int i, k;
	local array<string> Ids;
	local string s;

	i = Earned.Find( 'ID', SteamID );
	if ( i != INDEX_NONE )
	{
		for ( k = 0; k < Earned[i].Badges.Length; k++ )
		{
			Ids.AddItem( "\"" $ BadgeIds[Earned[i].Badges[k]] $ "\"" );
		}
	}
	JoinArray( Ids, s, ", " );
	return "[" $ s $ "]";
}

/** A player's totals, for !cdbadges and the actions page. */
function string TotalsText( PlayerReplicationInfo PRI )
{
	local int i, k, Total;
	local array<string> Parts, Lines;
	local string ID, s;

	if ( PRI == None )
	{
		return "";
	}
	ID = class'OnlineSubsystem'.static.UniqueNetIdToString( PRI.UniqueId );
	i = BadgeTotals.Find( 'ID', ID );
	if ( i != INDEX_NONE )
	{
		ParseStringIntoArray( BadgeTotals[i].Counts, Parts, ",", false );
	}
	Parts.Length = BADGE_COUNT;
	for ( k = 0; k < BADGE_COUNT; k++ )
	{
		Total += int( Parts[k] );
		Lines.AddItem( BadgeName(k) $ ": " $ int(Parts[k]) $ "  (<local>CD_Badges.Desc_" $ BadgeIds[k] $ "</local>)" );
	}
	JoinArray( Lines, s, "\n" );
	return PRI.PlayerName $ " - <local>CD_Badges.TotalsHeader</local> " $ Total $ "\n" $ s;
}

defaultproperties
{
	BadgeIds(0)="survivor"
	BadgeIds(1)="largehunter"
	BadgeIds(2)="ztmaster"
	BadgeIds(3)="medic"
	BadgeIds(4)="mvp"
	BadgeIds(5)="sharpshooter"
	BadgeIds(6)="ironwall"
	BadgeIds(7)="hoe"
	BadgeIds(8)="stier"
}
