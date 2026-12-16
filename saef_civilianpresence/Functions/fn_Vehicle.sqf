/**
	@namespace SAEF_CIVP
	@class Vehicle
	@method SAEF_CIVP_fnc_Vehicle
	@file fn_Vehicle.sqf
	@summary Household cars, civilian drivers, roadblocks and checkpoints: Update, StartDriving, routing, barriers

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["AddCheckpoint", ["checkpoint_1", getPosASL _gate, 40]] call SAEF_CIVP_fnc_Vehicle;```
**/

/*
	fn_Vehicle.sqf

	Description:
		Owner. A home with a garage (its Home module's Garage box) has a household car, parked by the
		garage while a player is near the town and removed again when nobody is. A car that is destroyed,
		moved or taken by someone else is lost to the household.

		When a town evacuates, the first resident of a household with a car walks to it and drives off to
		the evacuation target; the rest of the household rides along (they are gone with the car). Drivers
		are AI units in their own civilian group, since agents don't drive reliably, and follow paths from
		calculatePath. A driver nobody is near any more is gone for good.

		Roadblocks can't be passed: a path through one is replaced by a detour through a point 300, 600 or
		1000 m to either side (two legs, both clear of roadblocks). Without a detour the household tries the
		next nearest town once, and otherwise drives up to the roadblock and stays.
		Checkpoints can be passed: the car stops 30 m short, waits 30-90 seconds, then drives through.

		Both are markers (civ_roadblock... and civ_checkpoint..., their area or 30 m for an icon) or added
		with AddRoadblock / AddCheckpoint (for example by an insurgency checkpoint).

		Home record keys: car (the parked car), carState ("parked", "driving" or "lost"), parking
		([ATL position, direction] or [] when there is no room).
		SAEF_CIVP_Drivers: resident id to driver record (driver, car, destination, phase "routing",
		"driving", "checkpoint", "waiting" or "blocked", the rest of the path, waitUntil, passed checkpoints,
		and the detour search: directPath, vias, via, leg1, retargeted).
		SAEF_CIVP_CarTowns: the inactive towns that still have parked cars, which Update keeps checking
		until players leave and the cars are removed.

	How to Call:
		["Update", [_activeTownIds]] call SAEF_CIVP_fnc_Vehicle;		// every tick
		["IsClear", [_positionATL, _direction]] call SAEF_CIVP_fnc_Vehicle;	// room for a car
		["AddRoadblock", [_id, _positionASL, _radius]] call SAEF_CIVP_fnc_Vehicle;		// owner; route around
		["AddCheckpoint", [_id, _positionASL, _radius]] call SAEF_CIVP_fnc_Vehicle;	// owner; stop and pass
		["RemoveRoadblock", [_id]] call SAEF_CIVP_fnc_Vehicle;
		["RemoveCheckpoint", [_id]] call SAEF_CIVP_fnc_Vehicle;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Vehicle";
private _checkpointMargin = 30;

/*
	----------------
	-- ADDBARRIER --
	----------------

	Owner. Adds or moves a roadblock (drivers route around it) or a checkpoint (drivers stop, wait and
	go through).
*/
if (toUpper _type == "ADDBARRIER") exitWith
{
	_params params [["_kind", "roadblock", [""]], ["_id", "", [""]], ["_position", [0, 0, 0], [[]]], ["_radius", 30, [0]]];

	private _variable = ["SAEF_CIVP_Roadblocks", "SAEF_CIVP_Checkpoints"] select (_kind == "checkpoint");
	private _barriers = missionNamespace getVariable [_variable, createHashMap];
	_barriers set [_id, [_position, _radius]];
	missionNamespace setVariable [_variable, _barriers];
};

/*
	-------------------
	-- REMOVEBARRIER --
	-------------------

	Owner. Removes a roadblock or checkpoint added with AddBarrier.
*/
if (toUpper _type == "REMOVEBARRIER") exitWith
{
	_params params [["_kind", "roadblock", [""]], ["_id", "", [""]]];

	(missionNamespace getVariable [["SAEF_CIVP_Roadblocks", "SAEF_CIVP_Checkpoints"] select (_kind == "checkpoint"), createHashMap]) deleteAt _id;
};

// Shorthands for missions and other components
if (toUpper _type == "ADDROADBLOCK") exitWith { ["AddBarrier", ["roadblock"] + _params] call SAEF_CIVP_fnc_Vehicle };
if (toUpper _type == "REMOVEROADBLOCK") exitWith { ["RemoveBarrier", ["roadblock"] + _params] call SAEF_CIVP_fnc_Vehicle };
if (toUpper _type == "ADDCHECKPOINT") exitWith { ["AddBarrier", ["checkpoint"] + _params] call SAEF_CIVP_fnc_Vehicle };
if (toUpper _type == "REMOVECHECKPOINT") exitWith { ["RemoveBarrier", ["checkpoint"] + _params] call SAEF_CIVP_fnc_Vehicle };

/*
	-----------------
	-- GETBARRIERS --
	-----------------

	Returns a HashMap of id to [position ASL, radius] of every roadblock or checkpoint: the added ones and
	the civ_roadblock / civ_checkpoint markers.
*/
if (toUpper _type == "GETBARRIERS") exitWith
{
	_params params [["_kind", "roadblock", [""]]];

	private _isCheckpoint = _kind == "checkpoint";
	private _barriers = +(missionNamespace getVariable [["SAEF_CIVP_Roadblocks", "SAEF_CIVP_Checkpoints"] select _isCheckpoint, createHashMap]);
	private _prefix = ["civ_roadblock", "civ_checkpoint"] select _isCheckpoint;
	{
		if ((toLower _x) find _prefix == 0) then
		{
			private _size = getMarkerSize _x;
			private _radius = [30, (_size select 0) max (_size select 1)] select ((markerShape _x) in ["ELLIPSE", "RECTANGLE"]);
			_barriers set [_x, [AGLToASL (getMarkerPos _x), _radius]];
		};
	} forEach allMapMarkers;

	_barriers
};

/*
	--------------
	-- CROSSING --
	--------------

	Returns [path index, barrier id] of the first point of the path within a barrier (plus the margin),
	skipping the ids given, or [-1, ""] when the path is clear.
*/
if (toUpper _type == "CROSSING") exitWith
{
	_params params [["_path", [], [[]]], ["_barriers", createHashMap, [createHashMap]], ["_skip", [], [[]]]];

	private _first = [-1, ""];
	{
		private _barrierId = _x;
		_y params ["_position", "_radius"];
		if !(_barrierId in _skip) then
		{
			private _index = _path findIf { (_x distance2D _position) < (_radius + _checkpointMargin) };
			if (_index >= 0 && { (_first select 0) < 0 || { _index < (_first select 0) } }) then { _first = [_index, _barrierId] };
		};
	} forEach _barriers;

	_first
};

/*
	-------------
	-- PARKING --
	-------------

	Returns [ATL position, direction] for the home's car by its garage, or [] when there is no garage or
	no room. Tries the roadside of the roads near the garage first (nearest first, along the road), then
	open ground next to it; every spot is checked for room (IsClear) and spots other homes took are
	skipped. Found once per home.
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
		private _garagePosition = getPosATL _garage;
		private _candidates = [];		// [distance to the garage, ATL position, direction]

		// The roadside, on the right of the direction the car faces
		{
			(getRoadInfo _x) params ["", "_width", "_isPedestrian", "", "", "", "_begin", "_end", "_isBridge"];
			private _along = _end vectorDiff _begin;
			_along set [2, 0];
			private _length = vectorMagnitude _along;

			if (!_isPedestrian && { !_isBridge } && { _length > 1 }) then
			{
				_along = vectorNormalized _along;
				private _right = [_along select 1, -(_along select 0), 0];
				private _direction = (_along select 0) atan2 (_along select 1);
				private _offset = ((_width / 2) - 1.3) max 1;

				{
					private _point = _begin vectorAdd (_along vectorMultiply (_length * _x));
					{
						_x params ["_sign", "_facing"];
						private _position = _point vectorAdd (_right vectorMultiply (_offset * _sign));
						_position set [2, 0];
						_candidates pushBack [_position distance2D _garagePosition, _position, _facing];
					} forEach [[1, _direction], [-1, _direction + 180]];
				} forEach [0.1, 0.3, 0.5, 0.7, 0.9];
			};
		} forEach (_garagePosition nearRoads 60);

		// Open ground by the garage
		private _empty = _garagePosition findEmptyPosition [4, 20, _carClass];
		if (_empty isNotEqualTo []) then
		{
			_candidates pushBack [_empty distance2D _garagePosition, [_empty select 0, _empty select 1, 0], getDir _garage];
		};

		_candidates = _candidates select { (_x select 0) <= 50 };
		_candidates sort true;

		private _taken = missionNamespace getVariable ["SAEF_CIVP_ParkingTaken", []];
		private _index = _candidates findIf {
			private _position = _x select 1;
			(_taken findIf { (_x distance2D _position) < 7 }) < 0
				&& { ["IsClear", [_position, _x select 2]] call SAEF_CIVP_fnc_Vehicle }
		};

		if (_index >= 0) then
		{
			(_candidates select _index) params ["", "_position", "_direction"];
			_parking = [_position, _direction];
			_taken pushBack _position;
			missionNamespace setVariable ["SAEF_CIVP_ParkingTaken", _taken];
		};
	};

	_home set ["parking", _parking];
	_parking
};

/*
	-------------
	-- ISCLEAR --
	-------------

	Returns true when a car fits at the ATL position facing the direction: fairly level ground, nothing
	solid across its footprint (walls, buildings, fences; lines at bumper and roof height) and no vehicle,
	object, tree, bush or rock within a few metres.
*/
if (toUpper _type == "ISCLEAR") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_direction", 0, [0]]];

	if (((surfaceNormal _position) select 2) < 0.95) exitWith { false };
	if (surfaceIsWater _position) exitWith { false };

	private _forward = [sin _direction, cos _direction, 0];
	private _right = [cos _direction, -(sin _direction), 0];
	private _corners = [[1, 1], [1, -1], [-1, -1], [-1, 1]] apply {
		(_position vectorAdd (_forward vectorMultiply (2.7 * (_x select 0)))) vectorAdd (_right vectorMultiply (1.2 * (_x select 1)))
	};

	private _blocked = false;
	{
		private _height = _x;
		private _points = _corners apply { AGLToASL [_x select 0, _x select 1, _height] };
		{
			_x params ["_from", "_to"];
			if ((lineIntersectsSurfaces [_points select _from, _points select _to, objNull, objNull, true, 1, "GEOM", "FIRE"]) isNotEqualTo []) exitWith
			{
				_blocked = true;
			};
		} forEach [[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]];
		if (_blocked) exitWith {};
	} forEach [0.4, 1.3];

	!_blocked
		&& { (nearestObjects [_position, ["Car", "Tank", "Air", "Ship", "StaticWeapon", "Thing"], 4]) isEqualTo [] }
		&& { (nearestTerrainObjects [_position, ["TREE", "SMALL TREE", "BUSH", "ROCK", "ROCKS", "WALL", "FENCE", "HIDE"], 3.5, false, true]) isEqualTo [] }
};

/*
	-----------------
	-- SPAWNPARKED --
	-----------------

	Owner. Creates the household car on its parking spot (Parking) and returns it. It can't be damaged for
	its first few seconds, so a bad landing can't blow it up.
*/
if (toUpper _type == "SPAWNPARKED") exitWith
{
	_params params [["_carClass", "", [""]], ["_parking", [], [[]]]];
	_parking params ["_position", "_direction"];

	private _car = createVehicle [_carClass, _position, [], 0, "CAN_COLLIDE"];
	_car allowDamage false;
	_car setDir _direction;
	_car setPosATL _position;
	_car setVectorUp (surfaceNormal _position);
	_car setVariable ["SAEF_CIVP_HouseholdCar", true, true];

	[_car] spawn
	{
		params ["_car"];
		sleep 5;
		if (!isNull _car) then { _car allowDamage true };
	};

	["AddToZeus", [[_car]]] call SAEF_CIVP_fnc_Manager;
	_car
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

	// Looked up once; a population without cars keeps its empty list
	private _carClasses = missionNamespace getVariable "SAEF_CIVP_CarClasses";
	if (isNil "_carClasses") then
	{
		private _population = ["GetSetting", ["population", ""]] call SAEF_CIVP_fnc_Manager;
		if (_population == "") then { _population = (["GetTerrain"] call SAEF_CIVP_fnc_Config) getOrDefault ["population", "Default"] };
		_carClasses = ["GetPopulation", [_population, "vehicles"]] call SAEF_CIVP_fnc_Config;
		missionNamespace setVariable ["SAEF_CIVP_CarClasses", _carClasses];
	};

	private _players = ["GetTrue", [false, true]] call RS_PLYR_fnc_Players;
	private _created = 0;

	// Only active towns and towns that still have parked cars; parking is worked out when a town first
	// becomes active, never for the whole map at once
	private _carTowns = missionNamespace getVariable ["SAEF_CIVP_CarTowns", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_CarTowns", _carTowns];
	private _townIds = (keys _carTowns) + (_activeTowns select { !(_x in _carTowns) });

	{
		private _townId = _x;
		private _active = _townId in _activeTowns;
		private _carsLeft = 0;
		{
			private _home = _x;
			private _car = _home getOrDefault ["car", objNull];
			if ((_home get "garage") && { (_home getOrDefault ["carState", "parked"]) == "parked" } && { _carClasses isNotEqualTo [] }
				&& { _active || { !isNull _car } }) then
			{
				(_home get "position") params ["_hx", "_hy"];
				private _carClass = _carClasses select (((floor _hx) + (floor _hy)) mod (count _carClasses));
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
						_car = ["SpawnParked", [_carClass, _parking]] call SAEF_CIVP_fnc_Vehicle;
						_car setFuel (0.3 + random 0.7);
						_home set ["car", _car];
						_created = _created + 1;
					};

					if (!_active && { !isNull _car } && { (_players findIf { (_x distance _car) < 300 }) < 0 }) then
					{
						deleteVehicle _car;
						_home set ["car", objNull];
					};

					if (!isNull (_home getOrDefault ["car", objNull])) then { _carsLeft = _carsLeft + 1 };
				};
			};
		} forEach ((["Get", [_townId]] call SAEF_CIVP_fnc_Town) getOrDefault ["homes", []]);

		if (_carsLeft > 0) then { _carTowns set [_townId, true] } else { _carTowns deleteAt _townId };
	} forEach _townIds;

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
	missionNamespace setVariable ["SAEF_CIVP_CarTowns", createHashMap];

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

	["AddToZeus", [[_driver]]] call SAEF_CIVP_fnc_Manager;

	_resident set ["state", "driving"];
	_home set ["carState", "driving"];
	_home set ["car", objNull];

	// The rest of the household rides along, unless they are already out walking
	private _agents = ["GetAll"] call SAEF_CIVP_fnc_Agent;
	private _passengers = (_home getOrDefault ["residentIds", []]) select {
		_x != _id && { ((["Get", [_x]] call SAEF_CIVP_fnc_Resident) get "state") == "alive" } && { !(_x in _agents) }
	};
	["LoseMany", [_passengers, "evacuated"]] call SAEF_CIVP_fnc_Resident;

	private _drivers = missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Drivers", _drivers];
	_drivers set [_id, createHashMapFromArray [
		["driver", _driver], ["car", _car], ["destination", _destination],
		["path", []], ["phase", "routing"], ["waitUntil", 0], ["passed", []]
	]];

	["RequestPath", [_id, getPosASL _car, _destination, "direct"]] call SAEF_CIVP_fnc_Vehicle;
};

/*
	-----------------
	-- REQUESTPATH --
	-----------------

	Owner. Asks the engine for a car path (calculatePath) and hands it to PathReady with the tag.
*/
if (toUpper _type == "REQUESTPATH") exitWith
{
	_params params [["_id", "", [""]], ["_from", [0, 0, 0], [[]]], ["_to", [0, 0, 0], [[]]], ["_tag", "direct", [""]]];

	private _pathFinder = calculatePath ["car", "CARELESS", ASLToAGL _from, ASLToAGL _to];
	_pathFinder setVariable ["SAEF_CIVP_Route", [_id, _tag]];
	_pathFinder addEventHandler ["PathCalculated", {
		params ["_pathFinder", "_path"];
		if (_pathFinder getVariable ["SAEF_CIVP_Routed", false]) exitWith {};
		_pathFinder setVariable ["SAEF_CIVP_Routed", true];

		(_pathFinder getVariable ["SAEF_CIVP_Route", ["", ""]]) params ["_id", "_tag"];
		["PathReady", [_id, _path, _tag]] call SAEF_CIVP_fnc_Vehicle;
		deleteVehicle _pathFinder;
	}];
};

/*
	---------------
	-- PATHREADY --
	---------------

	Owner. Plans the drive around roadblocks. A direct path through one tries detours through points
	300, 600 and 1000 m either side of it (snapped to a road), each as two legs that must both be clear.
	With no detour the household tries the next nearest town once; failing that it drives up to the
	roadblock and stays there.
*/
if (toUpper _type == "PATHREADY") exitWith
{
	_params params [["_id", "", [""]], ["_path", [], [[]]], ["_tag", "direct", [""]]];

	private _record = (missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap]) getOrDefault [_id, createHashMap];
	if ((count _record) == 0) exitWith {};

	private _car = _record get "car";
	private _roadblocks = ["GetBarriers", ["roadblock"]] call SAEF_CIVP_fnc_Vehicle;
	(["Crossing", [_path, _roadblocks, []]] call SAEF_CIVP_fnc_Vehicle) params ["_blockedAt"];

	// The next detour: a first leg to the next via point
	private _tryNextVia = {
		private _vias = _record getOrDefault ["vias", []];
		if (_vias isNotEqualTo []) exitWith
		{
			private _via = _vias deleteAt 0;
			_record set ["via", _via];
			["RequestPath", [_id, getPosASL _car, _via, "leg1"]] call SAEF_CIVP_fnc_Vehicle;
		};

		if !(_record getOrDefault ["retargeted", false]) exitWith
		{
			_record set ["retargeted", true];
			private _destination = ["AlternativeTarget", [_record get "destination"]] call SAEF_CIVP_fnc_Vehicle;
			_record set ["destination", _destination];
			["RequestPath", [_id, getPosASL _car, _destination, "direct"]] call SAEF_CIVP_fnc_Vehicle;
		};

		// Nowhere to go: drive up to the roadblock on the direct path and stay
		private _direct = _record getOrDefault ["directPath", []];
		(["Crossing", [_direct, _roadblocks, []]] call SAEF_CIVP_fnc_Vehicle) params ["_stopIndex"];
		_record set ["phase", "blocked"];
		_car setDriveOnPath (_direct select [0, (_stopIndex max 1)]);
	};

	if (_tag == "direct") exitWith
	{
		if (_blockedAt < 0) exitWith { ["Drive", [_id, _path]] call SAEF_CIVP_fnc_Vehicle };

		// Via points either side of the roadblock, across the path's heading there
		private _point = _path select _blockedAt;
		private _before = _path select ((_blockedAt - 3) max 0);
		private _heading = _before getDir _point;
		private _vias = [];
		{
			private _offset = _x;
			{
				private _candidate = _point getPos [_offset, _heading + _x];
				private _road = [_candidate, 250] call BIS_fnc_nearestRoad;
				if (!isNull _road) then { _candidate = getPosATL _road };
				_vias pushBack (AGLToASL _candidate);
			} forEach [90, -90];
		} forEach [300, 600, 1000];

		_record set ["directPath", _path];
		_record set ["vias", _vias];
		call _tryNextVia;
	};

	if (_blockedAt >= 0) exitWith { call _tryNextVia };

	if (_tag == "leg1") exitWith
	{
		_record set ["leg1", _path];
		["RequestPath", [_id, _record get "via", _record get "destination", "leg2"]] call SAEF_CIVP_fnc_Vehicle;
	};

	["Drive", [_id, (_record get "leg1") + _path]] call SAEF_CIVP_fnc_Vehicle;
};

/*
	-----------------------
	-- ALTERNATIVETARGET --
	-----------------------

	Returns the centre (ASL) of the nearest town below threat 3 other than the one at the destination,
	or the destination itself when there is none.
*/
if (toUpper _type == "ALTERNATIVETARGET") exitWith
{
	_params params [["_destination", [0, 0, 0], [[]]]];

	private _target = _destination;
	private _nearest = 1e10;
	{
		private _centre = (_y get "area") select 0;
		private _distance = _centre distance2D _destination;
		if ((_y get "threat") < 3 && { _distance > 100 } && { _distance < _nearest }) then
		{
			_nearest = _distance;
			_target = _centre;
		};
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	_target
};

/*
	-----------
	-- DRIVE --
	-----------

	Owner. Drives the path, or the part of it up to 30 m before the first checkpoint not yet passed.
*/
if (toUpper _type == "DRIVE") exitWith
{
	_params params [["_id", "", [""]], ["_path", [], [[]]]];

	private _record = (missionNamespace getVariable ["SAEF_CIVP_Drivers", createHashMap]) getOrDefault [_id, createHashMap];
	if ((count _record) == 0 || { _path isEqualTo [] }) exitWith {};

	private _car = _record get "car";
	private _passed = _record get "passed";
	(["Crossing", [_path, ["GetBarriers", ["checkpoint"]] call SAEF_CIVP_fnc_Vehicle, _passed]] call SAEF_CIVP_fnc_Vehicle)
		params ["_stopIndex", "_checkpointId"];

	if (_stopIndex < 0) exitWith
	{
		_record set ["path", []];
		_record set ["phase", "driving"];
		_car setDriveOnPath _path;
	};

	_passed pushBack _checkpointId;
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
	private _nearPlayer = ((["GetTrue", [false, true]] call RS_PLYR_fnc_Players) findIf { (_x distance _position) < _range }) >= 0;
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
		["Drive", [_id, _record get "path"]] call SAEF_CIVP_fnc_Vehicle;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
