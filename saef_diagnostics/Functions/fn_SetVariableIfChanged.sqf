/**
	@namespace RS
	@class Helpers
	@method RS_fnc_SetVariableIfChanged
	@file fn_SetVariableIfChanged.sqf
	@summary Sets a variable only when its value changes, so a broadcast inside a loop only goes out on a change

	@param namespace|object|group _target	Where the variable lives (missionNamespace, a unit, a group, ...)
	@param string _name						The variable name
	@param any _value						The new value
	@param ?bool _public					Broadcast it (default true); false sets it locally
	@return bool							true when the value changed and was set
	@usage ```[player, "SAEF_SPTR_UsingNVG", _usingNvg] call RS_fnc_SetVariableIfChanged;```
**/
/*
	fn_SetVariableIfChanged.sqf

	Description:
		Sets a variable only when its value changes. Use it for any setVariable [..., true] inside a loop:
		every broadcast goes to every machine (and JIP), so an unchanged value is pure network traffic.

	How to Call:
		[_target, _name, _value, _public] call RS_fnc_SetVariableIfChanged;	// returns true when it changed
*/

params ["_target", ["_name", "", [""]], "_value", ["_public", true, [true]]];

if ((_target getVariable _name) isEqualTo _value) exitWith { false };

_target setVariable [_name, _value, _public];

true
