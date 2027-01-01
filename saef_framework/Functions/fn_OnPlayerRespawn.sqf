/*
	fn_OnPlayerRespawn.sqf

	Description:
		Standard respawn handling for SAEF framework missions.
		Steps can be switched off per mission (SAEF_FMW_fnc_Enabled).

	How to Call:
		First line of the mission's onPlayerRespawn.sqf:
			[] call SAEF_FMW_fnc_OnPlayerRespawn;
*/

// Execute the loadout
if (["Respawn_Loadout"] call SAEF_FMW_fnc_Enabled) then
{
	["Spawn", ["Loadouts\Core.sqf", [player]]] call RS_fnc_MissionScript;
};

// Respawn exactly on the marker's game logic, if it has one
if (["Respawn_Logic"] call SAEF_FMW_fnc_Enabled) then
{
	["PlaceUnit", [player]] call RS_fnc_RespawnLogic;
};

// Respawn
if (["Respawn_Respawn"] call SAEF_FMW_fnc_Enabled) then
{
	[player] spawn RS_fnc_RespawnCustomLocations;
};
