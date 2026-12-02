/*
	fn_TurnOffAllLamps.sqf

	Description:
		Turns off all lamps in given radius from given position

	Example:
		[
			(position player),
			300
		] call SAEF_SH_fnc_TurnOffAllLamps;
*/

params
[
	"_position",
	"_radius"
];

private
[
	"_lamps"
];

_lamps = nearestObjects [_position, ["Lamps_base_F"], _radius];

// Turn off all the lights
{
	_x params ["_lamp"];

	_lamp setDamage 0.95;
} forEach _lamps;

// Run the function to turn off all cup lamps
[_position, _radius] call SAEF_SH_fnc_TurnOffCUPLights;