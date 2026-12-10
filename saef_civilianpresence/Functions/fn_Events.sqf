/**
	@namespace SAEF_CIVP
	@class Events
	@method SAEF_CIVP_fnc_Events
	@file fn_Events.sqf
	@summary Mission-wide handlers: Init, Fired, Killed, ThreatChanged, PowerChanged, BuildingChanged

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Init"] call SAEF_CIVP_fnc_Events;```
**/

/*
	fn_Events.sqf

	Description:
		The server starts it on every machine, joining players included, once it has published the town
		areas (SAEF_CIVP_TownAreas), so only in missions with civilian presence. It reports incidents near
		towns for the units local to this machine:

			FiredMan		(CBA class event, every man) a bullet is a shot, at most one every 15 s per unit;
							anything else (grenades, rockets, shells) is an explosion where it goes off
			EntityKilled	a man killed is a death (a civilian's is a civilianDeath), a vehicle an explosion

		Every machine also follows SAEF_CIVP_ThreatChanged and SAEF_CIVP_PowerChanged: the server keeps its
		copy of the towns and stations up to date (for failover) and redraws the debug markers. The server
		clears ZEI furniture out of buildings that become ruins (BuildingChanged), and every player starts
		the town ambience (SAEF_CIVP_fnc_Ambience).

	How to Call:
		["Init"] remoteExecCall ["SAEF_CIVP_fnc_Events", 0, "SAEF_CIVP_Events"];	// server, from Manager Init
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Events";
private _gridCell = 100;

/*
	----------
	-- INIT --
	----------

	Adds the handlers, once.
*/
if (toUpper _type == "INIT") exitWith
{
	if (missionNamespace getVariable ["SAEF_CIVP_EventsAdded", false]) exitWith {};
	missionNamespace setVariable ["SAEF_CIVP_EventsAdded", true];

	["CAManBase", "FiredMan", { ["Fired", _this] call SAEF_CIVP_fnc_Events }] call CBA_fnc_addClassEventHandler;
	addMissionEventHandler ["EntityKilled", { ["Killed", _this] call SAEF_CIVP_fnc_Events }];
	["SAEF_CIVP_ThreatChanged", { ["ThreatChanged", _this] call SAEF_CIVP_fnc_Events }] call CBA_fnc_addEventHandler;
	["SAEF_CIVP_PowerChanged", { ["PowerChanged", _this] call SAEF_CIVP_fnc_Events }] call CBA_fnc_addEventHandler;

	if (isServer) then
	{
		addMissionEventHandler ["BuildingChanged", { ["BuildingChanged", _this] call SAEF_CIVP_fnc_Events }];
	};

	if (hasInterface) then { ["Start"] spawn SAEF_CIVP_fnc_Ambience };
};

/*
	-----------
	-- FIRED --
	-----------

	FiredMan, for local units only.
*/
if (toUpper _type == "FIRED") exitWith
{
	_params params ["_unit", "", "", "", "_ammo", "", "_projectile"];

	if (!local _unit) exitWith {};

	private _simulation = toLower (getText (configFile >> "CfgAmmo" >> _ammo >> "simulation"));
	if (_simulation in ["shotsmoke", "shotsmokex", "shotilluminating", "shotcm", "shotnvgmarker", "shotdirectionalbomb", "shotmine", "shotboundingmine"]) exitWith {};

	if (_simulation in ["shotbullet", "shotspread"]) exitWith
	{
		if ((time - (_unit getVariable ["SAEF_CIVP_LastShot", -100])) < 15) exitWith {};
		_unit setVariable ["SAEF_CIVP_LastShot", time];
		["Report", [getPosASL _unit, "shot"]] call SAEF_CIVP_fnc_Threat;
	};

	if (!isNull _projectile) then
	{
		_projectile addEventHandler ["Explode", {
			params ["", "_position"];
			["Report", [_position, "explosion"]] call SAEF_CIVP_fnc_Threat;
		}];
	};
};

/*
	------------
	-- KILLED --
	------------

	EntityKilled, for local entities only.
*/
if (toUpper _type == "KILLED") exitWith
{
	_params params ["_entity"];

	if (!local _entity) exitWith {};

	if (_entity isKindOf "CAManBase") exitWith
	{
		private _isCivilian = (getNumber ((configOf _entity) >> "side")) == 3;
		["Report", [getPosASL _entity, ["death", "civilianDeath"] select _isCivilian]] call SAEF_CIVP_fnc_Threat;
	};

	if (_entity isKindOf "AllVehicles") then
	{
		["Report", [getPosASL _entity, "explosion"]] call SAEF_CIVP_fnc_Threat;
	};
};

/*
	------------------
	-- POWERCHANGED --
	------------------

	Every machine. Others than the owner copy the station's state (the server keeps it for failover).
*/
if (toUpper _type == "POWERCHANGED") exitWith
{
	_params params ["_stationId", "_powered"];

	if (!(missionNamespace getVariable ["SAEF_CIVP_Running", false])) then
	{
		private _station = (["GetStations"] call SAEF_CIVP_fnc_Power) getOrDefault [_stationId, createHashMap];
		if ((count _station) > 0) then { _station set ["powered", _powered] };
	};
};

/*
	----------------------
	-- SIMPLEOBJECTGRID --
	----------------------

	Server. Returns the mission's simple objects (the ZEI furniture baked in Eden) in 100 m cells, built on
	the first call: [cell x, cell y] to an array of objects.
*/
if (toUpper _type == "SIMPLEOBJECTGRID") exitWith
{
	private _grid = missionNamespace getVariable "SAEF_CIVP_SimpleObjectGrid";
	if (!isNil "_grid") exitWith { _grid };

	_grid = createHashMap;
	{
		(getPosASL _x) params ["_px", "_py"];
		private _cell = [floor (_px / _gridCell), floor (_py / _gridCell)];
		private _objects = _grid getOrDefault [_cell, []];
		_objects pushBack _x;
		_grid set [_cell, _objects];
	} forEach (allSimpleObjects []);

	missionNamespace setVariable ["SAEF_CIVP_SimpleObjectGrid", _grid];
	_grid
};

/*
	---------------------
	-- BUILDINGCHANGED --
	---------------------

	Server. A building turned into a ruin: deletes the simple objects inside it (the ZEI furniture baked in
	Eden), so they don't float in the rubble. Only the grid cells the building covers are searched.
*/
if (toUpper _type == "BUILDINGCHANGED") exitWith
{
	_params params ["_from", "", "_isRuin"];

	if (!_isRuin || { isNull _from }) exitWith {};

	(boundingBoxReal _from) params ["_min", "_max", "_radius"];
	(getPosASL _from) params ["_bx", "_by"];
	private _grid = ["SimpleObjectGrid"] call SAEF_CIVP_fnc_Events;

	private _inside = [];
	for "_cx" from (floor ((_bx - _radius) / _gridCell)) to (floor ((_bx + _radius) / _gridCell)) do
	{
		for "_cy" from (floor ((_by - _radius) / _gridCell)) to (floor ((_by + _radius) / _gridCell)) do
		{
			private _objects = (_grid getOrDefault [[_cx, _cy], []]) select { !isNull _x };
			_inside append (_objects select {
				(_x distance _from) < _radius && {
					private _local = _from worldToModel (ASLToAGL (getPosASL _x));
					(_local select 0) >= (_min select 0) && { (_local select 0) <= (_max select 0) }
						&& { (_local select 1) >= (_min select 1) } && { (_local select 1) <= (_max select 1) }
				}
			});
			_grid set [[_cx, _cy], _objects - _inside];
		};
	};

	{ deleteVehicle _x } forEach _inside;
	[_scriptTag, 4, ["[BUILDINGCHANGED] %1 is a ruin, removed %2 interior objects", typeOf _from, count _inside]] call RS_fnc_LoggingHelper;
};

/*
	-------------------
	-- THREATCHANGED --
	-------------------

	Every machine. The owner already has the new level; others with town records copy it.
*/
if (toUpper _type == "THREATCHANGED") exitWith
{
	_params params ["_townId", "_old", "_new"];

	if (!(missionNamespace getVariable ["SAEF_CIVP_Running", false])) then
	{
		private _town = ["Get", [_townId]] call SAEF_CIVP_fnc_Town;
		if ((count _town) > 0) then { _town set ["threat", _new] };
	};

	["DrawTowns"] call SAEF_CIVP_fnc_Debug;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
