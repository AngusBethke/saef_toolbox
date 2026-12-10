/**
	@namespace SAEF_AAR
	@class Module
	@method SAEF_AAR_fnc_Module
	@file fn_Module.sqf
	@summary Handles the AAR Start module: remembers its area as the area of operations

	@param ?object _logic
	@param ?array _units
	@param ?bool _activated
**/

/*
	fn_Module.sqf

	Description:
		Handles the AAR Start module (SAEF_ModuleAARStart). Its area, set in Eden like a trigger's, becomes the area of
		operations: the after action report's clock starts when the first player enters it.
*/

if (!isServer) exitWith {};

if (is3DEN) exitWith {};

params
[
	["_logic", objNull, [objNull]],
	["_units", [], [[]]],
	["_activated", true, [true]]
];

if (_activated) then
{
	(_logic getVariable ["objectArea", [500, 500, 0, false, -1]]) params
	[
		["_a", 500, [0]],
		["_b", 500, [0]],
		["_angle", 0, [0]],
		["_isRectangle", false, [false]]
	];

	if (missionNamespace getVariable ["SAEF_AAR_StartArea", []] isNotEqualTo []) then
	{
		["SAEF AAR Module", 2, ["More than one AAR Start module: using the last one"]] call RS_fnc_LoggingHelper;
	};

	missionNamespace setVariable ["SAEF_AAR_StartArea", [getPosASL _logic, _a, _b, _angle, _isRectangle]];
};

deleteVehicle _logic;

true
