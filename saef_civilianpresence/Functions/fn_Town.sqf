/**
	@namespace SAEF_CIVP
	@class Town
	@method SAEF_CIVP_fnc_Town
	@file fn_Town.sqf
	@summary Town records: Register, Get, GetAll, PublishAreas, GetAreas, DamageHouses

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```private _town = ["Get", ["Kavala"]] call SAEF_CIVP_fnc_Town;```
**/

/*
	fn_Town.sqf

	Description:
		Owns the town records in SAEF_CIVP_Towns (town id to HashMap):

			id, name		the Town module's name (made unique), used as the id
			area			[centre, a, b, angle, isRectangle], for inArea
			threat			the current threat level, never below the master module's minimum
			evacuated		set once the town's residents left out of sight at threat 3 (Manager Tick),
							cleared when the threat changes
			curfew, work	[start hour, end hour], the Town module's values or the master module's
			station			the id of the power station the town is synced to, or ""
			homes			place records: kind, building, position (ASL), residents, garage, and residentIds
							once populated (SAEF_CIVP_fnc_Resident)
			workplaces		place records: kind, building, position, workers, open, close
			leisure			place records: kind, building, position, open, close

		A place module belongs to the town whose area holds it, or the nearest town within 300 m.

		Every machine has the town areas, 150 m wider, as SAEF_CIVP_TownAreas ([town id, area] each), so
		it can report incidents near a town (SAEF_CIVP_fnc_Threat) and run the ambience near one.

	How to Call:
		["Get", [_townId]] call SAEF_CIVP_fnc_Town;
		["GetAll"] call SAEF_CIVP_fnc_Town;
		["GetAreas"] call SAEF_CIVP_fnc_Town;		// any machine
		["DamageHouses", [_damageModules]] call SAEF_CIVP_fnc_Town;	// server, at mission start
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Town";

/*
	---------
	-- GET --
	---------

	Returns the town's record, or an empty HashMap when there is no such town.
*/
if (toUpper _type == "GET") exitWith
{
	_params params [["_id", "", [""]]];

	(["GetAll"] call SAEF_CIVP_fnc_Town) getOrDefault [_id, createHashMap]
};

/*
	------------
	-- GETALL --
	------------

	Returns the HashMap of every town record.
*/
if (toUpper _type == "GETALL") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_Towns", createHashMap]
};

/*
	------------------
	-- PUBLISHAREAS --
	------------------

	Server. Publishes every town's area, 150 m wider, to every machine.
*/
if (toUpper _type == "PUBLISHAREAS") exitWith
{
	private _areas = [];
	{
		(_y get "area") params ["_centre", "_a", "_b", "_angle", "_isRectangle"];
		_areas pushBack [_x, [_centre, _a + 150, _b + 150, _angle, _isRectangle]];
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	missionNamespace setVariable ["SAEF_CIVP_TownAreas", _areas, true];
};

/*
	------------------
	-- DAMAGEHOUSES --
	------------------

	Server. Damages or destroys the building nearest to each Civilian Damage module (within 15 m), without
	effects. Damaged: every window and about half the wall sections (hit points with "glass" or "hitzone"
	in their name) are broken. Destroyed: the building becomes its ruin. Returns the number of buildings.
*/
if (toUpper _type == "DAMAGEHOUSES") exitWith
{
	_params params [["_modules", [], [[]]]];

	private _count = 0;
	{
		private _state = _x getVariable ["State", 1];
		private _building = (nearestObjects [getPosATL _x, ["House", "Building"], 15]) param [0, objNull];

		if (!isNull _building) then
		{
			if (_state == 2) then
			{
				_building setDamage [1, false];
			}
			else
			{
				(getPosATL _building) params ["_bx", "_by"];
				private _seed = ((floor _bx) * 3 + (floor _by) * 7) mod 65537;
				{
					private _name = toLower _x;
					private _wall = "hitzone" in _name;
					if (_wall) then
					{
						(["Random", [_seed]] call SAEF_CIVP_fnc_Resident) params ["_roll", "_next"];
						_seed = _next;
						_wall = _roll < 0.5;
					};

					if ("glass" in _name || { _wall }) then { _building setHitPointDamage [_x, 1, false] };
				} forEach ((getAllHitPointsDamage _building) param [0, []]);
			};
			_count = _count + 1;
		};
	} forEach _modules;

	if (_count > 0) then
	{
		[_scriptTag, 3, ["[DAMAGEHOUSES] %1 houses damaged or destroyed", _count]] call RS_fnc_LoggingHelper;
	};
	_count
};

/*
	--------------
	-- GETAREAS --
	--------------

	Any machine. Returns the published town areas: [town id, area 150 m wider] each.
*/
if (toUpper _type == "GETAREAS") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_TownAreas", []]
};

/*
	--------------
	-- REGISTER --
	--------------

	Builds the town records from the Town modules and the place modules, and stores them. Returns them.
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params ["_townModules", "_homeModules", "_workplaceModules", "_leisureModules", "_stations"];

	private _settings = ["GetSettings"] call SAEF_CIVP_fnc_Manager;
	private _minimumThreat = _settings getOrDefault ["minimumThreat", 0];
	private _hours = {
		params ["_value", "_settingName", "_default"];
		[_value, _settings getOrDefault [_settingName, _default]] select (_value < 0)
	};

	private _towns = createHashMap;
	{
		private _module = _x;
		private _name = _module getVariable ["TownName", ""];
		if (_name == "") then { _name = format ["Town %1", _forEachIndex + 1] };
		private _id = _name;
		if (_id in _towns) then { _id = format ["%1 %2", _name, _forEachIndex + 1] };

		(_module getVariable ["objectArea", [200, 200, 0, false, -1]]) params ["_a", "_b", ["_angle", 0], ["_isRectangle", false]];
		private _centre = (getPosASL _module) select [0, 2];

		private _syncedStation = (synchronizedObjects _module) select { (typeOf _x) == "SAEF_ModuleCivilianPowerStation" };
		private _stationId = "";
		if (_syncedStation isNotEqualTo []) then
		{
			private _stationModule = _syncedStation select 0;
			{ if ((_y get "module") isEqualTo _stationModule) exitWith { _stationId = _x } } forEach _stations;
		};

		_towns set [_id, createHashMapFromArray [
			["id", _id],
			["name", _name],
			["area", [_centre + [0], _a, _b, _angle, _isRectangle]],
			["threat", (_module getVariable ["StartThreatLevel", 0]) max _minimumThreat],
			["curfew", [
				[_module getVariable ["CurfewStart", -1], "curfewStart", 21] call _hours,
				[_module getVariable ["CurfewEnd", -1], "curfewEnd", 6] call _hours
			]],
			["work", [
				[_module getVariable ["WorkStart", -1], "workStart", 8] call _hours,
				[_module getVariable ["WorkEnd", -1], "workEnd", 17] call _hours
			]],
			["station", _stationId],
			["homes", []],
			["workplaces", []],
			["leisure", []]
		]];
	} forEach _townModules;

	// The town whose area holds the position, else the nearest town centre within 300 m, else ""
	private _townAt = {
		params ["_position"];
		private _found = "";
		private _nearestDistance = 300;
		{
			private _area = _y get "area";
			if (_position inArea _area) exitWith { _found = _x };

			private _distance = _position distance2D (_area select 0);
			if (_distance < _nearestDistance) then { _found = _x; _nearestDistance = _distance };
		} forEach _towns;
		_found
	};

	// The nearest building with building positions within 15 m of the module
	private _buildingAt = {
		params ["_position"];
		(nearestObjects [ASLToAGL _position, ["House", "Building"], 15]) select { (_x buildingPos -1) isNotEqualTo [] } param [0, objNull]
	};

	private _unassigned = 0;
	private _addPlace = {
		params ["_module", "_listName", "_attributes"];
		private _position = getPosASL _module;
		private _townId = [_position] call _townAt;
		if (_townId == "") exitWith { _unassigned = _unassigned + 1 };

		private _place = createHashMapFromArray ([
			["kind", _listName],
			["building", [_position] call _buildingAt],
			["position", _position]
		] + _attributes);

		((_towns get _townId) get _listName) pushBack _place;
	};

	{
		[_x, "homes", [
			["residents", (_x getVariable ["Residents", 1]) max 0],
			["garage", _x getVariable ["Garage", false]]
		]] call _addPlace;
	} forEach _homeModules;

	{
		[_x, "workplaces", [
			["workers", (_x getVariable ["Workers", 2]) max 0],
			["open", _x getVariable ["OpenHour", -1]],
			["close", _x getVariable ["CloseHour", -1]]
		]] call _addPlace;
	} forEach _workplaceModules;

	{
		[_x, "leisure", [
			["open", _x getVariable ["OpenHour", 10]],
			["close", _x getVariable ["CloseHour", 22]]
		]] call _addPlace;
	} forEach _leisureModules;

	if (_unassigned > 0) then
	{
		[_scriptTag, 2, ["[REGISTER] %1 place modules are not inside or near any Civilian Town and were skipped", _unassigned]]
			call RS_fnc_LoggingHelper;
	};

	missionNamespace setVariable ["SAEF_CIVP_Towns", _towns];
	_towns
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
