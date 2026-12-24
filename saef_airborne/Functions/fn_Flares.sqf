/**
	@namespace SAEF_ABN
	@class Flares
	@method SAEF_ABN_fnc_Flares
	@file fn_Flares.sqf
	@summary Flares and missiles over a modern invasion: LaunchSites, Run, Show, Release, Chase

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Run", [_aircraft, 0.3, "M_Titan_AA"]] spawn SAEF_ABN_fnc_Flares;``` (server)
**/

/*
	fn_Flares.sqf

	Description:
		The invasion's aircraft drop flares now and then, and now and then a missile team on the ground fires at them.

		It is a show and harms nobody: each player's machine makes its own flares and missiles, and a missile bursts
		at the flare it chases. The server only decides when an aircraft drops flares and which team fires. The teams
		are real, so killing them stops their missiles, but they never open fire by themselves.

	How to Call:
		[
			_type,		// The method: LaunchSites, Run, Show, Release, Chase
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Flares;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Flares";

/*
	-- LAUNCHSITES --
	Server: puts a missile team on every marker with the prefix. A class is a soldier with a launcher or a crewed
	launcher. Returns the teams.
*/
if (toUpper _type == "LAUNCHSITES") exitWith
{
	_params params [["_prefix", "", [""]], ["_classes", [], [[]]], ["_side", east, [east]]];

	private _markers = allMapMarkers select { (_x find _prefix) == 0 };
	if ((_prefix == "") || {_classes isEqualTo []} || {_markers isEqualTo []}) exitWith
	{
		[_scriptTag, 2, ["No missile teams: prefix [%1], classes %2, %3 markers", _prefix, _classes, count _markers]]
			call RS_fnc_LoggingHelper;
		[]
	};

	private _teams = _markers apply
	{
		private _className = selectRandom _classes;
		private _group = createGroup [_side, true];
		private _team = objNull;

		if (_className isKindOf "CAManBase") then
		{
			_team = _group createUnit [_className, markerPos _x, [], 0, "NONE"];
			_team setUnitPos "UP";
		}
		else
		{
			_team = ([markerPos _x, markerDir _x, _className, _group] call BIS_fnc_spawnVehicle) select 0;
		};

		_team setDir (markerDir _x);
		_team setVariable ["acex_headless_blacklist", true];
		{
			_x setVariable ["acex_headless_blacklist", true];
			_x disableAI "PATH";
		} forEach (units _group);

		// Their own missiles would go for the players' aircraft
		_group setCombatMode "BLUE";
		_team
	};

	missionNamespace setVariable ["SAEF_ABN_LaunchSites", _teams];
	[_scriptTag, 3, ["Placed %1 missile teams", count _teams]] call RS_fnc_LoggingHelper;

	_teams
};

/*
	-- RUN --
	Server: has the aircraft drop flares every 15 to 45 seconds until it is gone or SAEF_ABN_Invasion_Stop. Each time,
	there is a chance (0 to 1) that a living missile team in range fires at them. Must be spawned.
*/
if (toUpper _type == "RUN") exitWith
{
	_params params
	[
		["_aircraft", objNull, [objNull]],
		["_missileChance", 0, [0]],
		["_missileAmmo", "", [""]]
	];

	private _range = 3000;
	sleep random 15;

	while { (alive _aircraft) && {!(missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false])} } do
	{
		private _team = objNull;
		if ((random 1) < _missileChance) then
		{
			private _inRange = (missionNamespace getVariable ["SAEF_ABN_LaunchSites", []]) select {
				(alive _x) && {((crew _x) findIf { alive _x }) >= 0} && {(_x distance2D _aircraft) < _range}
			};
			if !(_inRange isEqualTo []) then { _team = selectRandom _inRange; };
		};

		["Show", [_aircraft, _team, _missileAmmo]] remoteExec ["SAEF_ABN_fnc_Flares", [0, -2] select isDedicated];
		sleep (15 + random 30);
	};
};

/*
	-- SHOW --
	Player's machine: shows the flares, and the missile if a team fires, when they are near enough to see. Must be
	spawned (remoteExec does).
*/
if (toUpper _type == "SHOW") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_team", objNull, [objNull]], ["_missileAmmo", "", [""]]];

	private _visibleRange = 5000;
	if (!hasInterface || {(positionCameraToWorld [0, 0, 0]) distance2D _aircraft > _visibleRange}) exitWith {};

	private _flares = ["Release", [_aircraft]] call SAEF_ABN_fnc_Flares;

	if (!(isNull _team) && {!(_flares isEqualTo [])}) then
	{
		["Chase", [getPosASL _team, _flares select ((count _flares) - 1), _missileAmmo]] call SAEF_ABN_fnc_Flares;
	};
};

/*
	-- RELEASE --
	Drops eight flares from under the aircraft's tail, to the left and right in turn. They exist only on this
	machine. Returns them. Call it from scheduled code.
*/
if (toUpper _type == "RELEASE") exitWith
{
	_params params [["_aircraft", objNull, [objNull]]];

	private _flares = [];

	for "_i" from 1 to 8 do
	{
		if (!alive _aircraft) exitWith {};

		private _sideways = [-1, 1] select ((_i mod 2) == 0);
		private _position = _aircraft modelToWorldWorld [_sideways * 2, -10, -4];

		private _flare = "CMflareAmmo" createVehicleLocal (ASLToAGL _position);
		_flare setPosASL _position;
		_flare setVelocity (
			((velocity _aircraft) vectorMultiply 0.8) vectorAdd (_aircraft vectorModelToWorld [_sideways * 20, 0, -10])
		);
		_flares pushBack _flare;

		sleep 0.15;
	};

	_flares
};

/*
	-- CHASE --
	Fires a missile from the position (ASL) at the flare, and bursts it there. It exists only on this machine, and
	is removed before its warhead goes off. Returns the missile.
*/
if (toUpper _type == "CHASE") exitWith
{
	_params params [["_from", [0, 0, 0], [[]], 3], ["_flare", objNull, [objNull]], ["_missileAmmo", "", [""]]];

	private _launchPosition = _from vectorAdd [0, 0, 2];
	private _direction = _launchPosition vectorFromTo (getPosASL _flare);

	private _missile = _missileAmmo createVehicleLocal (ASLToAGL _launchPosition);
	_missile setPosASL _launchPosition;
	_missile setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];

	["Steer", [_missile, _flare, 350, {
		params ["_missile"];
		private _burst = getPosASL _missile;
		deleteVehicle _missile;
		"SmallSecondary" createVehicleLocal (ASLToAGL _burst);
	}, 15, [], 0.1]] call SAEF_EW_fnc_Guidance;

	_missile
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
