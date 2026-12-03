/**
	@namespace SAEF_EW
	@class Launcher
	@method SAEF_EW_fnc_Launcher
	@file fn_Launcher.sqf
	@summary Drone launch points and operator teams: Start, Tick, Team

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Team", [_group, "FPV", 120, -1, 300, false]] call SAEF_EW_fnc_Launcher;``` (where the group is local)
**/

/*
	fn_Launcher.sqf

	Description:
		Launches drones over and over, one airborne at a time, while a hostile player is within the activation
		distance, the side's cap allows it and the machine is not overloaded (SAEF_EW_fnc_Core, CanLaunch).

		A launch point launches from a fixed position (EW: Drone Launch Point module). An operator team launches from
		its leader and moves after each launch; killing the team stops the launches, and while one of its drones is
		up the detector picks the team up (SAEF Automated Spawning's Drone Operator Team module, or Team below).

		Spotters orbit the launch point (a team's spotter orbits the player it found). FPV and grenade drones are sent
		to the nearest hostile player's position and search from there. Loitering munitions circle the launch point.

		Runs on the machine that owns the drones; the modules send launch points to a headless client.

	How to Call:
		["Start", [_kind, _side, _positionASL, _radius, _class, _fibre, _tag, _stock, _interval, _activation]] call SAEF_EW_fnc_Launcher;
		["Team", [_group, _kind, _interval, _stock, _relocate, _fibre]] call SAEF_EW_fnc_Launcher;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Launcher";

/*
	-- START --
	Starts a launcher on this machine, checking every five seconds.
*/
if (toUpper _type == "START") exitWith
{
	_params params
	[
		["_kind", "FPV", [""]],
		["_side", east, [east]],
		["_position", [0, 0, 0], [[]]],
		["_radius", 500, [0]],
		["_class", "", [""]],
		["_fibre", false, [false]],
		["_tag", "", [""]],
		["_stock", -1, [0]],
		["_interval", 120, [0]],
		["_activation", 2000, [0]],
		["_group", grpNull, [grpNull]],
		["_relocate", 0, [0]]
	];

	private _launcher = createHashMapFromArray [
		["kind", toUpper _kind],
		["side", _side],
		["position", _position],
		["radius", _radius],
		["class", _class],
		["fibre", _fibre],
		["tag", _tag],
		["stock", _stock],
		["interval", _interval],
		["activation", _activation],
		["group", _group],
		["relocate", _relocate],
		["next", time],
		["drones", []]
	];

	[{
		params ["_args", "_handle"];
		_args params ["_launcher"];

		if !(["Tick", [_launcher]] call SAEF_EW_fnc_Launcher) then
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
		};
	}, 5, [_launcher]] call CBA_fnc_addPerFrameHandler;

	[_scriptTag, 3, format ["Started %1 launcher for %2 (team: %3)", _kind, _side, _group]] call RS_fnc_LoggingHelper;
};

/*
	-- TICK --
	Launches the next drone when everything allows it. Returns false when the launcher is finished (out of stock, or
	its team is dead).
*/
if (toUpper _type == "TICK") exitWith
{
	_params params ["_launcher"];

	private _group = _launcher get "group";
	private _hasTeam = !isNull _group;

	if (_hasTeam && {({ alive _x } count (units _group)) == 0}) exitWith { false };
	if ((_launcher get "stock") == 0) exitWith { false };

	private _drones = (_launcher get "drones") select { alive _x };
	_launcher set ["drones", _drones];

	if ((time < (_launcher get "next")) || {_drones isNotEqualTo []}) exitWith { true };

	private _side = _launcher get "side";
	private _kind = _launcher get "kind";
	private _origin = if (_hasTeam) then { getPosASL (leader _group) } else { _launcher get "position" };

	private _player = ["NearestEnemyPlayer", [_origin, _side, _launcher get "activation"]] call SAEF_EW_fnc_Core;
	if (isNull _player) exitWith { true };
	if !(["CanLaunch", [_side, _kind]] call SAEF_EW_fnc_Core) exitWith { true };

	private _center = switch (true) do
	{
		case (_kind in ["FPV", "GRENADE"]): { getPosASL _player };
		case (_hasTeam && {_kind == "SPOTTER"}): { getPosASL _player };
		default { _origin };
	};

	private _operator = if (_hasTeam) then { leader _group } else { objNull };

	private _drone = ["Spawn", [
		_kind, _side, _origin, _center, _launcher get "radius", _launcher get "class",
		_launcher get "fibre", _launcher get "tag", _operator
	]] call SAEF_EW_fnc_Drone;

	_drones pushBack _drone;
	_launcher set ["next", time + (_launcher get "interval")];
	if ((_launcher get "stock") > 0) then { _launcher set ["stock", (_launcher get "stock") - 1]; };

	// The team moves on after a launch, so finding it takes work
	private _relocate = _launcher get "relocate";
	if (_hasTeam && {_relocate > 0}) then
	{
		private _move = ["Offset", [_origin, _relocate * (0.5 + random 0.5), random 360]] call SAEF_EW_fnc_Drone;
		_group move (ASLToAGL _move);
	};

	true
};

/*
	-- TEAM --
	Makes a group an operator team. Called from the spawner's group code for every unit, so it only acts once per group.
	Must run where the group is local.
*/
if (toUpper _type == "TEAM") exitWith
{
	_params params
	[
		["_group", grpNull, [grpNull, objNull]],
		["_kind", "FPV", [""]],
		["_interval", 120, [0]],
		["_stock", -1, [0]],
		["_relocate", 300, [0]],
		["_fibre", false, [false]]
	];

	if (_group isEqualType objNull) then { _group = group _group; };
	if (isNull _group || {_group getVariable ["SAEF_EW_OperatorTeam", false]}) exitWith {};
	_group setVariable ["SAEF_EW_OperatorTeam", true, true];

	private _radius = createHashMapFromArray [
		["SPOTTER", 400],
		["GRENADE", 300],
		["LOITER", 1500]
	] getOrDefault [toUpper _kind, 500];

	["Start", [
		_kind,
		side _group,
		getPosASL (leader _group),
		_radius,
		"",
		_fibre,
		"",
		_stock,
		_interval,
		2000,
		_group,
		_relocate
	]] call SAEF_EW_fnc_Launcher;
	["Note", ["SKY", _kind]] remoteExecCall ["SAEF_EW_fnc_Briefing", 2];
	["Track", [
		units _group,
		"Drone team",
		"An enemy drone team is operating nearby. Find the operators (the detector picks them up while their drone is in the air) and take them out.",
		side _group
	]] remoteExecCall ["SAEF_EW_fnc_Tasks", 2];
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
