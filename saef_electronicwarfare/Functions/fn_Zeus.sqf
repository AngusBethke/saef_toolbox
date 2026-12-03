/**
	@namespace SAEF_EW
	@class Zeus
	@method SAEF_EW_fnc_Zeus
	@file fn_Zeus.sqf
	@summary Zeus modules for drones and EW (needs ZEN): Init, Drone, Team, Jammer, Strike, ServerDrone

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Init"] call SAEF_EW_fnc_Zeus;``` (player; Core does this)
**/

/*
	fn_Zeus.sqf

	Description:
		With Zeus Enhanced loaded, adds a "SAEF Drones and EW" category of Zeus modules:

			Launch drone			a spotter, FPV, grenade drone or loitering munition from where it is placed
			Drone operator team		makes the group of the unit it is placed on an operator team
			Jammer					makes the object it is placed on a jammer
			Stand-off strike		rockets, a glide bomb, a cruise missile or artillery where it is placed

		Each one asks for its settings in a dialog. Without ZEN nothing is added.

	How to Call:
		["Init"] call SAEF_EW_fnc_Zeus;		// player (Core does this)
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Zeus";

/*
	-- INIT --
	Player: registers the modules when ZEN is loaded.
*/
if (toUpper _type == "INIT") exitWith
{
	if (isNil "zen_custom_modules_fnc_register") exitWith {};

	private _category = "SAEF Drones and EW";

	[_category, "Launch drone", { ["Drone", _this] call SAEF_EW_fnc_Zeus; }] call zen_custom_modules_fnc_register;
	[_category, "Drone operator team", { ["Team", _this] call SAEF_EW_fnc_Zeus; }] call zen_custom_modules_fnc_register;
	[_category, "Jammer", { ["Jammer", _this] call SAEF_EW_fnc_Zeus; }] call zen_custom_modules_fnc_register;
	[_category, "Stand-off strike", { ["Strike", _this] call SAEF_EW_fnc_Zeus; }] call zen_custom_modules_fnc_register;
};

/*
	-- DRONE --
	Zeus: asks for the kind and side, then launches one drone from the position (on a headless client if there is one).
*/
if (toUpper _type == "DRONE") exitWith
{
	_params params ["_position"];

	["Launch drone", [
		[
			"COMBO",
			"Drone",
			[["SPOTTER", "FPV", "GRENADE", "LOITER"], ["Spotter", "FPV attack", "Grenade drop", "Loitering munition"], 1]
		],
		["SIDES", "Side", east],
		["CHECKBOX", "Fibre-optic (ignores jammers)", false]
	], {
		params ["_values", "_position"];
		_values params ["_kind", "_side", "_fibre"];
		["ServerDrone", [_position, _kind, _side, _fibre]] remoteExecCall ["SAEF_EW_fnc_Zeus", 2];
	}, {}, _position] call zen_dialog_fnc_create;
};

/*
	-- SERVERDRONE --
	Server: launches the Zeus drone. Attack drones head for the nearest hostile player within 2 km.
*/
if (toUpper _type == "SERVERDRONE") exitWith
{
	_params params ["_position", "_kind", "_side", "_fibre"];

	private _center = _position;
	if (_kind in ["FPV", "GRENADE"]) then
	{
		private _player = ["NearestEnemyPlayer", [_position, _side, 2000]] call SAEF_EW_fnc_Core;
		if (!isNull _player) then { _center = getPosASL _player; };
	};

	private _radius = createHashMapFromArray [["SPOTTER", 400], ["GRENADE", 300], ["LOITER", 1500]] getOrDefault [_kind, 500];

	[
		["Spawn", [_kind, _side, _position, _center, _radius, "", _fibre]],
		"SAEF_EW_fnc_Drone",
		"call"
	] call RS_fnc_ExecScriptHandler;
};

/*
	-- TEAM --
	Zeus: makes the group of the unit the module was placed on an operator team.
*/
if (toUpper _type == "TEAM") exitWith
{
	_params params ["", ["_unit", objNull]];

	if (isNull _unit || {!(_unit isKindOf "CAManBase")}) exitWith { ["Place the module on a unit"] call CBA_fnc_notify; };

	["Drone operator team", [
		[
			"COMBO",
			"Drone",
			[["SPOTTER", "FPV", "GRENADE", "LOITER"], ["Spotter", "FPV attack", "Grenade drop", "Loitering munition"], 1]
		],
		["SLIDER", "Launch interval (s)", [30, 600, 120, 0]],
		["SLIDER", "Move after launch (m)", [0, 1000, 300, 0]],
		["CHECKBOX", "Fibre-optic (ignores jammers)", false]
	], {
		params ["_values", "_unit"];
		_values params ["_kind", "_interval", "_relocate", "_fibre"];
		["Team", [
			group _unit,
			_kind,
			_interval,
			-1,
			_relocate,
			_fibre
		]] remoteExecCall ["SAEF_EW_fnc_Launcher", leader (group _unit)];
	}, {}, _unit] call zen_dialog_fnc_create;
};

/*
	-- JAMMER --
	Zeus: makes the object the module was placed on a jammer.
*/
if (toUpper _type == "JAMMER") exitWith
{
	_params params ["", ["_object", objNull]];

	if (isNull _object) exitWith { ["Place the module on an object"] call CBA_fnc_notify; };

	["Jammer", [
		["SIDES", "Works for", west],
		["SLIDER", "Radius (m)", [50, 2000, SAEF_EW_JammerRadius, 0]],
		["CHECKBOX", "Jams drones", true],
		["CHECKBOX", "Jams radios", false],
		["CHECKBOX", "Denies GPS", false],
		["CHECKBOX", "Players can switch it", true]
	], {
		params ["_values", "_object"];
		_values params ["_side", "_radius", "_drones", "_radio", "_gps", "_toggle"];

		private _modes = [];
		if (_drones) then { _modes pushBack "DRONE"; };
		if (_radio) then { _modes pushBack "RADIO"; };
		if (_gps) then { _modes pushBack "GPS"; };

		["Register", [_object, _side, _radius, true, _modes, _toggle]] call SAEF_EW_fnc_Jammer;
	}, {}, _object] call zen_dialog_fnc_create;
};

/*
	-- STRIKE --
	Zeus: a salvo on the position.
*/
if (toUpper _type == "STRIKE") exitWith
{
	_params params ["_position"];

	["Stand-off strike", [
		["COMBO", "Weapon", [["ARTY", "ROCKET", "GLIDE", "CRUISE"], ["Artillery", "Rockets", "Glide bomb", "Cruise missile"], 1]],
		["SLIDER", "Rounds", [1, 12, 4, 0]],
		["SLIDER", "Spread (m)", [0, 200, 40, 0]],
		["SIDES", "Fired by", west]
	], {
		params ["_values", "_position"];
		_values params ["_kind", "_rounds", "_spread", "_side"];
		["Salvo", [_position, _kind, round _rounds, _spread, _side]] remoteExecCall ["SAEF_EW_fnc_Strike", 2];
	}, {}, _position] call zen_dialog_fnc_create;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
