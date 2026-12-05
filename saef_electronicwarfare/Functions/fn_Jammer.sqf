/**
	@namespace SAEF_EW
	@class Jammer
	@method SAEF_EW_fnc_Jammer
	@file fn_Jammer.sqf
	@summary Jammers for drones, radios and GPS: Register, Remove, SetActive, IsJammed, State, AddAction, ClientInit, ClientTick

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Register", [jammer_1, west, 300, true, ["DRONE", "RADIO"], true]] call SAEF_EW_fnc_Jammer;``` (server)
**/

/*
	fn_Jammer.sqf

	Description:
		Any object can be a jammer for a side, with a radius, an on/off state and what it jams:

			DRONE	enemy drones inside fall (attack drones) or lose their link (spotters, resupply, a player's UAV)
			RADIO	enemy players' TFAR range collapses; keying the radio plays static and says "Signal jammed"
			GPS		enemy players' GPS panel goes dark

		The server keeps the list (SAEF_EW_Jammers) and broadcasts it only when it changes, so drones and clients
		check distance against a short list. Destroying the object removes the jammer. Players can switch a jammer
		on and off with an ACE action when the module allows it, including an enemy one they reach.

	How to Call:
		["Register", [_object, _side, _radius, _active, _modes, _toggle]] call SAEF_EW_fnc_Jammer;	// server
		["SetActive", [_object, false]] call SAEF_EW_fnc_Jammer;										// server
		["IsJammed", [_positionASL, _sideOfThingJammed, "DRONE"]] call SAEF_EW_fnc_Jammer;				// any machine
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Jammer";

/*
	-- REGISTER --
	Server: makes the object a jammer.
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params
	[
		["_object", objNull, [objNull]],
		["_side", west, [west]],
		["_radius", 0, [0]],
		["_active", true, [true]],
		["_modes", ["DRONE"], [[]]],
		["_toggle", true, [true]]
	];

	if (!isServer) exitWith { ["Register", _params] remoteExecCall ["SAEF_EW_fnc_Jammer", 2]; };
	if (isNull _object) exitWith { [_scriptTag, 1, "Register: no object given"] call RS_fnc_LoggingHelper; };

	if (_radius <= 0) then { _radius = SAEF_EW_JammerRadius; };

	private _jammers = (missionNamespace getVariable ["SAEF_EW_Jammers", []]) select { (_x select 0) != _object };
	_jammers pushBack [_object, _side, _radius, _active, _modes apply { toUpper _x }];
	missionNamespace setVariable ["SAEF_EW_Jammers", _jammers, true];

	if (_toggle) then
	{
		["AddAction", [_object]] remoteExecCall ["SAEF_EW_fnc_Jammer", 0, _object];
	};

	// Registering again only changes the settings above
	if (_object getVariable ["SAEF_EW_JammerRegistered", false]) exitWith {};
	_object setVariable ["SAEF_EW_JammerRegistered", true];

	_object addMPEventHandler ["MPKilled", {
		params ["_object"];
		if (isServer) then { ["Remove", [_object]] call SAEF_EW_fnc_Jammer; };
	}];

	["Track", [
		[_object],
		"Enemy jammer",
		"An enemy jammer is blinding our drones and radios nearby. Destroy it.",
		_side
	]] call SAEF_EW_fnc_Tasks;

	[
		_scriptTag,
		3,
		["Registered jammer %1 for %2, radius %3, modes %4", _object, _side, _radius, _modes]
	] call RS_fnc_LoggingHelper;
};

/*
	-- REMOVE --
	Server: the object stops being a jammer.
*/
if (toUpper _type == "REMOVE") exitWith
{
	_params params ["_object"];

	private _jammers = (missionNamespace getVariable ["SAEF_EW_Jammers", []]) select { ((_x select 0) != _object) && {!isNull (_x select 0)} };
	missionNamespace setVariable ["SAEF_EW_Jammers", _jammers, true];
};

/*
	-- SETACTIVE --
	Server: switches a jammer on or off (toggles it when no state is given).
*/
if (toUpper _type == "SETACTIVE") exitWith
{
	_params params ["_object", ["_active", nil]];

	if (!isServer) exitWith { ["SetActive", _params] remoteExecCall ["SAEF_EW_fnc_Jammer", 2]; };

	private _jammers = missionNamespace getVariable ["SAEF_EW_Jammers", []];
	private _index = _jammers findIf { (_x select 0) == _object };
	if (_index < 0) exitWith {};

	private _entry = _jammers select _index;
	if (isNil "_active") then { _active = !(_entry select 3); };
	_entry set [3, _active];

	missionNamespace setVariable ["SAEF_EW_Jammers", _jammers, true];
};

/*
	-- ISJAMMED --
	True if an active jammer hostile to the side covers the position for the mode ("DRONE", "RADIO", "GPS").
*/
if (toUpper _type == "ISJAMMED") exitWith
{
	_params params ["_position", "_side", ["_mode", "DRONE"]];

	((missionNamespace getVariable ["SAEF_EW_Jammers", []]) findIf {
		_x params ["_object", "_jammerSide", "_radius", "_active", "_modes"];

		_active
		&& {alive _object}
		&& {_mode in _modes}
		&& {((getPosASL _object) distance2D _position) < _radius}
		&& {["Hostile", [_side, _jammerSide]] call SAEF_EW_fnc_Core}
	}) > -1
};

/*
	-- STATE --
	Whether the object is a registered jammer, and whether it is on: [isJammer, isActive].
*/
if (toUpper _type == "STATE") exitWith
{
	_params params ["_object"];

	private _entry = (missionNamespace getVariable ["SAEF_EW_Jammers", []]) select { (_x select 0) == _object };
	if (_entry isEqualTo []) exitWith { [false, false] };

	[true, (_entry select 0) select 3]
};

/*
	-- ADDACTION --
	Every machine (JIP): an ACE action on the jammer to switch it on or off.
*/
if (toUpper _type == "ADDACTION") exitWith
{
	_params params ["_object"];

	if (!hasInterface || {_object getVariable ["SAEF_EW_JammerAction", false]}) exitWith {};
	_object setVariable ["SAEF_EW_JammerAction", true];

	private _action = ["SAEF_EW_ToggleJammer", "Switch jammer on/off", "",
		{
			params ["_target"];
			// The server switches it; the new state is worked out here because the broadcast list arrives later
			private _active = !((["State", [_target]] call SAEF_EW_fnc_Jammer) select 1);
			["SetActive", [_target, _active]] call SAEF_EW_fnc_Jammer;
			[["Jammer switched on", "Jammer switched off"] select _active] call CBA_fnc_notify;
		},
		{
			params ["_target"];
			alive _target && {(["State", [_target]] call SAEF_EW_fnc_Jammer) select 0}
		}
	] call ace_interact_menu_fnc_createAction;

	[_object, 0, ["ACE_MainActions"], _action] call ace_interact_menu_fnc_addActionToObject;
};

/*
	-- CLIENTINIT --
	Player: checks once a second whether the player, or the drone they fly, is jammed, and gives feedback when they
	key a jammed radio.
*/
if (toUpper _type == "CLIENTINIT") exitWith
{
	[{ ["ClientTick"] call SAEF_EW_fnc_Jammer; }, 1] call CBA_fnc_addPerFrameHandler;

	if (!isNil "TFAR_fnc_addEventHandler") then
	{
		["SAEF_EW_RadioJammed", "OnTangent", {
			params ["", "", "", "", ["_buttonDown", false]];

			if (_buttonDown && {player getVariable ["SAEF_EW_RadioJammed", false]}) then
			{
				playSound (selectRandom ["SAEF_EW_Static_01", "SAEF_EW_Static_02", "SAEF_EW_Static_03"]);
				["Signal jammed"] call CBA_fnc_notify;
			};
		}, missionNamespace] call TFAR_fnc_addEventHandler;
	};
};

/*
	-- CLIENTTICK --
	Player: applies radio jamming (TFAR range multipliers), GPS denial (the GPS panel) and the drone link check.
	Changes are applied only when the state changes.
*/
if (toUpper _type == "CLIENTTICK") exitWith
{
	if (!alive player || {(missionNamespace getVariable ["SAEF_EW_Jammers", []]) isEqualTo [] && {!(player getVariable ["SAEF_EW_RadioJammed", false])} && {!(missionNamespace getVariable ["SAEF_EW_GpsJammed", false])}}) exitWith {};

	private _side = side group player;
	private _position = getPosASL player;

	// Radio (TFAR reads the sending multiplier on the listener's machine, so it is broadcast; only on change)
	private _radioJammed = ["IsJammed", [_position, _side, "RADIO"]] call SAEF_EW_fnc_Jammer;
	if (_radioJammed != (player getVariable ["SAEF_EW_RadioJammed", false])) then
	{
		player setVariable ["SAEF_EW_RadioJammed", _radioJammed];

		private _factor = [1, SAEF_EW_RadioJamFactor] select _radioJammed;
		player setVariable ["tf_sendingDistanceMultiplicator", _factor, true];
		player setVariable ["tf_receivingDistanceMultiplicator", _factor];

		if (SAEF_EW_RadioScramble && {!isNil "TFAR_fnc_activeSwRadio"}) then
		{
			if (_radioJammed) then
			{
				[player, "SAEF_EW_RadioScramble"] spawn RS_TFR_fnc_JamTfrRadios;
			}
			else
			{
				player setVariable ["SAEF_EW_RadioScramble", false, true];
			};
		};
	};

	// GPS (showGPS is for this machine, not the unit, so the flag is too: it survives a respawn)
	private _gpsJammed = ["IsJammed", [_position, _side, "GPS"]] call SAEF_EW_fnc_Jammer;
	if (_gpsJammed != (missionNamespace getVariable ["SAEF_EW_GpsJammed", false])) then
	{
		missionNamespace setVariable ["SAEF_EW_GpsJammed", _gpsJammed];
		showGPS !_gpsJammed;
		[["GPS signal restored", "GPS signal lost"] select _gpsJammed] call CBA_fnc_notify;
	};

	// The drone this player flies (fibre-optic drones keep their link)
	private _uav = getConnectedUAV player;
	if (!isNull _uav && {!((_uav getVariable ["SAEF_EW_Drone", ["", sideUnknown, false]]) select 2)} && {["IsJammed", [getPosASL _uav, _side, "DRONE"]] call SAEF_EW_fnc_Jammer}) then
	{
		player connectTerminalToUAV objNull;
		["Drone link lost: jammed"] call CBA_fnc_notify;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
