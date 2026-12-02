/*
	fn_BurningCity_PostProcess.sqf

	Description:
		Adds post processing to tint everything red in a burning city

	Examples:
		[] call SAEF_SH_fnc_BurningCity_PostProcess;
*/

// Cannot apply color corrections to something without an interface
if (!hasInterface) exitWith {};

// Color Corrections
0 = ["ColorCorrections", 1500, [0.75, 1.25, 0, [0, 0, 0, 0], [1, 0.4, 0.1, 0.25], [0.299, 0.587, 0.114, 0]]] spawn 
{
	params ["_name", "_priority", "_effect", "_handle"];
	while {
		_handle = ppEffectCreate [_name, _priority];
		_handle < 0
	} do {
		_priority = _priority + 1;
	};
	_handle ppEffectEnable true;
	_handle ppEffectAdjust _effect;
	_handle ppEffectCommit 1;
	waitUntil {ppEffectCommitted _handle};
	
	// Set the player's currently running effect
	player setVariable ["SAEF_BurningCity_CC", _handle, true];
};