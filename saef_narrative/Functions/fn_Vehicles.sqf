/*
	Vehicles.sqf

	Description:
		Handles narrative vehicle functions

	Execution Locality:
		Must be server

	How to Call:
		_result = [_type, _params] call SAEF_NF_fnc_Vehicles;
*/

params
[
	"_type",
	["_params", []]
];

// ------------------------ //
// ----- MAIN SECTION ----- //
// ------------------------ //

if (toUpper(_type) == "WATCHFORITEM") exitWith
{
	if (!isServer) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Vehicles", 2, (format ["Type [%1] may only be executed by the server!", _type])] call RS_fnc_LoggingHelper;
	};

	_params params
	[
		"_itemClassName",
		"_vehicles"
	];

	private
	[
		"_complete",
		"_success",
		"_vehicleSets"
	];

	_complete = true;
	_success = true;
	_vehicleSets = [];

	{
		private
		[
			"_vehicle",
			"_attachedObjectClassnames"
		];

		_vehicle = _x;
		_attachedObjectClassnames = [];

		{
			_attachedObjectClassnames pushBack (typeOf _x);
		} forEach (attachedObjects _vehicle);

		_vehicleSets pushBack [(alive _x), (_itemClassName in _attachedObjectClassnames)];
	} forEach _vehicles;

	{
		_x params
		[
			"_alive",
			"_itemAttached"
		];

		if (_alive) then
		{
			if (!_itemAttached) then
			{
				_complete = false;
			};
		}
		else
		{
			_success = false;
		};
	} forEach _vehicleSets;

	[_complete, _success]
};

["SAEF_NF_fnc_Vehicles", 1, (format ["Unrecognized type [%1] no execution occurred!", _type])] call RS_fnc_LoggingHelper;