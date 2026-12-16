/**
	@namespace SAEF_CIVP
	@class Manager
	@method SAEF_CIVP_fnc_Manager
	@file fn_Manager.sqf
	@summary Runs civilian presence: Init, Register, Start, Loop, Tick, Failover, AddToZeus, settings

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager;```
**/

/*
	fn_Manager.sqf

	Description:
		Owns the mission-wide civilian settings (from the Civilian Presence module) and runs civilian
		presence on one machine, the owner (a headless client, or the server).

			Server		Init: reads the data modules into records (Register), picks the owner and starts it
			Owner		Start: registers from the same modules, builds the residents, runs the loop
			Server		once the owner has registered, deletes the modules; if the owner leaves, takes over
						with its own records (Failover)

		One scheduled loop (Loop) runs every 5 seconds on the owner. Each Tick materialises the residents
		near players as agents, removes the ones nobody needs any more, and steps every agent's behaviour.

		State:
			SAEF_CIVP_Settings		HashMap of the master module's settings
			SAEF_CIVP_Towns			HashMap of town id to town record (SAEF_CIVP_fnc_Town)
			SAEF_CIVP_OwnerId		everywhere: the owner's client id (2 for the server)
			SAEF_CIVP_Running		owner: the loop runs while this is true

		Power stations, town areas and the published town state belong to SAEF_CIVP_fnc_Power and
		SAEF_CIVP_fnc_Town (GetStations, GetAreas, GetState).

	How to Call:
		["Init"] spawn SAEF_CIVP_fnc_Manager;			// server, started by the Civilian Presence module
		["Stop"] call SAEF_CIVP_fnc_Manager;			// owner, stops the loop and removes every agent
		["GetSetting", ["debug", false]] call SAEF_CIVP_fnc_Manager;
		["AddToZeus", [[_agent]]] call SAEF_CIVP_fnc_Manager;	// owner or server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Manager";
private _tickSeconds = 5;
private _moduleClasses =
[
	"SAEF_ModuleCivilianSetup", "SAEF_ModuleCivilianTown", "SAEF_ModuleCivilianHome",
	"SAEF_ModuleCivilianWorkplace", "SAEF_ModuleCivilianLeisure", "SAEF_ModuleCivilianPowerStation",
	"SAEF_ModuleCivilianDamage", "SAEF_ModuleCivilianExclusion"
];

/*
	-----------------
	-- GETSETTINGS --
	-----------------

	Returns the settings HashMap; empty when no Civilian Presence module has run.
*/
if (toUpper _type == "GETSETTINGS") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_Settings", createHashMap]
};

/*
	-----------------
	-- SETSETTINGS --
	-----------------

	Stores the settings HashMap on this machine.
*/
if (toUpper _type == "SETSETTINGS") exitWith
{
	_params params [["_settings", createHashMap, [createHashMap]]];

	missionNamespace setVariable ["SAEF_CIVP_Settings", _settings];
};

/*
	----------------
	-- GETSETTING --
	----------------

	Returns one setting, or the default when it isn't set.
*/
if (toUpper _type == "GETSETTING") exitWith
{
	_params params [["_name", "", [""]], ["_default", nil]];

	(["GetSettings"] call SAEF_CIVP_fnc_Manager) getOrDefault [_name, _default]
};

/*
	---------------
	-- ADDTOZEUS --
	---------------

	Lets every Zeus edit the objects, when the master module's Add to Zeus is on. Curators are changed on
	the server, so the owner sends the objects there.
*/
if (toUpper _type == "ADDTOZEUS") exitWith
{
	_params params [["_objects", [], [[]]]];

	if !(["GetSetting", ["addToZeus", true]] call SAEF_CIVP_fnc_Manager) exitWith {};
	if (!isServer) exitWith { ["AddToZeus", [_objects]] remoteExecCall ["SAEF_CIVP_fnc_Manager", 2] };

	_objects = _objects select { !isNull _x };
	if (_objects isEqualTo []) exitWith {};

	{ _x addCuratorEditableObjects [_objects, false] } forEach allCurators;
};

/*
	--------------
	-- REGISTER --
	--------------

	Reads every Power Station, Town, Home, Workplace and Leisure module into records on this machine and
	stores them. Returns [towns, stations].
*/
if (toUpper _type == "REGISTER") exitWith
{
	private _modulesOf = { entities [[_this], [], false, false] };

	private _stations = ["Register", ["SAEF_ModuleCivilianPowerStation" call _modulesOf]] call SAEF_CIVP_fnc_Power;

	private _towns = ["Register", [
		"SAEF_ModuleCivilianTown" call _modulesOf,
		"SAEF_ModuleCivilianHome" call _modulesOf,
		"SAEF_ModuleCivilianWorkplace" call _modulesOf,
		"SAEF_ModuleCivilianLeisure" call _modulesOf
	]] call SAEF_CIVP_fnc_Town;

	["LinkTowns", [_towns]] call SAEF_CIVP_fnc_Power;

	[_towns, _stations]
};

/*
	-------------------
	-- DELETEMODULES --
	-------------------

	Server. Deletes every civilian data module; the records hold all they had.
*/
if (toUpper _type == "DELETEMODULES") exitWith
{
	if (!isServer) exitWith {};

	{
		{ deleteVehicle _x } forEach (entities [[_x], [], false, false]);
	} forEach _moduleClasses;

	[_scriptTag, 3, "[DELETEMODULES] Civilian data modules deleted"] call RS_fnc_LoggingHelper;
};

/*
	----------
	-- INIT --
	----------

	Server, spawned by the Civilian Presence module. Registers the setup, picks the owner and starts it.
	Waits 10 seconds into the mission so headless clients have connected.
*/
if (toUpper _type == "INIT") exitWith
{
	if (!isServer) exitWith {};

	// Before players look around: damaged and destroyed houses from the setup
	["DamageHouses", [entities [["SAEF_ModuleCivilianDamage"], [], false, false]]] call SAEF_CIVP_fnc_Town;

	waitUntil { sleep 1; time > 10 };

	(["Register"] call SAEF_CIVP_fnc_Manager) params ["_towns", "_stations"];

	private _homes = 0;
	{ _homes = _homes + count (_y get "homes") } forEach _towns;
	[_scriptTag, 0, ["[INIT] Registered %1 towns, %2 homes and %3 power stations", count _towns, _homes, count _stations]]
		call RS_fnc_LoggingHelper;

	if ((count _towns) == 0) exitWith
	{
		[_scriptTag, 2, "[INIT] No Civilian Town modules: generate a setup in Eden (Tools > Generate SAEF civilian setup)"]
			call RS_fnc_LoggingHelper;
		["DeleteModules"] call SAEF_CIVP_fnc_Manager;
	};

	["DrawTowns"] call SAEF_CIVP_fnc_Debug;

	["PublishAreas"] call SAEF_CIVP_fnc_Town;
	["Init"] remoteExecCall ["SAEF_CIVP_fnc_Events", 0, "SAEF_CIVP_Events"];

	addMissionEventHandler ["PlayerDisconnected", {
		params ["", "", "", "", "_ownerId"];
		if (_ownerId == (missionNamespace getVariable ["SAEF_CIVP_OwnerId", -1])) then
		{
			["Failover"] spawn SAEF_CIVP_fnc_Manager;
		};
	}];

	private _target = ["GetTarget", [["GetSetting", ["locality", "<any>"]] call SAEF_CIVP_fnc_Manager]] call SAEF_HC_fnc_Headless;

	if (_target isEqualTo 2) exitWith
	{
		missionNamespace setVariable ["SAEF_CIVP_OwnerId", 2, true];
		["DeleteModules"] call SAEF_CIVP_fnc_Manager;
		["Start", [false]] spawn SAEF_CIVP_fnc_Manager;
	};

	missionNamespace setVariable ["SAEF_CIVP_OwnerId", owner _target, true];
	[_scriptTag, 0, ["[INIT] Civilians run on %1", _target]] call RS_fnc_LoggingHelper;
	["Start", [true, ["GetSettings"] call SAEF_CIVP_fnc_Manager]] remoteExec ["SAEF_CIVP_fnc_Manager", _target];
};

/*
	-----------
	-- START --
	-----------

	Owner, spawned. Registers from the modules when asked (a headless client has no records yet) and tells
	the server it can delete them, builds the residents and runs the loop.
*/
if (toUpper _type == "START") exitWith
{
	_params params [["_register", false, [false]], ["_settings", createHashMap, [createHashMap]]];

	if (!canSuspend) exitWith { ["Start", _params] spawn SAEF_CIVP_fnc_Manager };

	if (_register) then
	{
		["SetSettings", [_settings]] call SAEF_CIVP_fnc_Manager;
		["Register"] call SAEF_CIVP_fnc_Manager;
		["DeleteModules"] remoteExecCall ["SAEF_CIVP_fnc_Manager", 2];
	};

	["Populate"] call SAEF_CIVP_fnc_Resident;
	["PublishState"] call SAEF_CIVP_fnc_Power;
	["Loop"] call SAEF_CIVP_fnc_Manager;
};

/*
	--------------
	-- FAILOVER --
	--------------

	Server, spawned when the owner disconnects. Its agents are gone or now the server's; the server
	adopts the ones it was handed, rebuilds the residents from its own records and runs the loop.
*/
if (toUpper _type == "FAILOVER") exitWith
{
	if (!isServer) exitWith {};

	[_scriptTag, 1, "[FAILOVER] The civilian owner disconnected, the server takes over"] call RS_fnc_LoggingHelper;
	missionNamespace setVariable ["SAEF_CIVP_OwnerId", 2, true];

	// What the old owner left behind: its agents, drivers and parked cars
	{
		if (local _x && { (_x getVariable ["SAEF_CIVP_ResidentId", ""]) != "" }) then { deleteVehicle _x };
	} forEach ((agents apply { agent _x }) + allUnits);
	{
		if (local _x && { _x getVariable ["SAEF_CIVP_Dog", false] }) then { deleteVehicle _x };
	} forEach (agents apply { agent _x });
	{
		if (local _x && { (crew _x) isEqualTo [] }) then { deleteVehicle _x };
	} forEach (vehicles select { _x getVariable ["SAEF_CIVP_HouseholdCar", false] });

	["Start", [false]] call SAEF_CIVP_fnc_Manager;
};

/*
	----------
	-- LOOP --
	----------

	Owner, scheduled. Ticks every 5 seconds until Stop.
*/
if (toUpper _type == "LOOP") exitWith
{
	if (missionNamespace getVariable ["SAEF_CIVP_Running", false]) exitWith {};
	missionNamespace setVariable ["SAEF_CIVP_Running", true];

	[_scriptTag, 0, "[LOOP] Civilian presence running"] call RS_fnc_LoggingHelper;

	private _lastStatus = 0;
	private _lastCombatCheck = 0;
	while { missionNamespace getVariable ["SAEF_CIVP_Running", false] } do
	{
		["Tick"] call SAEF_CIVP_fnc_Manager;
		["Decay"] call SAEF_CIVP_fnc_Threat;

		if ((time - _lastCombatCheck) >= 30) then
		{
			["CheckCombat", [missionNamespace getVariable ["SAEF_CIVP_ActiveTowns", []]]] call SAEF_CIVP_fnc_Threat;
			_lastCombatCheck = time;
		};

		if ((time - _lastStatus) >= 60) then
		{
			["LogStatus"] call SAEF_CIVP_fnc_Debug;
			_lastStatus = time;
		};

		sleep _tickSeconds;
	};
};

/*
	----------
	-- STOP --
	----------

	Owner. Stops the loop and deletes every civilian agent, driver and household car.
*/
if (toUpper _type == "STOP") exitWith
{
	missionNamespace setVariable ["SAEF_CIVP_Running", false];

	{
		["Dematerialise", [_x, true]] call SAEF_CIVP_fnc_Agent;
	} forEach (keys (["GetAll"] call SAEF_CIVP_fnc_Agent));

	["Remove"] call SAEF_CIVP_fnc_Vehicle;
	["Remove"] call SAEF_CIVP_fnc_Ambience;
};

/*
	----------
	-- TICK --
	----------

	Owner. One pass: works out which residents should be agents (outdoors, in an active town, within spawn
	range of a player, nearest first, up to the maximum), removes the agents nobody needs, creates a few
	new ones out of sight, and steps every agent's behaviour.
*/
if (toUpper _type == "TICK") exitWith
{
	private _spawnRange = ["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager;
	private _maxAgents = ["GetSetting", ["maxAgents", 48]] call SAEF_CIVP_fnc_Manager;
	private _playerPositions = (["GetTrue", [false, true]] call RS_PLYR_fnc_Players) apply { getPosASL _x };

	private _towns = ["GetAll"] call SAEF_CIVP_fnc_Town;
	private _activeTowns = (keys _towns) select {
		private _area = (_towns get _x) get "area";
		private _reach = _spawnRange + ((_area select 1) max (_area select 2));
		(_playerPositions findIf { (_x distance2D (_area select 0)) <= _reach }) >= 0
	};

	missionNamespace setVariable ["SAEF_CIVP_ActiveTowns", _activeTowns];

	// Nobody sees an evacuation far from players: those residents are simply gone, in one message per town
	{
		if (!(_x in _activeTowns) && { (_y get "threat") == 3 } && { !(_y getOrDefault ["evacuated", false]) }) then
		{
			private _leaving = (["GetByTown", [_x]] call SAEF_CIVP_fnc_Resident) select { (_x get "state") == "alive" };
			["LoseMany", [_leaving apply { _x get "id" }, "evacuated"]] call SAEF_CIVP_fnc_Resident;
			_y set ["evacuated", true];
		};
	} forEach _towns;

	// [distance to the nearest player, resident id] for every resident of an active town who should be
	// outside as an agent; agents whose residents are going indoors are left to walk home (SAEF_CIVP_fnc_Behaviour)
	private _agents = ["GetAll"] call SAEF_CIVP_fnc_Agent;
	private _wanted = [];
	private _goingIn = [];
	{
		{
			private _resident = _x;
			private _id = _resident get "id";

			if ((_resident get "state") == "alive") then
			{
				(["Activity", [_resident]] call SAEF_CIVP_fnc_Resident) params ["_activity", "_place"];
				private _position = [_place get "position", (_resident get "home") get "position"] select (_activity == "evacuate");
				private _nearest = 1e10;
				{ _nearest = _nearest min (_x distance2D _position) } forEach _playerPositions;

				if (_nearest <= _spawnRange) then
				{
					if (_activity in ["sleep", "indoors"]) then
					{
						if (_id in _agents) then { _goingIn pushBack _id };
					}
					else
					{
						_wanted pushBack [_nearest, _id];
					};
				};
			};
		} forEach (["GetByTown", [_x]] call SAEF_CIVP_fnc_Resident);
	} forEach _activeTowns;

	_wanted sort true;
	_wanted resize ((count _wanted) min _maxAgents);
	private _wantedIds = _wanted apply { _x select 1 };

	{
		if !(_x in _wantedIds || { _x in _goingIn }) then { ["Dematerialise", [_x, false]] call SAEF_CIVP_fnc_Agent };
	} forEach (keys _agents);

	private _created = 0;
	{
		if (_created >= 3 || { (count _agents) >= _maxAgents }) exitWith {};
		if !(_x in _agents) then
		{
			if (!isNull (["Materialise", [_x]] call SAEF_CIVP_fnc_Agent)) then { _created = _created + 1 };
		};
	} forEach _wantedIds;

	{
		["Update", [_x]] call SAEF_CIVP_fnc_Behaviour;
	} forEach (keys _agents);

	["Update", [_activeTowns]] call SAEF_CIVP_fnc_Vehicle;
	["UpdateDogs", [_activeTowns]] call SAEF_CIVP_fnc_Ambience;
	["Check"] call SAEF_CIVP_fnc_Power;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
