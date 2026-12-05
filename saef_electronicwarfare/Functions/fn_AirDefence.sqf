/**
	@namespace SAEF_EW
	@class AirDefence
	@method SAEF_EW_fnc_AirDefence
	@file fn_AirDefence.sqf
	@summary Air defence and counter-missile batteries: Register, Town, Live, ServerTick, CoverAt, Launch, FireWatch, Fired, Watch, FindBattery, Intercept, Airburst, UseInterceptor

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Register", ["sofia", [radar_1], [sam_1, sam_2], 4000, 100, east]] call SAEF_EW_fnc_AirDefence;``` (server)
**/

/*
	fn_AirDefence.sqf

	Description:
		An air-defence site is one or more radars and its launchers. Its cover is a circle around each live radar, and
		it sees only what flies above its detection height (above the ground). While any radar lives:

		- Aircraft (F1): a hostile aircraft inside the cover and above the height gets a lock warning, then a SAM from
		  the nearest live launcher (or from off-map if none is placed and SAEF_EW_ADOffMap allows it). Flying low keeps
		  an aircraft under the radar.
		- Counter-missile batteries (F2): a missile, rocket or bomb fired by a hostile aircraft from above the height is
		  watched, and once it comes within the cover (plus SAEF_EW_InterceptMargin) the nearest launcher with stock fires
		  an interceptor at it, which bursts in the air. Batteries hold SAEF_EW_Interceptors and reload when empty, so a
		  salvo can saturate them. Scripted stand-off strikes (SAEF_EW_fnc_Strike) are watched the same way.

		Killing every radar takes the site down for everyone. The briefing (N1) describes each site, and players near a
		radar or launcher get an optional task to destroy it.

		The site list (SAEF_EW_AirDefence) and battery stock live on the server and are broadcast when they change.
		Interception runs on the machine that fired the shot, because that machine owns the projectile.

	How to Call:
		["Register", [_name, _radars, _launchers, _radius, _height, _side]] call SAEF_EW_fnc_AirDefence;	// server
		["Watch", [_projectile, _firedHeight, _shooterSide]] call SAEF_EW_fnc_AirDefence;				// where the projectile is local
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_AirDefence";

/*
	-- REGISTER --
	Server: adds a site and starts the server's two-second check.
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params
	[
		["_name", "site", [""]],
		["_radars", [], [[]]],
		["_launchers", [], [[]]],
		["_radius", 0, [0]],
		["_height", 0, [0]],
		["_side", east, [east]]
	];

	if (!isServer) exitWith { ["Register", _params] remoteExecCall ["SAEF_EW_fnc_AirDefence", 2]; };

	_radars = _radars select { !isNull _x };
	_launchers = _launchers select { !isNull _x };
	if (_radars isEqualTo []) exitWith { [_scriptTag, 1, ["Site [%1] has no radar, not registered", _name]] call RS_fnc_LoggingHelper; };

	if (_radius <= 0) then { _radius = SAEF_EW_ADRadius; };
	if (_height <= 0) then { _height = SAEF_EW_ADHeight; };

	{ _x setVariable ["SAEF_EW_Interceptors", SAEF_EW_Interceptors, true]; } forEach _launchers;

	private _sites = missionNamespace getVariable ["SAEF_EW_AirDefence", []];
	_sites pushBack [_name, _radars, _launchers, _radius, _height, _side, false];
	missionNamespace setVariable ["SAEF_EW_AirDefence", _sites, true];

	if !(missionNamespace getVariable ["SAEF_EW_AirDefenceRunning", false]) then
	{
		missionNamespace setVariable ["SAEF_EW_AirDefenceRunning", true];
		[{ ["ServerTick"] call SAEF_EW_fnc_AirDefence; }, 2] call CBA_fnc_addPerFrameHandler;
	};

	private _town = ["Town", [getPosASL (_radars select 0)]] call SAEF_EW_fnc_AirDefence;
	["Note", ["GROUND", format [
		"Enemy air defence covers about %1 km around %2. Aircraft above %3 m inside it are engaged, and missiles or bombs fired into it from altitude are shot down. Fly low, or destroy the radar.",
		round (_radius / 1000), _town, round _height
	]]] call SAEF_EW_fnc_Briefing;

	["Track", [
		_radars,
		"Enemy radar",
		format ["The radar near %1 holds the enemy air defence up. Destroy it and our aircraft and strikes can get through.", _town],
		_side
	]] call SAEF_EW_fnc_Tasks;
	{
		["Track", [
			[_x],
			"Counter-missile battery",
			format ["A battery near %1 shoots down our missiles and bombs. Destroy it.", _town],
			_side
		]] call SAEF_EW_fnc_Tasks;
	} forEach _launchers;

	[
		_scriptTag,
		3,
		["Registered air-defence site [%1]: %2 radars, %3 launchers, %4 m, above %5 m", _name, count _radars, count _launchers, _radius, _height]
	] call RS_fnc_LoggingHelper;
};

/*
	-- TOWN --
	The name of the nearest town to a position, for briefings and tasks.
*/
if (toUpper _type == "TOWN") exitWith
{
	_params params ["_position"];

	private _location = nearestLocation [ASLToAGL _position, "NameCity"];
	if (isNull _location) exitWith { mapGridPosition (ASLToAGL _position) };

	text _location
};

/*
	-- LIVE --
	True if any of the site's radars is alive.
*/
if (toUpper _type == "LIVE") exitWith
{
	_params params ["_site"];

	((_site select 1) findIf { alive _x }) > -1
};

/*
	-- SERVERTICK --
	Server: takes down sites whose radars are dead, and engages hostile aircraft flying high inside live cover.
*/
if (toUpper _type == "SERVERTICK") exitWith
{
	private _sites = missionNamespace getVariable ["SAEF_EW_AirDefence", []];
	private _changed = false;

	{
		if (!(_x select 6) && {!(["Live", [_x]] call SAEF_EW_fnc_AirDefence)}) then
		{
			_x set [6, true];
			_changed = true;
			private _town = ["Town", [getPosASL ((_x select 1) select 0)]] call SAEF_EW_fnc_AirDefence;
			["Notify", [format ["Enemy air defence near %1 is down", _town], 0]] call SAEF_EW_fnc_Core;
			[_scriptTag, 3, ["Site [%1] is down", _x select 0]] call RS_fnc_LoggingHelper;
		};
	} forEach _sites;

	if (_changed) then { missionNamespace setVariable ["SAEF_EW_AirDefence", _sites, true]; };

	{
		private _aircraft = _x;
		private _height = (getPosATL _aircraft) select 2;

		// Aircraft down low are out of sight, so a landed helicopter gets a fresh warning when it climbs again
		private _site = [];
		if (_height > 20) then
		{
			_site = ["CoverAt", [getPosASL _aircraft, _height, side _aircraft, 0]] call SAEF_EW_fnc_AirDefence;
		};

		if (_site isEqualTo []) then
		{
			_aircraft setVariable ["SAEF_EW_LockStart", -1];
		}
		else
		{
			private _lockStart = _aircraft getVariable ["SAEF_EW_LockStart", -1];

			if (_lockStart < 0) then
			{
				_aircraft setVariable ["SAEF_EW_LockStart", time];
				private _crew = (crew _aircraft) select { isPlayer _x };
				if (_crew isNotEqualTo []) then { ["Notify", ["Missile lock warning", _crew]] call SAEF_EW_fnc_Core; };
			}
			else
			{
				if (((time - _lockStart) > SAEF_EW_ADWarning) && {time > (_aircraft getVariable ["SAEF_EW_NextSam", 0])}) then
				{
					_aircraft setVariable ["SAEF_EW_NextSam", time + 10];
					["Launch", [_site, _aircraft]] call SAEF_EW_fnc_AirDefence;
				};
			};
		};
	} forEach ((entities "Air") select { alive _x && {!(_x isKindOf "ParachuteBase")} && {(crew _x) isNotEqualTo []} });
};

/*
	-- COVERAT --
	The first live site hostile to the side whose cover holds the position (plus a margin) and whose detection height
	is below the given height, or [].
*/
if (toUpper _type == "COVERAT") exitWith
{
	_params params ["_position", "_height", "_side", ["_margin", 0]];

	private _sites = (missionNamespace getVariable ["SAEF_EW_AirDefence", []]) select {
		_x params ["", "_radars", "", "_radius", "_siteHeight", "_siteSide", "_down"];

		!_down
		&& {_height > _siteHeight}
		&& {["Hostile", [_side, _siteSide]] call SAEF_EW_fnc_Core}
		&& {(_radars findIf { alive _x && {((getPosASL _x) distance2D _position) < (_radius + _margin)} }) > -1}
	};

	if (_sites isEqualTo []) exitWith { [] };
	_sites select 0
};

/*
	-- LAUNCH --
	Server: fires a SAM at the aircraft from the site's nearest live launcher, or from off-map.
*/
if (toUpper _type == "LAUNCH") exitWith
{
	_params params ["_site", "_aircraft"];

	private _launchers = (_site select 2) select { alive _x };
	private _from = [];

	if (_launchers isNotEqualTo []) then
	{
		private _launcher = ([_launchers, [], { _x distance _aircraft }, "ASCEND"] call BIS_fnc_sortBy) select 0;
		_from = (getPosASL _launcher) vectorAdd [0, 0, 6];
	}
	else
	{
		if (!SAEF_EW_ADOffMap) exitWith {};
		private _radar = ((_site select 1) select { alive _x }) select 0;
		_from = (["Offset", [
			getPosASL _radar,
			(_site select 3) + 3000,
			random 360
		]] call SAEF_EW_fnc_Drone) vectorAdd [0, 0, 150];
	};

	if (_from isEqualTo []) exitWith {};

	private _direction = _from vectorFromTo ((getPosASL _aircraft) vectorAdd [0, 0, 300]);
	["Missile", [SAEF_EW_SamAmmo, _from, _direction, 600, _aircraft, 40, 0.25]] call SAEF_EW_fnc_Guidance;
};

/*
	-- FIREWATCH --
	Every machine: watches shots fired from aircraft (a CBA class event handler, so it costs nothing until a shot).
*/
if (toUpper _type == "FIREWATCH") exitWith
{
	["Air", "Fired", { ["Fired", _this] call SAEF_EW_fnc_AirDefence; }, true, [], true] call CBA_fnc_addClassEventHandler;
};

/*
	-- FIRED --
	A shot from an aircraft, on the machine that fired it: missiles, rockets and bombs fired from above the lowest
	detection height are watched while any site stands.
*/
if (toUpper _type == "FIRED") exitWith
{
	_params params ["_aircraft", "", "", "", "_ammo", "", "_projectile", ["_gunner", objNull]];

	private _shooter = [_gunner, _aircraft] select (isNull _gunner);
	if (!local _shooter || {isNull _projectile}) exitWith {};
	if (((missionNamespace getVariable ["SAEF_EW_AirDefence", []]) findIf { !(_x select 6) }) < 0) exitWith {};

	private _simulation = toLower (getText (configFile >> "CfgAmmo" >> _ammo >> "simulation"));
	if !(_simulation in ["shotmissile", "shotrocket", "shotbomb"]) exitWith {};

	["Watch", [_projectile, (getPosATL _aircraft) select 2, side group _shooter]] call SAEF_EW_fnc_AirDefence;
};

/*
	-- WATCH --
	Checks a projectile four times a second until it enters a battery's reach, then intercepts it.
*/
if (toUpper _type == "WATCH") exitWith
{
	_params params ["_projectile", "_height", "_side"];

	[{
		params ["_args", "_handle"];
		_args params ["_projectile", "_height", "_side"];

		if (isNull _projectile) exitWith { [_handle] call CBA_fnc_removePerFrameHandler; };

		private _battery = ["FindBattery", [getPosASL _projectile, _height, _side]] call SAEF_EW_fnc_AirDefence;
		if (isNull _battery) exitWith {};

		[_handle] call CBA_fnc_removePerFrameHandler;
		["Intercept", [_battery, _projectile]] call SAEF_EW_fnc_AirDefence;
	}, 0.25, [_projectile, _height, _side]] call CBA_fnc_addPerFrameHandler;
};

/*
	-- FINDBATTERY --
	The nearest launcher with interceptors left at a live site that covers the position for a shot fired from the
	height by the side, or objNull.
*/
if (toUpper _type == "FINDBATTERY") exitWith
{
	_params params ["_position", "_height", "_side"];

	private _site = ["CoverAt", [_position, _height, _side, SAEF_EW_InterceptMargin]] call SAEF_EW_fnc_AirDefence;
	if (_site isEqualTo []) exitWith { objNull };

	private _launchers = (_site select 2) select { alive _x && {(_x getVariable ["SAEF_EW_Interceptors", 0]) > 0} };
	if (_launchers isEqualTo []) exitWith { objNull };

	([_launchers, [], { (getPosASL _x) distance _position }, "ASCEND"] call BIS_fnc_sortBy) select 0
};

/*
	-- INTERCEPT --
	Fires an interceptor from the battery on a course that leads the projectile, re-aimed four times a second, and
	bursts it on a timed fuse where they meet.
*/
if (toUpper _type == "INTERCEPT") exitWith
{
	_params params ["_battery", "_projectile"];

	// The server keeps the count; a client lowers its own copy at once so a second shot this frame finds the truth
	if (!isServer) then
	{
		_battery setVariable ["SAEF_EW_Interceptors", ((_battery getVariable ["SAEF_EW_Interceptors", 0]) - 1) max 0];
	};
	["UseInterceptor", [_battery]] remoteExecCall ["SAEF_EW_fnc_AirDefence", 2];

	private _from = (getPosASL _battery) vectorAdd [0, 0, 6];
	private _direction = _from vectorFromTo (getPosASL _projectile);
	private _interceptor = createVehicle [SAEF_EW_InterceptorAmmo, ASLToAGL _from, [], 0, "CAN_COLLIDE"];
	_interceptor setPosASL _from;
	_interceptor setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];

	private _hit = (random 1) < SAEF_EW_InterceptChance;

	["Steer", [_interceptor, _projectile, 900, {
		params ["_interceptor", "_projectile", "_arguments"];
		_arguments params ["_hit"];
		["Airburst", [_interceptor, _projectile, _hit]] call SAEF_EW_fnc_AirDefence;
	}, 15, [_hit], 0.25]] call SAEF_EW_fnc_Guidance;
};

/*
	-- AIRBURST --
	The interceptor bursts. On a hit (the chance rolled, and the round within 150 m) the incoming round is destroyed
	with a big explosion in the sky; otherwise the interceptor bursts alone and the round flies on.
*/
if (toUpper _type == "AIRBURST") exitWith
{
	_params params ["_interceptor", "_projectile", "_hit"];

	private _position = getPosASL _interceptor;
	deleteVehicle _interceptor;

	if (!_hit || {isNull _projectile} || {((getPosASL _projectile) distance _position) > 150}) exitWith
	{
		createVehicle ["HelicopterExploSmall", ASLToAGL _position, [], 0, "CAN_COLLIDE"];
	};

	deleteVehicle _projectile;
	createVehicle ["HelicopterExploBig", ASLToAGL _position, [], 0, "CAN_COLLIDE"];
};

/*
	-- USEINTERCEPTOR --
	Server: one interceptor fewer at the battery. An empty battery reloads in full after SAEF_EW_InterceptorReload.
*/
if (toUpper _type == "USEINTERCEPTOR") exitWith
{
	_params params ["_battery"];

	private _left = ((_battery getVariable ["SAEF_EW_Interceptors", 0]) - 1) max 0;
	_battery setVariable ["SAEF_EW_Interceptors", _left, true];

	if (_left == 0) then
	{
		[{
			if (alive _this) then { _this setVariable ["SAEF_EW_Interceptors", SAEF_EW_Interceptors, true]; };
		}, _battery, SAEF_EW_InterceptorReload] call CBA_fnc_waitAndExecute;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
