/**
	@namespace SAEF_ABN
	@class Flight
	@method SAEF_ABN_fnc_Flight
	@file fn_Flight.sqf
	@summary Flight methods: Create, Get, Set, Start, Board, Leave, Find, Request, Phase, End

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Request", ["PARA", _beacon, player]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];```
**/

/*
	fn_Flight.sqf

	Description:
		A flight is one aircraft on one route with a drop zone: the invasion's planes, a beacon paradrop or
		cargo drop, an ambient fly-over. Flights live on the server in the SAEF_ABN_Flights registry (a hashmap
		of flight id to state), read and written only through Get and Set. Clients see a flight through its
		aircraft: SAEF_ABN_JumpStyle and SAEF_ABN_FlightId are set on it for every machine.

		Phases: BOARDING > CLOSED (no more boarding) > RED (stand up) > GREEN (jump or drop) > EGRESS > DONE

	How to Call:
		[
			_type,		// The method: Create, Get, Set, Start, Board, Leave, Find, Request, Phase, End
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
	_seats: player seats; -1 takes every free cargo seat once the aircraft exists.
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
		["jumpInterval", 5],		// seconds between jumpers (at least 5 for static-line jumpers)
		["jumpStyle", ""],			// EJECT or STATICLINE; "" takes the aircraft profile's
		["screenText", ""],			// text on the black screen while boarding
		["hideHud", false],			// hide the HUD from boarding to landing
		["flak", false],			// flak bursts around jumpers
		["misdrop", false],			// jumpers may lose their map, compass or rifle
		["fillers", []],			// AI classes that fill the seats players don't take
		["cargo", []],				// [className, [[params, script], ...]] dropped at the green light
		["dummies", false]			// drop empty parachutes at the green light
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
	Spawns the flight's aircraft, fills spare seats with AI if asked, and starts its phases. Returns the aircraft.
*/
if (toUpper _type == "START") exitWith
{
	_params params [["_id", "", [""]]];

	private _className = ["Get", [_id, "className"]] call SAEF_ABN_fnc_Flight;
	private _route = ["Get", [_id, "route"]] call SAEF_ABN_fnc_Flight;
	_route params ["_start", "_drop"];

	private _direction = _start getDir _drop;
	private _side = ["Get", [_id, "side"]] call SAEF_ABN_fnc_Flight;
	private _aircraft = ["Spawn", [_className, _side, _start, _direction]] call SAEF_ABN_fnc_Aircraft;

	["Route", [_aircraft, _route select [1]]] call SAEF_ABN_fnc_Aircraft;

	_aircraft setVariable ["SAEF_ABN_FlightId", _id, true];
	private _jumpStyle = ["Get", [_id, "jumpStyle", ""]] call SAEF_ABN_fnc_Flight;
	if (_jumpStyle == "") then
	{
		_jumpStyle = ["Profile", [_className, "jumpStyle"]] call SAEF_ABN_fnc_Aircraft;
	};
	_aircraft setVariable ["SAEF_ABN_JumpStyle", _jumpStyle, true];
	["Set", [_id, "aircraft", _aircraft]] call SAEF_ABN_fnc_Flight;

	private _freeSeats = _aircraft emptyPositions "Cargo";
	private _seats = ["Get", [_id, "seats"]] call SAEF_ABN_fnc_Flight;
	if ((_seats < 0) || {_seats > _freeSeats}) then
	{
		_seats = _freeSeats;
		["Set", [_id, "seats", _seats]] call SAEF_ABN_fnc_Flight;
	};

	// AI first, so players take the seats nearest the door
	private _fillers = ["Get", [_id, "fillers"]] call SAEF_ABN_fnc_Flight;
	if (!(_fillers isEqualTo []) && {_freeSeats > _seats}) then
	{
		private _group = createGroup [_side, true];
		for "_i" from 1 to (_freeSeats - _seats) do
		{
			private _unit = _group createUnit [selectRandom _fillers, [0,0,0], [], 0, "CAN_COLLIDE"];
			_unit setVariable ["acex_headless_blacklist", true];
			_unit moveInCargo _aircraft;
		};
	};

	["Set", [_id, "phase", "BOARDING"]] call SAEF_ABN_fnc_Flight;
	["Watchdog", [_aircraft, _start, _direction]] spawn SAEF_ABN_fnc_Aircraft;
	["Phase", [_id]] spawn SAEF_ABN_fnc_Flight;

	_aircraft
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
	if ((count _passengers) >= _seats) exitWith { false };
	if (_unit in _passengers) exitWith { false };

	_passengers pushBack _unit;

	if ((count _passengers) >= _seats) then
	{
		["Set", [_id, "phase", "CLOSED"]] call SAEF_ABN_fnc_Flight;
	};

	private _boardOptions = ["screenText", "hideHud", "flak", "misdrop"] apply {
		["Get", [_id, _x]] call SAEF_ABN_fnc_Flight
	};
	private _aircraft = ["Get", [_id, "aircraft"]] call SAEF_ABN_fnc_Flight;

	[_scriptTag, 3, ["[%1] boarded flight [%2] (%3 of %4 seats)", _unit, _id, count _passengers, _seats]]
		call RS_fnc_LoggingHelper;
	["Board", [_aircraft, _boardOptions]] remoteExec ["SAEF_ABN_fnc_Passenger", _unit];

	true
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
			&& {(count (_y get "passengers")) < (_y get "seats")}) then
		{
			_found = _x;
		};
	} forEach (["Registry"] call SAEF_ABN_fnc_Flight);

	_found
};

/*
	-- REQUEST --
	A player asks for a paradrop ("PARA") or a cargo drop ("CARGO") over a deployment beacon. Joins an open
	flight to the same beacon or starts a new one; tells the player when it can't.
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
	// In from the south over the beacon, a turn to the north, and back out to the south
	private _route =
	[
		_location getRelPos [3000, 180],
		getPosATL _location,
		_location getRelPos [1000, 0],
		_location getRelPos [3000, 180]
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
				["jumpInterval", 1], ["jumpStyle", "EJECT"]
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
		_aircraft setVehicleLock "UNLOCKED";

		private _jumpers = call _players;
		if !(_jumpers isEqualTo []) then
		{
			["Lights", [_aircraft, "RED"]] call SAEF_ABN_fnc_Aircraft;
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
			["Lights", [_aircraft, "GREEN"]] call SAEF_ABN_fnc_Aircraft;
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
