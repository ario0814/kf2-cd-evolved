//=============================================================================
// CD_SystemSettings: KF2's own "WebAdmin Settings" for the WebAdmin v2
//=============================================================================
// KF2's class reads the values only once, while it draws its own page. This one
// reads them when v2 asks (Begin); saving is KF2's own code (saveSettings).
//=============================================================================
class CD_SystemSettings extends WebAdminSystemSettings;

function Begin(WebAdmin App)
{
	// the names of the settings are KF2's localized texts, which only its own class has
	PropertyMappings = class'WebAdminSystemSettings'.default.PropertyMappings;
	SettingsGroups = class'WebAdminSystemSettings'.default.SettingsGroups;
	init(App);
	delayedInit();
	loadSettings();
}

defaultproperties
{
}
