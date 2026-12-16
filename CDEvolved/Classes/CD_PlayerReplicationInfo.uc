class CD_PlayerReplicationInfo extends KFPlayerReplicationInfo;

var int DmgD;
var int AuthorityLevel;
var bool bIsReadyForNextWave;
var bool bAFK;          // !cdafk: away, does not hold up the ready check
var bool bAFKMoved;     // moved to the spectators because of bAFK (server only)
var float PlayTimeSeconds;

replication
{
	if(bNetDirty)
		DmgD, AuthorityLevel, bIsReadyForNextWave, bAFK;
}

defaultproperties
{	
	bIsReadyForNextWave=false
	AuthorityLevel=0
}
