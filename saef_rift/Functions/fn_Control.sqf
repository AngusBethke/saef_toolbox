/**
	@namespace SAEF_RIFT
	@class Control
	@method SAEF_RIFT_fnc_Control
	@file fn_Control.sqf
	@summary Rift control devices and camera feeds: Register, Disable, Timeout, Camera

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Register", ["rift_device_1", 30]] call SAEF_RIFT_fnc_Control;``` (every machine)
**/

/*
	fn_Control.sqf

	Description:
		Control devices: objects players switch off (an ACE action, optionally taking some seconds) to work
		against the Rift. The server keeps SAEF_RIFT_ControlObjects and SAEF_RIFT_ControlObjects_Disabled, so
		the mission can react (for example, ["Close"] call SAEF_RIFT_fnc_Rift once all are disabled).

	How to Call:
		["Register", [_objectVariableName, _secondsToDisable]] call SAEF_RIFT_fnc_Control;	// every machine (init.sqf)
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Control";

/*
	-- REGISTER --
	Every machine: the server starts the device's hum and lists it; players get the "Disable Device" action.
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params [["_objectName", "", [""]], ["_delay", 0, [0]]];

	private _object = missionNamespace getVariable [_objectName, objNull];
	if (isNull _object) exitWith
	{
		[_scriptTag, 1, ["Object [%1] does not exist, cannot register a rift control device", _objectName]] call RS_fnc_LoggingHelper;
	};

	if (isServer) then
	{
		private _soundVariable = format ["SAEF_RIFT_DeviceSounds_%1", _objectName];
		missionNamespace setVariable [_soundVariable, true, true];
		["Sounds", [_object, _soundVariable]] spawn SAEF_RIFT_fnc_Effects;

		private _devices = missionNamespace getVariable ["SAEF_RIFT_ControlObjects", []];
		_devices pushBackUnique _object;
		missionNamespace setVariable ["SAEF_RIFT_ControlObjects", _devices, true];
	};

	if (hasInterface) then
	{
		private _action = [format ["SAEF_RIFT_DisableDevice_%1", _objectName], "Disable Device", "",
			{
				params ["_target", "_player", "_params"];
				_params params ["_objectName", "_delay"];

				_target setVariable ["SAEF_RIFT_DeviceEnabled", false, true];

				[_objectName, _delay, _target] spawn
				{
					params ["_objectName", "_delay", "_target"];

					if (_delay > 0) then
					{
						["Timeout", [_delay]] call SAEF_RIFT_fnc_Control;
					};

					["Disable", [_target, _objectName]] remoteExecCall ["SAEF_RIFT_fnc_Control", 2];
				};
			},
			{
				params ["_target"];
				_target getVariable ["SAEF_RIFT_DeviceEnabled", true]
			},
			{}, [_objectName, _delay], [0, 0, 0], 5
		] call ace_interact_menu_fnc_createAction;

		[_object, 0, ["ACE_MainActions"], _action] call ace_interact_menu_fnc_addActionToObject;
	};
};

/*
	-- DISABLE --
	Server: a device has been switched off: its hum stops, its light goes out, and it's listed as disabled.
*/
if (toUpper _type == "DISABLE") exitWith
{
	_params params [["_object", objNull, [objNull]], ["_objectName", "", [""]]];

	if (!isServer || {isNull _object}) exitWith {};

	missionNamespace setVariable [format ["SAEF_RIFT_DeviceSounds_%1", _objectName], false, true];

	private _disabled = missionNamespace getVariable ["SAEF_RIFT_ControlObjects_Disabled", []];
	_disabled pushBackUnique _object;
	missionNamespace setVariable ["SAEF_RIFT_ControlObjects_Disabled", _disabled, true];

	[_object, ["light_1_hit", 1]] remoteExecCall ["setHit", _object];
	_object setDamage 1;

	"[<!>] Device Disabled [<!>]" remoteExecCall ["hintSilent", 0];

	[_scriptTag, 3, ["Rift device [%1] disabled (%2 of %3)", _objectName, count _disabled, count (missionNamespace getVariable ["SAEF_RIFT_ControlObjects", []])]] call RS_fnc_LoggingHelper;
};

/*
	-- TIMEOUT --
	Local: a progress hint while the player disables a device.
*/
if (toUpper _type == "TIMEOUT") exitWith
{
	_params params [["_delay", 0, [0]]];

	if (!hasInterface || {_delay <= 0}) exitWith {};

	private _steps = 20;
	for "_i" from 1 to _steps do
	{
		hintSilent format ["[<!>] Disabling Device %1%2... [<!>]", round ((_i / _steps) * 100), "%"];
		sleep (_delay / _steps);
	};
};

/*
	-- CAMERA --
	Local: shows a camera feed (from _cameraObject, looking at _focusObject) on the given screens.
*/
if (toUpper _type == "CAMERA") exitWith
{
	_params params [["_cameraObject", objNull, [objNull]], ["_screens", [], [[]]], ["_focusObject", objNull, [objNull]]];

	if (!hasInterface || {isNull _cameraObject}) exitWith {};

	private _index = missionNamespace getVariable ["SAEF_RIFT_CameraCount", 0];
	missionNamespace setVariable ["SAEF_RIFT_CameraCount", _index + 1];
	private _renderTarget = format ["rendertarget%1_rift", _index];

	private _position = getPosATL _cameraObject;
	private _camera = "camera" camCreate [_position select 0, _position select 1, (_position select 2) + 1];
	_camera camSetFov 0.6;
	_camera camSetTarget _focusObject;
	_camera camCommit 2;

	_renderTarget setPiPEffect [3, 1, 0.6, 1.2, 0, [0, 0, 0, 0], [0.1, 0.1, 0.9, 0.8], [0.299, 0.587, 0.114, 0]];
	_camera cameraEffect ["INTERNAL", "BACK", _renderTarget];

	{
		_x setObjectTexture [0, format ["#(argb,256,256,1)r2t(%1,1.0)", _renderTarget]];
	} forEach _screens;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
