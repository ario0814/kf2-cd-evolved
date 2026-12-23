//=============================================================================
// CD_WipeScene
//=============================================================================
// The moment before a team wipe, kept to be practiced again (ROADMAP #70):
// the zeds near the team with their places and health, and where the living
// players stood with their health, armor, weapons and ammo. No names and no
// Steam IDs. CD_WipeAnalysis takes it, CD_Module_Training plays it.
//
// The newest KEEP are kept in KFCDEvolvedStats.ini, sections "W<slot>
// CD_WipeScene", like the matches of CD_StatsArchive: the game can read its
// ini, not the files it writes to KFGame/Stats.
//
// It is not a snapshot of the game: attacks, paths, projectiles, doors and the
// zeds that came later are not in it.
//=============================================================================
class CD_WipeScene extends Object
	config( CDEvolvedStats )
	perobjectconfig
	DependsOn( CD_Loadout );

const KEEP = 8;

var config string Stamp;
var config string Id;          // "1223-1746-w3": month, day, hour, minute, wave
var config string Map;
var config string SpawnCycle;
var config int Wave;
var config int Players;        // at the start of the wave
var config int Before;         // seconds until the wipe
var config int Later;          // zeds that came between this moment and the wipe
var config int More;           // zeds alive but too far away to be kept
var config int CX, CY, CZ;     // the middle of the living players
var config int Face;           // the way they faced on average, rotator units
var config array<string> Team; // perk|health|armor|grenades|x|y|z|yaw|weapon;weapon   weapon = class:upgrade:mag:mag2:spare:spare2
var config array<string> Zeds; // code|x|y|z|health percent

/* The stored scenes, newest first */
static function Load( out array<CD_WipeScene> List )
{
	local CD_WipeScene S;
	local int i, k;

	List.Length = 0;
	for ( i = 0; i < KEEP; i++ )
	{
		S = new(None, "W" $ i) class'CD_WipeScene';
		if ( S.Id == "" || S.Zeds.Length == 0 )
		{
			continue;
		}
		for ( k = 0; k < List.Length && List[k].Stamp > S.Stamp; k++ ) {}
		List.InsertItem( k, S );
	}
}

/* The slot to write: the one with this Id, a free one or the oldest */
static function CD_WipeScene Slot( string NewId )
{
	local CD_WipeScene S, Best;
	local int i;

	for ( i = 0; i < KEEP; i++ )
	{
		S = new(None, "W" $ i) class'CD_WipeScene';
		if ( S.Id ~= NewId )
		{
			return S;
		}
		if ( Best == None || ( Best.Id != "" && ( S.Id == "" || S.Stamp < Best.Stamp ) ) )
		{
			Best = S;
		}
	}
	return Best;
}

/* "1" is the newest; or an Id */
static function CD_WipeScene Find( string What )
{
	local array<CD_WipeScene> List;
	local int i;

	Load( List );
	for ( i = 0; i < List.Length; i++ )
	{
		if ( List[i].Id ~= What || string( i + 1 ) == What )
		{
			return List[i];
		}
	}
	return None;
}

/* "2026/12/23 - 17:46:36", 3 -> "1223-1746-w3" */
static function string MakeId( string Time, int WaveNo )
{
	return Mid( Time, 5, 2 ) $ Mid( Time, 8, 2 ) $ "-" $ Mid( Time, 13, 2 ) $ Mid( Time, 16, 2 ) $ "-w" $ WaveNo;
}

/* How many of each kind, in the order they appear */
function Count( out array<string> Codes, out array<int> Ns )
{
	local int i, k;
	local string C;

	Codes.Length = 0;
	Ns.Length = 0;
	for ( i = 0; i < Zeds.Length; i++ )
	{
		C = Left( Zeds[i], InStr( Zeds[i], "|" ) );
		k = Codes.Find( C );
		if ( k == INDEX_NONE )
		{
			Codes.AddItem( C );
			Ns.AddItem( 1 );
		}
		else
		{
			Ns[k]++;
		}
	}
}

/* "SC 2 / FP 1 / CR 6" */
function string ZedText()
{
	local array<string> Codes;
	local array<int> Ns;
	local string S;
	local int i;

	Count( Codes, Ns );
	for ( i = 0; i < Codes.Length; i++ )
	{
		S $= ( i > 0 ? " / " : "" ) $ Codes[i] $ " " $ Ns[i];
	}
	return S;
}

/* For the match file (teamWaves[].wipe.scene) */
function string JSON()
{
	local array<string> Codes;
	local array<int> Ns;
	local string S;
	local int i;

	Count( Codes, Ns );
	for ( i = 0; i < Codes.Length; i++ )
	{
		S $= ( i > 0 ? ", " : "" ) $ "\"" $ Codes[i] $ "\": " $ Ns[i];
	}
	return "{\"id\": \"" $ Id $ "\", \"before\": " $ Before $ ", \"players\": " $ Players $ ", \"living\": " $ Team.Length
		$ ", \"zeds\": {" $ S $ "}, \"more\": " $ More $ ", \"later\": " $ Later $ "}";
}

/* One player as text; the Dosh is not kept */
static function string PlayerText( KFPawn_Human P, name Perk )
{
	local SavedLoadout L;
	local string S;
	local int i;

	class'CD_Loadout'.static.CaptureLoadout( P, P.PlayerReplicationInfo, L );
	S = Perk $ "|" $ P.Health $ "|" $ L.Armor $ "|" $ L.Grenades $ "|" $ int( P.Location.X ) $ "|" $ int( P.Location.Y ) $ "|" $ int( P.Location.Z )
		$ "|" $ ( P.Rotation.Yaw & 65535 ) $ "|";
	for ( i = 0; i < L.Weapons.Length; i++ )
	{
		S $= ( i > 0 ? ";" : "" ) $ PathName( L.Weapons[i].WeaponClass ) $ ":" $ L.Weapons[i].UpgradeIndex
			$ ":" $ L.Weapons[i].Ammo[0] $ ":" $ L.Weapons[i].Ammo[1] $ ":" $ L.Weapons[i].SpareAmmo[0] $ ":" $ L.Weapons[i].SpareAmmo[1];
	}
	return S;
}

/* Reads Team[i]; false when the line is broken */
function bool ReadPlayer( int i, out string Perk, out int Health, out vector Loc, out int Yaw, out SavedLoadout L )
{
	local array<string> F, W, P;
	local SavedWeapon SW;
	local int k;

	ParseStringIntoArray( Team[i], F, "|", false );
	if ( F.Length < 9 )
	{
		return false;
	}
	Perk = F[0];
	Health = int( F[1] );
	L.Armor = byte( Clamp( int( F[2] ), 0, 255 ) );
	L.Grenades = byte( Clamp( int( F[3] ), 0, 255 ) );
	Loc.X = int( F[4] );
	Loc.Y = int( F[5] );
	Loc.Z = int( F[6] );
	Yaw = int( F[7] );
	L.Weapons.Length = 0;
	ParseStringIntoArray( F[8], W, ";", true );
	for ( k = 0; k < W.Length; k++ )
	{
		ParseStringIntoArray( W[k], P, ":", false );
		if ( P.Length < 6 )
		{
			continue;
		}
		SW.WeaponClass = class<KFWeapon>( DynamicLoadObject( P[0], class'Class', true ) );
		if ( SW.WeaponClass == None )
		{
			continue;
		}
		SW.UpgradeIndex = int( P[1] );
		SW.Ammo[0] = int( P[2] );
		SW.Ammo[1] = int( P[3] );
		SW.SpareAmmo[0] = int( P[4] );
		SW.SpareAmmo[1] = int( P[5] );
		L.Weapons.AddItem( SW );
	}
	return true;
}

/* Reads Zeds[i] */
function bool ReadZed( int i, out string Code, out vector Loc, out float Health )
{
	local array<string> F;

	ParseStringIntoArray( Zeds[i], F, "|", false );
	if ( F.Length < 5 )
	{
		return false;
	}
	Code = F[0];
	Loc.X = int( F[1] );
	Loc.Y = int( F[2] );
	Loc.Z = int( F[3] );
	Health = FClamp( float( F[4] ) / 100.0, 0.01, 1.0 );
	return true;
}
