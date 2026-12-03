/**
	@namespace SAEF_EW
	@class Signature
	@method SAEF_EW_fnc_Signature
	@file fn_Signature.sqf
	@summary Signature strikes: Register, ClientInit, Transmission, MarkDetected, Tick, Radio, Vehicles, Hit

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Register", [east, [arty_1], true, true, "ARTY"]] call SAEF_EW_fnc_Signature;``` (server)
**/

/*
	fn_Signature.sqf

	Description:
		The enemy listens and watches, and strikes what gives itself away (F4):

		- Direction finding: long-range radio calls made by players from one spot add up. Once SAEF_EW_RadioSeconds of
		  transmission within 300 m have gone out in ten minutes, that spot draws a strike. The briefing warns players.
		- Parked vehicles: SAEF_EW_ClusterSize or more vehicles parked together near players for SAEF_EW_ClusterMinutes
		  draw a strike, but only once the players there have been detected (a spotter or loitering drone saw them, or
		  the enemy knows about the vehicle).

		The first SAEF_EW_WarningStrikes strikes land safely around the players (SAEF_EW_fnc_Strike, Warning); the
		ones after that are real. A spot is struck at most once per SAEF_EW_StrikeCooldown.

		Runs on the server; players' radios report their transmissions to it.

	How to Call:
		["Register", [_side, _guns, _directionFinding, _vehicles, _kind]] call SAEF_EW_fnc_Signature;	// server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Signature";

/*
	-- REGISTER --
	Server: the side starts striking signatures, with the guns (or a virtual kind of strike when it has none).
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params
	[
		["_side", east, [east]],
		["_guns", [], [[]]],
		["_directionFinding", true, [true]],
		["_vehicles", true, [true]],
		["_kind", "ARTY", [""]]
	];

	if (!isServer) exitWith { ["Register", _params] remoteExecCall ["SAEF_EW_fnc_Signature", 2]; };

	private _entry = createHashMapFromArray [
		["side", _side],
		["guns", _guns select { !isNull _x }],
		["directionFinding", _directionFinding],
		["vehicles", _vehicles],
		["kind", toUpper _kind],
		["strikes", 0]
	];

	private _entries = missionNamespace getVariable ["SAEF_EW_Signatures", []];
	_entries pushBack _entry;
	missionNamespace setVariable ["SAEF_EW_Signatures", _entries];

	if (_directionFinding) then
	{
		missionNamespace setVariable ["SAEF_EW_DirectionFinding", true, true];
		["Note", ["RADIO", "The enemy is direction-finding radio traffic. Long-range calls made from one spot will draw fire, so keep them short and move after you send."]] call SAEF_EW_fnc_Briefing;
	};

	if (_vehicles) then
	{
		["Note", ["GROUND", "Vehicles parked together near you are a target once the enemy has found you. Spread them out and keep them moving."]] call SAEF_EW_fnc_Briefing;
	};

	if !(missionNamespace getVariable ["SAEF_EW_SignatureRunning", false]) then
	{
		missionNamespace setVariable ["SAEF_EW_SignatureRunning", true];
		[{ ["Tick"] call SAEF_EW_fnc_Signature; }, 30] call CBA_fnc_addPerFrameHandler;
	};

	["Track", [_guns, "Enemy artillery", "Enemy guns are firing on our positions. Silence them.", _side]] call SAEF_EW_fnc_Tasks;

	[
		_scriptTag,
		3,
		format ["Signature strikes for %1: direction finding %2, vehicles %3, %4 guns", _side, _directionFinding, _vehicles, count _guns]
	] call RS_fnc_LoggingHelper;
};

/*
	-- CLIENTINIT --
	Player: reports each long-range transmission (how long the button was held) to the server while direction finding
	is on.
*/
if (toUpper _type == "CLIENTINIT") exitWith
{
	if (isNil "TFAR_fnc_addEventHandler") exitWith {};

	["SAEF_EW_RadioSignature", "OnTangent", {
		params ["", ["_radio", ""], "", "", ["_buttonDown", false]];

		if !(_radio isEqualType []) exitWith {};	// long-range radios are [object, id]; handhelds are strings

		if (_buttonDown) exitWith { player setVariable ["SAEF_EW_TransmitStart", time]; };

		private _start = player getVariable ["SAEF_EW_TransmitStart", -1];
		if (_start < 0) exitWith {};
		player setVariable ["SAEF_EW_TransmitStart", -1];

		if (missionNamespace getVariable ["SAEF_EW_DirectionFinding", false]) then
		{
			["Transmission", [getPosASL player, time - _start, side group player]] remoteExecCall ["SAEF_EW_fnc_Signature", 2];
		};
	}, missionNamespace] call TFAR_fnc_addEventHandler;
};

/*
	-- TRANSMISSION --
	Server: remembers a long-range transmission.
*/
if (toUpper _type == "TRANSMISSION") exitWith
{
	_params params ["_position", "_seconds", "_side"];

	private _transmissions = missionNamespace getVariable ["SAEF_EW_Transmissions", []];
	_transmissions pushBack [time, _position, _seconds, _side];
	missionNamespace setVariable ["SAEF_EW_Transmissions", _transmissions];
};

/*
	-- MARKDETECTED --
	Server: the enemy has seen players at this position (a spotter or loitering drone found them).
*/
if (toUpper _type == "MARKDETECTED") exitWith
{
	_params params ["_position"];

	if (!isServer) exitWith { ["MarkDetected", _params] remoteExecCall ["SAEF_EW_fnc_Signature", 2]; };

	private _detected = missionNamespace getVariable ["SAEF_EW_Detected", []];
	_detected pushBack [time, _position];
	missionNamespace setVariable ["SAEF_EW_Detected", _detected];
};

/*
	-- TICK --
	Server, every 30 seconds: forgets anything older than ten minutes, then checks radio traffic and parked vehicles
	for every striking side.
*/
if (toUpper _type == "TICK") exitWith
{
	private _since = time - 600;
	missionNamespace setVariable ["SAEF_EW_Transmissions", (missionNamespace getVariable ["SAEF_EW_Transmissions", []]) select { (_x select 0) > _since }];
	missionNamespace setVariable ["SAEF_EW_Detected", (missionNamespace getVariable ["SAEF_EW_Detected", []]) select { (_x select 0) > _since }];

	{
		if (_x get "directionFinding") then { ["Radio", [_x]] call SAEF_EW_fnc_Signature; };
		if (_x get "vehicles") then { ["Vehicles", [_x]] call SAEF_EW_fnc_Signature; };
	} forEach (missionNamespace getVariable ["SAEF_EW_Signatures", []]);
};

/*
	-- RADIO --
	Server: a spot where hostile transmissions within 300 m add up to SAEF_EW_RadioSeconds is struck, and those
	transmissions are used up.
*/
if (toUpper _type == "RADIO") exitWith
{
	_params params ["_entry"];

	private _side = _entry get "side";
	private _transmissions = missionNamespace getVariable ["SAEF_EW_Transmissions", []];
	private _hostile = _transmissions select { ["Hostile", [_side, _x select 3]] call SAEF_EW_fnc_Core };

	private _index = _hostile findIf {
		private _position = _x select 1;
		private _total = 0;
		{ if (((_x select 1) distance2D _position) < 300) then { _total = _total + (_x select 2); }; } forEach _hostile;
		_total >= SAEF_EW_RadioSeconds
	};
	if (_index < 0) exitWith {};

	private _position = (_hostile select _index) select 1;
	missionNamespace setVariable ["SAEF_EW_Transmissions", _transmissions select { ((_x select 1) distance2D _position) >= 300 }];

	[
		_scriptTag,
		3,
		format ["Radio traffic direction-found at %1", mapGridPosition (ASLToAGL _position)]
	] call RS_fnc_LoggingHelper;
	["Hit", [_position, _entry]] call SAEF_EW_fnc_Signature;
};

/*
	-- VEHICLES --
	Server: vehicles near hostile players that have stood still together long enough, where the players have been
	detected, draw a strike.
*/
if (toUpper _type == "VEHICLES") exitWith
{
	_params params ["_entry"];

	private _side = _entry get "side";
	private _players = (["Players"] call SAEF_EW_fnc_Core) select { ["Hostile", [_side, side group _x]] call SAEF_EW_fnc_Core };
	private _parkedFor = SAEF_EW_ClusterMinutes * 60;
	private _parked = [];

	{
		{
			if ((abs (speed _x)) < 1) then
			{
				private _still = _x getVariable ["SAEF_EW_StillSince", -1];
				if (_still < 0) then { _x setVariable ["SAEF_EW_StillSince", time]; _still = time; };
				if ((time - _still) >= _parkedFor) then { _parked pushBackUnique _x; };
			}
			else
			{
				_x setVariable ["SAEF_EW_StillSince", -1];
			};
		} forEach ((_x nearEntities ["LandVehicle", 75]) select { alive _x });
	} forEach _players;

	private _detected = missionNamespace getVariable ["SAEF_EW_Detected", []];

	private _index = _parked findIf {
		private _vehicle = _x;
		private _position = getPosASL _vehicle;

		(({ (_x distance2D _vehicle) < 50 } count _parked) >= SAEF_EW_ClusterSize)
		&& {((_detected findIf { ((_x select 1) distance2D _position) < 150 }) > -1) || {(_side knowsAbout _vehicle) > 1.5}}
	};
	if (_index < 0) exitWith {};

	private _vehicle = _parked select _index;
	{ if ((_x distance2D _vehicle) < 50) then { _x setVariable ["SAEF_EW_StillSince", time]; }; } forEach _parked;

	[_scriptTag, 3, format ["Parked vehicles detected at %1", mapGridPosition _vehicle]] call RS_fnc_LoggingHelper;
	["Hit", [getPosASL _vehicle, _entry]] call SAEF_EW_fnc_Signature;
};

/*
	-- HIT --
	Server: strikes the position, at most once per SAEF_EW_StrikeCooldown for its 200 m square. The side's first
	SAEF_EW_WarningStrikes strikes are warnings that land safely around the players.
*/
if (toUpper _type == "HIT") exitWith
{
	_params params ["_position", "_entry"];

	private _key = format ["%1_%2", floor ((_position select 0) / 200), floor ((_position select 1) / 200)];
	private _cooldowns = missionNamespace getVariable ["SAEF_EW_SignatureCooldowns", createHashMap];
	if (time < (_cooldowns getOrDefault [_key, 0])) exitWith {};
	_cooldowns set [_key, time + SAEF_EW_StrikeCooldown];
	missionNamespace setVariable ["SAEF_EW_SignatureCooldowns", _cooldowns];

	private _strikes = _entry get "strikes";
	_entry set ["strikes", _strikes + 1];

	private _side = _entry get "side";
	private _guns = (_entry get "guns") select { alive _x };

	if (_strikes < SAEF_EW_WarningStrikes) exitWith
	{
		["Warning", [_position, _side, _guns]] call SAEF_EW_fnc_Strike;
	};

	["Fire", [_position, _side, _guns, _entry get "kind"]] call SAEF_EW_fnc_Strike;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
