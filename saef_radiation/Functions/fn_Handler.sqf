/**
	@namespace RS_Radiation
	@class Radiation
	@method RS_Radiation_fnc_Handler
	@file fn_Handler.sqf
	@summary Handles the radiation

	@param arry _markerList
	@param int _size
	@param unit _unit
	@param string _variable

	@usage ```[_markerList, _size, _unit, _variable] spawn RS_Radiation_fnc_Handler;```

**/

/*
	fn_Handler.sqf
	Description: Handles the radiation
	[_markerList, _size, _unit, _variable] spawn RS_Radiation_fnc_Handler;
*/

params
[
	"_markerList"
	,"_size"
	,"_unit"
	,"_variable"
];

private _selections = ["head", "body", "leg_r", "leg_l"];

// The rings of a zone, from the edge in: [outer and inner edge as a share of the zone's size,
// damage added per body part every 12 s without and with a gas mask, geiger beeps]
private _rings =
[
	[1, 0.5, 0.1, 0, 1],		// Light
	[0.5, 0.25, 0.25, 0.1, 3],	// Medium
	[0.25, -1, 1, 0.5, 6]		// Heavy
];

// Log load to server
["Radiation", 3, ["Handler started with parameters: %1", [_size, _unit, _variable]], true] call RS_fnc_LoggingHelper;

while { (_unit getVariable [_variable, false]) && (alive _unit) } do
{
	// Get our closest marker
	([_markerList, _size] call RS_Radiation_fnc_GetClosestMarker) params ["_marker", "_markerSize"];
	_size = _markerSize;

	if (_marker != "") then
	{
		// Set the position for radiation checks
		private _pos = markerPos _marker;

		// Reset Radiation Damage: it builds up again while the unit stays in the zone
		{
			_unit setVariable [(format ["RS_Rad_Damage_%1", _x]), 0];
		} forEach _selections;

		// Work inwards through the rings while the closest zone stays the same
		private _sameMarker = true;
		{
			_x params ["_outer", "_inner", "_damageWithoutMask", "_damageWithMask", "_beeps"];

			private _inRing = {
				private _distance = _unit distance _pos;
				(_distance <= (_size * _outer)) && (_distance > (_size * _inner)) && (_unit getVariable [_variable, false]) && (alive _unit)
			};

			while { _sameMarker && (call _inRing) } do
			{
				private _damageStep = [_damageWithoutMask, _damageWithMask] select (_unit getVariable ["RS_Radiation_Wearing_Gasmask", false]);

				if (_damageStep > 0) then
				{
					{
						private _hitPoint = format ["RS_Rad_Damage_%1", _x];
						private _damage = (_unit getVariable [_hitPoint, 0]) + _damageStep;
						_unit setVariable [_hitPoint, _damage];

						[_unit, _damage, _x, "backblast"] call ace_medical_fnc_addDamageToUnit;
					} forEach _selections;
				};

				// Play Radiation Sound
				[_beeps] spawn {
					params ["_beeps"];

					for "_i" from 1 to _beeps do
					{
						playSound "geiger_counter";
						sleep 0.5;
					};
				};

				// Do we need to break out? Only if another zone is now the closest
				_sameMarker = ((([_markerList, _size] call RS_Radiation_fnc_GetClosestMarker) select 0) == _marker);

				sleep 12;
			};
		} forEach _rings;
	};

	sleep 5;
};

["Radiation", 3, ["Handler stopped for variable: %1", _variable]] call RS_fnc_LoggingHelper;

// Make sure if the unit dies and the variable is still active that we restart the handler
waitUntil {
	sleep 10;
	(alive player)
};

if (_unit != player) then
{
	["Radiation", 3, (format ["Unit: %1 is not Player: %2", _unit, player])] call RS_fnc_LoggingHelper;
	_unit = player;
};

// Restart
if (_unit getVariable [_variable, false]) then
{
	["Radiation", 3, (format ["Handler restarting for variable: %1", _variable])] call RS_fnc_LoggingHelper;
	[_markerList, _size, _unit, _variable] spawn RS_Radiation_fnc_Handler;
};