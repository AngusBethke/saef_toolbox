/**
	@namespace SAEF_CIVP
	@class Vehicle
	@method SAEF_CIVP_fnc_Vehicle
	@file fn_Vehicle.sqf
	@summary Household cars, civilian drivers and roadblocks: Update, HouseholdCar, StartDriving, Route, roadblocks

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["AddRoadblock", ["checkpoint_1", getPosASL _gate, 40]] call SAEF_CIVP_fnc_Vehicle;```
**/

/*
	fn_Vehicle.sqf

	Description:
		Owner. A home with a garage (its Home module's Garage box) has a household car, parked by the
		garage while a player is near the town and removed again when nobody is. A car that is destroyed,
		moved or taken by someone else is lost to the household.

		When a town evacuates, the first resident of a household with a car walks to it and drives off to
		the evacuation target; the rest of the household rides along (they are gone with the car). Drivers
		are AI units in their own civilian group, since agents don't drive reliably, and follow a path from
		calculatePath. A path through a roadblock stops 30 m short of it, waits 30-90 seconds as at a
		checkpoint, then carries on. A driver nobody is near any more is gone for good.

		Roadblocks: markers whose names start with "civ_roadblock" (their area, or 30 m for an icon), and
		any added with AddRoadblock (for example by an insurgency checkpoint).

		Home record keys: car (the parked car), carState ("parked", "driving" or "lost"), parking
		([ATL position, direction] or [] when there is no room).
		SAEF_CIVP_Drivers: resident id to driver record (driver, car, destination, path, phase, waitUntil,
		passed roadblocks).

	How to Call:
		["Update", [_activeTownIds]] call SAEF_CIVP_fnc_Vehicle;		// every tick
		["AddRoadblock", [_id, _positionASL, _radius]] call SAEF_CIVP_fnc_Vehicle;
		["RemoveRoadblock", [_id]] call SAEF_CIVP_fnc_Vehicle;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Vehicle";
private _checkpointMargin = 30;

/*
	------------------
	-- ADDROADBLOCK --
	------------------

	Owner. Adds or moves a roadblock drivers stop at.
*/
if (toUpper _type == "ADDROADBLOCK") exitWith
{
	_params params [["_id", "", [""]], ["_position", [0, 0, 0], [[]]], ["_radius", 30, [0]]];

	private _roadblocks = missionNamespace getVariable ["SAEF_CIVP_Roadblocks", createHashMap];
	_roadblocks set [_id, [_position, _radius]];
	missionNamespace setVariable ["SAEF_CIVP_Roadblocks", _roadblocks];
};

/*
	---------------------
	-- REMOVEROADBLOCK --
	---------------------

	Owner. Removes a roadblock added with AddRoadblock.
*/
if (toUpper _type == "REMOVEROADBLOCK") exitWith
{
	_params params [["_id", "", [""]]];

	(missionNamespace getVariable ["SAEF_CIVP_Roadblocks", createHashMap]) deleteAt _id;
};

/*
	-------------------
	-- GETROADBLOCKS --
	-------------------

	Returns a HashMap of roadblock id to [position ASL, radius]: the added ones and the civ_roadblock markers.
*/
if (toUpper _type == "GETROADBLOCKS") exitWith
{
	private _roadblocks = +(missionNamespace getVariable ["SAEF_CIVP_Roadblocks", createHashMap]);
	{
		if ((toLower _x) find "civ_roadblock" == 0) then
		{
			private _size = getMarkerSize _x;
			private _radius = [30, (_size select 0) max (_size select 1)] select ((markerShape _x) in ["ELLIPSE", "RECTANGLE"]);
			_roadblocks set [_x, [AGLToASL (getMarkerPos _x), _radius]];
		};
	} forEach allMapMarkers;

	_roadblocks
};

/*
	-------------
	-- PARKING --
	-------------

	Returns [ATL position, direction] for the home's car by its garage, or [] when there is no garage or
	no room. Found once per home.
*/
if (toUpper _type == "PARKING") exitWith
{
	_params params [["_home", createHashMap, [createHashMap]], ["_carClass", "", [""]]];

	if ("parking" in _home) exitWith { _home get "parking" };

	private _roles = missionNamespace getVariable ["SAEF_CIVP_Roles", createHashMap];
	if ((count _roles) == 0) then
	{
		_roles = (["GetTerrain"] call SAEF_CIVP_fnc_Config) get "roles";
		missionNamespace setVariable ["SAEF_CIVP_Roles", _roles];
	};

	private _garages = (nearestObjects [ASLToAGL (_home get "position"), ["House", "Building"], 25])
		select { (["ClassifyBuilding", [_x, _roles]] call SAEF_CIVP_fnc_Config) == "garage" };

	private _parking = [];
	if (_garages isNotEqualTo []) then
	{
		private _garage = _garages select 0;
		private _position = (getPosATL _garage) findEmptyPosition [0, 15, _carClass];
		if (_position isNotEqualTo []) then { _parking = [_position, getDir _garage] };
	};

	_home set ["parking", _parking];
	_parking
};

/*
	------------------
	-- HOUSEHOLDCAR --
	------------------

	Returns the resident's household car when it is parked and drivable, else objNull.
*/
if (toUpper _type == "HOUSEHOLDCAR") exitWith
{
	_params params [["_resident", createHashMap, [createHashMap]]];

	private _home = _resident get "home";
	private _car = _home getOrDefault ["car", objNull];
	if ((_home getOrDefault ["carState", "parked"]) != "parked" || { !(canMove _car) }) exitWith { objNull };
	_car
};

/*
	------------
	-- UPDATE --
	------------

	Owner, every tick. Parks or removes the household cars and steps every driver.
*/
if (toUpper _type == "UPDATE") exitWith
{
	_params params [["_activeTowns", [], [[]]]];

	private _population = ["GetSetting", ["population", ""]] call SAEF_CIVP_fnc_Manager;
	if (_population == "") then { _population = (["GetTerrain"] call SAEF_CIVP_fnc_Config) getOrDefault ["population", "Default"] };
	private _carClasses = missionNamespace getVariable ["SAEF_CIVP_CarClasses", []];
	if (_carClasses isEqualTo []) then
	{
		_carClasses = ["GetPopulation", [_population, "vehicles"]] call SAEF_CIVP_fnc_Config;
		missionNamespace setVariable ["SAEF_CIVP_CarClasses", _carClasses];
	};

	private _players = ["Players"] call SAEF_CIVP_fnc_Agent;
	private _created = 0;

	{
		private _active = _x in _activeTowns;
		{
			private _home = _x;
			if ((_home get "garage") && { (_home getOrDefault ["carState", "parked"]) == "parked" } && { _carClasses isNotEqualTo [] }) then
			{
				(_home get "position") params ["_hx", "_hy"];
				private _carClass = _carClasses select (((floor _hx) + (floor _hy)) mod (count _carClasses));
				private _car = _home getOrDefault ["car", objNull];
				private _parking = ["Parking", [_home, _carClass]] call SAEF_CIVP_fnc_Vehicle;

				private _taken = !isNull _car && {
					!(alive _car) || { (crew _car) isNotEqualTo [] } || { (_car distance2D (_parking select 0)) > 15 }
				};

				if (_taken) then
				{
					_home set ["carState", "lost"];
					_home set ["car", objNull];
				}
				else
				{
					if (_active && { isNull _car } && { _parking isNotEqualTo [] } && { _created < 4 }) then
					{
						_car = createVehicle [_carClass, _parking select 0, [], 0, "NONE"];
						_car setDir (_parking select 1);
						_car setFuel (0.3 + random 0.7);
						_car setVariable ["SAEF_CIVP_HouseholdCar", true, true];
						_home set ["car", _car];
						_created = _created + 1;
					};

					if (!_active && { !isNull _car } && { (_players findIf { (_x distance _car) < 300 }) < 0 }) then
					{
						deleteVehicle _car;
						_home set ["car", objNull];
					};
				};
			};
		} forEach (_y get "homes");
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	{
		["UpdateDriver", [_x]] call SAEF_CIVP_fnc_Vehicle;
	} forEach (keys (missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap]));
};

/*
	------------
	-- REMOVE --
	------------

	Owner, on Stop. Deletes every parked household car and every driver with its car.
*/
if (toUpper _type == "REMOVE") exitWith
{
	{
		{
			deleteVehicle (_x getOrDefault ["car", objNull]);
			_x set ["car", objNull];
		} forEach (_y get "homes");
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	private _drivers = missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap];
	{
		private _group = group (_y get "driver");
		deleteVehicle (_y get "car");
		deleteVehicle (_y get "driver");
		deleteGroup _group;
	} forEach _drivers;
	missionNamespace setVariable ["SAEF_CIVP_Drivers", createHashMap];
};

/*
	------------------
	-- STARTDRIVING --
	------------------

	Owner. The resident's agent sits in its household car: swaps it for an AI driver, takes the household
	along and asks for a path to the destination (ASL).
*/
if (toUpper _type == "STARTDRIVING") exitWith
{
	_params params [["_id", "", [""]], ["_car", objNull, [objNull]], ["_destination", [0, 0, 0], [[]]]];

	private _resident = ["Get", [_id]] call SAEF_CIVP_fnc_Resident;
	private _home = _resident get "home";
	private _agent = ["Get", [_id]] call SAEF_CIVP_fnc_Agent;

	(["GetAll"] call SAEF_CIVP_fnc_Agent) deleteAt _id;
	if (!isNull _agent) then { _car deleteVehicleCrew _agent };

	private _group = createGroup [civilian, true];
	private _driver = _group createUnit [_resident get "unitClass", getPosATL _car, [], 0, "CAN_COLLIDE"];
	_driver moveInDriver _car;
	_driver setVariable ["SAEF_CIVP_ResidentId", _id, true];
	_group setBehaviourStrong "CARELESS";
	_group setCombatMode "BLUE";
	_group setSpeedMode "NORMAL";
	_driver addEventHandler ["Killed", {
		params ["_unit"];
		private _residentId = _unit getVariable ["SAEF_CIVP_ResidentId", ""];
		(missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap]) deleteAt _residentId;
		["Lose", [_residentId, "dead"]] call SAEF_CIVP_fnc_Resident;
	}];

	_resident set ["state", "driving"];
	_home set ["carState", "driving"];
	_home set ["car", objNull];

	// The rest of the household rides along, unless they are already out walking
	private _agents = ["GetAll"] call SAEF_CIVP_fnc_Agent;
	{
		if (_x != _id && { (_y get "home") isEqualTo _home } && { (_y get "state") == "alive" } && { !(_x in _agents) }) then
		{
			["Lose", [_x, "evacuated"]] call SAEF_CIVP_fnc_Resident;
		};
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Resident);

	private _drivers = missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Drivers", _drivers];
	_drivers set [_id, createHashMapFromArray [
		["driver", _driver], ["car", _car], ["destination", _destination],
		["path", []], ["phase", "routing"], ["waitUntil", 0], ["passed", []]
	]];

	private _pathFinder = calculatePath ["car", "CARELESS", getPosATL _car, ASLToAGL _destination];
	_pathFinder setVariable ["SAEF_CIVP_ResidentId", _id];
	_pathFinder addEventHandler ["PathCalculated", {
		params ["_pathFinder", "_path"];
		if (_pathFinder getVariable ["SAEF_CIVP_Routed", false]) exitWith {};
		_pathFinder setVariable ["SAEF_CIVP_Routed", true];

		["Route", [_pathFinder getVariable ["SAEF_CIVP_ResidentId", ""], _path]] call SAEF_CIVP_fnc_Vehicle;
		deleteVehicle _pathFinder;
	}];
};

/*
	-----------
	-- ROUTE --
	-----------

	Owner. Drives the path, or the part of it up to 30 m before the first roadblock not yet passed.
*/
if (toUpper _type == "ROUTE") exitWith
{
	_params params [["_id", "", [""]], ["_path", [], [[]]]];

	private _record = (missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap]) getOrDefault [_id, createHashMap];
	if ((count _record) == 0 || { _path isEqualTo [] }) exitWith {};

	private _passed = _record get "passed";
	private _stopIndex = -1;
	private _roadblockId = "";
	{
		private _roadblock = _x;
		_y params ["_position", "_radius"];
		if !(_roadblock in _passed) then
		{
			private _index = _path findIf { (_x distance2D _position) < (_radius + _checkpointMargin) };
			if (_index >= 0 && { _stopIndex < 0 || { _index < _stopIndex } }) then
			{
				_stopIndex = _index;
				_roadblockId = _roadblock;
			};
		};
	} forEach (["GetRoadblocks"] call SAEF_CIVP_fnc_Vehicle);

	private _car = _record get "car";
	if (_stopIndex < 0) exitWith
	{
		_record set ["path", []];
		_record set ["phase", "driving"];
		_car setDriveOnPath _path;
	};

	_passed pushBack _roadblockId;
	_record set ["path", _path select [_stopIndex]];
	_record set ["phase", "checkpoint"];
	_record set ["stop", _path select ((_stopIndex - 1) max 0)];
	_car setDriveOnPath (_path select [0, _stopIndex max 1]);
};

/*
	------------------
	-- UPDATEDRIVER --
	------------------

	Owner, every tick. Waits at checkpoints, carries on, and ends the drive: gone for good when no player
	is near or once it arrives out of sight; a driver left without a car just stays until nobody is near.
*/
if (toUpper _type == "UPDATEDRIVER") exitWith
{
	_params params [["_id", "", [""]]];

	private _drivers = missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap];
	private _record = _drivers getOrDefault [_id, createHashMap];
	if ((count _record) == 0) exitWith {};

	private _driver = _record get "driver";
	private _car = _record get "car";
	private _range = ["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager;
	private _position = getPosASL ([_driver, _car] select (alive _car));
	private _nearPlayer = ((["Players"] call SAEF_CIVP_fnc_Agent) findIf { (_x distance _position) < _range }) >= 0;
	private _arrived = (_position distance2D (_record get "destination")) < 50
		&& { ["Hidden", [_position, 50, _car]] call SAEF_CIVP_fnc_Agent };

	if (!alive _driver) exitWith { _drivers deleteAt _id };

	if (!_nearPlayer || { _arrived }) exitWith
	{
		if (alive _car && { (crew _car) isEqualTo [_driver] }) then { deleteVehicle _car };
		private _group = group _driver;
		deleteVehicle _driver;
		deleteGroup _group;
		_drivers deleteAt _id;
		["Lose", [_id, "evacuated"]] call SAEF_CIVP_fnc_Resident;
	};

	private _phase = _record get "phase";
	if (_phase == "checkpoint" && { (_car distance2D (_record get "stop")) < 20 }) exitWith
	{
		_record set ["phase", "waiting"];
		_record set ["waitUntil", time + 30 + random 60];
	};

	if (_phase == "waiting" && { time >= (_record get "waitUntil") }) then
	{
		["Route", [_id, _record get "path"]] call SAEF_CIVP_fnc_Vehicle;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
