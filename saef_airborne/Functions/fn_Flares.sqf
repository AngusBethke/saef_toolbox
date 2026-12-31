/**
	@namespace SAEF_ABN
	@class Flares
	@method SAEF_ABN_fnc_Flares
	@file fn_Flares.sqf
	@summary Flares and missiles over a modern invasion: LaunchSites, LaunchSite, HoldFire, AddSite, Run, Release, Chase

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Run", [_aircraft, 0.3, "M_Titan_AA"]] spawn SAEF_ABN_fnc_Flares;``` (server)
**/

/*
	fn_Flares.sqf

	Description:
		The invasion's aircraft drop flares now and then, and now and then a missile team on the ground fires at them.

		The server decides when an aircraft drops flares and which team fires. The machine that owns the aircraft makes
		the flares, and the machine that owns the team makes and flies the missile, once for everyone. A missile bursts
		at the flare it chases, without its warhead. Killing a team stops its missiles; it never opens fire by itself.

	How to Call:
		[
			_type,		// The method: LaunchSites, LaunchSite, HoldFire, AddSite, Run, Release, Chase
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Flares;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Flares";

/*
	-- LAUNCHSITES --
	Server: puts a missile team on every marker with the prefix, spread over the headless clients. A class is a soldier
	with a launcher or a crewed launcher. The teams join SAEF_ABN_LaunchSites (on the server) as they are created. Must
	be spawned.
*/
if (toUpper _type == "LAUNCHSITES") exitWith
{
	_params params [["_prefix", "", [""]], ["_classes", [], [[]]], ["_side", east, [east]]];

	private _markers = allMapMarkers select { (_x find _prefix) == 0 };
	if ((_prefix == "") || {_classes isEqualTo []} || {_markers isEqualTo []}) exitWith
	{
		[_scriptTag, 2, ["No missile teams: prefix [%1], classes %2, %3 markers", _prefix, _classes, count _markers]]
			call RS_fnc_LoggingHelper;
	};

	{
		[["LaunchSite", [_x, selectRandom _classes, _side]], "SAEF_ABN_fnc_Flares"] call RS_fnc_ExecScriptHandler;
		sleep 2;	// lets the team count for the headless client that gets it
	} forEach _markers;
};

/*
	-- LAUNCHSITE --
	Internal, on the machine that will own the team: puts a missile team on the marker and reports it to the server.
*/
if (toUpper _type == "LAUNCHSITE") exitWith
{
	_params params [["_marker", "", [""]], ["_className", "", [""]], ["_side", east, [east]]];

	private _group = createGroup [_side, true];
	private _team = objNull;

	if (_className isKindOf "CAManBase") then
	{
		_team = _group createUnit [_className, markerPos _marker, [], 0, "NONE"];
		[_team] joinSilent _group;	// a new unit keeps its class's side until it joins
		_team setUnitPos "UP";
	}
	else
	{
		_team = ([markerPos _marker, markerDir _marker, _className, _group] call BIS_fnc_spawnVehicle) select 0;
	};

	_team setDir (markerDir _marker);
	_team setVariable ["acex_headless_blacklist", true, true];
	{
		_x setVariable ["acex_headless_blacklist", true, true];
		_x disableAI "PATH";
		_x disableAI "TARGET";
		_x disableAI "AUTOTARGET";
	} forEach (units _group);
	_group setVariable ["Vcm_Disable", true, true];

	["HoldFire", [_team, _group]] spawn SAEF_ABN_fnc_Flares;

	["AddSite", [_team]] remoteExecCall ["SAEF_ABN_fnc_Flares", 2];
	["AddToZeus", [_group]] spawn SAEF_ABN_fnc_Invasion;
};

/*
	-- HOLDFIRE --
	Internal, on the machine that owns the team: keeps it from firing by itself for as long as it lives, because its own
	missiles would go for the players' aircraft. AI mods can change a group's combat mode (Vcom sets new groups to YELLOW
	before it checks Vcm_Disable). Must be spawned.
*/
if (toUpper _type == "HOLDFIRE") exitWith
{
	_params params [["_team", objNull, [objNull]], ["_group", grpNull, [grpNull]]];

	while { alive _team } do
	{
		if ((combatMode _group) != "BLUE") then
		{
			_group setCombatMode "BLUE";
		};
		sleep 2;
	};
};

/*
	-- ADDSITE --
	Internal, on the server: adds a new missile team to the ones that can fire.
*/
if (toUpper _type == "ADDSITE") exitWith
{
	_params params [["_team", objNull, [objNull]]];

	private _teams = missionNamespace getVariable ["SAEF_ABN_LaunchSites", []];
	_teams pushBack _team;
	missionNamespace setVariable ["SAEF_ABN_LaunchSites", _teams];

	[_scriptTag, 3, ["Missile team [%1] ready on machine %2", _team, owner _team]] call RS_fnc_LoggingHelper;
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

		["Release", [_aircraft, _team, _missileAmmo]] remoteExec ["SAEF_ABN_fnc_Flares", _aircraft];
		sleep (15 + random 30);
	};
};

/*
	-- RELEASE --
	The aircraft's machine: drops eight flares from under the tail, to the left and right in turn, and has the team
	(if one is given) fire a missile at the last one. Returns the flares. Call it from scheduled code.
*/
if (toUpper _type == "RELEASE") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_team", objNull, [objNull]], ["_missileAmmo", "", [""]]];

	private _flares = [];

	for "_i" from 1 to 8 do
	{
		if (!alive _aircraft) exitWith {};

		private _sideways = [-1, 1] select ((_i mod 2) == 0);
		private _position = _aircraft modelToWorldWorld [_sideways * 2, -10, -4];

		private _flare = createVehicle ["CMflareAmmo", ASLToAGL _position, [], 0, "CAN_COLLIDE"];
		_flare setPosASL _position;
		_flare setVelocity (
			((velocity _aircraft) vectorMultiply 0.8) vectorAdd (_aircraft vectorModelToWorld [_sideways * 20, 0, -10])
		);
		_flares pushBack _flare;

		sleep 0.15;
	};

	if (!(isNull _team) && {!(_flares isEqualTo [])}) then
	{
		private _flare = _flares select ((count _flares) - 1);
		["Chase", [_team, _flare, getPosASL _flare, _missileAmmo]] remoteExecCall ["SAEF_ABN_fnc_Flares", _team];
	};

	_flares
};

/*
	-- CHASE --
	The team's machine: fires a missile from the team at the flare, and bursts it there, removing it before its
	warhead goes off. The flare's position (ASL) is the target if the flare isn't known here. Returns the missile.
*/
if (toUpper _type == "CHASE") exitWith
{
	_params params
	[
		["_team", objNull, [objNull]],
		["_flare", objNull, [objNull]],
		["_flarePosition", [0, 0, 0], [[]], 3],
		["_missileAmmo", "", [""]]
	];

	if (!alive _team) exitWith { objNull };

	private _launchPosition = (getPosASL _team) vectorAdd [0, 0, 2];
	private _target = [_flare, _flarePosition] select (isNull _flare);
	private _direction = _launchPosition vectorFromTo _flarePosition;

	private _missile = createVehicle [_missileAmmo, ASLToAGL _launchPosition, [], 0, "CAN_COLLIDE"];
	_missile setPosASL _launchPosition;
	_missile setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];

	["Steer", [_missile, _target, 350, {
		params ["_missile"];
		private _burst = getPosASL _missile;
		deleteVehicle _missile;
		createVehicle ["SmallSecondary", ASLToAGL _burst, [], 0, "CAN_COLLIDE"];
	}, 15, [], 0.1]] call SAEF_EW_fnc_Guidance;

	[_scriptTag, 3, ["Missile team [%1] fired [%2]", _team, _missile]] call RS_fnc_LoggingHelper;

	_missile
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
