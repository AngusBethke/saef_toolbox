/*
	fn_TurnOffCUPLights.sqf

	Description:
		Turn off all cup building lights from given position in given radius

	Example:
		[
			(position player),
			300
		] call SAEF_SH_fnc_TurnOffCUPLights;
*/

if (isNil "CUP_fnc_Lights_off") exitWith
{
	["Scenery Helper", 2, "CUP Function 'CUP_fnc_Lights_off' for disabling lights not found!"] call RS_fnc_LoggingHelper;
};

params
[
	"_position",
	"_radius"
];

private
[
	"_buildings",
	"_buildingTestCode"
];

_buildings = nearestObjects [_position, ["House"], _radius];
_buildingTestCode = {
	params 
	[
		"_hitPoints", 
		"_classNames", 
		"_damagePoints"
	];

	private
	[
		"_damageFree"
	];

	_damageFree = true;

	{
		if (_x > 0) then
		{
			_damageFree = false;
		};
	} forEach _damagePoints;

	// Return damage setting
	_damageFree
};

// Turn off all the lights on the found buildings
{
	_x params ["_building"];

	private
	[
		"_allHitPoints"
	];

	_allHitPoints = (getAllHitPointsDamage _building);

	// If no damage has been done to the building
	if (!(_allHitPoints isEqualTo [])) then
	{
		if (_allHitPoints call _buildingTestCode) then
		{
			// Set damage
			_building setDamage 0.9;
		};
	};
} forEach _buildings;