/**
	@namespace SAEF_ABN
	@class Flight
	@method SAEF_ABN_fnc_Flight
	@file fn_Flight.sqf
	@summary Flight methods: Create, Get, Set, Start, Launch, Launched, Board, Seat, Leave, Find, Request, Phase, End

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Request", ["PARA", _beacon, player]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];```
**/

/*
	fn_Flight.sqf

	Description:
		A flight is one aircraft on one route with a drop zone: the invasion's planes, a beacon paradrop or
		cargo drop, an ambient fly-over. Flights live on the server in the SAEF_ABN_Flights registry (a hashmap
		of flight id to state), read and written only through Get and Set. The aircraft, its crew and the AI aboard
		live on a headless client when there is one (Start, Launch, Launched). Clients see a flight through its
		aircraft: SAEF_ABN_JumpStyle and SAEF_ABN_FlightId are set on it for every machine.

		Phases: BOARDING > CLOSED (no more boarding) > RED (stand up) > GREEN (jump or drop) > EGRESS > DONE

	How to Call:
		[
			_type,		// The method: Create, Get, Set, Start, Launch, Launched, Board, Seat, Leave, Find, Request, Phase, End
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Flight;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Flight";

/*
	-- REGISTRY --
	Internal: the hashmap of every flight's state, keyed by flight id.
*/
if (toUpper _type == "REGISTRY") exitWith
{
	if (isNil "SAEF_ABN_Flights") then
	{
		missionNamespace setVariable ["SAEF_ABN_Flights", createHashMap];
	};

	missionNamespace getVariable "SAEF_ABN_Flights"
};

/*
	-- CREATE --
	Registers a flight without spawning it, and returns its id.
	_route: [start, drop, ...waypoints after the drop]; the last position is where the aircraft is deleted.
	_seats: player seats; -1 takes every free cargo seat (and books without a limit until the aircraft exists).
	_options: a hashmap overriding any of the defaults below.
*/
if (toUpper _type == "CREATE") exitWith
{
	_params params
	[
		["_kind", "", [""]],
		["_className", "", [""]],
		["_side", civilian, [civilian]],
		["_route", [], [[]]],
		["_location", objNull, [objNull, []]],
		["_seats", -1, [0]],
		["_options", createHashMap, [createHashMap]]
	];

	private _state = createHashMapFromArray
	[
		["closeDistance", 900],		// boarding closes this far from the drop zone (metres)
		["redDistance", 800],		// red light: unlock, static-line jumpers stand up
		["greenDistance", 400],		// green light: jump, drop the cargo or the empty chutes
		["jumpInterval", 1],		// seconds between jumpers (at least 5 for static-line jumpers)
		["jumpStyle", ""],			// EJECT or STATICLINE; "" takes the aircraft profile's
		["screenText", ""],			// text on the black screen while boarding
		["hideHud", false],			// hide the HUD from boarding to landing
		["flak", false],			// flak bursts around jumpers
		["misdrop", false],			// jumpers may lose their map, compass or rifle
		["fillers", []],			// AI classes that fill the seats players don't take
		["cargo", []],				// [className, [[params, script], ...]] dropped at the green light
		["dummies", false],			// drop empty parachutes at the green light
		["flares", []]				// [missile chance, missile ammo]: drop flares along the route
	];
	_state merge [_options, true];

	private _registry = ["Registry"] call SAEF_ABN_fnc_Flight;
	private _counter = (missionNamespace getVariable ["SAEF_ABN_FlightCounter", 0]) + 1;
	missionNamespace setVariable ["SAEF_ABN_FlightCounter", _counter];

	private _id = format ["%1_%2", toUpper _kind, _counter];
	_state merge [createHashMapFromArray
	[
		["id", _id],
		["kind", toUpper _kind],
		["className", _className],
		["side", _side],
		["route", _route],
		["location", _location],
		["seats", _seats],
		["passengers", []],
		["aircraft", objNull],
		["phase", "CREATED"]
	], true];

	_registry set [_id, _state];
	_id
};

/*
	-- GET --
	Returns a value from a flight's state, or the default when the flight or the key doesn't exist.
*/
if (toUpper _type == "GET") exitWith
{
	_params params [["_id", "", [""]], ["_key", "", [""]], ["_default", nil]];

	private _state = (["Registry"] call SAEF_ABN_fnc_Flight) getOrDefault [_id, createHashMap];

	// An undefined variable can't go in an array, so a call without a default reads the key directly (nil if missing)
	if (isNil "_default") exitWith { _state get _key };

	_state getOrDefault [_key, _default]
};

/*
	-- SET --
	Sets a value in a flight's state, and logs phase changes.
*/
if (toUpper _type == "SET") exitWith
{
	_params params [["_id", "", [""]], ["_key", "", [""]], "_value"];

	private _state = (["Registry"] call SAEF_ABN_fnc_Flight) getOrDefault [_id, createHashMap];
	_state set [_key, _value];

	if (_key == "phase") then
	{
		[_scriptTag, 3, ["Flight [%1] is now %2", _id, _value]] call RS_fnc_LoggingHelper;
	};
};

/*
	-- START --
	Opens the flight for boarding and has a headless client launch its aircraft (the server, if none is connected).
	The aircraft follows a moment later (Launched); seats can be booked right away. Server only.
*/
if (toUpper _type == "START") exitWith
{
	_params params [["_id", "", [""]]];

	private _className = ["Get", [_id, "className"]] call SAEF_ABN_fnc_Flight;
	if ((["Get", [_id, "jumpStyle", ""]] call SAEF_ABN_fnc_Flight) == "") then
	{
		["Set", [_id, "jumpStyle", ["Profile", [_className, "jumpStyle"]] call SAEF_ABN_fnc_Aircraft]] call SAEF_ABN_fnc_Flight;
	};

	private _launch = [_id, _className] + (["side", "route", "jumpStyle", "seats", "fillers"] apply {
		["Get", [_id, _x]] call SAEF_ABN_fnc_Flight
	});

	["Set", [_id, "phase", "BOARDING"]] call SAEF_ABN_fnc_Flight;
	[["Launch", _launch], "SAEF_ABN_fnc_Flight"] call RS_fnc_ExecScriptHandler;

	// The headless client may drop out before it launches the aircraft
	[_id, _scriptTag] spawn
	{
		params ["_id", "_scriptTag"];
		sleep 30;

		if !(_id in (["Registry"] call SAEF_ABN_fnc_Flight)) exitWith {};
		if !(isNull (["Get", [_id, "aircraft"]] call SAEF_ABN_fnc_Flight)) exitWith {};

		[_scriptTag, 1, ["Flight [%1] never got its aircraft", _id]] call RS_fnc_LoggingHelper;
		{
			["Notify", ["The aircraft didn't make it. Please try again."]] remoteExecCall ["SAEF_ABN_fnc_Passenger", _x];
		} forEach (["Get", [_id, "passengers", []]] call SAEF_ABN_fnc_Flight);
		["End", [_id]] call SAEF_ABN_fnc_Flight;
	};
};

/*
	-- LAUNCH --
	Internal, on the machine that will own the aircraft: spawns it with its crew, sends it on its route, fills spare
	seats with AI if asked, and hands it to the server's flight.
*/
if (toUpper _type == "LAUNCH") exitWith
{
	_params params
	[
		["_id", "", [""]],
		["_className", "", [""]],
		["_side", civilian, [civilian]],
		["_route", [], [[]]],
		["_jumpStyle", "", [""]],
		["_seats", -1, [0]],
		["_fillers", [], [[]]]
	];
	_route params ["_start", "_drop"];

	private _direction = _start getDir _drop;
	private _aircraft = ["Spawn", [_className, _side, _start, _direction]] call SAEF_ABN_fnc_Aircraft;
	["Route", [_aircraft, _route select [1]]] call SAEF_ABN_fnc_Aircraft;

	_aircraft setVariable ["SAEF_ABN_FlightId", _id, true];
	_aircraft setVariable ["SAEF_ABN_JumpStyle", _jumpStyle, true];

	private _freeSeats = _aircraft emptyPositions "Cargo";
	if ((_seats < 0) || {_seats > _freeSeats}) then
	{
		_seats = _freeSeats;
	};

	// AI first, so players take the seats nearest the door
	if (!(_fillers isEqualTo []) && {_freeSeats > _seats}) then
	{
		private _group = createGroup [_side, true];
		for "_i" from 1 to (_freeSeats - _seats) do
		{
			private _unit = _group createUnit [selectRandom _fillers, [0,0,0], [], 0, "CAN_COLLIDE"];
			[_unit] joinSilent _group;	// a new unit keeps its class's side until it joins
			_unit setVariable ["acex_headless_blacklist", true, true];
			_unit moveInCargo _aircraft;
		};
	};

	["Watchdog", [_aircraft, _start, _direction]] spawn SAEF_ABN_fnc_Aircraft;
	["Launched", [_id, _aircraft, _seats]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];
};

/*
	-- LAUNCHED --
	Internal, on the server: the flight's aircraft is in the air. Moves everyone aboard who booked before it existed,
	and starts the flight's phases.
*/
if (toUpper _type == "LAUNCHED") exitWith
{
	_params params [["_id", "", [""]], ["_aircraft", objNull, [objNull]], ["_seats", 0, [0]]];

	if !(_id in (["Registry"] call SAEF_ABN_fnc_Flight)) exitWith
	{
		[_scriptTag, 2, ["Flight [%1] ended before its aircraft came, removing it", _id]] call RS_fnc_LoggingHelper;
		["Remove", [_aircraft]] spawn SAEF_ABN_fnc_Aircraft;
	};

	["Set", [_id, "aircraft", _aircraft]] call SAEF_ABN_fnc_Flight;
	["Set", [_id, "seats", _seats]] call SAEF_ABN_fnc_Flight;

	private _passengers = ["Get", [_id, "passengers", []]] call SAEF_ABN_fnc_Flight;
	while { (count _passengers) > _seats } do
	{
		private _unit = _passengers deleteAt ((count _passengers) - 1);
		["Notify", ["The aircraft is full. Please try again in a moment."]] remoteExecCall ["SAEF_ABN_fnc_Passenger", _unit];
	};

	{
		["Seat", [_id, _x]] call SAEF_ABN_fnc_Flight;
	} forEach _passengers;

	private _flares = ["Get", [_id, "flares"]] call SAEF_ABN_fnc_Flight;
	if !(_flares isEqualTo []) then
	{
		["Run", [_aircraft] + _flares] spawn SAEF_ABN_fnc_Flares;
	};

	["Phase", [_id]] spawn SAEF_ABN_fnc_Flight;
};

/*
	-- BOARD --
	Books the unit a seat on the flight and moves them aboard. Returns false when boarding has closed, the
	flight is full, or the unit is already booked.
*/
if (toUpper _type == "BOARD") exitWith
{
	_params params [["_id", "", [""]], ["_unit", objNull, [objNull]]];

	private _passengers = ["Get", [_id, "passengers", []]] call SAEF_ABN_fnc_Flight;
	private _seats = ["Get", [_id, "seats", 0]] call SAEF_ABN_fnc_Flight;

	if ((["Get", [_id, "phase", ""]] call SAEF_ABN_fnc_Flight) != "BOARDING") exitWith { false };
	if ((_seats >= 0) && {(count _passengers) >= _seats}) exitWith { false };
	if (_unit in _passengers) exitWith { false };

	_passengers pushBack _unit;

	if ((_seats >= 0) && {(count _passengers) >= _seats}) then
	{
		["Set", [_id, "phase", "CLOSED"]] call SAEF_ABN_fnc_Flight;
	};

	[_scriptTag, 3, ["[%1] boarded flight [%2] (%3 of %4 seats)", _unit, _id, count _passengers, _seats]]
		call RS_fnc_LoggingHelper;

	// Without an aircraft yet, Launched moves them aboard
	if !(isNull (["Get", [_id, "aircraft"]] call SAEF_ABN_fnc_Flight)) then
	{
		["Seat", [_id, _unit]] call SAEF_ABN_fnc_Flight;
	};

	true
};

/*
	-- SEAT --
	Internal: moves a booked unit aboard the flight's aircraft.
*/
if (toUpper _type == "SEAT") exitWith
{
	_params params [["_id", "", [""]], ["_unit", objNull, [objNull]]];

	private _boardOptions = ["screenText", "hideHud", "flak", "misdrop"] apply {
		["Get", [_id, _x]] call SAEF_ABN_fnc_Flight
	};
	private _aircraft = ["Get", [_id, "aircraft"]] call SAEF_ABN_fnc_Flight;
	["Board", [_aircraft, _boardOptions]] remoteExec ["SAEF_ABN_fnc_Passenger", _unit];
};

/*
	-- LEAVE --
	Frees the unit's seat (the passenger could not be moved aboard).
*/
if (toUpper _type == "LEAVE") exitWith
{
	_params params [["_id", "", [""]], ["_unit", objNull, [objNull]]];

	private _passengers = ["Get", [_id, "passengers", []]] call SAEF_ABN_fnc_Flight;
	_passengers deleteAt (_passengers find _unit);
};

/*
	-- FIND --
	Returns the id of a flight of the kind, for the location, that is still boarding and has a free seat;
	"" when there is none.
*/
if (toUpper _type == "FIND") exitWith
{
	_params params [["_kind", "", [""]], ["_location", objNull, [objNull, []]]];

	private _found = "";
	{
		if ((_found == "")
			&& {(_y get "kind") == toUpper _kind}
			&& {(_y get "location") isEqualTo _location}
			&& {(_y get "phase") == "BOARDING"}
			&& {((_y get "seats") < 0) || {(count (_y get "passengers")) < (_y get "seats")}}) then
		{
			_found = _x;
		};
	} forEach (["Registry"] call SAEF_ABN_fnc_Flight);

	_found
};

/*
	-- REQUEST --
	A player asks for a paradrop ("PARA") or a cargo drop ("CARGO") over a deployment beacon. Joins an open
	flight to the same beacon or starts a new one; tells the player when it can't. Refused until the mission's
	invasion has ended, if it has one.
	["Request", ["PARA", _beacon, player]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];
	["Request", ["CARGO", _beacon, player, [_className, _additionalScripts]]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];
*/
if (toUpper _type == "REQUEST") exitWith
{
	_params params
	[
		["_kind", "", [""]],
		["_location", objNull, [objNull]],
		["_requester", objNull, [objNull]],
		["_cargo", [], [[]]]
	];

	if (!isServer) exitWith
	{
		[_scriptTag, 1, "Request must run on the server"] call RS_fnc_LoggingHelper;
	};

	private _notify = {
		params ["_text"];
		["Notify", [_text]] remoteExecCall ["SAEF_ABN_fnc_Passenger", _requester];
	};

	if !(["BeaconsOpen"] call SAEF_ABN_fnc_Invasion) exitWith
	{
		["The invasion's aircraft have the sky. The beacon opens once it is over."] call _notify;
	};

	private _isCargo = (toUpper _kind == "CARGO");
	private _aircraftVariable = ["SAEF_ABN_ParadropAircraft", "SAEF_ABN_CargoAircraft"] select _isCargo;
	private _aircraftClasses = missionNamespace getVariable [_aircraftVariable, []];
	if (_aircraftClasses isEqualTo []) then
	{
		_aircraftClasses = missionNamespace getVariable ["SAEF_ABN_ParadropAircraft", []];
	};

	if (_aircraftClasses isEqualTo []) exitWith
	{
		[_scriptTag, 1, ["No aircraft set for %1 drops (SAEF_ABN_ParadropAircraft)", _kind]] call RS_fnc_LoggingHelper;
		["No aircraft is available for the drop right now."] call _notify;
	};

	private _side = missionNamespace getVariable ["SAEF_ABN_ParadropSide", civilian];
	// Straight over the beacon in the direction it faces: a plane that turned back would meet the next one
	private _route =
	[
		_location getRelPos [3000, 180],
		getPosATL _location,
		_location getRelPos [3000, 0]
	];

	if (_isCargo) exitWith
	{
		// One drop at a time per beacon, until the one before has dropped its crate
		private _alreadyFlying = ((values (["Registry"] call SAEF_ABN_fnc_Flight)) findIf {
			((_x get "kind") == "CARGO")
				&& {(_x get "location") isEqualTo _location}
				&& {(_x get "phase") in ["CREATED", "BOARDING", "CLOSED", "RED"]}
		}) >= 0;

		if (_alreadyFlying) exitWith
		{
			["A supply drop is already on its way to this beacon."] call _notify;
		};

		private _id = ["Create",
		[
			"CARGO",
			selectRandom _aircraftClasses,
			_side,
			_route,
			_location,
			0,
			createHashMapFromArray [["closeDistance", 200], ["redDistance", 200], ["greenDistance", 200], ["cargo", _cargo]]
		]] call SAEF_ABN_fnc_Flight;

		["Start", [_id]] call SAEF_ABN_fnc_Flight;
		["Supply drop inbound."] call _notify;
	};

	private _id = ["Find", ["PARA", _location]] call SAEF_ABN_fnc_Flight;
	if (_id == "") then
	{
		// Beacon paradrops always eject with a parachute, whatever the aircraft's profile says
		_id = ["Create",
		[
			"PARA",
			selectRandom _aircraftClasses,
			_side,
			_route,
			_location,
			-1,
			createHashMapFromArray
			[
				["closeDistance", 1500], ["redDistance", 600], ["greenDistance", 200],
				["jumpStyle", "EJECT"]
			]
		]] call SAEF_ABN_fnc_Flight;

		["Start", [_id]] call SAEF_ABN_fnc_Flight;
	};

	if !(["Board", [_id, _requester]] call SAEF_ABN_fnc_Flight) then
	{
		["The aircraft is full or already on its run. Please try again in a moment."] call _notify;
	};
};

/*
	-- PHASE --
	Runs the flight from boarding to cleanup as the aircraft closes on the drop zone. Must be spawned.
*/
if (toUpper _type == "PHASE") exitWith
{
	_params params [["_id", "", [""]]];

	private _aircraft = ["Get", [_id, "aircraft"]] call SAEF_ABN_fnc_Flight;
	private _route = ["Get", [_id, "route"]] call SAEF_ABN_fnc_Flight;
	private _drop = _route select 1;

	private _reached = {
		params ["_distance"];
		waitUntil {
			sleep 1;
			(!alive _aircraft) || {(_aircraft distance2D _drop) <= _distance}
		};
		alive _aircraft
	};

	private _players = {
		(["Get", [_id, "passengers", []]] call SAEF_ABN_fnc_Flight) select { (alive _x) && {(vehicle _x) == _aircraft} }
	};

	if ([["Get", [_id, "closeDistance"]] call SAEF_ABN_fnc_Flight] call _reached) then
	{
		["Set", [_id, "phase", "CLOSED"]] call SAEF_ABN_fnc_Flight;
	};

	if ([["Get", [_id, "redDistance"]] call SAEF_ABN_fnc_Flight] call _reached) then
	{
		["Set", [_id, "phase", "RED"]] call SAEF_ABN_fnc_Flight;
		[_aircraft, "UNLOCKED"] remoteExecCall ["setVehicleLock", _aircraft];

		private _jumpers = call _players;
		if !(_jumpers isEqualTo []) then
		{
			["Lights", [_aircraft, "RED"]] remoteExecCall ["SAEF_ABN_fnc_Aircraft", _aircraft];
		};

		{
			["Stand", [_aircraft, _forEachIndex == 0]] remoteExec ["SAEF_ABN_fnc_Passenger", _x];
		} forEach _jumpers;
	};

	if ([["Get", [_id, "greenDistance"]] call SAEF_ABN_fnc_Flight] call _reached) then
	{
		["Set", [_id, "phase", "GREEN"]] call SAEF_ABN_fnc_Flight;

		private _cargo = ["Get", [_id, "cargo"]] call SAEF_ABN_fnc_Flight;
		if !(_cargo isEqualTo []) then
		{
			["Drop", [_aircraft] + _cargo] spawn SAEF_ABN_fnc_Cargo;
		};

		if (["Get", [_id, "dummies"]] call SAEF_ABN_fnc_Flight) then
		{
			["Dummies", [_aircraft]] spawn SAEF_ABN_fnc_Cargo;
		};

		// The jump master stood first, so jumps last
		private _jumpers = call _players;
		if !(_jumpers isEqualTo []) then
		{
			["Lights", [_aircraft, "GREEN"]] remoteExecCall ["SAEF_ABN_fnc_Aircraft", _aircraft];
			sleep 2;
		};

		reverse _jumpers;
		private _jumpInterval = ["Get", [_id, "jumpInterval"]] call SAEF_ABN_fnc_Flight;
		if ((_aircraft getVariable ["SAEF_ABN_JumpStyle", "EJECT"]) == "STATICLINE") then
		{
			// Each static-line jumper spends about four seconds moving to the door
			_jumpInterval = _jumpInterval max 5;
		};
		{
			["Jump", [_aircraft]] remoteExec ["SAEF_ABN_fnc_Passenger", _x];
			sleep _jumpInterval;
		} forEach _jumpers;

		["Set", [_id, "phase", "EGRESS"]] call SAEF_ABN_fnc_Flight;
	};

	if (alive _aircraft) then
	{
		["Cleanup", [_aircraft, _route select ((count _route) - 1)]] call SAEF_ABN_fnc_Aircraft;
	}
	else
	{
		[_scriptTag, 2, ["Flight [%1] lost its aircraft", _id]] call RS_fnc_LoggingHelper;
	};

	["End", [_id]] call SAEF_ABN_fnc_Flight;
};

/*
	-- END --
	Removes a finished flight from the registry.
*/
if (toUpper _type == "END") exitWith
{
	_params params [["_id", "", [""]]];

	["Set", [_id, "phase", "DONE"]] call SAEF_ABN_fnc_Flight;
	(["Registry"] call SAEF_ABN_fnc_Flight) deleteAt _id;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
