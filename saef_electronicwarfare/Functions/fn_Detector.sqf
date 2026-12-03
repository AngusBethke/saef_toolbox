/**
	@namespace SAEF_EW
	@class Detector
	@method SAEF_EW_fnc_Detector
	@file fn_Detector.sqf
	@summary The drone detector (Contact's spectrum device): Init, Has, Signals, Tick, Display, Scan

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Scan"] call SAEF_EW_fnc_Detector;``` (player)
**/

/*
	fn_Detector.sqf

	Description:
		A player carrying the detector (a weapon whose class contains SAEF_EW_DetectorClass, Contact's spectrum device by
		default) hears a beep that speeds up as a hostile drone closes in, within SAEF_EW_DetectorRange. Hostile drones,
		the operator teams flying them and active enemy jammers all give a signal.

		The ACE self-action "Scan for drones" gives a rough bearing and range to the strongest signal. While the device
		is in the player's hands, the signals are also shown on its own display (strongest where the player points).

	How to Call:
		["Init"] call SAEF_EW_fnc_Detector;		// player, once (Core does this)
		["Scan"] call SAEF_EW_fnc_Detector;		// player
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Detector";

/*
	-- INIT --
	Player: the half-second check and the Scan action.
*/
if (toUpper _type == "INIT") exitWith
{
	[{ ["Tick"] call SAEF_EW_fnc_Detector; }, 0.5] call CBA_fnc_addPerFrameHandler;

	private _action = ["SAEF_EW_Scan", "Scan for drones", "",
		{ ["Scan"] call SAEF_EW_fnc_Detector; },
		{ ["Has"] call SAEF_EW_fnc_Detector }
	] call ace_interact_menu_fnc_createAction;

	[player, 1, ["ACE_SelfActions", "SAEF_EW_Actions"], _action, true] call ace_interact_menu_fnc_addActionToObject;
};

/*
	-- HAS --
	True if the player carries the detector.
*/
if (toUpper _type == "HAS") exitWith
{
	private _fragment = toLower SAEF_EW_DetectorClass;
	((weapons player) findIf { (toLower _x) find _fragment >= 0 }) > -1
};

/*
	-- SIGNALS --
	Hostile signals in range of the player: [[distance, bearing, label], ...], nearest first.
*/
if (toUpper _type == "SIGNALS") exitWith
{
	private _side = side group player;
	private _signals = [];

	{
		if (alive _x && {(_x distance player) < SAEF_EW_DetectorRange} && {["Hostile", [_side, side _x]] call SAEF_EW_fnc_Core}) then
		{
			_signals pushBack [_x distance player, player getDir _x, "Drone"];

			private _operator = (_x getVariable ["SAEF_EW_Drone", []]) param [4, objNull];
			if (alive _operator && {(_operator distance player) < SAEF_EW_DetectorRange}) then
			{
				_signals pushBack [_operator distance player, player getDir _operator, "Drone operator"];
			};
		};
	} forEach allUnitsUAV;

	{
		_x params ["_object", "_jammerSide", "", "_active"];
		if (_active && {alive _object} && {(_object distance player) < SAEF_EW_DetectorRange} && {["Hostile", [_side, _jammerSide]] call SAEF_EW_fnc_Core}) then
		{
			_signals pushBack [_object distance player, player getDir _object, "Jammer"];
		};
	} forEach (missionNamespace getVariable ["SAEF_EW_Jammers", []]);

	_signals sort true;
	_signals
};

/*
	-- TICK --
	Player: beeps faster the closer the nearest signal is, and feeds the device's display.
*/
if (toUpper _type == "TICK") exitWith
{
	if (!alive player || {!(["Has"] call SAEF_EW_fnc_Detector)}) exitWith {};

	private _signals = ["Signals"] call SAEF_EW_fnc_Detector;
	["Display", [_signals]] call SAEF_EW_fnc_Detector;

	if (_signals isEqualTo []) exitWith {};

	// Every tick when close, every sixth tick (3 s) at the edge of range
	private _nearest = (_signals select 0) select 0;
	private _every = (ceil ((_nearest / SAEF_EW_DetectorRange) * 6)) max 1;
	private _count = (player getVariable ["SAEF_EW_DetectorCount", 0]) + 1;
	player setVariable ["SAEF_EW_DetectorCount", _count];

	if ((_count mod _every) == 0) then
	{
		playSound SAEF_EW_DetectorSound;
	};
};

/*
	-- DISPLAY --
	Player: while the spectrum device is in the player's hands, shows each signal on its display, strongest where the
	player points. Uses the device's own mission variables (#EM_...).
*/
if (toUpper _type == "DISPLAY") exitWith
{
	_params params ["_signals"];

	if !((toLower (currentWeapon player)) find (toLower SAEF_EW_DetectorClass) >= 0) exitWith {};

	private _frequencies = createHashMapFromArray [["Drone", 433], ["Drone operator", 410], ["Jammer", 460]];
	private _heading = getDir player;
	private _values = [];

	{
		_x params ["_distance", "_bearing", "_label"];
		private _offAxis = abs (((_bearing - _heading) + 540) mod 360 - 180);
		private _facing = (cos (_offAxis min 90)) max 0.1;
		private _strength = -110 + (70 * (1 - (_distance / SAEF_EW_DetectorRange)) * _facing);
		_values append [_frequencies getOrDefault [_label, 433], _strength];
	} forEach _signals;

	missionNamespace setVariable ["#EM_FMin", 390];
	missionNamespace setVariable ["#EM_FMax", 500];
	missionNamespace setVariable ["#EM_SMin", -110];
	missionNamespace setVariable ["#EM_SMax", -40];
	missionNamespace setVariable ["#EM_Values", _values];
};

/*
	-- SCAN --
	Player: a rough bearing and range to the strongest signal, e.g. "Drone, north-east, about 400 m".
*/
if (toUpper _type == "SCAN") exitWith
{
	private _signals = ["Signals"] call SAEF_EW_fnc_Detector;

	if (_signals isEqualTo []) exitWith { ["Nothing on the detector"] call CBA_fnc_notify; };

	(_signals select 0) params ["_distance", "_bearing", "_label"];

	private _directions = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"];
	private _direction = _directions select ((round (_bearing / 45)) mod 8);
	private _rounded = (round (_distance / 50)) * 50 max 50;

	[format ["%1, %2, about %3 m", _label, _direction, _rounded]] call CBA_fnc_notify;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
