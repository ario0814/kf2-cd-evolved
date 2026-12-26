//=============================================================================
// Solo practice: the course of a perk, in three levels (docs: solo training).
//
// What each level plays, where, and which weapons it lends. The server reads
// it here and takes only the level from the client, so a changed client cannot
// ask for other weapons; the window reads it to show what comes.
//
// CD_TrainLoop plays it: 3 drills in order, twice each. Every weapon is one the
// trader sells to everyone: its KFWeapDef has no SharedUnlockId (no DLC).
//=============================================================================
class CD_TrainCourse extends Object
	abstract;

const LEVELS = 3;
const RUNS = 6;
const NEEDED = 5;          // runs to clear for a pass
const REST = 3;

/* What a group of perks plays on one level. Drills as in the window's setup, "zeds:count:meters" */
struct CourseLevel
{
	var string Area;       // on the practice map; "": the takedown room
	var array<string> Drills;
};

struct CoursePerk
{
	var class<KFPerk> Perk;
	var int Group;         // its levels are Plan[Group * LEVELS] and the ones after it
	var array< class<KFWeapon> > Easy, Middle, Hard;
};

var const array<CourseLevel> Plan;
var const array<CoursePerk> Perks;

var localized string Level1, Level2, Level3;

/* false: no course for this perk or level */
static function bool Read( name Perk, int Level, out CourseLevel L, out array< class<KFWeapon> > Weapons )
{
	local int i;

	for ( i = 0; i < default.Perks.Length; i++ )
	{
		if ( default.Perks[i].Perk.Name == Perk )
		{
			break;
		}
	}
	if ( i == default.Perks.Length || Level < 1 || Level > LEVELS )
	{
		return false;
	}
	L = default.Plan[default.Perks[i].Group * LEVELS + Level - 1];
	switch ( Level )
	{
		case 1: Weapons = default.Perks[i].Easy; break;
		case 2: Weapons = default.Perks[i].Middle; break;
		case 3: Weapons = default.Perks[i].Hard; break;
	}
	return true;
}

static function string LevelName( int Level )
{
	switch ( Level )
	{
		case 1: return default.Level1;
		case 2: return default.Level2;
		case 3: return default.Level3;
	}
	return "";
}

/* The course in a setup text ("6,3,0,0,,2", see CD_TrainLoop.StartText); 0 for a free practice */
static function int LevelOf( string Setup )
{
	local array<string> L, F;

	ParseStringIntoArray( Setup, L, "/", true );
	if ( L.Length == 0 )
	{
		return 0;
	}
	ParseStringIntoArray( L[0], F, ",", false );
	return F.Length > 5 ? int( F[5] ) : 0;
}

static function string SetupOf( int Level )
{
	return RUNS $ "," $ REST $ ",0,0,," $ Level;
}

defaultproperties
{
	// 0: the perks that aim for the head of large zeds
	Plan(0)=(Area="RANGE",Drills=("SC:1:15"))
	Plan(1)=(Drills=("SC:1:10","FP:1:15","SC:1:10"))
	Plan(2)=(Drills=("SC+FP:2:15","FP:1:10","SC+FP:2:10"))
	// 1: the ones that take large zeds down by force
	Plan(3)=(Drills=("HU+SI:2:15","SC:1:15","HU+SI:2:15"))
	Plan(4)=(Drills=("SC:1:10","FP:1:15","SC:1:10"))
	Plan(5)=(Drills=("SC+FP:2:15","FP:1:10","SC+FP:2:10"))
	// 2: the ones for small zeds and specials
	Plan(6)=(Drills=("CY+GF+CR:4:15","ST+CR:4:15","CY+GF+CR:6:15"))
	Plan(7)=(Drills=("CY+GF+CR:8:15","HU+SI:2:15","CY+GF+ST+CR:8:10"))
	Plan(8)=(Drills=("CY+GF+ST+CR:12:10","HU+SI:4:15","BL+HU+SI:3:15"))

	Perks.Add((Perk=class'KFPerk_Sharpshooter',Group=0,Easy=(class'KFWeap_Rifle_M14EBR'),Middle=(class'KFWeap_Rifle_RailGun'),Hard=(class'KFWeap_Rifle_M99')))
	Perks.Add((Perk=class'KFPerk_Gunslinger',Group=0,Easy=(class'KFWeap_Pistol_DualDeagle'),Middle=(class'KFWeap_Revolver_DualSW500'),Hard=(class'KFWeap_Revolver_DualSW500',class'KFWeap_Pistol_DualDeagle')))

	Perks.Add((Perk=class'KFPerk_Support',Group=1,Easy=(class'KFWeap_Shotgun_M4'),Middle=(class'KFWeap_Shotgun_AA12'),Hard=(class'KFWeap_Shotgun_ElephantGun',class'KFWeap_Shotgun_DoubleBarrel')))
	Perks.Add((Perk=class'KFPerk_Demolitionist',Group=1,Easy=(class'KFWeap_AssaultRifle_M16M203'),Middle=(class'KFWeap_RocketLauncher_RPG7'),Hard=(class'KFWeap_RocketLauncher_RPG7',class'KFWeap_GrenadeLauncher_M79')))
	Perks.Add((Perk=class'KFPerk_Berserker',Group=1,Easy=(class'KFWeap_Edged_Katana'),Middle=(class'KFWeap_Blunt_Pulverizer'),Hard=(class'KFWeap_Eviscerator',class'KFWeap_Edged_Katana')))
	Perks.Add((Perk=class'KFPerk_Survivalist',Group=1,Easy=(class'KFWeap_Shotgun_M4'),Middle=(class'KFWeap_Shotgun_AA12'),Hard=(class'KFWeap_RocketLauncher_RPG7',class'KFWeap_Shotgun_M4')))

	Perks.Add((Perk=class'KFPerk_Commando',Group=2,Easy=(class'KFWeap_AssaultRifle_Bullpup'),Middle=(class'KFWeap_AssaultRifle_AK12'),Hard=(class'KFWeap_AssaultRifle_SCAR')))
	Perks.Add((Perk=class'KFPerk_SWAT',Group=2,Easy=(class'KFWeap_SMG_MP5RAS'),Middle=(class'KFWeap_SMG_P90'),Hard=(class'KFWeap_SMG_Kriss')))
	Perks.Add((Perk=class'KFPerk_FieldMedic',Group=2,Easy=(class'KFWeap_SMG_Medic'),Middle=(class'KFWeap_AssaultRifle_Medic'),Hard=(class'KFWeap_AssaultRifle_MedicRifleGrenadeLauncher')))
	Perks.Add((Perk=class'KFPerk_Firebug',Group=2,Easy=(class'KFWeap_Flame_Flamethrower'),Middle=(class'KFWeap_Beam_Microwave'),Hard=(class'KFWeap_AssaultRifle_Microwave')))
}
