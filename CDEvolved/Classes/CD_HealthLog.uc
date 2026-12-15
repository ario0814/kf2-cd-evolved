//=============================================================================
// CD_HealthLog (ROADMAP #24)
//=============================================================================
// Writes a health line to the log at a fixed interval (zeds, actors,
// dropped weapons, projectiles, players, frame time) and keeps the last
// events of the match in a ring buffer.  The buffer is written to the log
// at the end of every match and on !cdhealth, so the state just before a
// crash or a hitch can be traced from Launch.log.
//
// It also caps the number of dropped weapons on the ground: when there are
// more than MaxDroppedPickups, the oldest are removed (weapons a player
// dropped on purpose are kept as long as possible, see TrimPickups).
//
// KFCDEvolved.ini, [CDEvolved.CD_HealthLog]:
//   HealthLogInterval  seconds between health lines; 0 = 60, -1 = off
//   EventBufferSize    events kept for the dump; 0 = 64
//   MaxDroppedPickups  dropped weapons allowed on the ground; 0 = 120, -1 = no cap
//=============================================================================

class CD_HealthLog extends Info
	config( CDEvolved );

var config int HealthLogInterval;
var config int EventBufferSize;
var config int MaxDroppedPickups;

var CD_Survival CD;

var array<string> Events;
var int EventNext;
var int EventTotal;

var float FrameSum;
var int FrameCount;
var float FrameMax;

var string LastLine;
var int PickupsRemoved;

function PostBeginPlay()
{
	Super.PostBeginPlay();

	CD = CD_Survival(Owner);
	if ( GetInterval() > 0 )
	{
		SetTimer( GetInterval(), true, nameof(Report) );
	}
	Note( "Health log started on " $ WorldInfo.GetMapName(true) );
}

function float GetInterval()
{
	if ( HealthLogInterval < 0 )
	{
		return 0.f;
	}
	return (HealthLogInterval == 0) ? 60.f : float(Max(HealthLogInterval, 5));
}

function int GetBufferSize()
{
	return (EventBufferSize <= 0) ? 64 : Clamp(EventBufferSize, 8, 512);
}

function int GetPickupCap()
{
	if ( MaxDroppedPickups < 0 )
	{
		return 0;
	}
	return (MaxDroppedPickups == 0) ? 120 : Max(MaxDroppedPickups, 20);
}

event Tick( float DeltaTime )
{
	// real seconds per frame (TimeDilation slows game time during ZED time)
	DeltaTime /= FMax( WorldInfo.TimeDilation, 0.01f );
	FrameSum += DeltaTime;
	FrameCount++;
	FrameMax = FMax( FrameMax, DeltaTime );
}

/** Adds one line to the ring buffer.  Cheap: no logging until the dump. */
function Note( string Event )
{
	local int Size, Sec;

	Size = GetBufferSize();
	if ( Events.Length != Size )
	{
		Events.Length = Size;
		EventNext = EventNext % Size;
	}
	Sec = int( WorldInfo.RealTimeSeconds );
	Events[EventNext] = "[" $ (Sec / 60) $ ":" $ Right("0" $ (Sec % 60), 2) $ "] " $ Event;
	EventNext = (EventNext + 1) % Size;
	EventTotal++;
}

function Report()
{
	LastLine = BuildLine();
	`log( LastLine, true, 'CDHealth' );
	TrimPickups();
}

function string BuildLine()
{
	local KFPawn_Monster Zed;
	local KFDroppedPickup Pickup;
	local Projectile Proj;
	local Actor A;
	local int Zeds, Pickups, Projs, Actors, Players;
	local Controller C;
	local float AvgMs, MaxMs;
	local string Wave;

	foreach WorldInfo.AllPawns( class'KFPawn_Monster', Zed )
	{
		if ( Zed.IsAliveAndWell() )
		{
			Zeds++;
		}
	}
	foreach DynamicActors( class'KFDroppedPickup', Pickup )
	{
		Pickups++;
	}
	foreach DynamicActors( class'Projectile', Proj )
	{
		Projs++;
	}
	foreach DynamicActors( class'Actor', A )
	{
		Actors++;
	}
	foreach WorldInfo.AllControllers( class'Controller', C )
	{
		if ( C.bIsPlayer && PlayerController(C) != None && C.PlayerReplicationInfo != None
			&& !C.PlayerReplicationInfo.bOnlySpectator )
		{
			Players++;
		}
	}

	if ( FrameCount > 0 )
	{
		AvgMs = FrameSum / FrameCount * 1000.f;
		MaxMs = FrameMax * 1000.f;
	}
	FrameSum = 0.f;
	FrameCount = 0;
	FrameMax = 0.f;

	Wave = "-";
	if ( CD != None && CD.MyKFGRI != None )
	{
		Wave = CD.MyKFGRI.WaveNum $ "/" $ CD.MyKFGRI.WaveMax
			$ (CD.MyKFGRI.bTraderIsOpen ? " trader" : (CD.IsWaveActive() ? " wave" : ""));
	}

	return "wave=" $ Wave
		$ " players=" $ Players
		$ " zeds=" $ Zeds
		$ " pickups=" $ Pickups
		$ " projectiles=" $ Projs
		$ " actors=" $ Actors
		$ " frameAvgMs=" $ Round(AvgMs * 10) / 10.f
		$ " frameMaxMs=" $ Round(MaxMs)
		$ " pickupsRemoved=" $ PickupsRemoved;
}

/**
 * Removes the oldest dropped weapons when there are more than the cap.
 * Weapons that dropped from a dead player go first (they pile up when
 * everyone dies with a full loadout), then the oldest of the rest.
 */
function TrimPickups()
{
	local KFDroppedPickup Pickup;
	local array<KFDroppedPickup> List;
	local int Cap, i, Oldest, Pass;

	Cap = GetPickupCap();
	if ( Cap <= 0 )
	{
		return;
	}
	foreach DynamicActors( class'KFDroppedPickup', Pickup )
	{
		if ( !Pickup.bDeleteMe )
		{
			List.AddItem( Pickup );
		}
	}

	for ( Pass = 0; List.Length > Cap && Pass < 512; Pass++ )
	{
		Oldest = 0;
		for ( i = 1; i < List.Length; i++ )
		{
			if ( IsLessWorth( List[i], List[Oldest] ) )
			{
				Oldest = i;
			}
		}
		List[Oldest].Destroy();
		List.Remove( Oldest, 1 );
		PickupsRemoved++;
	}
	if ( Pass > 0 )
	{
		Note( "Removed " $ Pass $ " old dropped weapons (cap " $ Cap $ ")" );
	}
}

/** true when A should be removed before B. */
function bool IsLessWorth( KFDroppedPickup A, KFDroppedPickup B )
{
	local bool bDeadA, bDeadB;

	bDeadA = (A.Instigator == None || A.Instigator.Health <= 0);
	bDeadB = (B.Instigator == None || B.Instigator.Health <= 0);
	if ( bDeadA != bDeadB )
	{
		return bDeadA;
	}
	return A.CreationTime < B.CreationTime;
}

/** Writes the buffered events (oldest first) and a fresh health line. */
function Dump( string Why )
{
	local int i, Size, Index;

	Size = Events.Length;
	`log( "---- event dump (" $ Why $ "), " $ Min(EventTotal, Size) $ " of " $ EventTotal $ " events ----", true, 'CDHealth' );
	for ( i = 0; i < Size; i++ )
	{
		Index = (EventNext + i) % Size;
		if ( Events[Index] != "" )
		{
			`log( Events[Index], true, 'CDHealth' );
		}
	}
	Report();
	`log( "---- end of event dump ----", true, 'CDHealth' );
}

/** Chat / GUI summary for !cdhealth. */
function string GetSummary()
{
	Dump( "requested" );
	return "<local>CD_HealthLog.SummaryString</local>" $ "\n" $ LastLine;
}

defaultproperties
{
	bAlwaysTick=true
}
