//=============================================================================
// CD_CycleGenerator (ROADMAP #39, Dynamic Cycle Generator)
//=============================================================================
// Builds the squads of one wave from templates, aimed at a wave score
// (CD_CycleScorer.ScoreWave at the tier list baseline).  For each wave it
// makes CANDIDATES random waves, scores them and keeps the one closest to
// the target.  The random numbers come from a seeded generator, so the same
// seed, wave, target and VERSION always give the same squads.
//
// Constraints: at most two large-zed squads in a row, at most two large
// zeds in a squad, and wave 1 has no Fleshpounds or Quarter Pounds and at
// most one Scrake squad (the starting weapons and dosh must cope).  When no
// candidate can be read, FALLBACK is used.
//
// Change VERSION when the templates or the rules change: a stored seed then
// says which generator made the match (the match JSON keeps both).
//=============================================================================

class CD_CycleGenerator extends Object
	DependsOn( CD_CycleScorer );

const VERSION = 1;
const CANDIDATES = 24;
const FALLBACK = "4CY,3SL,2AL_2GF,2CR,1BL_1SI,2ST,3CY_1AL,1HU_2CY";

var CD_CycleScorer Scorer;
var int Rng;

var const array<string> TrashSquads, AlbinoSquads, MediumSquads, ScrakeSquads, FleshpoundSquads, QuarterPoundSquads;

function Init()
{
	if ( Scorer == None )
	{
		Scorer = new class'CD_CycleScorer';
	}
}

/* The wave score a generated wave aims at: from Lo on the first wave to Hi on the last */
static function float BaseTarget( string Preset, int WaveIdx, int WaveCount )
{
	local float Lo, Hi, A;

	switch ( Preset )
	{
		case "easy":    Lo = 10.f; Hi = 35.f; break;
		case "hard":    Lo = 30.f; Hi = 62.f; break;
		case "extreme": Lo = 42.f; Hi = 78.f; break;
		default:        Lo = 20.f; Hi = 50.f; break;   // normal, custom
	}
	A = WaveCount > 1 ? float( Clamp( WaveIdx, 0, WaveCount - 1 ) ) / float( WaveCount - 1 ) : 0.f;
	return Lo + ( Hi - Lo ) * A;
}

/*
 * One wave aimed at Target.  GL is the game length (0 Short, 1 Medium,
 * 2 Long).  OutScore gets the chosen wave's score.
 */
function string GenerateWave( int Seed, int WaveIdx, int WaveCount, int GL, float Target, out float OutScore )
{
	local CD_CycleScorer.ScoreCondition Cond;
	local int c;
	local string Def, Best, Err;
	local float S, BestErr;

	Init();
	Cond = Scorer.GetBaseline();
	Cond.GameLength = GL;
	BestErr = 1000000.f;
	for ( c = 0; c < CANDIDATES; c++ )
	{
		SetSeed( Seed, WaveIdx, c, Round( Target * 10.f ) );
		Def = BuildCandidate( WaveIdx, Target );
		if ( !Scorer.ScoreWave( Def, WaveIdx, Cond, S, Err ) )
		{
			continue;
		}
		if ( Abs( S - Target ) < BestErr )
		{
			BestErr = Abs( S - Target );
			Best = Def;
			OutScore = S;
		}
	}
	if ( Best == "" )
	{
		Best = FALLBACK;
		Scorer.ScoreWave( Best, WaveIdx, Cond, OutScore, Err );
	}
	return Best;
}

/* ------------------------------------------------------------ candidates */

function string BuildCandidate( int WaveIdx, float Target )
{
	local int N, s, RunLarge, NScrake;
	local float PLarge, PMedium, PFP, PQP, PAlbino, PRaged, R, K;
	local array<string> Squads;
	local string Out;

	N = 8 + NextInt( 5 );
	PLarge = FClamp( 0.01f + Target * 0.0045f + ( NextFloat() - 0.5f ) * 0.12f, 0.f, 0.5f );
	PMedium = FClamp( 0.12f + Target * 0.0015f + ( NextFloat() - 0.5f ) * 0.08f, 0.05f, 0.35f );
	PFP = FClamp( ( Target - 25.f ) / 90.f, 0.05f, 0.55f );
	PQP = 0.15f;
	PAlbino = FClamp( Target / 200.f, 0.f, 0.45f );
	PRaged = Target > 70.f ? FClamp( ( Target - 70.f ) / 100.f, 0.f, 0.3f ) : 0.f;
	if ( WaveIdx == 0 )
	{
		PLarge = Target < 45.f ? 0.f : FMin( PLarge, 0.12f );
		PFP = 0.f;
		PQP = 0.f;
	}

	for ( s = 0; s < N; s++ )
	{
		R = NextFloat();
		if ( R < PLarge && RunLarge < 2 && !( WaveIdx == 0 && NScrake >= 1 ) )
		{
			RunLarge++;
			K = NextFloat();
			if ( K < PFP )
			{
				Squads.AddItem( NextFloat() < PRaged ? "1FP!" : Pick( FleshpoundSquads ) );
			}
			else if ( K < PFP + PQP )
			{
				Squads.AddItem( Pick( QuarterPoundSquads ) );
			}
			else
			{
				Squads.AddItem( Pick( ScrakeSquads ) );
				NScrake++;
			}
			continue;
		}
		RunLarge = 0;
		if ( R < PLarge + PMedium )
		{
			Squads.AddItem( Pick( MediumSquads ) );
		}
		else
		{
			Squads.AddItem( NextFloat() < PAlbino ? Pick( AlbinoSquads ) : Pick( TrashSquads ) );
		}
	}
	JoinArray( Squads, Out, "," );
	return Out;
}

function string Pick( const out array<string> List )
{
	return List[ NextInt( List.Length ) ];
}

/* --------------------------------------------------------------- random */

/* One stream per seed, wave, candidate and target */
function SetSeed( int Seed, int WaveIdx, int Candidate, int TargetTenths )
{
	Rng = Seed;
	Rng = Rng * 31 + WaveIdx * 7919 + 17;
	Rng = Rng * 31 + Candidate * 104729 + 3;
	Rng = Rng * 31 + TargetTenths;
	NextInt( 2 );
	NextInt( 2 );
}

/* 0 .. Max-1 (linear congruential, wraps at 32 bits) */
function int NextInt( int Max )
{
	Rng = Rng * 1103515245 + 12345;
	if ( Max <= 1 )
	{
		return 0;
	}
	return ( ( Rng >>> 8 ) & 0x7fffff ) % Max;
}

function float NextFloat()
{
	return float( NextInt( 100000 ) ) / 100000.f;
}

defaultproperties
{
	TrashSquads(0)="4CY"
	TrashSquads(1)="3CY_1AL"
	TrashSquads(2)="2AL_2SL"
	TrashSquads(3)="3SL"
	TrashSquads(4)="2GF_2CY"
	TrashSquads(5)="3CR"
	TrashSquads(6)="2ST_2CY"
	TrashSquads(7)="2CY_2SL"
	TrashSquads(8)="1AL_2GF"
	TrashSquads(9)="2CR_2ST"

	AlbinoSquads(0)="1AL_1AL*_1SL"
	AlbinoSquads(1)="2GF_1GF*"
	AlbinoSquads(2)="2CR_1CR*"
	AlbinoSquads(3)="2AL*_2CY"
	AlbinoSquads(4)="1GF*_1AL*_2SL"

	MediumSquads(0)="1BL"
	MediumSquads(1)="1SI"
	MediumSquads(2)="1HU"
	MediumSquads(3)="1BL_1SI"
	MediumSquads(4)="1HU_2CY"
	MediumSquads(5)="1SI_2ST"
	MediumSquads(6)="2HU"
	MediumSquads(7)="1BL_2CR"

	ScrakeSquads(0)="1SC"
	ScrakeSquads(1)="1SC_2CY"
	ScrakeSquads(2)="1SC_1SI"

	FleshpoundSquads(0)="1FP"
	FleshpoundSquads(1)="1FP_2SL"
	FleshpoundSquads(2)="1FP_1AL"

	QuarterPoundSquads(0)="1QP"
	QuarterPoundSquads(1)="2QP"
	QuarterPoundSquads(2)="1QP_1AL"
}
