/**
	@namespace SAEF_VD
	@class ViewDistance
	@method SAEF_VD_fnc_ModuleViewDistance
	@file fn_ModuleViewDistance.sqf
	@summary Handles the View Distance module: reads its attributes and starts the adaptive view distance

	@param ?object _logic
	@param ?array _units
	@param ?bool _activated
**/

/*
	fn_ModuleViewDistance.sqf

	Description:
		Handles the View Distance module: reads its attributes and starts the adaptive view distance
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
	[
		"Init",
		[
			_logic getVariable ["ServerViewDistance", 1200],
			_logic getVariable ["PlayerViewDistance", 1200],
			_logic getVariable ["AircraftViewDistance", 5000],
			_logic getVariable ["ShadowViewDistance", 50],
			_logic getVariable ["FixedCeiling", 150],
			_logic getVariable ["Sightlines", true],
			_logic getVariable ["Enclosure", true],
			_logic getVariable ["Atmosphere", true]
		]
	] call SAEF_VD_fnc_ViewDistance;
};

deleteVehicle _logic;

true
