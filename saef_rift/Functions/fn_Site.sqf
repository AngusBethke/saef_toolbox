/**
	@namespace SAEF_RIFT
	@class Site
	@method SAEF_RIFT_fnc_Site
	@file fn_Site.sqf
	@summary Rift sites: Create, SetupLocal, Markers, GetNearest

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Create", [rift_site_1, "CTRL"]] spawn SAEF_RIFT_fnc_Site;``` (server)
**/

/*
	fn_Site.sqf

	Description:
		Rift sites: an object composition (CfgSAEFRiftSites in saef_rift's config) built around a start object.
		Portals in it move players into or out of the Rift, effects give it particles and a hum, and screens show
		a camera feed of the entry portal. A mission can add its own site types in description.ext's
		CfgSAEFRiftSites (missionConfigFile is checked first).

		Site types: CTRL (controlled: container, decon showers to enter and exit, camera screens), UCTRL
		(uncontrolled: a crater portal; its direction parameter makes it an entry (0) or exit (1)), CPOINT (a
		small device point, effects only), POINT (effects on the start object itself).

		Zone markers: map markers whose name contains "rift_zone" get a fuzzy area marker while the Rift is open.

	How to Call:
		["Create", [_startObject, "CTRL"]] spawn SAEF_RIFT_fnc_Site;		// server
		["Create", [_startObject, "UCTRL", 1]] spawn SAEF_RIFT_fnc_Site;	// an exit crater
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Site";

/*
	-- CREATE --
	Server: builds a site of the given type around the start object (once per start object).
*/
if (toUpper _type == "CREATE") exitWith
{
	_params params [["_startObject", objNull, [objNull]], ["_siteType", "POINT", [""]], ["_direction", 0, [0]]];

	if (!isServer) exitWith
	{
		[_scriptTag, 1, "Create must run on the server"] call RS_fnc_LoggingHelper;
	};

	if (isNull _startObject || {_startObject getVariable ["SAEF_RIFT_SiteCreated", false]}) exitWith {};

	private _config = missionConfigFile >> "CfgSAEFRiftSites" >> _siteType;
	if (!isClass _config) then { _config = configFile >> "CfgSAEFRiftSites" >> _siteType; };
	if (!isClass _config) exitWith
	{
		[_scriptTag, 1, ["Unrecognised rift site type [%1]", _siteType]] call RS_fnc_LoggingHelper;
	};

	_startObject setVariable ["SAEF_RIFT_SiteCreated", true, true];

	private _simulation = (getNumber (_config >> "simulation")) > 0;
	private _startDir = getDir _startObject;
	private _raised = ((getPosATL _startObject) select 2) > 0.5;
	private _portals = [];		// [object, "enter" / "exit"]
	private _screens = [];

	private _addRole = {
		params ["_object", "_role"];

		switch (toLower _role) do
		{
			case "enter";
			case "exit":
			{
				_portals pushBack [_object, toLower _role];
				["SetupLocal", [_object, toLower _role]] remoteExecCall ["SAEF_RIFT_fnc_Site", 0, _object];
				["Sounds", [_object]] spawn SAEF_RIFT_fnc_Effects;
			};
			case "portal":
			{
				private _resolved = if (_direction > 0) then { "exit" } else { "enter" };
				_portals pushBack [_object, _resolved];
				["SetupLocal", [_object, _resolved]] remoteExecCall ["SAEF_RIFT_fnc_Site", 0, _object];
				["Sounds", [_object]] spawn SAEF_RIFT_fnc_Effects;
			};
			case "effect":
			{
				["SetupLocal", [_object, "effect"]] remoteExecCall ["SAEF_RIFT_fnc_Site", 0, _object];
				["Sounds", [_object]] spawn SAEF_RIFT_fnc_Effects;
			};
			case "screen":
			{
				_screens pushBack _object;
			};
			default {};
		};
	};

	{
		_x params ["_class", "_distance", "_bearing", "_rotation", ["_height", 0], ["_role", ""]];

		private _position = _startObject getRelPos [_distance, _bearing];
		_position set [2, (_position select 2) + _height];

		private _object = createVehicle [_class, _position, [], 0, "CAN_COLLIDE"];

		// On a raised start object (a roof, a deck), keep the composition at its height
		if (_raised) then
		{
			private _asl = getPosASL _object;
			_object setPosASL [_asl select 0, _asl select 1, ((getPosASL _startObject) select 2) + _height];
		};

		_object setDir (_startDir - _rotation);

		if (!_simulation) then { _object enableSimulationGlobal false; };

		[_object, _role] call _addRole;

		if (canSuspend) then { sleep 0.2; };
	} forEach (getArray (_config >> "objects"));

	private _startRole = getText (_config >> "startObjectRole");
	if (_startRole != "") then
	{
		[_startObject, _startRole] call _addRole;
	};

	// Screens show a feed from the exit portal looking at the entry portal
	private _enter = _portals select { (_x select 1) == "enter" };
	private _exit = _portals select { (_x select 1) == "exit" };
	if ((_screens isNotEqualTo []) && {_enter isNotEqualTo []} && {_exit isNotEqualTo []}) then
	{
		["Camera", [((_exit select 0) select 0), _screens, ((_enter select 0) select 0)]] remoteExecCall ["SAEF_RIFT_fnc_Control", 0, (_screens select 0)];
	};

	private _sites = missionNamespace getVariable ["SAEF_RIFT_Sites", []];
	_sites pushBack [_startObject, _siteType];
	missionNamespace setVariable ["SAEF_RIFT_Sites", _sites];

	[_scriptTag, 3, ["Created rift site [%1] at [%2]", _siteType, _startObject]] call RS_fnc_LoggingHelper;
};

/*
	-- SETUPLOCAL --
	Local (every machine, late joiners included): a portal's or effect object's particles, and for a portal the
	trigger that moves this machine's player through it.
*/
if (toUpper _type == "SETUPLOCAL") exitWith
{
	_params params [["_object", objNull, [objNull]], ["_role", "effect", [""]]];

	if (!hasInterface || {isNull _object}) exitWith {};

	["Particles", [_object]] call SAEF_RIFT_fnc_Effects;

	if !(_role in ["enter", "exit"]) exitWith {};

	private _trigger = createTrigger ["EmptyDetector", getPosATL _object, false];
	if (_role == "enter") then
	{
		_trigger setTriggerArea [1, 2, 0, true, 3];
	}
	else
	{
		_trigger setTriggerArea [2, 2, 0, false, 3];
	};

	private _statement = format ["['Switch', ['%1']] spawn SAEF_RIFT_fnc_Rift;", (["INSIDE", "OUTSIDE"] select (_role == "exit"))];
	_trigger setTriggerActivation ["ANYPLAYER", "PRESENT", true];
	_trigger setTriggerStatements ["this && {(vehicle player) in thisList} && {!(missionNamespace getVariable ['SAEF_RIFT_Closed', false])}", _statement, ""];
};

/*
	-- MARKERS --
	Server (spawned): a fuzzy area marker over every "rift_zone" map marker while the Rift is open.
*/
if (toUpper _type == "MARKERS") exitWith
{
	private _zones = allMapMarkers select { "rift_zone" in (toLower _x) };
	if (_zones isEqualTo []) exitWith {};

	private _markers = [];
	{
		private _zone = markerPos _x;
		private _name = format ["%1_RiftMarker_%2", _x, _forEachIndex];

		// Off-centre, so the marker hints at the area rather than pinpointing it
		private _marker = createMarkerLocal [_name, [((_zone select 0) - random 100) + 100, ((_zone select 1) - random 100) + 100]];
		_marker setMarkerShapeLocal "ELLIPSE";
		_marker setMarkerSizeLocal [250, 250];
		_marker setMarkerColorLocal "colorCivilian";
		_marker setMarkerAlphaLocal 0.25;
		_marker setMarkerDir (random 360);

		_markers pushBack _marker;
	} forEach _zones;

	waitUntil { sleep 10; missionNamespace getVariable ["SAEF_RIFT_Closed", false] };

	{ deleteMarker _x; } forEach _markers;
};

/*
	-- GETNEAREST --
	The nearest object from SAEF_RIFT_InteractionPointObjects (variable names) that has no site yet.
*/
if (toUpper _type == "GETNEAREST") exitWith
{
	_params params [["_unit", player, [objNull]], ["_force", false, [false]]];

	private _nearest = objNull;
	private _nearestDistance = 10000000;
	{
		private _object = missionNamespace getVariable [_x, objNull];
		if (!isNull _object && {_force || {!(_object getVariable ["SAEF_RIFT_SiteCreated", false])}}) then
		{
			private _distance = _object distance _unit;
			if (_distance < _nearestDistance) then
			{
				_nearestDistance = _distance;
				_nearest = _object;
			};
		};
	} forEach (missionNamespace getVariable ["SAEF_RIFT_InteractionPointObjects", []]);

	_nearest
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
