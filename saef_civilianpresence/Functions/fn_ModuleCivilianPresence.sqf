/**
	@namespace SAEF_CIVP
	@class CivilianPresence
	@method SAEF_CIVP_fnc_ModuleCivilianPresence
	@file fn_ModuleCivilianPresence.sqf
	@summary Handles the Civilian Presence module: reads its attributes and starts the civilian manager

	@param ?object _logic
	@param ?array _units
	@param ?bool _activated
**/

/*
	fn_ModuleCivilianPresence.sqf

	Description:
		Handles the Civilian Presence (master) module: reads its attributes into the settings and starts
		the manager on the server. Only the first master module counts.
*/

if (!isServer) exitWith {};

if (is3DEN) exitWith {};

params
[
	["_logic", objNull, [objNull]],
	["_units", [], [[]]],
	["_activated", true, [true]]
];

private _scriptTag = "SAEF CIVP Module";

if (!_activated) exitWith {};

if ((count (["GetSettings"] call SAEF_CIVP_fnc_Manager)) > 0) exitWith
{
	[_scriptTag, 2, "More than one Civilian Presence module is placed; only the first counts"] call RS_fnc_LoggingHelper;
	deleteVehicle _logic;
};

private _settings = createHashMapFromArray
[
	["integrateInsurgency", _logic getVariable ["IntegrateInsurgency", false]],
	["minimumThreat", _logic getVariable ["MinimumThreatLevel", 0]],
	["curfewStart", _logic getVariable ["CurfewStart", 21]],
	["curfewEnd", _logic getVariable ["CurfewEnd", 6]],
	["workStart", _logic getVariable ["WorkStart", 8]],
	["workEnd", _logic getVariable ["WorkEnd", 17]],
	["population", _logic getVariable ["Population", ""]],
	["spawnRange", _logic getVariable ["SpawnRange", 600]],
	["maxAgents", _logic getVariable ["MaxAgents", 48]],
	["locality", _logic getVariable ["ExecutionLocality", "<any>"]],
	["addToZeus", _logic getVariable ["AddToZeus", true]],
	["debug", _logic getVariable ["Debug", false]]
];

deleteVehicle _logic;

["SetSettings", [_settings]] call SAEF_CIVP_fnc_Manager;
["Init"] spawn SAEF_CIVP_fnc_Manager;

true
