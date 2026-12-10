/**
	@namespace SAEF_CIVP
	@class Power
	@method SAEF_CIVP_fnc_Power
	@file fn_Power.sqf
	@summary The power grid: Check, SetPowered, IsPowered, PublishState, GetState, GetStations, SetStations

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["SetPowered", ["station_0", false]] call SAEF_CIVP_fnc_Power;```
**/

/*
	fn_Power.sqf

	Description:
		Towns are synced to a Power Station module (SAEF_CIVP_PowerStations, built by the manager). A town
		with no station always has power. A station goes down when its building is destroyed or badly
		damaged, or when a mission says so (SetPowered); every town on it loses power at once: street
		lamps, house lights, TVs and radios go off (SAEF_CIVP_fnc_Ambience).

		The owner publishes every town's threat and power as SAEF_CIVP_TownState (town id to
		[threat, powered]) for the clients' ambience, and raises the CBA event SAEF_CIVP_PowerChanged
		[station id, powered, town ids] everywhere.

	How to Call:
		["SetPowered", [_stationId, false]] call SAEF_CIVP_fnc_Power;	// any machine, e.g. a mission task
		["IsPowered", [_townId]] call SAEF_CIVP_fnc_Power;				// owner
		["GetState"] call SAEF_CIVP_fnc_Power;							// any machine
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Power";

/*
	---------------
	-- ISPOWERED --
	---------------

	Owner. True when the town has power.
*/
if (toUpper _type == "ISPOWERED") exitWith
{
	_params params [["_townId", "", [""]]];

	private _stationId = (["Get", [_townId]] call SAEF_CIVP_fnc_Town) getOrDefault ["station", ""];
	if (_stationId == "") exitWith { true };

	((["GetStations"] call SAEF_CIVP_fnc_Power) getOrDefault [_stationId, createHashMap]) getOrDefault ["powered", true]
};

/*
	-----------------
	-- GETSTATIONS --
	-----------------

	Returns the HashMap of station id to station record (the owner's, and the server's for failover).
*/
if (toUpper _type == "GETSTATIONS") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_PowerStations", createHashMap]
};

/*
	-----------------
	-- SETSTATIONS --
	-----------------

	Keeps the station records the manager registered.
*/
if (toUpper _type == "SETSTATIONS") exitWith
{
	_params params [["_stations", createHashMap, [createHashMap]]];

	missionNamespace setVariable ["SAEF_CIVP_PowerStations", _stations];
};

/*
	--------------
	-- GETSTATE --
	--------------

	Any machine. Returns the published state: town id to [threat, powered].
*/
if (toUpper _type == "GETSTATE") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_TownState", createHashMap]
};

/*
	-----------
	-- CHECK --
	-----------

	Owner, every tick. Takes down stations whose building is destroyed or at least half damaged.
*/
if (toUpper _type == "CHECK") exitWith
{
	{
		private _building = _y get "building";
		if ((_y get "powered") && { !isNull _building } && { !(alive _building) || { (damage _building) >= 0.5 } }) then
		{
			["SetPowered", [_x, false, "station damaged"]] call SAEF_CIVP_fnc_Power;
		};
	} forEach (["GetStations"] call SAEF_CIVP_fnc_Power);
};

/*
	----------------
	-- SETPOWERED --
	----------------

	Any machine; runs on the owner. Turns a station on or off.
*/
if (toUpper _type == "SETPOWERED") exitWith
{
	_params params [["_stationId", "", [""]], ["_powered", true, [true]], ["_reason", "mission", [""]]];

	if !(missionNamespace getVariable ["SAEF_CIVP_Running", false]) exitWith
	{
		["SetPowered", [_stationId, _powered, _reason]] remoteExecCall ["SAEF_CIVP_fnc_Power", missionNamespace getVariable ["SAEF_CIVP_OwnerId", 2]];
	};

	private _station = (["GetStations"] call SAEF_CIVP_fnc_Power) getOrDefault [_stationId, createHashMap];
	if ((count _station) == 0) exitWith
	{
		[_scriptTag, 2, ["[SETPOWERED] No power station [%1]", _stationId]] call RS_fnc_LoggingHelper;
	};
	if ((_station get "powered") isEqualTo _powered) exitWith {};

	_station set ["powered", _powered];
	[_scriptTag, 3, ["[SETPOWERED] %1 %2 (%3), towns %4", _stationId, ["off", "on"] select _powered, _reason, _station get "towns"]]
		call RS_fnc_LoggingHelper;

	["PublishState"] call SAEF_CIVP_fnc_Power;
	["SAEF_CIVP_PowerChanged", [_stationId, _powered, _station get "towns"]] call CBA_fnc_globalEvent;
};

/*
	------------------
	-- PUBLISHSTATE --
	------------------

	Owner. Publishes [threat, powered] for every town to every machine.
*/
if (toUpper _type == "PUBLISHSTATE") exitWith
{
	private _state = createHashMap;
	{
		_state set [_x, [_y get "threat", ["IsPowered", [_x]] call SAEF_CIVP_fnc_Power]];
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	missionNamespace setVariable ["SAEF_CIVP_TownState", _state, true];
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
