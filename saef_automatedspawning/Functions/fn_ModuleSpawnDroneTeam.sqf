/**
	@namespace SAEF_AS
	@class AutomatedSpawning
	@method SAEF_AS_fnc_ModuleSpawnDroneTeam
	@file fn_ModuleSpawnDroneTeam.sqf
	@summary Handles module functionality for the Drone Operator Team: spawns a team from the tag's units that launches drones

	@param object _logic
	@param array _units
	@param bool _activated
	@param bool _fromQueue
**/

/*
	fn_ModuleSpawnDroneTeam.sqf

	Description:
		Spawns a small team from the tag's configured units (as the Hunter Killer module does) when a player comes
		within the activation distance. The team becomes a drone operator team (SAEF_EW_fnc_Launcher, Team): it
		launches drones of the chosen kind at nearby players, moves after each launch, and stops when it is killed.
		While one of its drones is up, the drone detector picks the team up.
*/

if (!isServer) exitWith {};
if (is3DEN) exitWith {};

params
[
	["_logic", objNull, [objNull]],
	["_units", [], [[]]],
	["_activated", true, [true]],
	["_fromQueue", false, [false]]
];

private _scriptTag = "SAEF_AS_fnc_ModuleSpawnDroneTeam";

if (!_activated) exitWith {};

// Processed through the module queue, like the other spawn modules, so the mission's configuration is in place
if (!_fromQueue) exitWith
{
	["Enqueue", [
		"SAEF_AS_ModuleQueue",
		[_logic, _units, _activated, true],
		"SAEF_AS_fnc_ModuleSpawnDroneTeam"
	]] call RS_MQ_fnc_Message;
};

if (isNil "SAEF_EW_fnc_Launcher") exitWith
{
	[_scriptTag, 1, "saef_electronicwarfare is not loaded, the drone team will not be spawned!"] call RS_fnc_LoggingHelper;
};

private _tag = _logic getVariable ["Tag", ""];
private _tagIndex = (missionNamespace getVariable ["SAEF_AreaMarkerTags", []]) findIf { toUpper (_x select 0) == toUpper _tag };

if (_tagIndex < 0) exitWith
{
	[
		_scriptTag,
		1,
		format ["Tag [%1] not found in variable [SAEF_AreaMarkerTags], the drone team will not be spawned!", _tag]
	] call RS_fnc_LoggingHelper;
};

((missionNamespace getVariable ["SAEF_AreaMarkerTags", []]) select _tagIndex) params ["", "", ["_config", ""]];
(missionNamespace getVariable [_config, []]) params ["", "", ["_unitVar", ""], ["_sideVar", ""]];

if (_unitVar == "" || {_sideVar == ""}) exitWith
{
	[
		_scriptTag,
		1,
		format ["Spawn units or side not defined for [%1], the drone team will not be spawned!", _config]
	] call RS_fnc_LoggingHelper;
};

private _kind = _logic getVariable ["Kind", "FPV"];
// At least two: the spawner treats a single unit as a vehicle
private _count = (_logic getVariable ["Count", 3]) max 2;
private _activation = _logic getVariable ["Activation", 2000];
private _interval = _logic getVariable ["Interval", 120];
private _stock = _logic getVariable ["Stock", -1];
private _relocate = _logic getVariable ["Relocate", 300];
private _fibre = _logic getVariable ["Fibre", false];

// The spawner needs a marker to spawn on
private _teamNumber = (missionNamespace getVariable ["SAEF_AS_DroneTeamCount", 0]) + 1;
missionNamespace setVariable ["SAEF_AS_DroneTeamCount", _teamNumber];

private _marker = createMarker [format ["SAEF_AS_DroneTeam_%1", _teamNumber], getPosATL _logic];
_marker setMarkerShape "ELLIPSE";
_marker setMarkerSize [50, 50];
_marker setMarkerAlpha 0;

// Runs for each unit where the group spawns; the Team method acts once per group. The settings are baked into the
// code because the spawner passes it through the message queue.
private _groupCode = compile format [
	"[""Team"", [group _x, %1, %2, %3, %4, %5]] call SAEF_EW_fnc_Launcher;",
	str _kind, _interval, _stock, _relocate, _fibre
];

["Enqueue", ["SAEF_SpawnerQueue", [
	_marker,		// Marker
	"NON",			// No patrol or garrison orders: the team holds and moves itself
	_unitVar,
	_sideVar,
	_count,
	_marker,		// Secondary marker
	50,				// Area
	_activation,	// Range
	_groupCode,
	true,			// Spawn when players come within range
	"",				// No despawn
	{true},
	[],
	{true},
	false			// Fixed team size, not the AI Director's
], "SAEF_AS_fnc_Spawner"]] call RS_MQ_fnc_Message;

[
	_scriptTag,
	3,
	format ["[%1] Drone operator team (%2, %3 units) queued at %4", _tag, _kind, _count, mapGridPosition _logic]
] call RS_fnc_LoggingHelper;
