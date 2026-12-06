/**
	@namespace SAEF_ABN
	@class Helicopter
	@method SAEF_ABN_fnc_Helicopter
	@file fn_Helicopter.sqf
	@summary Helicopter methods: Insertion, AddAction, WaitForStart, Waypoints, HandleLanding, HandleFastRope, WaitForApproach, PlayerFastRope, HandleRecursion, NoPlayersInVehicle

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Insertion", [heli_1, "saef_deploy_beacon_1", "Objective", true, true, 30, "FASTROPE"]] call SAEF_ABN_fnc_Helicopter;```
**/

/*
	fn_Helicopter.sqf

	Description:
		Helicopter insertion to a deployment beacon. An Eden-placed helicopter waits for players; anyone aboard
		starts the run with the "Start the Insertion" self-action. It flies to the beacon, lands or holds a hover
		for fast-roping, flies back to where it started and, when repeating, waits for the next run. Missions list
		their helicopters in SAEF_ABN_Helicopters (see fn_Init.sqf). Server side, except AddAction and
		PlayerFastRope.

	How to Call:
		[
			_type,		// The method: Insertion, AddAction, WaitForStart, Waypoints, HandleLanding, HandleFastRope,
						// PlayerFastRope, HandleRecursion, NoPlayersInVehicle
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Helicopter;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Helicopter";

/*
	-- INSERTION --
	Sets a helicopter up for an insertion to the beacon and waits for a player to start it.
*/
if (toUpper _type == "INSERTION") exitWith
{
	_params params
	[
		["_vehicle", objNull, [objNull]],
		["_waypointObjectString", "", [""]],
		["_deploymentLocationName", "", [""]],
		["_repeatInsertion", false, [false]],
		["_allowDamage", true, [true]],
		["_flightHeight", 30, [0]],
		["_mode", "AUTO", [""]]		// "AUTO": fast-rope when the helicopter can take FRIES, else land; "LAND"; "FASTROPE"
	];

	private _canDeployFastRope = false;

	if (_vehicle isKindOf "Helicopter") then
	{
		[_vehicle] call ace_fastroping_fnc_equipFRIES;
		_canDeployFastRope = [_vehicle] call ace_fastroping_fnc_canPrepareFRIES;

		if (_canDeployFastRope) then
		{
			[_scriptTag, 4, ["Equipped vehicle [%1] with FRIES", _vehicle]] call RS_fnc_LoggingHelper;
		}
		else
		{
			[_scriptTag, 2, ["Cannot equip vehicle [%1] with FRIES", _vehicle]] call RS_fnc_LoggingHelper;
		};
	};

	// The mission can ask for a landing even where fast-roping is possible
	if (toUpper _mode == "LAND") then
	{
		_canDeployFastRope = false;
	};

	if ((toUpper _mode == "FASTROPE") && !_canDeployFastRope) then
	{
		[_scriptTag, 2, ["Vehicle [%1] can't fast-rope (no FRIES), it will land instead", _vehicle]]
			call RS_fnc_LoggingHelper;
	};

	private _crew = ["Crew", [_vehicle, _allowDamage, _flightHeight]] call SAEF_ABN_fnc_Aircraft;

	// The waypoints go to a crew member who isn't the pilot where there is one
	private _waypointCrew = _crew param [1, _crew select 0];

	["AddAction", [_vehicle, _deploymentLocationName]] remoteExecCall ["SAEF_ABN_fnc_Helicopter", 0, _vehicle];
	["WaitForStart", [_vehicle, _waypointObjectString, _waypointCrew, _canDeployFastRope]] spawn SAEF_ABN_fnc_Helicopter;
	["Doors", [_vehicle]] spawn SAEF_ABN_fnc_Aircraft;

	if (_repeatInsertion) then
	{
		["HandleRecursion", _params] spawn SAEF_ABN_fnc_Helicopter;
	};
};

/*
	-- ADDACTION --
	Adds the "Start the Insertion" self-action for players aboard. Runs on every machine (JIP keyed to the vehicle).
*/
if (toUpper _type == "ADDACTION") exitWith
{
	if (!hasInterface) exitWith {};

	_params params [["_vehicle", objNull, [objNull]], ["_deploymentLocationName", "", [""]]];

	private _addedVariable = format ["SAEF_ABN_AceAction_%1", vehicleVarName _vehicle];
	if (player getVariable [_addedVariable, false]) exitWith {};

	private _action =
	[
		format ["SAEF_ABN_StartInsertion_%1", vehicleVarName _vehicle],
		format ["Start the Insertion: %1", _deploymentLocationName],
		"",
		{
			params ["_target", "_player", "_params"];
			_target setVariable ["SAEF_ABN_StartInsertion", true, true];
		},
		{
			params ["_target", "_player", "_params"];
			!(_target getVariable ["SAEF_ABN_StartInsertion", false])
		},
		{},
		[],
		[0,0,0],
		3
	] call ace_interact_menu_fnc_createAction;

	[_vehicle, 1, ["ACE_SelfActions"], _action] call ace_interact_menu_fnc_addActionToObject;
	player setVariable [_addedVariable, true];
};

/*
	-- WAITFORSTART --
	Waits for the start action, then sends the helicopter on its way. Must be spawned.
*/
if (toUpper _type == "WAITFORSTART") exitWith
{
	_params params
	[
		["_vehicle", objNull, [objNull]],
		["_waypointObjectString", "", [""]],
		["_waypointCrew", objNull, [objNull]],
		["_canDeployFastRope", false, [false]]
	];

	waitUntil {
		sleep 1;
		(_vehicle getVariable ["SAEF_ABN_StartInsertion", false])
	};

	["Waypoints", [_vehicle, _waypointCrew, _waypointObjectString, _canDeployFastRope]] call SAEF_ABN_fnc_Helicopter;

	_vehicle setFuel 1;
	{
		_x enableAI "PATH";
	} forEach (crew _vehicle);
};

/*
	-- WAYPOINTS --
	Approach waypoints to the beacon (600 m and 300 m out, then over it) and the same route back. The last
	inbound waypoint lands or holds for the fast-rope.
*/
if (toUpper _type == "WAYPOINTS") exitWith
{
	_params params
	[
		["_vehicle", objNull, [objNull]],
		["_waypointCrew", objNull, [objNull]],
		["_waypointObjectString", "", [""]],
		["_canDeployFastRope", false, [false]]
	];

	private _waypointObject = missionNamespace getVariable [_waypointObjectString, objNull];
	if (isNull _waypointObject) exitWith
	{
		[_scriptTag, 1, ["Object [%1] does not exist! Cannot generate waypoints!", _waypointObjectString]]
			call RS_fnc_LoggingHelper;
	};

	private _group = group _waypointCrew;
	private _waypoints =
	[
		[_waypointObject getRelPos [600, 180], false],
		[_waypointObject getRelPos [300, 180], true],
		[getPosATL _waypointObject, true]
	];
	private _returnWaypoints = [[getPosATL _vehicle, false]];

	{
		_x params ["_position", "_limited"];

		private _isFirstWaypoint = (_forEachIndex == 0);
		private _isLastWaypoint = (_forEachIndex == ((count _waypoints) - 1));

		if (!_isLastWaypoint) then
		{
			_returnWaypoints = [[_position, _limited]] + _returnWaypoints;
		};

		private _waypoint = _group addWaypoint [_position, _forEachIndex];
		_waypoint setWaypointBehaviour "CARELESS";
		_waypoint setWaypointSpeed (["NORMAL", "LIMITED"] select _limited);
		_waypoint setWaypointType "MOVE";

		// Waypoint statements run on every machine: only the group's owner broadcasts
		if (_isFirstWaypoint) then
		{
			_waypoint setWaypointStatements
			[
				"true",
				"if (local this) then { (vehicle this) setVariable ['SAEF_ABN_HelicopterOnApproach', true, true]; };"
			];
		};

		if (_isLastWaypoint) then
		{
			// Fast-roping holds a 15 m hover; landing sets down
			private _padHeight = [1.5, 15] select _canDeployFastRope;
			private _landingPad = ["LandingPad",
			[
				format ["%1_LandingPad", vehicleVarName _vehicle],
				[_position select 0, _position select 1, _padHeight]
			]] call SAEF_ABN_fnc_Aircraft;

			if (_canDeployFastRope) then
			{
				_waypoint setWaypointStatements
				[
					"(vehicle this) getVariable ['SAEF_ABN_FastRopeComplete', false]",
					"if (local this) then { (vehicle this) setVariable ['SAEF_ABN_InsertionComplete', true, true]; };"
				];
				["HandleFastRope", [_vehicle, _position, _landingPad]] spawn SAEF_ABN_fnc_Helicopter;
			}
			else
			{
				_waypoint setWaypointType "TR UNLOAD";
				_waypoint setWaypointStatements
				[
					"(['NoPlayersInVehicle', [(vehicle this)]] call SAEF_ABN_fnc_Helicopter)",
					"if (local this) then { (vehicle this) setVariable ['SAEF_ABN_InsertionComplete', true, true]; };"
				];
				["HandleLanding", [_vehicle, _position, _landingPad]] spawn SAEF_ABN_fnc_Helicopter;
			};
		};
	} forEach _waypoints;

	{
		_x params ["_position", "_limited"];

		private _waypoint = _group addWaypoint [_position, _forEachIndex];
		_waypoint setWaypointBehaviour "CARELESS";
		_waypoint setWaypointType "MOVE";
		_waypoint setWaypointSpeed (["NORMAL", "LIMITED"] select _limited);

		if (_forEachIndex == ((count _returnWaypoints) - 1)) then
		{
			_waypoint setWaypointScript "A3\functions_f\waypoints\fn_wpLand.sqf";
		};
	} forEach _returnWaypoints;
};

/*
	-- HANDLELANDING --
	On approach, lands at the pad and waits for every player to get out. Must be spawned.
*/
if (toUpper _type == "HANDLELANDING") exitWith
{
	_params params [["_vehicle", objNull, [objNull]], ["_position", [0,0,0], [[]]], ["_landingPad", objNull, [objNull]]];

	if !(["WaitForApproach", [_vehicle, _position]] call SAEF_ABN_fnc_Helicopter) exitWith {};

	_vehicle land "GET OUT";
	_vehicle landAt _landingPad;
	[_scriptTag, 4, ["Vehicle [%1] ordered to land...", _vehicle]] call RS_fnc_LoggingHelper;

	waitUntil {
		sleep 5;
		(["NoPlayersInVehicle", [_vehicle]] call SAEF_ABN_fnc_Helicopter) || !(alive _vehicle)
	};

	if (!alive _vehicle) exitWith {};

	_vehicle land "NONE";
};

/*
	-- HANDLEFASTROPE --
	On approach, holds a hover over the pad, drops the ropes, sends everyone in cargo down them, then cuts the
	ropes and lets the helicopter leave. Must be spawned.
*/
if (toUpper _type == "HANDLEFASTROPE") exitWith
{
	_params params [["_vehicle", objNull, [objNull]], ["_position", [0,0,0], [[]]], ["_landingPad", objNull, [objNull]]];

	if !(["WaitForApproach", [_vehicle, _position]] call SAEF_ABN_fnc_Helicopter) exitWith {};

	_vehicle land "GET OUT";
	_vehicle landAt _landingPad;
	[_scriptTag, 4, ["Vehicle [%1] ordered to land...", _vehicle]] call RS_fnc_LoggingHelper;

	waitUntil {
		sleep 0.1;
		((_vehicle distance _landingPad) <= 5) || !(alive _vehicle)
	};

	if (!alive _vehicle) exitWith {};

	// Hold the hover
	private _pilot = driver _vehicle;
	doStop _pilot;
	_pilot disableAI "ALL";

	waitUntil {
		sleep 0.1;
		([_vehicle] call ace_fastroping_fnc_canPrepareFRIES) || !(alive _vehicle)
	};

	if (!alive _vehicle) exitWith {};

	[_vehicle] call ace_fastroping_fnc_prepareFRIES;
	[_vehicle, objNull, "ACE_rope36"] call ace_fastroping_fnc_deployRopes;
	[_scriptTag, 4, ["Vehicle [%1] deploying ropes...", _vehicle]] call RS_fnc_LoggingHelper;

	sleep 5;

	private _deployableUnits = (crew _vehicle) select { (toLower ((assignedVehicleRole _x) param [0, ""])) == "cargo" };
	{
		if (isPlayer _x) then
		{
			["PlayerFastRope", [_vehicle, _forEachIndex]] remoteExec ["SAEF_ABN_fnc_Helicopter", _x];
		}
		else
		{
			["PlayerFastRope", [_vehicle, _forEachIndex, _x]] spawn SAEF_ABN_fnc_Helicopter;
		};
	} forEach _deployableUnits;

	[_scriptTag, 4, ["Units %1 deployed from vehicle [%2]...", _deployableUnits, _vehicle]] call RS_fnc_LoggingHelper;

	waitUntil {
		sleep 0.1;
		(_deployableUnits findIf { (alive _x) && {(vehicle _x) == _vehicle} }) < 0
	};

	// Give the last one time to reach the ground
	sleep 10;

	_vehicle land "NONE";
	_pilot enableAI "ALL";
	_pilot doMove (getPosATL _vehicle);

	[_vehicle] call ace_fastroping_fnc_cutRopes;
	_vehicle setVariable ["SAEF_ABN_FastRopeComplete", true, true];

	[_scriptTag, 4, ["Ropes cut, deployment complete for vehicle [%1]...", _vehicle]] call RS_fnc_LoggingHelper;
};

/*
	-- WAITFORAPPROACH --
	Internal: waits until the helicopter is on approach and within 150 m of the position. Returns false if it
	was destroyed on the way.
*/
if (toUpper _type == "WAITFORAPPROACH") exitWith
{
	_params params [["_vehicle", objNull, [objNull]], ["_position", [0,0,0], [[]]]];

	waitUntil {
		sleep 5;
		(_vehicle getVariable ["SAEF_ABN_HelicopterOnApproach", false]) || !(alive _vehicle)
	};

	waitUntil {
		sleep 5;
		((_vehicle distance2D _position) <= 150) || !(alive _vehicle)
	};

	alive _vehicle
};

/*
	-- PLAYERFASTROPE --
	Sends the unit down the ropes after a delay by its place in the queue. Runs where the unit is local.
*/
if (toUpper _type == "PLAYERFASTROPE") exitWith
{
	_params params [["_vehicle", objNull, [objNull]], ["_index", 0, [0]], ["_unit", player, [objNull]]];

	sleep _index;
	[_unit, _vehicle] call ace_fastroping_fnc_fastRope;
};

/*
	-- HANDLERECURSION --
	Waits for the helicopter to come home from a run, lands it where it started, resets it and sets up the next
	insertion. Must be spawned.
*/
if (toUpper _type == "HANDLERECURSION") exitWith
{
	_params params [["_vehicle", objNull, [objNull]]];

	private _startPosition = getPosATL _vehicle;
	private _padName = format ["%1_Start_LandingPad", vehicleVarName _vehicle];
	private _landingPad = ["LandingPad", [_padName, _startPosition]] call SAEF_ABN_fnc_Aircraft;

	waitUntil {
		sleep 5;
		(!alive _vehicle)
			|| {(_vehicle getVariable ["SAEF_ABN_InsertionComplete", false])
				&& {(_vehicle distance2D _startPosition) <= 150}}
	};

	if (!alive _vehicle) exitWith {};

	_vehicle land "LAND";
	_vehicle landAt _landingPad;

	waitUntil {
		sleep 1;
		((_vehicle distance _startPosition) <= 5) || !(alive _vehicle)
	};

	if (!alive _vehicle) exitWith {};

	_vehicle engineOn false;
	_vehicle land "NONE";

	{
		_vehicle setVariable [_x, nil, true];
	} forEach
	[
		"SAEF_ABN_StartInsertion", "SAEF_ABN_InsertionComplete",
		"SAEF_ABN_FastRopeComplete", "SAEF_ABN_HelicopterOnApproach"
	];

	["Insertion", _params] call SAEF_ABN_fnc_Helicopter;
};

/*
	-- NOPLAYERSINVEHICLE --
	Returns true when no player is left in the vehicle's cargo.
*/
if (toUpper _type == "NOPLAYERSINVEHICLE") exitWith
{
	_params params [["_vehicle", objNull, [objNull]]];

	((crew _vehicle) findIf {
		(isPlayer _x) && {(toLower ((assignedVehicleRole _x) param [0, ""])) == "cargo"}
	}) < 0
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
