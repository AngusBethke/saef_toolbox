/**
	@namespace SAEF_EW
	@class PlayerDrone
	@method SAEF_EW_fnc_PlayerDrone
	@file fn_PlayerDrone.sqf
	@summary Players' own drones: Init, MarkTarget, Arm, ArmLocal, Detonate, ResupplyRegister, ResupplyRequest

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["ResupplyRegister", [west, "", "Box_NATO_Ammo_F", 600, getPosASL _logic]] call SAEF_EW_fnc_PlayerDrone;``` (server)
**/

/*
	fn_PlayerDrone.sqf

	Description:
		What players can do with drones of their own, all under the "Drones and fires" self-action:

		- Mark drone target: while flying a UAV, marks where its camera points on the group's map.
		- Arm as FPV: a player with a demolition charge can strap it to a Darter-type drone (ACE action on the drone).
		  The armed drone goes off when it hits something, when it is shot down, or with "Detonate FPV".
		- Request resupply drone: calls a drone from a resupply point (EW: Resupply Drone module) to drop a crate on the
		  player, once per cooldown.

	How to Call:
		["Init"] call SAEF_EW_fnc_PlayerDrone;																// player (Core does this)
		["ResupplyRegister", [_side, _class, _crate, _cooldown, _homeASL]] call SAEF_EW_fnc_PlayerDrone;	// server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_PlayerDrone";

/*
	-- INIT --
	Player: the self-actions, and the action to arm a small drone.
*/
if (toUpper _type == "INIT") exitWith
{
	private _mark = ["SAEF_EW_MarkTarget", "Mark drone target", "",
		{ ["MarkTarget"] call SAEF_EW_fnc_PlayerDrone; },
		{ !isNull (getConnectedUAV player) }
	] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", "SAEF_EW_Actions"], _mark, true] call ace_interact_menu_fnc_addActionToObject;

	private _detonate = ["SAEF_EW_DetonateFpv", "Detonate FPV", "",
		{
			private _uav = getConnectedUAV player;
			["Detonate", [_uav]] remoteExecCall ["SAEF_EW_fnc_PlayerDrone", _uav];
		},
		{ (getConnectedUAV player) getVariable ["SAEF_EW_PlayerFpv", false] }
	] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", "SAEF_EW_Actions"], _detonate, true] call ace_interact_menu_fnc_addActionToObject;

	private _resupply = ["SAEF_EW_Resupply", "Request resupply drone", "", {}, {
		((missionNamespace getVariable ["SAEF_EW_Resupply", []]) findIf { (_x select 1) == side group player }) > -1
	}, {
		private _children = [];
		{
			_x params ["_id", "_side", "", "", "", "_home", "_readyAt"];
			if (_side == side group player) then
			{
				private _town = ["Town", [_home]] call SAEF_EW_fnc_AirDefence;
				private _wait = round (_readyAt - CBA_missionTime);
				private _name = [format ["From %1 (ready in %2 s)", _town, _wait], format ["From %1", _town]] select (_wait <= 0);

				private _child = [format ["SAEF_EW_Resupply_%1", _id], _name, "",
					{ params ["", "", "_actionParams"]; _actionParams params ["_id"]; ["ResupplyRequest", [_id, player]] remoteExecCall ["SAEF_EW_fnc_PlayerDrone", 2]; },
					{ true }, {}, [_id]
				] call ace_interact_menu_fnc_createAction;
				_children pushBack [_child, [], player];
			};
		} forEach (missionNamespace getVariable ["SAEF_EW_Resupply", []]);
		_children
	}] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", "SAEF_EW_Actions"], _resupply, true] call ace_interact_menu_fnc_addActionToObject;

	private _arm = ["SAEF_EW_ArmFpv", "Arm as FPV (uses a demolition charge)", "",
		{ params ["_target"]; ["Arm", [_target]] call SAEF_EW_fnc_PlayerDrone; },
		{
			params ["_target"];
			alive _target
			&& {!(_target getVariable ["SAEF_EW_PlayerFpv", false])}
			&& {SAEF_EW_FpvChargeMagazine in (magazines player)}
		}
	] call ace_interact_menu_fnc_createAction;
	["UAV_01_base_F", 0, ["ACE_MainActions"], _arm, true] call ace_interact_menu_fnc_addActionToClass;
};

/*
	-- MARKTARGET --
	Player: marks where the drone's camera points (the centre of the screen) on the group's map.
*/
if (toUpper _type == "MARKTARGET") exitWith
{
	private _position = screenToWorld [0.5, 0.5];
	private _markCount = (missionNamespace getVariable ["SAEF_EW_DroneMarkCount", 0]) + 1;
	missionNamespace setVariable ["SAEF_EW_DroneMarkCount", _markCount];
	private _name = format ["SAEF_EW_DroneMark_%1_%2", getPlayerUID player, _markCount];

	private _marker = createMarker [_name, _position, 3, player];
	_marker setMarkerType "hd_destroy";
	_marker setMarkerColor "ColorRed";
	_marker setMarkerText format ["Drone target %1", [daytime] call BIS_fnc_timeToString];

	["Notify", [format ["Drone target marked at %1", mapGridPosition _position], group player]] call SAEF_EW_fnc_Core;
};

/*
	-- ARM --
	Player: uses a demolition charge to arm the drone, and arms it on every machine (its owner can change).
*/
if (toUpper _type == "ARM") exitWith
{
	_params params ["_uav"];

	player removeMagazine SAEF_EW_FpvChargeMagazine;
	_uav setVariable ["SAEF_EW_PlayerFpv", true, true];
	["ArmLocal", [_uav]] remoteExecCall ["SAEF_EW_fnc_PlayerDrone", 0, _uav];

	["Drone armed. It goes off when it hits something"] call CBA_fnc_notify;
};

/*
	-- ARMLOCAL --
	Every machine (JIP): an armed drone goes off on impact or when it is shot down, on whichever machine owns it.
*/
if (toUpper _type == "ARMLOCAL") exitWith
{
	_params params ["_uav"];

	if (isNull _uav || {_uav getVariable ["SAEF_EW_ArmedHere", false]}) exitWith {};
	_uav setVariable ["SAEF_EW_ArmedHere", true];

	_uav addEventHandler ["EpeContactStart", {
		params ["_uav"];
		if (local _uav && {(speed _uav) > 15}) then { ["Detonate", [_uav]] call SAEF_EW_fnc_PlayerDrone; };
	}];

	_uav addEventHandler ["Killed", {
		params ["_uav"];
		if (local _uav) then { ["Detonate", [_uav]] call SAEF_EW_fnc_PlayerDrone; };
	}];
};

/*
	-- DETONATE --
	Where the drone is local: sets off its charge.
*/
if (toUpper _type == "DETONATE") exitWith
{
	_params params ["_uav"];

	if (isNull _uav || {!local _uav} || {!(_uav getVariable ["SAEF_EW_PlayerFpv", false])}) exitWith {};

	["Detonate", [_uav, SAEF_EW_WarheadAT]] call SAEF_EW_fnc_Drone;
};

/*
	-- RESUPPLYREGISTER --
	Server: a point players of the side can call a resupply drone from.
*/
if (toUpper _type == "RESUPPLYREGISTER") exitWith
{
	_params params
	[
		["_side", west, [west]],
		["_class", "", [""]],
		["_crate", "Box_NATO_Ammo_F", [""]],
		["_cooldown", 600, [0]],
		["_home", [0, 0, 0], [[]]]
	];

	if (!isServer) exitWith { ["ResupplyRegister", _params] remoteExecCall ["SAEF_EW_fnc_PlayerDrone", 2]; };

	private _points = missionNamespace getVariable ["SAEF_EW_Resupply", []];
	_points pushBack [count _points, _side, _class, _crate, _cooldown, _home, 0];
	missionNamespace setVariable ["SAEF_EW_Resupply", _points, true];
};

/*
	-- RESUPPLYREQUEST --
	Server: sends the point's drone to the player when the point is ready.
*/
if (toUpper _type == "RESUPPLYREQUEST") exitWith
{
	_params params ["_id", "_player"];

	private _points = missionNamespace getVariable ["SAEF_EW_Resupply", []];
	private _index = _points findIf { (_x select 0) == _id };
	if (_index < 0 || {isNull _player}) exitWith {};

	(_points select _index) params ["", "_side", "_class", "_crate", "_cooldown", "_home", "_readyAt"];

	if (CBA_missionTime < _readyAt) exitWith
	{
		["Notify", [format ["Resupply drone ready in %1 seconds", round (_readyAt - CBA_missionTime)], _player]] call SAEF_EW_fnc_Core;
	};

	(_points select _index) set [6, CBA_missionTime + _cooldown];
	missionNamespace setVariable ["SAEF_EW_Resupply", _points, true];

	private _drone = ["Spawn", ["RESUPPLY", _side, _home, getPosASL _player, 0, _class]] call SAEF_EW_fnc_Drone;
	_drone setVariable ["SAEF_EW_Crate", _crate];

	["Notify", [format ["Resupply drone inbound to %1", mapGridPosition _player], group _player]] call SAEF_EW_fnc_Core;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
