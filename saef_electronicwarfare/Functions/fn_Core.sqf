/**
	@namespace SAEF_EW
	@class Core
	@method SAEF_EW_fnc_Core
	@file fn_Core.sqf
	@summary Electronic warfare core: PostInit, Side, Hostile, DefaultClass, CanLaunch, NearestEnemyPlayer, Players, Notify

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Hostile", [east, west]] call SAEF_EW_fnc_Core;```
**/

/*
	fn_Core.sqf

	Description:
		Shared helpers for the electronic warfare addon (drones, jammers, air defence and strikes), and its start-up.
		Nothing runs until a module or a call sets something up: the client checks only look at the registries.

	How to Call:
		["Side", ["EAST"]] call SAEF_EW_fnc_Core;							// "EAST", "WEST", "GUER" -> side
		["Hostile", [_sideA, _sideB]] call SAEF_EW_fnc_Core;				// true if the sides are enemies
		["DefaultClass", [east, "FPV"]] call SAEF_EW_fnc_Core;				// the side's vanilla drone class
		["CanLaunch", [east, "FPV"]] call SAEF_EW_fnc_Core;					// cap and load guard
		["NearestEnemyPlayer", [_posASL, east, 2000]] call SAEF_EW_fnc_Core;
		["Notify", ["Text", _targets]] call SAEF_EW_fnc_Core;				// CBA notification on the targets
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Core";

/*
	-- POSTINIT --
	Every machine (CfgFunctions postInit). Starts the fire watch for counter-missile batteries, the server's
	listeners, and the player's jammer, detector, drone and Zeus actions.
*/
if (toUpper _type == "POSTINIT") exitWith
{
	if (missionNamespace getVariable ["SAEF_EW_Initialised", false]) exitWith {};
	missionNamespace setVariable ["SAEF_EW_Initialised", true];

	["FireWatch"] call SAEF_EW_fnc_AirDefence;

	// Every machine reveals spotted players to its own groups
	["SAEF_EW_DroneSpotted", {
		params ["_position", "_side", "_target"];
		{
			if (local _x && {((leader _x) distance _target) < SAEF_EW_RevealRadius}) then
			{
				_x reveal [vehicle _target, 4];
			};
		} forEach (allGroups select { (side _x) == _side });
	}] call CBA_fnc_addEventHandler;

	if (isServer) then
	{
		["Init"] call SAEF_EW_fnc_Strike;
		["Init"] call SAEF_EW_fnc_Briefing;
	};

	if (hasInterface) then
	{
		[] spawn
		{
			waitUntil { sleep 0.5; !isNull player };

			// One self-action menu for everything players do with drones and fires
			private _action = ["SAEF_EW_Actions", "Drones and fires", "", {}, {true}] call ace_interact_menu_fnc_createAction;
			[player, 1, ["ACE_SelfActions"], _action, true] call ace_interact_menu_fnc_addActionToObject;

			["ClientInit"] call SAEF_EW_fnc_Jammer;
			["Init"] call SAEF_EW_fnc_Detector;
			["Init"] call SAEF_EW_fnc_PlayerDrone;
			["StandOffActions"] call SAEF_EW_fnc_Strike;
			["ClientInit"] call SAEF_EW_fnc_Signature;
			["Init"] call SAEF_EW_fnc_Zeus;
		};
	};

	[_scriptTag, 3, "Electronic warfare initialised"] call RS_fnc_LoggingHelper;
};

/*
	-- SIDE --
	A module's side string ("EAST", "WEST", "GUER") as a side. Unknown strings give east.
*/
if (toUpper _type == "SIDE") exitWith
{
	_params params [["_side", "EAST", [""]]];

	[east, west, resistance] select ((["EAST", "WEST", "GUER"] find (toUpper _side)) max 0)
};

/*
	-- HOSTILE --
	True if the two sides are enemies.
*/
if (toUpper _type == "HOSTILE") exitWith
{
	_params params ["_sideA", "_sideB"];

	if ((_sideA == civilian) || (_sideB == civilian) || (_sideA == sideUnknown) || (_sideB == sideUnknown)) exitWith { false };

	[_sideA, _sideB] call BIS_fnc_sideIsEnemy
};

/*
	-- DEFAULTCLASS --
	The side's vanilla airframe for a drone kind: Darter for small drones, Greyhawk for loitering munitions,
	Pelican for resupply.
*/
if (toUpper _type == "DEFAULTCLASS") exitWith
{
	_params params ["_side", "_kind"];

	private _prefix = ["O", "B", "I"] select (([east, west, resistance] find _side) max 0);

	switch (toUpper _kind) do
	{
		case "LOITER": { format ["%1_UAV_02_dynamicLoadout_F", _prefix] };
		case "RESUPPLY": { format ["%1_UAV_06_F", _prefix] };
		default { format ["%1_UAV_01_F", _prefix] };
	}
};

/*
	-- CANLAUNCH --
	True if the side has room under its cap for another drone of this kind, and this machine is not overloaded.
*/
if (toUpper _type == "CANLAUNCH") exitWith
{
	_params params ["_side", "_kind"];

	if (diag_fps < SAEF_EW_LoadGuardFps) exitWith
	{
		[_scriptTag, 3, format ["Load guard: %1 FPS, holding drone launches", round diag_fps]] call RS_fnc_LoggingHelper;
		false
	};

	private _cap = switch (toUpper _kind) do
	{
		case "SPOTTER": { SAEF_EW_MaxSpotter };
		case "GRENADE": { SAEF_EW_MaxGrenade };
		case "LOITER": { SAEF_EW_MaxLoiter };
		default { SAEF_EW_MaxFpv };
	};

	private _active = { (_x getVariable ["SAEF_EW_Drone", []]) params [["_droneKind", ""], ["_droneSide", sideUnknown]]; alive _x && {_droneKind == _kind} && {_droneSide == _side} } count allUnitsUAV;

	_active < (round (_cap * SAEF_EW_Difficulty))
};

/*
	-- PLAYERS --
	Living players, without headless clients.
*/
if (toUpper _type == "PLAYERS") exitWith
{
	(allPlayers - (entities "HeadlessClient_F")) select { alive _x }
};

/*
	-- NEARESTENEMYPLAYER --
	The nearest living player hostile to the side within the range, or objNull.
*/
if (toUpper _type == "NEARESTENEMYPLAYER") exitWith
{
	_params params ["_position", "_side", "_range"];

	private _players = (["Players"] call SAEF_EW_fnc_Core) select {
		((_x distance2D _position) < _range) && {["Hostile", [_side, side group _x]] call SAEF_EW_fnc_Core}
	};

	if (_players isEqualTo []) exitWith { objNull };

	private _sorted = [_players, [], { _x distance2D _position }, "ASCEND"] call BIS_fnc_sortBy;
	_sorted select 0
};

/*
	-- NOTIFY --
	A CBA notification for the targets (a remoteExec target: object, side, group, array, or 0 for everyone).
*/
if (toUpper _type == "NOTIFY") exitWith
{
	_params params [["_text", "", [""]], ["_targets", 0]];

	[_text] remoteExecCall ["CBA_fnc_notify", _targets];
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
