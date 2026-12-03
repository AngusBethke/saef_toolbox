/*
	fn_InitPlayerLocal.sqf

	Description:
		Standard player initialisation for SAEF framework missions. Steps can be switched off per mission (SAEF_FMW_fnc_Enabled).
		Returns false when the caller should stop (headless client or virtual spectator),
		true once the player has been set up and mission-specific code can run.

	How to Call:
		First line of the mission's initPlayerLocal.sqf:
			if !([] call SAEF_FMW_fnc_InitPlayerLocal) exitWith {};
*/

// Headless Client
if !(hasInterface) exitWith
{
	["initPlayerLocal", 3, "Headless Client Exiting ..."] call RS_fnc_LoggingHelper;
	[] execVM "initHeadlessClient.sqf";
	false
};

// Wait until mission setup is complete (off for older missions whose initMissionSetup.sqf never sets
// initMissionSetup_Complete; otherwise every client would run the setup again after the timeout)
if (["Player_SetupWait"] call SAEF_FMW_fnc_Enabled) then
{
	private _control = 0;
	waitUntil {
		sleep 0.1;
		_control = _control + 1;
		((_control >= 100) || (missionNamespace getVariable ["initMissionSetup_Complete", false]))
	};

	if (!(missionNamespace getVariable ["initMissionSetup_Complete", false])) then
	{
		["initPlayerLocal", 1, "InitMissionSetup did not complete for player within alotted timeout, executing locally..."] call RS_fnc_LoggingHelper;

		private _scriptHandle = [] execVM "initMissionSetup.sqf";
		waitUntil {
			sleep 0.1;
			((scriptDone _scriptHandle) || (isNull _scriptHandle))
		};
	};
};

// Wait until player is not null
waitUntil {
	sleep 1;
	(!(isNull player) && (time > 0))
};

// Virtual Spectator
if ((typeOf player) == "VirtualSpectator_F") exitWith
{
	["initPlayerLocal", 3, "Virtual Spectator Exiting ..."] call RS_fnc_LoggingHelper;
	false
};

// Singleplayer Debug
if (isServer && hasInterface) then
{
	{
		_x params ["_unit"];
		if (_unit != player) then
		{
			private _scriptHandle = ["Spawn", ["Loadouts\Core.sqf", [_unit]]] call RS_fnc_MissionScript;
			waitUntil {
				sleep 0.1;
				((scriptDone _scriptHandle) || (isNull _scriptHandle))
			};
		};
	} forEach units (group player);
};

// Execute the loadout
if (["Player_Loadout"] call SAEF_FMW_fnc_Enabled) then
{
	["Spawn", ["Loadouts\Core.sqf", [player]]] call RS_fnc_MissionScript;
};

// Toolbox
if (["Player_Toolbox"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn SAEF_FMW_fnc_AdminActions;
};

// Setup the ace support actions for the player
if (["Player_SupportActions"] call SAEF_FMW_fnc_Enabled) then
{
	[] call SAEF_ASA_fnc_InitPlayer;
};

// The Rift (optional)
if (["Rift", 0] call SAEF_FMW_fnc_Enabled) then
{
	["Init"] call SAEF_RIFT_fnc_Rift;
};

// HUD toggle (optional)
if (["Player_HudToggle", 0] call SAEF_FMW_fnc_Enabled) then
{
	[] call RS_PLYR_fnc_TogglePlayerHud;
};

// Rain Textures
if (["Player_RainTextures"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn SAEF_ENV_fnc_DisableRainTextures;
};

// Briefing (only missions that have one)
if ((["Player_Briefing"] call SAEF_FMW_fnc_Enabled) && {fileExists "Scripts\Mission\Briefing.sqf"}) then
{
	[] execVM "Scripts\Mission\Briefing.sqf";
};

// Respawn System (only missions with a redeploy object)
if ((["Player_RespawnPoints"] call SAEF_FMW_fnc_Enabled) && {!isNil "redeploy_action_object_1"}) then
{
	["AceAction", ["redeploy_action_object_1", "redeploy_point"]] spawn RS_fnc_RespawnPoints;
};

// Add player group to Zeus
if (["Player_ZeusGroup"] call SAEF_FMW_fnc_Enabled) then
{
	[(group player)] remoteExec ["RS_DS_fnc_AddGroupToZeus", 2, false];
};

true