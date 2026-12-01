/*
	fn_BurningCity.sqf

	Description:
		Creates a light point for a burning object that lights up a city

	Example:
		[(getPos player)] call SAEF_SH_fnc_BurningCity;
*/

// This should only execute on the server
if (!isServer) exitWith {};

params
[
	"_position"
];

// Create a light point
private
[
	"_light"
];

_light = "#lightpoint" createVehicle _position;
_light setLightBrightness 3.0;
_light setLightAmbient [1.0, 0.3, 0.1];
_light setLightColor [1.0, 0.3, 0.1];