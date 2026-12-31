/**
	@namespace SAEF_ABN
	@class Aircraft
	@method SAEF_ABN_fnc_Aircraft
	@file fn_Aircraft.sqf
	@summary Aircraft methods: Profile, Spawn, Route, Crew, LandingPad, Doors, Lights, Watchdog, Cleanup, Remove

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Spawn", ["LIB_C47_Skytrain", INDEPENDENT, [_x, _y], 180]] call SAEF_ABN_fnc_Aircraft;```
**/

/*
	fn_Aircraft.sqf

	Description:
		Spawning, routing and cleaning up the aircraft behind every airborne insertion. Spawn runs on the machine
		that will own the aircraft; Route, Lights and Watchdog run where it lives. Any machine can read Profile.

	How to Call:
		[
			_type,		// The method: Profile, Spawn, Route, Crew, LandingPad, Doors, Lights, Watchdog, Cleanup, Remove
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Aircraft;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Aircraft";

/*
	-- PROFILE --
	Returns a property of the aircraft's profile in CfgSAEFAirborneAircraft: the profile of its class or the
	nearest parent class that has one, else Default. The mission's description.ext is checked before the mod.
*/
if (toUpper _type == "PROFILE") exitWith
{
	_params params [["_className", "", [""]], ["_property", "", [""]]];

	private _configs = [missionConfigFile >> "CfgSAEFAirborneAircraft", configFile >> "CfgSAEFAirborneAircraft"];
	private _vehicleConfig = configFile >> "CfgVehicles" >> _className;
	private _entry = configNull;

	while { isNull _entry && {isClass _vehicleConfig} } do
	{
		private _profileName = configName _vehicleConfig;
		{
			private _candidate = _x >> _profileName >> _property;
			if (isNull _entry && {!isNull _candidate}) then { _entry = _candidate; };
		} forEach _configs;

		_vehicleConfig = inheritsFrom _vehicleConfig;
	};

	if (isNull _entry) then
	{
		{
			private _candidate = _x >> "Default" >> _property;
			if (isNull _entry && {!isNull _candidate}) then { _entry = _candidate; };
		} forEach _configs;
	};

	if (isNull _entry) exitWith
	{
		[_scriptTag, 1, ["No profile property [%1] for aircraft [%2]", _property, _className]] call RS_fnc_LoggingHelper;
		nil
	};

	if (isArray _entry) exitWith { getArray _entry };
	if (isNumber _entry) exitWith { getNumber _entry };
	getText _entry
};

/*
	-- SPAWN --
	Spawns a crewed aircraft at its profile's cruise height, invulnerable and locked (players are moved in by
	script; the lock keeps them in until the red light). Returns the aircraft.
*/
if (toUpper _type == "SPAWN") exitWith
{
	_params params
	[
		["_className", "", [""]],
		["_side", civilian, [civilian]],
		["_position", [0,0,0], [[]], [2, 3]],
		["_direction", 0, [0]]
	];

	private _height = ["Profile", [_className, "height"]] call SAEF_ABN_fnc_Aircraft;
	_position params ["_posX", "_posY"];

	private _aircraft = createVehicle [_className, [_posX, _posY, _height], [], 0, "FLY"];
	private _group = _side createVehicleCrew _aircraft;
	_aircraft setDir _direction;

	// Hold the height over land and over water alike
	_aircraft setPosATL [_posX, _posY, _height];
	if (((getPosASL _aircraft) select 2) < _height) then
	{
		_aircraft setPosASL [_posX, _posY, _height];
	};

	// Turned and moved into place, a plane may have lost the speed it was created with, and without speed it falls
	private _spawnSpeed = ["Profile", [_className, "spawnSpeed"]] call SAEF_ABN_fnc_Aircraft;
	if ((_spawnSpeed == 0) && {_aircraft isKindOf "Plane"}) then
	{
		_spawnSpeed = 2 * (getNumber (configOf _aircraft >> "stallSpeed")) / 3.6;	// km/h in the config
	};
	if (_spawnSpeed > 0) then
	{
		_aircraft setVelocityModelSpace [0, _spawnSpeed, 0];
	};
	_aircraft engineOn true;

	{
		private _unit = _group createUnit [_x, [0,0,0], [], 0, "CARGO"];
		[_unit] joinSilent _group;	// a new unit keeps its class's side until it joins
	} forEach (["Profile", [_className, "extraCrew"]] call SAEF_ABN_fnc_Aircraft);

	{
		_x allowDamage false;
		_x allowFleeing 0;
		_x setVariable ["acex_headless_blacklist", true, true];
	} forEach (units _group);

	// Vcom gives groups waypoints of its own, and a plane without its route heads for the nearest airfield to land
	_group setVariable ["Vcm_Disable", true, true];

	_group setBehaviour "CARELESS";
	_aircraft flyInHeight _height;
	_aircraft allowDamage false;
	_aircraft setVariable ["acex_headless_blacklist", true, true];
	_aircraft setVehicleLock "LOCKED";

	clearWeaponCargoGlobal _aircraft;
	clearBackpackCargoGlobal _aircraft;
	clearMagazineCargoGlobal _aircraft;
	clearItemCargoGlobal _aircraft;

	private _doorAnimation = ["Profile", [_className, "doorAnimation"]] call SAEF_ABN_fnc_Aircraft;
	if (_doorAnimation != "") then
	{
		_aircraft animate [_doorAnimation, 1];
	};

	[_scriptTag, 3, ["Spawned [%1] (%2) at %3, flying at %4 m", _aircraft, _className, _position, _height]]
		call RS_fnc_LoggingHelper;

	_aircraft
};

/*
	-- ROUTE --
	Gives the aircraft's crew a MOVE waypoint for each position, at its profile's speed, in place of any they had.
*/
if (toUpper _type == "ROUTE") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_positions", [], [[]]]];

	private _group = group (driver _aircraft);
	private _speed = ["Profile", [typeOf _aircraft, "speed"]] call SAEF_ABN_fnc_Aircraft;

	_aircraft setVariable ["SAEF_ABN_Route", +_positions];	// what is left to fly, kept up to date by the watchdog
	for "_i" from ((count (waypoints _group)) - 1) to 0 step -1 do
	{
		deleteWaypoint [_group, _i];
	};

	{
		private _waypoint = _group addWaypoint [_x, 0];
		_waypoint setWaypointType "MOVE";
		_waypoint setWaypointSpeed _speed;
		_waypoint setWaypointBehaviour "CARELESS";
		if (_forEachIndex == 0) then
		{
			_group setCurrentWaypoint _waypoint;
		};
	} forEach _positions;
};

/*
	-- CREW --
	Crews an Eden-placed vehicle (if it has no crew) and sets its crew up for an insertion. Returns the crew.
*/
if (toUpper _type == "CREW") exitWith
{
	_params params
	[
		["_vehicle", objNull, [objNull]],
		["_allowDamage", true, [true]],
		["_flightHeight", 30, [0]]
	];

	if ((crew _vehicle) isEqualTo []) then
	{
		createVehicleCrew _vehicle;
	};

	_vehicle allowDamage _allowDamage;

	private _isHelicopter = _vehicle isKindOf "Helicopter";
	{
		_x allowFleeing 0;
		_x allowDamage _allowDamage;
		_x disableAI "PATH";

		if (_isHelicopter) then
		{
			_x flyInHeight _flightHeight;
		};
	} forEach (crew _vehicle);

	crew _vehicle
};

/*
	-- LANDINGPAD --
	Returns the invisible helipad with the given global name, created or moved to the position.
*/
if (toUpper _type == "LANDINGPAD") exitWith
{
	_params params [["_name", "", [""]], ["_position", [0,0,0], [[]], [2, 3]]];

	private _landingPad = missionNamespace getVariable [_name, objNull];

	if (isNull _landingPad) then
	{
		_landingPad = createVehicle ["Land_HelipadEmpty_F", _position, [], 0, "CAN_COLLIDE"];
		["GlobalRename", [_landingPad, _name]] call SAEF_VEH_fnc_RnR;
	}
	else
	{
		_landingPad setPosATL _position;
	};

	_landingPad
};

/*
	-- DOORS --
	Opens the vehicle's doors below 20 m and closes them above, for as long as it lives. Runs once per vehicle
	(a repeating insertion calls it on every run). Must be spawned.
*/
if (toUpper _type == "DOORS") exitWith
{
	_params params [["_vehicle", objNull, [objNull]]];

	if (_vehicle getVariable ["SAEF_ABN_DoorsWatched", false]) exitWith {};
	_vehicle setVariable ["SAEF_ABN_DoorsWatched", true];

	private _doors = (configProperties [configFile >> "CfgVehicles" >> (typeOf _vehicle) >> "AnimationSources"])
		select { "door" in toLower (getText (_x >> "source")) }
		apply { configName _x };

	[_scriptTag, 4, ["Vehicle [%1] doors: %2", _vehicle, _doors]] call RS_fnc_LoggingHelper;

	if (_doors isEqualTo []) exitWith {};

	private _doorsOpen = false;
	while { alive _vehicle } do
	{
		private _lowEnough = ((getPosATL _vehicle) select 2) <= 20;

		if !(_lowEnough isEqualTo _doorsOpen) then
		{
			_doorsOpen = _lowEnough;
			{
				_vehicle animateDoor [_x, [0, 1] select _doorsOpen];
			} forEach _doors;
		};

		sleep 5;
	};
};

/*
	-- LIGHTS --
	Switches the aircraft's jump lights ("RED" or "GREEN"), for profiles with IFA3 lights.
*/
if (toUpper _type == "LIGHTS") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_colour", "", [""]]];

	if ((["Profile", [typeOf _aircraft, "lights"]] call SAEF_ABN_fnc_Aircraft) != "IFA3") exitWith {};

	switch (toUpper _colour) do
	{
		case "RED": { [_aircraft] spawn LIB_fnc_turnInteriorLightStatement; };
		case "GREEN": { [_aircraft, true] spawn LIB_fnc_changeLightStatement; };
		default
		{
			[_scriptTag, 1, ["Unrecognised light colour [%1] for [%2]", _colour, _aircraft]] call RS_fnc_LoggingHelper;
		};
	};
};

/*
	-- WATCHDOG --
	Keeps the aircraft on its route: a plane that runs out of waypoints before the end, or flies away from its next
	position for ten seconds, gets the rest of its route again. Left alone it would go and land at the nearest airfield.

	Also puts the aircraft back at the start of its route if it drops below 30 m. After five tries it sends the players
	aboard back to their respawn and deletes the aircraft and its crew, which ends the flight. Must be spawned.
*/
if (toUpper _type == "WATCHDOG") exitWith
{
	_params params
	[
		["_aircraft", objNull, [objNull]],
		["_position", [0,0,0], [[]], [2, 3]],
		["_direction", 0, [0]]
	];

	private _height = ["Profile", [typeOf _aircraft, "height"]] call SAEF_ABN_fnc_Aircraft;
	private _maxRecoveries = 5;
	private _recoveries = 0;
	private _secondsOffCourse = 0;

	// Remove runs on another machine than the crew's when they live on a headless client
	private _isFlying = { (alive _aircraft) && {!(_aircraft getVariable ["SAEF_ABN_Removing", false])} };

	while { (call _isFlying) && {_recoveries <= _maxRecoveries} } do
	{
		private _currentPosition = getPosATL _aircraft;
		if (((_currentPosition select 2) < 30) && _isFlying) then
		{
			_recoveries = _recoveries + 1;
			private _group = group (driver _aircraft);
			[_scriptTag, 2, ["Aircraft [%1] is too low at %4, recovery %2 of %3 (waypoint %5 of %6)", _aircraft, _recoveries,
				_maxRecoveries, _currentPosition, currentWaypoint _group, count (waypoints _group)]] call RS_fnc_LoggingHelper;

			_position params ["_posX", "_posY"];
			_aircraft setPosATL [_posX, _posY, _height];
			_aircraft setDir _direction;
			_aircraft setVelocityModelSpace [0, 30, 0];
			_aircraft engineOn true;
			["Route", [_aircraft, _aircraft getVariable ["SAEF_ABN_Route", []]]] call SAEF_ABN_fnc_Aircraft;
		};

		private _route = _aircraft getVariable ["SAEF_ABN_Route", []];
		if (((count _route) > 1) && {(_aircraft distance2D (_route select 0)) < 500}) then
		{
			_route deleteAt 0;
			_secondsOffCourse = 0;
		};

		// Close to the end Cleanup takes over, and the last waypoint may already be done
		if (!(_route isEqualTo []) && {(_aircraft distance2D (_route select 0)) > 1000}) then
		{
			private _group = group (driver _aircraft);
			private _hasWaypoint = (currentWaypoint _group) < (count (waypoints _group));
			private _bearing = _aircraft getRelDir (_route select 0);
			private _isOffCourse = (_bearing > 60) && {_bearing < 300};
			_secondsOffCourse = [0, _secondsOffCourse + 1] select _isOffCourse;

			if (!_hasWaypoint || {_secondsOffCourse >= 10}) then
			{
				[_scriptTag, 2, ["Aircraft [%1] lost its route at %2, renewing it (waypoint %3 of %4, bearing to its next position %5)",
					_aircraft, getPosATL _aircraft, currentWaypoint _group, count (waypoints _group), round _bearing]]
					call RS_fnc_LoggingHelper;
				["Route", [_aircraft, _route]] call SAEF_ABN_fnc_Aircraft;
				_aircraft flyInHeight _height;
				_secondsOffCourse = 0;
			};
		};

		sleep 1;
	};

	if ((call _isFlying) && {_recoveries > _maxRecoveries}) then
	{
		[_scriptTag, 1, ["Aircraft [%1] could not be recovered, removing it", _aircraft]] call RS_fnc_LoggingHelper;
		["Remove", [_aircraft]] call SAEF_ABN_fnc_Aircraft;
	};
};

/*
	-- CLEANUP --
	Waits until the aircraft is near the end of its route, or has turned away from it, then removes it. Returns once
	it is gone. Must be spawned.
*/
if (toUpper _type == "CLEANUP") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_endPosition", [0,0,0], [[]], [2, 3]]];

	private _nearest = _aircraft distance2D _endPosition;
	private _strayed = false;
	waitUntil {
		sleep 3;
		private _distance = _aircraft distance2D _endPosition;
		_nearest = _nearest min _distance;
		_strayed = _distance > (_nearest + 500);
		(!alive _aircraft) || {_distance <= 300} || _strayed
	};

	if (_strayed && {alive _aircraft}) then
	{
		[_scriptTag, 2, ["Aircraft [%1] left its route at %2, removing it", _aircraft, getPosATL _aircraft]]
			call RS_fnc_LoggingHelper;
	};

	["Remove", [_aircraft]] call SAEF_ABN_fnc_Aircraft;
};

/*
	-- REMOVE --
	Sends any player still aboard back to their respawn, then deletes the aircraft and its crew. Must be spawned.
*/
if (toUpper _type == "REMOVE") exitWith
{
	_params params [["_aircraft", objNull, [objNull]]];

	if (isNull _aircraft) exitWith {};

	private _players = (crew _aircraft) select { isPlayer _x };
	{
		["Reset", []] remoteExecCall ["SAEF_ABN_fnc_Passenger", _x];
	} forEach _players;

	private _timeout = time + 10;
	waitUntil {
		sleep 1;
		(((crew _aircraft) findIf { isPlayer _x }) < 0) || {time > _timeout}
	};

	[_scriptTag, 3, ["Deleting aircraft [%1] and its crew", _aircraft]] call RS_fnc_LoggingHelper;
	_aircraft setVariable ["SAEF_ABN_Removing", true, true];	// stops its watchdog

	{
		if (!isPlayer _x) then
		{
			deleteVehicle _x;
		};
	} forEach (crew _aircraft);

	deleteVehicle _aircraft;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
