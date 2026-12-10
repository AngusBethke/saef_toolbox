/**
	@namespace SAEF_CIVP
	@class Manager
	@method SAEF_CIVP_fnc_Manager
	@file fn_Manager.sqf
	@summary Runs civilian presence: Init, Register, GetSettings, SetSettings, GetSetting

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager;```
**/

/*
	fn_Manager.sqf

	Description:
		Owns the mission-wide civilian settings (from the Civilian Presence module) and starts civilian
		presence: the data modules are read into town and power station records, then deleted, so they
		cost nothing on the network for the rest of the mission.

		State:
			SAEF_CIVP_Settings		HashMap of the master module's settings
			SAEF_CIVP_Towns			HashMap of town id to town record (SAEF_CIVP_fnc_Town)
			SAEF_CIVP_PowerStations	HashMap of station id to station record

	How to Call:
		["Init"] spawn SAEF_CIVP_fnc_Manager;			// server, started by the Civilian Presence module
		["GetSetting", ["debug", false]] call SAEF_CIVP_fnc_Manager;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Manager";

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

	Stores the settings HashMap.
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
	--------------
	-- REGISTER --
	--------------

	Reads every Power Station, Town, Home, Workplace and Leisure module into records, then deletes the
	modules (and the Civilian Setup modules, which only matter in Eden). Returns [towns, stations].
*/
if (toUpper _type == "REGISTER") exitWith
{
	private _modulesOf = { entities [[_this], [], false, false] };

	private _stations = createHashMap;
	{
		private _id = format ["station_%1", _forEachIndex];
		private _position = getPosASL _x;
		private _building = (nearestObjects [ASLToAGL _position, ["House", "Building"], 25]) param [0, objNull];

		_stations set [_id, createHashMapFromArray [
			["id", _id],
			["module", _x],
			["position", _position],
			["building", _building],
			["towns", []],
			["powered", true]
		]];
	} forEach ("SAEF_ModuleCivilianPowerStation" call _modulesOf);

	private _towns = ["Register", [
		"SAEF_ModuleCivilianTown" call _modulesOf,
		"SAEF_ModuleCivilianHome" call _modulesOf,
		"SAEF_ModuleCivilianWorkplace" call _modulesOf,
		"SAEF_ModuleCivilianLeisure" call _modulesOf,
		_stations
	]] call SAEF_CIVP_fnc_Town;

	{
		_y deleteAt "module";
		private _stationId = _x;
		(_y get "towns") append ((keys _towns) select { ((_towns get _x) get "station") == _stationId });
	} forEach _stations;

	missionNamespace setVariable ["SAEF_CIVP_PowerStations", _stations];

	{
		{ deleteVehicle _x } forEach (_x call _modulesOf);
	} forEach
	[
		"SAEF_ModuleCivilianSetup", "SAEF_ModuleCivilianTown", "SAEF_ModuleCivilianHome",
		"SAEF_ModuleCivilianWorkplace", "SAEF_ModuleCivilianLeisure", "SAEF_ModuleCivilianPowerStation"
	];

	[_towns, _stations]
};

/*
	----------
	-- INIT --
	----------

	Server, spawned by the Civilian Presence module. Waits for the mission to start, then registers the
	setup. Logs a summary.
*/
if (toUpper _type == "INIT") exitWith
{
	if (!isServer) exitWith {};

	waitUntil { sleep 1; time > 0 };

	(["Register"] call SAEF_CIVP_fnc_Manager) params ["_towns", "_stations"];

	private _homes = 0;
	{ _homes = _homes + count (_y get "homes") } forEach _towns;

	[_scriptTag, 0, ["[INIT] Civilian presence registered %1 towns, %2 homes and %3 power stations", count _towns, _homes, count _stations]]
		call RS_fnc_LoggingHelper;

	if (_towns isEqualTo createHashMap) then
	{
		[_scriptTag, 2, "[INIT] No Civilian Town modules: generate a setup in Eden (Tools > Generate SAEF civilian setup)"]
			call RS_fnc_LoggingHelper;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
