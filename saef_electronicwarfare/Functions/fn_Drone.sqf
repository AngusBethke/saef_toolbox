/**
	@namespace SAEF_EW
	@class Drone
	@method SAEF_EW_fnc_Drone
	@file fn_Drone.sqf
	@summary AI drones: Spawn, Tick, Jammed, Spotter, Fpv, Grenade, Loiter, Resupply, Search, MoveTo, Order, PickTarget, Dive, Detonate, Offset, Remove

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Spawn", ["FPV", east, _launchPosASL, _targetPosASL]] call SAEF_EW_fnc_Drone;``` (on the machine that should own it)
**/

/*
	fn_Drone.sqf

	Description:
		Enemy (and friendly resupply) drones. The engine's AI pilot flies every drone: scripts only pick where it goes
		and when it attacks, on timers, so nothing depends on a steady frame rate. Each drone runs its own timer on the
		machine that owns it (a headless client when there is one):

			SPOTTER		orbits a point, builds awareness of players it can see, then reveals them (2 s)
			FPV			flies low to the target area, picks the nearest target (vehicles first) and dives (0.5 s)
			GRENADE		hovers over infantry, drops a grenade, flies home to reload (0.5 s)
			LOITER		circles high, picks vehicles and static weapons, dives with a heavy warhead (1 s)
			RESUPPLY	flies to a player, drops a crate under a parachute, flies home (1 s)

		Every tick a drone checks for enemy jammers (fibre-optic drones excepted): attack drones wobble and fall,
		spotters and resupply drones lose the link and turn for home.

		The last seconds of a dive are either an engine-guided munition (SAEF_EW_DiveMode "GUIDED") or the drone itself
		steered by velocity ("STEER"); see SAEF_EW_fnc_Guidance.

	How to Call:
		private _drone = ["Spawn", [_kind, _side, _launchPosASL, _centerASL, _radius, _class, _fibre, _tag, _operator]] call SAEF_EW_fnc_Drone;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Drone";

/*
	-- SPAWN --
	Creates a drone of the kind at the launch position, crewed by its side, and starts its timer. Run it on the machine
	that should own the drone. Returns the drone.
*/
if (toUpper _type == "SPAWN") exitWith
{
	_params params
	[
		["_kind", "FPV", [""]],
		["_side", east, [east]],
		["_position", [0, 0, 0], [[]]],
		["_center", [], [[]]],
		["_radius", 500, [0]],
		["_class", "", [""]],
		["_fibre", false, [false]],
		["_tag", "", [""]],
		["_operator", objNull, [objNull]]
	];

	_kind = toUpper _kind;
	if (_class == "") then { _class = ["DefaultClass", [_side, _kind]] call SAEF_EW_fnc_Core; };
	if (_center isEqualTo []) then { _center = _position; };

	private _heights = createHashMapFromArray [["SPOTTER", 150], ["FPV", 30], ["GRENADE", 40], ["LOITER", 400], ["RESUPPLY", 60]];
	private _height = _heights getOrDefault [_kind, 50];

	private _start = _position vectorAdd [0, 0, 15];
	private _drone = createVehicle [_class, ASLToAGL _start, [], 0, "FLY"];
	_drone setPosASL _start;
	createVehicleCrew _drone;

	if ((side (driver _drone)) != _side) then
	{
		(crew _drone) joinSilent (createGroup [_side, true]);
	};

	private _group = group (driver _drone);
	_group setBehaviourStrong "CARELESS";
	_group setCombatMode "BLUE";
	_drone flyInHeight _height;

	_drone setVariable ["SAEF_EW_Drone", [_kind, _side, _fibre, _tag, _operator], true];
	_drone setVariable ["SAEF_EW_State", createHashMapFromArray [
		["home", _position],
		["center", _center],
		["radius", _radius],
		["height", _height],
		["phase", "SEARCH"],
		["target", objNull],
		["orderPosition", []],
		["jammedSince", -1],
		["launched", time],
		["awareness", createHashMap],
		["sorties", 3],
		["reloadUntil", 0]
	]];

	// Wrecks go after a minute
	_drone addEventHandler ["Killed", {
		params ["_drone"];
		[{ { deleteVehicle _x } forEach (crew _this); deleteVehicle _this; }, _drone, 60] call CBA_fnc_waitAndExecute;
	}];

	switch (_kind) do
	{
		case "SPOTTER":
		{
			// Six points round the orbit, cycled
			for "_i" from 0 to 5 do
			{
				private _point = ["Offset", [_center, _radius, _i * 60]] call SAEF_EW_fnc_Drone;
				private _waypoint = _group addWaypoint [ASLToAGL _point, 0];
				_waypoint setWaypointType "MOVE";
			};
			(_group addWaypoint [ASLToAGL (["Offset", [_center, _radius, 0]] call SAEF_EW_fnc_Drone), 0]) setWaypointType "CYCLE";
		};
		case "LOITER":
		{
			private _waypoint = _group addWaypoint [ASLToAGL _center, 0];
			_waypoint setWaypointType "LOITER";
			_waypoint setWaypointLoiterRadius (_radius max 300);
			_waypoint setWaypointLoiterType "CIRCLE_L";
		};
		default
		{
			["Order", [_drone, _center]] call SAEF_EW_fnc_Drone;
		};
	};

	private _interval = createHashMapFromArray [["SPOTTER", 2], ["LOITER", 1], ["RESUPPLY", 1]] getOrDefault [_kind, 0.5];

	[{
		params ["_args", "_handle"];
		_args params ["_drone"];

		if !(["Tick", [_drone]] call SAEF_EW_fnc_Drone) then
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
		};
	}, _interval, [_drone]] call CBA_fnc_addPerFrameHandler;

	[_scriptTag, 3, ["Launched %1 drone %2 for %3", _kind, _class, _side]] call RS_fnc_LoggingHelper;

	_drone
};

/*
	-- TICK --
	One step of a drone's behaviour. Returns false when the drone is finished and its timer should stop.
*/
if (toUpper _type == "TICK") exitWith
{
	_params params ["_drone"];

	if (!alive _drone || {!local _drone}) exitWith { false };

	(_drone getVariable ["SAEF_EW_Drone", []]) params [["_kind", ""], ["_side", east], ["_fibre", false]];
	private _state = _drone getVariable "SAEF_EW_State";

	if (!_fibre && {["IsJammed", [getPosASL _drone, _side, "DRONE"]] call SAEF_EW_fnc_Jammer}) exitWith
	{
		["Jammed", [_drone]] call SAEF_EW_fnc_Drone
	};
	_state set ["jammedSince", -1];

	switch (_kind) do
	{
		case "SPOTTER": { ["Spotter", [_drone]] call SAEF_EW_fnc_Drone };
		case "FPV": { ["Fpv", [_drone]] call SAEF_EW_fnc_Drone };
		case "GRENADE": { ["Grenade", [_drone]] call SAEF_EW_fnc_Drone };
		case "LOITER": { ["Loiter", [_drone]] call SAEF_EW_fnc_Drone };
		case "RESUPPLY": { ["Resupply", [_drone]] call SAEF_EW_fnc_Drone };
		default { false };
	}
};

/*
	-- JAMMED --
	Inside an enemy jammer. Spotters and resupply drones lose the link and head home. Attack drones wobble for a few
	seconds, then lose power and fall. Returns whether the drone's timer should keep running.
*/
if (toUpper _type == "JAMMED") exitWith
{
	_params params ["_drone"];

	(_drone getVariable ["SAEF_EW_Drone", []]) params [["_kind", ""]];
	private _state = _drone getVariable "SAEF_EW_State";

	if (_kind in ["SPOTTER", "RESUPPLY"]) exitWith
	{
		_state set ["awareness", createHashMap];
		["MoveTo", [_drone, _state get "home"]] call SAEF_EW_fnc_Drone;
		true
	};

	if ((_state get "jammedSince") < 0) then
	{
		_state set ["jammedSince", time];
		["Order", [_drone, getPosASL _drone]] call SAEF_EW_fnc_Drone;
	};

	if ((time - (_state get "jammedSince")) > 3) exitWith
	{
		_drone setFuel 0;
		[{ if (alive _this) then { _this setDamage 1; }; }, _drone, 20] call CBA_fnc_waitAndExecute;
		false
	};

	_drone setVelocity ((velocity _drone) vectorAdd [(random 8) - 4, (random 8) - 4, (random 2) - 1.5]);
	true
};

/*
	-- SPOTTER --
	Builds awareness of each hostile player in range from what the drone can see (checkVisibility covers trees,
	buildings and smoke; fog and rain lower it). A player who stays in view long enough is spotted: every machine
	reveals them to its groups nearby, and the server's listeners (drone-spotted artillery, signature strikes) react.
*/
if (toUpper _type == "SPOTTER") exitWith
{
	_params params ["_drone"];

	(_drone getVariable ["SAEF_EW_Drone", []]) params ["", "_side", "", ["_tag", ""]];
	private _state = _drone getVariable "SAEF_EW_State";
	private _awareness = _state get "awareness";

	private _tick = 2;
	private _gain = _tick / ((SAEF_EW_SpotSeconds / SAEF_EW_Difficulty) max 1);
	private _weather = (1 - (fog * 0.7) - (rain * 0.3)) max 0.1;
	private _eye = getPosASL _drone;

	{
		private _player = _x;
		private _key = netId _player;
		private _value = _awareness getOrDefault [_key, 0];

		if (_value < 0) then
		{
			// Cooling down after a sighting
			_value = (_value + (_tick / 30)) min 0;
		}
		else
		{
			private _visibility = ([_drone, "VIEW", vehicle _player] checkVisibility [_eye, eyePos _player]) * _weather;
			_value = if (_visibility > 0) then { _value + (_visibility * _gain) } else { (_value - (_gain / 2)) max 0 };

			if (_value >= 1) then
			{
				["SAEF_EW_DroneSpotted", [getPosASL _player, _side, _player, _tag, _drone]] call CBA_fnc_globalEvent;
				[_scriptTag, 3, ["Spotter %1 spotted %2", _drone, name _player]] call RS_fnc_LoggingHelper;
				_value = -1;
			};
		};

		_awareness set [_key, _value];
	} forEach ((["Players"] call SAEF_EW_fnc_Core) select {
		((_x distance _drone) < SAEF_EW_SpotRange) && {["Hostile", [_side, side group _x]] call SAEF_EW_fnc_Core}
	});

	true
};

/*
	-- FPV --
	Searches the target area, then flies at the nearest target and dives when close.
*/
if (toUpper _type == "FPV") exitWith
{
	_params params ["_drone"];

	(_drone getVariable ["SAEF_EW_Drone", []]) params ["", "_side"];
	private _state = _drone getVariable "SAEF_EW_State";
	private _target = _state get "target";

	if (!alive _target || {(_target distance _drone) > ((_state get "radius") * 2)}) then
	{
		_target = ["PickTarget", [_drone, _side, _state get "radius", ["LandVehicle", "CAManBase"], true]] call SAEF_EW_fnc_Drone;
		_state set ["target", _target];
	};

	if (isNull _target) exitWith
	{
		["Search", [_drone]] call SAEF_EW_fnc_Drone
	};

	if ((_drone distance _target) < SAEF_EW_DiveDistance) exitWith
	{
		["Dive", [_drone, _target]] call SAEF_EW_fnc_Drone;
		false
	};

	["MoveTo", [_drone, getPosASL _target]] call SAEF_EW_fnc_Drone;
	true
};

/*
	-- GRENADE --
	Hovers over infantry, drops a grenade, flies home and reloads, for a set number of sorties.
*/
if (toUpper _type == "GRENADE") exitWith
{
	_params params ["_drone"];

	(_drone getVariable ["SAEF_EW_Drone", []]) params ["", "_side"];
	private _state = _drone getVariable "SAEF_EW_State";
	private _home = _state get "home";

	switch (_state get "phase") do
	{
		case "SEARCH":
		{
			private _target = ["PickTarget", [_drone, _side, _state get "radius", ["CAManBase"], false]] call SAEF_EW_fnc_Drone;
			if (isNull _target) exitWith { ["Search", [_drone]] call SAEF_EW_fnc_Drone };

			_state set ["target", _target];
			_state set ["phase", "HOVER"];
			true
		};
		case "HOVER":
		{
			private _target = _state get "target";
			if (!alive _target) exitWith { _state set ["phase", "SEARCH"]; true };

			["MoveTo", [_drone, getPosASL _target]] call SAEF_EW_fnc_Drone;

			if (((_drone distance2D _target) < 8) && {(speed _drone) < 10}) then
			{
				private _drop = (getPosASL _drone) vectorAdd [0, 0, -1.5];
				private _grenade = createVehicle [SAEF_EW_GrenadeAmmo, ASLToAGL _drop, [], 0, "CAN_COLLIDE"];
				_grenade setPosASL _drop;
				_grenade setVelocity ((velocity _target) vectorAdd [0, 0, -5]);

				_state set ["sorties", (_state get "sorties") - 1];
				_state set ["phase", "RETURN"];
				["Order", [_drone, _home]] call SAEF_EW_fnc_Drone;
			};
			true
		};
		case "RETURN":
		{
			if ((_drone distance2D (ASLToAGL _home)) < 30) then
			{
				_state set ["phase", "RELOAD"];
				_state set ["reloadUntil", time + 30];
			};
			true
		};
		case "RELOAD":
		{
			if (time < (_state get "reloadUntil")) exitWith { true };

			if ((_state get "sorties") <= 0) exitWith
			{
				["Remove", [_drone]] call SAEF_EW_fnc_Drone;
				false
			};

			_state set ["phase", "SEARCH"];
			["Order", [_drone, _state get "center"]] call SAEF_EW_fnc_Drone;
			true
		};
		default { false };
	}
};

/*
	-- LOITER --
	Circles high over its area; dives on the first vehicle or static weapon it can see.
*/
if (toUpper _type == "LOITER") exitWith
{
	_params params ["_drone"];

	(_drone getVariable ["SAEF_EW_Drone", []]) params ["", "_side"];
	private _state = _drone getVariable "SAEF_EW_State";

	private _target = ["PickTarget", [
		_drone,
		_side,
		((_state get "radius") max 1500),
		["LandVehicle", "StaticWeapon"],
		true
	]] call SAEF_EW_fnc_Drone;
	if (isNull _target) exitWith
	{
		if ((time - (_state get "launched")) > 1200) exitWith { ["Remove", [_drone]] call SAEF_EW_fnc_Drone; false };
		true
	};

	["Dive", [_drone, _target, SAEF_EW_WarheadLoiter, "GUIDED"]] call SAEF_EW_fnc_Drone;
	false
};

/*
	-- RESUPPLY --
	Flies to its destination, drops a crate under a parachute, then flies home and lands out of play.
*/
if (toUpper _type == "RESUPPLY") exitWith
{
	_params params ["_drone"];

	private _state = _drone getVariable "SAEF_EW_State";
	private _destination = _state get "center";

	switch (_state get "phase") do
	{
		case "SEARCH":
		{
			["MoveTo", [_drone, _destination]] call SAEF_EW_fnc_Drone;

			if ((_drone distance2D (ASLToAGL _destination)) < 30) then
			{
				private _drop = (getPosASL _drone) vectorAdd [0, 0, -4];
				private _chute = createVehicle ["B_Parachute_02_F", ASLToAGL _drop, [], 0, "FLY"];
				_chute setPosASL _drop;
				private _crate = createVehicle [
					_drone getVariable ["SAEF_EW_Crate", "Box_NATO_Ammo_F"],
					ASLToAGL _drop,
					[],
					0,
					"CAN_COLLIDE"
				];
				_crate attachTo [_chute, [0, 0, -1]];

				[
					{ (isNull (_this select 1)) || {((getPosATL (_this select 0)) select 2) < 2} },
					{ detach (_this select 0); },
					[_crate, _chute],
					120,
					{ detach (_this select 0); }
				] call CBA_fnc_waitUntilAndExecute;

				_state set ["phase", "RETURN"];
				["Order", [_drone, _state get "home"]] call SAEF_EW_fnc_Drone;
			};
			true
		};
		case "RETURN":
		{
			if ((_drone distance2D (ASLToAGL (_state get "home"))) < 50) exitWith
			{
				["Remove", [_drone]] call SAEF_EW_fnc_Drone;
				false
			};
			true
		};
		default { false };
	}
};

/*
	-- SEARCH --
	No target: sweep random points around the target area, and give up after ten minutes. Returns whether to keep
	the timer running.
*/
if (toUpper _type == "SEARCH") exitWith
{
	_params params ["_drone"];

	private _state = _drone getVariable "SAEF_EW_State";

	if ((time - (_state get "launched")) > 600) exitWith
	{
		["Remove", [_drone]] call SAEF_EW_fnc_Drone;
		false
	};

	if (unitReady (driver _drone)) then
	{
		private _point = ["Offset", [_state get "center", random (_state get "radius"), random 360]] call SAEF_EW_fnc_Drone;
		["Order", [_drone, _point]] call SAEF_EW_fnc_Drone;
	};
	true
};

/*
	-- MOVETO --
	Orders the drone to a position, but only when it differs enough from the last order, so the AI pilot is not
	re-planning every tick.
*/
if (toUpper _type == "MOVETO") exitWith
{
	_params params ["_drone", "_position"];

	private _last = (_drone getVariable "SAEF_EW_State") get "orderPosition";

	if ((_last isEqualTo []) || {(_last distance2D _position) > 25}) then
	{
		["Order", [_drone, _position]] call SAEF_EW_fnc_Drone;
	};
};

/*
	-- ORDER --
	Orders the drone to an ASL position and remembers it, so MoveTo compares against the order the pilot really has.
	Every move order goes through here.
*/
if (toUpper _type == "ORDER") exitWith
{
	_params params ["_drone", "_position"];

	(_drone getVariable "SAEF_EW_State") set ["orderPosition", _position];
	(driver _drone) doMove (ASLToAGL _position);
};

/*
	-- PICKTARGET --
	The best hostile target the drone can see within the range: the nearest, with vehicles counted 300 m closer
	when preferred. Returns objNull when there is none.
*/
if (toUpper _type == "PICKTARGET") exitWith
{
	_params params ["_drone", "_side", "_range", "_kinds", ["_preferVehicles", true]];

	private _eye = getPosASL _drone;
	private _candidates = ((ASLToAGL _eye) nearEntities [_kinds, _range]) select {
		alive _x
		&& {["Hostile", [_side, side _x]] call SAEF_EW_fnc_Core}
		&& {([_drone, "VIEW", _x] checkVisibility [_eye, aimPos _x]) > 0.2}
	};

	if (_candidates isEqualTo []) exitWith { objNull };

	private _sorted = [_candidates, [], {
		(_x distance _drone) - ([0, 300] select (_preferVehicles && {!(_x isKindOf "CAManBase")}))
	}, "ASCEND"] call BIS_fnc_sortBy;

	_sorted select 0
};

/*
	-- DIVE --
	The last seconds of an attack. GUIDED: the drone hands over to an engine-guided munition carrying the warhead.
	STEER: the drone itself (its AI pilot removed) is flown into the target by velocity and detonates on arrival or
	contact.
*/
if (toUpper _type == "DIVE") exitWith
{
	_params params ["_drone", "_target", ["_warhead", ""], ["_mode", ""]];

	if (_mode == "") then { _mode = SAEF_EW_DiveMode; };
	if (_warhead == "") then
	{
		_warhead = [SAEF_EW_WarheadAP, SAEF_EW_WarheadAT] select !(_target isKindOf "CAManBase");
	};

	if (toUpper _mode == "GUIDED") exitWith
	{
		private _from = getPosASL _drone;
		private _direction = _from vectorFromTo (aimPos _target);
		private _speed = (vectorMagnitude (velocity _drone)) max 30;

		["Remove", [_drone]] call SAEF_EW_fnc_Drone;
		["Missile", [_warhead, _from, _direction, _speed, _target, 8, 0.1]] call SAEF_EW_fnc_Guidance;
	};

	_drone addEventHandler ["EpeContactStart", {
		params ["_drone"];
		["Detonate", [_drone]] call SAEF_EW_fnc_Drone;
	}];
	_drone setVariable ["SAEF_EW_Warhead", _warhead];

	// The AI pilot would pull the drone back onto its own course between ticks, so it hands over for the dive
	{ _drone deleteVehicleCrew _x; } forEach (crew _drone);

	["Steer", [_drone, _target, 40, {
		params ["_drone"];
		["Detonate", [_drone]] call SAEF_EW_fnc_Drone;
	}, 8, [], 0.1]] call SAEF_EW_fnc_Guidance;
};

/*
	-- DETONATE --
	Removes the drone and sets off its warhead where it was. Runs once per drone.
*/
if (toUpper _type == "DETONATE") exitWith
{
	_params params ["_drone", ["_warhead", ""]];

	if (isNull _drone || {_drone getVariable ["SAEF_EW_Detonated", false]}) exitWith {};
	_drone setVariable ["SAEF_EW_Detonated", true];

	if (_warhead == "") then { _warhead = _drone getVariable ["SAEF_EW_Warhead", SAEF_EW_WarheadAT]; };

	private _position = getPosASL _drone;
	private _direction = vectorDir _drone;

	["Remove", [_drone]] call SAEF_EW_fnc_Drone;

	private _shell = createVehicle [_warhead, ASLToAGL _position, [], 0, "CAN_COLLIDE"];
	_shell setPosASL _position;
	_shell setVectorDir _direction;
	triggerAmmo _shell;
};

/*
	-- OFFSET --
	The position at a distance and bearing from an ASL position, at the terrain height there (ASL).
*/
if (toUpper _type == "OFFSET") exitWith
{
	_params params ["_position", "_distance", "_bearing"];

	private _point = _position vectorAdd [_distance * (sin _bearing), _distance * (cos _bearing), 0];
	_point set [2, getTerrainHeightASL _point];
	_point
};

/*
	-- REMOVE --
	Deletes the drone and its crew.
*/
if (toUpper _type == "REMOVE") exitWith
{
	_params params ["_drone"];

	{ deleteVehicle _x } forEach (crew _drone);
	deleteVehicle _drone;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
