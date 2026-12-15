//=============================================================================
// CD_Contribution
//=============================================================================
// Contribution scoring (ROADMAP #23): how much each player did for the team,
// on four axes instead of one number, compared with what the player's perk is
// expected to do so that no perk wins by its nature.
//
// - Clear:    damage to normal zeds, as a share of each zed's health times the
//             zed's worth (the game's own XP value of the zed, a clot = 1), so
//             overkill, splash and burn past the zed's health do not count.
// - Large:    the same for scrakes, fleshpounds, quarter pounds and bosses,
//             plus a point for each stun or knockdown on one of them.
// - Support:  heals given to others (after the cap, so overheal does not
//             count), ZED time extensions (seconds that every living player
//             gets) and ammo, armor or grenades handed out.
// - Survival: damage taken, deaths and grabs; the less, the better.
//
// For each wave attempt, a player's expected share of an axis is the team's
// total times (perk weight x time alive) / the team's sum of the same, so a
// medic is expected to heal more and a sharpshooter to take on more large
// zeds. The index is what they did / what was expected: 1.00 (shown as 100)
// is what the perk is expected to do. Alone, there is no team to compare
// with: the points per minute are compared with a base rate (an estimate),
// and support is left out.
//
// The weights and base rates below are a first estimate; the per-wave numbers
// in the match JSON (contribWaves) are there to tune them.
//=============================================================================

class CD_Contribution extends Object
	abstract;

const AX_CLEAR    = 0;
const AX_LARGE    = 1;
const AX_SUPPORT  = 2;
const AX_SURVIVAL = 3;
const AX_COUNT    = 4;

var float HealHPPerPoint;      // heal given to others, HP per point
var float ZTPointsPerPlayer;   // each ZED time extension, points per living player
var float SupplyPoints;        // each supply handed out
var float LargeStunPoints;     // each stun or knockdown of a large zed
var float DeathBurden;         // damage-taken equivalent of a death
var float GrabBurden;          // damage-taken equivalent of a grab
var float SoloClearRate;       // alone: clear points per minute at index 100
var float SoloLargeRate;       // alone: large points per minute (waves with large zeds)
var float SoloBurdenRate;      // alone: damage taken per minute at index 100
var float IndexCap;            // highest index on one axis
var float SurvivalShare;       // weight of survival in the total

/* What a zed is worth: the game's XP for it at Normal, a clot = 1 */
static function float ZedWorth(KFPawn_Monster Zed)
{
	return FMax(Zed.GetXPValue(0), 1.f) / 8.f;
}

/* Expected share weights of a perk: clear, large, support, and how much damage it is expected to take */
static function PerkWeights(name Perk, out array<float> W)
{
	W.Length = AX_COUNT;
	switch ( Perk )
	{
		case 'KFPerk_Berserker':     W[0] = 1.0; W[1] = 1.0; W[2] = 0.3; W[3] = 2.0; break;
		case 'KFPerk_Commando':      W[0] = 1.3; W[1] = 0.4; W[2] = 1.0; W[3] = 1.0; break;
		case 'KFPerk_Support':       W[0] = 1.0; W[1] = 1.0; W[2] = 1.0; W[3] = 1.0; break;
		case 'KFPerk_FieldMedic':    W[0] = 0.7; W[1] = 0.4; W[2] = 3.0; W[3] = 1.0; break;
		case 'KFPerk_Demolitionist': W[0] = 1.0; W[1] = 1.2; W[2] = 0.5; W[3] = 1.0; break;
		case 'KFPerk_Firebug':       W[0] = 1.5; W[1] = 0.3; W[2] = 0.2; W[3] = 1.0; break;
		case 'KFPerk_Gunslinger':    W[0] = 1.0; W[1] = 1.0; W[2] = 0.5; W[3] = 1.0; break;
		case 'KFPerk_Sharpshooter':  W[0] = 0.6; W[1] = 1.6; W[2] = 0.5; W[3] = 0.8; break;
		case 'KFPerk_SWAT':          W[0] = 1.4; W[1] = 0.4; W[2] = 0.5; W[3] = 1.2; break;
		case 'KFPerk_Survivalist':   W[0] = 1.0; W[1] = 1.0; W[2] = 0.6; W[3] = 1.0; break;
		default:                     W[0] = 1.0; W[1] = 1.0; W[2] = 0.5; W[3] = 1.0;
	}
}

/* Index as shown: 100 = what the perk is expected to do, "-" when there is nothing to compare */
static function string IndexText(float Idx)
{
	if ( Idx < 0.f )
	{
		return "-";
	}
	return string(Round(Idx * 100.f));
}

/* Index as JSON: a number, or null */
static function string IndexJSON(float Idx)
{
	if ( Idx < 0.f )
	{
		return "null";
	}
	return class'CD_SpawnManager'.static.FormatFloatToTwoDecimalPlaces(Idx);
}

static function string AxisKey(int Axis)
{
	switch ( Axis )
	{
		case AX_CLEAR:   return "<local>CD_DetailStats.AxisClear</local>";
		case AX_LARGE:   return "<local>CD_DetailStats.AxisLarge</local>";
		case AX_SUPPORT: return "<local>CD_DetailStats.AxisSupport</local>";
	}
	return "<local>CD_DetailStats.AxisSurvival</local>";
}

defaultproperties
{
	HealHPPerPoint=50.0
	ZTPointsPerPlayer=0.4
	SupplyPoints=1.0
	LargeStunPoints=1.0
	DeathBurden=150.0
	GrabBurden=25.0
	SoloClearRate=40.0
	SoloLargeRate=4.0
	SoloBurdenRate=40.0
	IndexCap=3.0
	SurvivalShare=0.25
}
