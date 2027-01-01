/*
	fn_InitServer.sqf

	Description:
		Standard server initialisation for SAEF framework missions.
		Runs the mission setup, then the standard services. A mission can switch any service off in its
		description.ext (see SAEF_FMW_fnc_Enabled), e.g. SAEF_FMW_Server_Weather = 0;

	How to Call:
		First line of the mission's initServer.sqf:
			[] call SAEF_FMW_fnc_InitServer;
*/

// Respawn markers with a game logic named <marker>_logic move to it; the mission setup can still move them afterwards
if (["Server_RespawnLogic"] call SAEF_FMW_fnc_Enabled) then
{
	["MoveMarkers"] call RS_fnc_RespawnLogic;
};

private _scriptHandle = [] execVM "initMissionSetup.sqf";
waitUntil {
	sleep 0.1;
	((scriptDone _scriptHandle) || (isNull _scriptHandle))
};

// Run the dead body cleanup
if (["Server_BodyCleanup"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn RS_BC_fnc_DeadBodyCleanUpPersitent;
};

// Setup the ace support actions on the server
if (["Server_SupportActions"] call SAEF_FMW_fnc_Enabled) then
{
	[] call SAEF_ASA_fnc_InitServer;
};

// Airborne insertion: beacon paradrops and cargo drops, helicopter insertions
if (["Server_Insertion"] call SAEF_FMW_fnc_Enabled) then
{
	[] call SAEF_ABN_fnc_Init;
};

// Rain Textures
if (["Server_RainTextures"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn SAEF_ENV_fnc_DisableRainTextures;
};

// Weather
if (["Server_Weather"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn SAEF_ENV_fnc_WeatherHandler;
};

// The Rift (optional)
if (["Rift", 0] call SAEF_FMW_fnc_Enabled) then
{
	["Init"] call SAEF_RIFT_fnc_Rift;
};

// WW2 ambient voices (optional)
if (["Server_AmbientVoices", 0] call SAEF_FMW_fnc_Enabled) then
{
	[
		getMissionConfigValue ["SAEF_FMW_AmbientVoices_Faction", ""],
		getMissionConfigValue ["SAEF_FMW_AmbientVoices_Interval", 120]
	] spawn SAEF_AB_fnc_Voices;
};

// Setup the mission's tasks (older missions create tasks elsewhere and have no Tasks.sqf)
if ((["Server_Tasks"] call SAEF_FMW_fnc_Enabled) && {fileExists "Scripts\Mission\Tasks.sqf"}) then
{
	[] execVM "Scripts\Mission\Tasks.sqf";
};

// Automated tests (only present in builds made by 'saef test')
if (fileExists "FMW\Tests\TestList.sqf") then
{
	[] spawn SAEF_FMW_fnc_RunTests;
};
