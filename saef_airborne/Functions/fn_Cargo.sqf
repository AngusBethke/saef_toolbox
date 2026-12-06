/**
	@namespace SAEF_ABN
	@class Cargo
	@method SAEF_ABN_fnc_Cargo
	@file fn_Cargo.sqf
	@summary Cargo methods: Drop, Dummies

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Drop", [_aircraft, "B_supplyCrate_F", []]] spawn SAEF_ABN_fnc_Cargo;```
**/

/*
	fn_Cargo.sqf

	Description:
		What a flight drops at the green light that isn't a player: a supply crate on a parachute, or empty
		parachutes for an ambient fly-over. Server side; both methods must be spawned.

	How to Call:
		[
			_type,		// The method: Drop, Dummies
			_params		// (Optional) The method's parameters
		] spawn SAEF_ABN_fnc_Cargo;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Cargo";

/*
	-- DROP --
	Drops a crate of the class under the aircraft on its profile's cargo chute, runs the mission's scripts on it
	([_crate] + params), and lets go of the chute on landing (or after two minutes).
*/
if (toUpper _type == "DROP") exitWith
{
	_params params
	[
		["_aircraft", objNull, [objNull]],
		["_className", "", [""]],
		["_additionalScripts", [], [[]]]
	];

	if (_className == "") exitWith
	{
		[_scriptTag, 1, ["No cargo class given for the drop from [%1]", _aircraft]] call RS_fnc_LoggingHelper;
	};

	private _dropPosition = _aircraft modelToWorld [0, -15, -10];
	private _chuteClass = ["Profile", [typeOf _aircraft, "cargoChute"]] call SAEF_ABN_fnc_Aircraft;
	private _chute = createVehicle [_chuteClass, _dropPosition, [], 0, "CAN_COLLIDE"];
	private _crate = createVehicle [_className, _dropPosition, [], 0, "CAN_COLLIDE"];
	_crate attachTo [_chute, [0, 0, 0]];

	{
		_x params ["_scriptParams", "_script"];
		["Spawn", [_script, [_crate] + _scriptParams]] call RS_fnc_MissionScript;
	} forEach _additionalScripts;

	private _timeout = time + 120;
	waitUntil {
		sleep 0.5;
		(isNull _chute) || {((getPosATL _crate) select 2) < 1} || {time > _timeout}
	};

	detach _crate;
	[_scriptTag, 3, ["Crate [%1] landed at %2", _crate, getPosATL _crate]] call RS_fnc_LoggingHelper;
};

/*
	-- DUMMIES --
	Drops empty parachutes behind the aircraft (twelve, two seconds apart) and deletes each one near the ground.
*/
if (toUpper _type == "DUMMIES") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_count", 12, [0]], ["_interval", 2, [0]]];

	private _chuteClass = ["Profile", [typeOf _aircraft, "dummyChute"]] call SAEF_ABN_fnc_Aircraft;

	for "_i" from 1 to _count do
	{
		if (!alive _aircraft) exitWith {};

		private _chute = createVehicle [_chuteClass, _aircraft modelToWorld [0, -10, -10], [], 0, "CAN_COLLIDE"];

		[_chute] spawn
		{
			params ["_chute"];
			waitUntil {
				sleep 5;
				(isNull _chute) || {((getPosATL _chute) select 2) < 20}
			};
			deleteVehicle _chute;
		};

		sleep _interval;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
