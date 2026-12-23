//=============================================================================
// The "selftest" template (#61): changes nothing in the game. It counts the
// calls of each entry point and writes them to the log, so an admin can check
// that a Labs or Training server picks the template, starts the module, calls
// it and cleans up (!cdtemplate shows the counts).
//=============================================================================
class CD_Module_SelfTest extends CD_Module;

var int Waves, Cleared, Traders, Joins, Leaves, Restores;

function ModuleStarted()
{
	LogInternal( "Module selftest started (ruleset " $ Ruleset $ ")", 'CD' );
}

function WaveStarted( int Wave )
{
	Waves++;
	LogInternal( "Module selftest: wave " $ Wave $ " started", 'CD' );
}

function WaveEnded( int Wave, bool bCleared )
{
	if ( bCleared )
	{
		Cleared++;
	}
	LogInternal( "Module selftest: wave " $ Wave $ ( bCleared ? " cleared" : " lost" ), 'CD' );
}

function TraderOpened()
{
	Traders++;
}

function PlayerJoined( PlayerController PC )
{
	Joins++;
}

function PlayerLeft( Controller C )
{
	Leaves++;
}

function MatchEnded( bool bVictory )
{
	LogInternal( "Module selftest: match " $ ( bVictory ? "won" : "lost" ) $ ", " $ StatusText(), 'CD' );
}

function RestoreWave()
{
	Restores++;
}

function string StatusText()
{
	return "waves " $ Waves $ ", cleared " $ Cleared $ ", traders " $ Traders $ ", joins " $ Joins $ ", leaves " $ Leaves $ ", restores " $ Restores;
}
