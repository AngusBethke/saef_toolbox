/**
	@namespace SAEF_CIVP
	@class Power
	@method SAEF_CIVP_fnc_Power
	@file fn_Power.sqf
	@summary The power grid: Register, Check, SetPowered, IsPoweredAt, IsPowered, PublishState, GetZones, GetState, GetStations, SetStations

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["SetPowered", ["station_0", false]] call SAEF_CIVP_fnc_Power;```
**/

/*
	fn_Power.sqf

	Description:
		Every Power Station module is a station with two circles:

			supply radius	its area: everything inside has power while the station works. The Eden generator
							sets it half way to the next grid station for grid stations (transformers,
							substations) and to the terrain's generatorRadius (200 m) for generators
			cluster radius	the power objects (Roles powerGrid and powerGenerators classes) within it belong
							to the station: damage to any of them (destroyed, or half damaged) is an outage

		Where supply areas overlap, any working station gives power, so a generator keeps its surroundings
		lit when the grid around it is down. A place no station covers always has power. A mission can also
		turn a station off or on (SetPowered). Without power: no street lamps, house lights, TVs or radios
		(SAEF_CIVP_fnc_Ambience).

		The owner publishes the supply areas as SAEF_CIVP_PowerZones ([position ASL, radius, powered] each)
		and every town's threat and power at its centre as SAEF_CIVP_TownState (town id to [threat, powered]),
		and raises the CBA event SAEF_CIVP_PowerChanged [station id, powered, town ids] everywhere.

		Station ids are the module's variable name, or station_<n> when it has none.

	How to Call:
		["SetPowered", [_stationId, false]] call SAEF_CIVP_fnc_Power;	// any machine, e.g. a mission task
		["IsPoweredAt", [_positionASL]] call SAEF_CIVP_fnc_Power;		// any machine
		["IsPowered", [_townId]] call SAEF_CIVP_fnc_Power;				// any machine, at the town's centre
		["GetZones"] call SAEF_CIVP_fnc_Power;							// any machine
		["GetState"] call SAEF_CIVP_fnc_Power;							// any machine
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Power";

/*
	--------------
	-- REGISTER --
	--------------

	Builds the station records from the Power Station modules, stores them and returns them: id, position
	(ASL), radius, clusterRadius, cluster (the power objects in it; the nearest building within 25 m when it
	has none), towns (the towns its supply area reaches, once towns exist) and powered (false when the
	module's Start Off is ticked).
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params [["_modules", [], [[]]]];

	private _roles = (["GetTerrain"] call SAEF_CIVP_fnc_Config) get "roles";

	private _stations = createHashMap;
	{
		private _id = vehicleVarName _x;
		if (_id == "" || { _id in _stations }) then { _id = format ["station_%1", _forEachIndex] };

		private _position = getPosASL _x;
		private _radius = (_x getVariable ["objectArea", [200, 200]]) select 0;
		private _clusterRadius = _x getVariable ["ClusterRadius", 40];

		private _cluster = ["FindPower", [ASLToAGL _position, _clusterRadius, _roles]] call SAEF_CIVP_fnc_Config;
		if (_cluster isEqualTo []) then
		{
			_cluster = [(nearestObjects [ASLToAGL _position, ["House", "Building"], 25]) param [0, objNull]] - [objNull];
			[_scriptTag, 1, ["[REGISTER] %1 has no power objects within %2 m, using the nearest building %3", _id, _clusterRadius,
				_cluster apply { typeOf _x }]] call RS_fnc_LoggingHelper;
		};
		private _startOff = _x getVariable ["StartOff", false];
		[_scriptTag, 0, ["[REGISTER] %1: supply radius %2 m, %3 power objects within %4 m%5", _id, _radius, count _cluster,
			_clusterRadius, ["", ", starts off"] select _startOff]] call RS_fnc_LoggingHelper;

		_stations set [_id, createHashMapFromArray [
			["id", _id],
			["position", _position],
			["radius", _radius],
			["clusterRadius", _clusterRadius],
			["cluster", _cluster],
			["towns", []],
			["powered", !_startOff]
		]];
	} forEach _modules;

	["SetStations", [_stations]] call SAEF_CIVP_fnc_Power;
	_stations
};

/*
	----------------
	-- LINKTOWNS --
	----------------

	Records on every station the towns its supply area reaches (for logs and the PowerChanged event).
*/
if (toUpper _type == "LINKTOWNS") exitWith
{
	_params params [["_towns", createHashMap, [createHashMap]]];

	{
		private _station = _y;
		_station set ["towns", (keys _towns) select {
			((_towns get _x) get "area") params ["_centre", "_a", "_b"];
			((_station get "position") distance2D _centre) <= ((_station get "radius") + (_a max _b))
		}];
	} forEach (["GetStations"] call SAEF_CIVP_fnc_Power);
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

	Keeps the station records.
*/
if (toUpper _type == "SETSTATIONS") exitWith
{
	_params params [["_stations", createHashMap, [createHashMap]]];

	missionNamespace setVariable ["SAEF_CIVP_PowerStations", _stations];
};

/*
	--------------
	-- GETZONES --
	--------------

	Any machine. Returns the published supply areas: [position ASL, radius, powered] each.
*/
if (toUpper _type == "GETZONES") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_PowerZones", []]
};

/*
	-----------------
	-- ISPOWEREDAT --
	-----------------

	Any machine. True when a working station's supply area holds the position, or no station's does. Pass
	the zones to skip looking them up (a client checking many houses).
*/
if (toUpper _type == "ISPOWEREDAT") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_zones", nil, [[]]]];

	if (isNil "_zones") then { _zones = ["GetZones"] call SAEF_CIVP_fnc_Power };

	private _covering = _zones select { (_position distance2D (_x select 0)) <= (_x select 1) };
	_covering isEqualTo [] || { (_covering findIf { _x select 2 }) >= 0 }
};

/*
	---------------
	-- ISPOWERED --
	---------------

	Any machine. True when the town's centre has power.
*/
if (toUpper _type == "ISPOWERED") exitWith
{
	_params params [["_townId", "", [""]]];

	private _area = (["GetAreas"] call SAEF_CIVP_fnc_Town) select { (_x select 0) == _townId };
	if (_area isEqualTo []) exitWith { true };

	["IsPoweredAt", [((_area select 0) select 1) select 0]] call SAEF_CIVP_fnc_Power
};

/*
	--------------
	-- GETSTATE --
	--------------

	Any machine. Returns the published town state: town id to [threat, powered at its centre].
*/
if (toUpper _type == "GETSTATE") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_TownState", createHashMap]
};

/*
	-----------
	-- CHECK --
	-----------

	Owner, every tick. Takes down a station when any power object of its cluster is destroyed or at least
	half damaged.
*/
if (toUpper _type == "CHECK") exitWith
{
	{
		private _damaged = (_y get "cluster") findIf { !(alive _x) || { (damage _x) >= 0.5 } };
		if ((_y get "powered") && { _damaged >= 0 }) then
		{
			private _object = (_y get "cluster") select _damaged;
			private _name = [typeOf _object, (getModelInfo _object) select 0] select ((typeOf _object) == "");
			["SetPowered", [_x, false, format ["%1 damaged", _name]]] call SAEF_CIVP_fnc_Power;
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
	[_scriptTag, 0, ["[SETPOWERED] %1 %2 (%3), towns %4", _stationId, ["off", "on"] select _powered, _reason, _station get "towns"]]
		call RS_fnc_LoggingHelper;

	["PublishState"] call SAEF_CIVP_fnc_Power;
	["SAEF_CIVP_PowerChanged", [_stationId, _powered, _station get "towns"]] call CBA_fnc_globalEvent;
};

/*
	------------------
	-- PUBLISHSTATE --
	------------------

	Owner. Publishes the supply areas when they changed, then [threat, powered] for every town, to every
	machine.
*/
if (toUpper _type == "PUBLISHSTATE") exitWith
{
	private _zones = (values (["GetStations"] call SAEF_CIVP_fnc_Power)) apply {
		[_x get "position", _x get "radius", _x get "powered"]
	};
	if (_zones isNotEqualTo (["GetZones"] call SAEF_CIVP_fnc_Power)) then
	{
		missionNamespace setVariable ["SAEF_CIVP_PowerZones", _zones, true];
	};

	private _state = createHashMap;
	{
		(_y get "area") params ["_centre"];
		_state set [_x, [_y get "threat", ["IsPoweredAt", [_centre, _zones]] call SAEF_CIVP_fnc_Power]];
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	missionNamespace setVariable ["SAEF_CIVP_TownState", _state, true];
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
