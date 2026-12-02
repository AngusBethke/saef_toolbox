/*
	Hostage.sqf

	Description:
		Handles the hostage

	Execution Locality:
		Must be server

	How to Call:
		_result = [_type, _params, _scopedVariablePointer] call SAEF_NF_fnc_Hostage;
*/

params
[
	"_type",
	["_params", []],
	["_scopedVariablePointer", "SAEF_NF_Hostage_ScopedVariablePointer"]
];

// ----------------------------------- //
// ----- SCOPED VARIABLE SECTION ----- //
// ----------------------------------- //
private
[
	"_scopedVariables",
	"_detonateVariable",
	"_completeVariable",
	"_intelVariable"
];

_scopedVariables = missionNamespace getVariable [_scopedVariablePointer, 
	["SAEF_NF_Hostage_Detonate_Variable", "SAEF_NF_Hostage_Complete_Variable", "SAEF_NF_Hostage_Intel_Variable"]
];

_detonateVariable = missionNamespace getVariable [(_scopedVariables select 0), "SAEF_NF_Hostage_Detonate"];
_completeVariable = missionNamespace getVariable [(_scopedVariables select 1), "SAEF_NF_Hostage_Complete"];
_intelVariable = missionNamespace getVariable [(_scopedVariables select 2), "SAEF_NF_Hostage_Intel"];

// ------------------------ //
// ----- MAIN SECTION ----- //
// ------------------------ //

if (toUpper(_type) == "INIT") exitWith
{
	if (!isServer) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Hostage", 2, (format ["Type [%1] may only be executed by the server!", _type])] call RS_fnc_LoggingHelper;
	};

	_params params
	[
		"_unit",
		"_chair",
		["_explosiveParams", []]
	];

	// Attach unit to chair and play animation
	_unit setCaptive true;
	_unit attachTo [_chair, [0,0,0]];
	[_unit, "Acts_Onchair_Dead"] remoteExecCall ["switchMove", 0, _unit];
	_unit disableAI "ANIM";
	_unit setDir 180;

	if (!(_explosiveParams isEqualTo [])) then
	{
		_explosiveParams params
		[
			"_vehicles"
		];
		
		// Attach remote charges to the unit
		private
		[
			"_attachToInformation",
			"_explosives"
		];

		_attachToInformation = 
		[
			["Pelvis", [-0.1, 0.1, 0.15], [[0.5, 0.5, 0], [-0.5, 0.5, 0]]],
			["Pelvis", [0, 0.15, 0.15], [[1, 0, 0], [0, 1, 0]]],
			["Pelvis", [0.1, 0.1, 0.15], [[0.5, -0.5, 0], [0.5, 0.5, 0]]]
		];

		_explosives = [];

		{
			_x params
			[
				"_hitPoint",
				"_attachPoint",
				"_vectorDirAndUp"
			];

			private
			[
				"_explosive"
			];

			_explosive = "DemoCharge_Remote_Ammo" createVehicle position _unit;
			[_explosive, [_unit, _attachPoint, _hitPoint]] remoteExecCall ["attachTo", 0, _explosive];
			[_explosive, _vectorDirAndUp] remoteExecCall ["setVectorDirAndUp", 0, _explosive];

			_explosives pushBack _explosive;

		} forEach _attachToInformation;

		["Handle", [_unit, _explosives, _vehicles], _scopedVariablePointer] spawn SAEF_NF_fnc_Hostage;
	};

	["HandleHostage", [_unit], _scopedVariablePointer] spawn SAEF_NF_fnc_Hostage;
};

if (toUpper(_type) == "HANDLE") exitWith
{
	if (!isServer) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Hostage", 2, (format ["Type [%1] may only be executed by the server!", _type])] call RS_fnc_LoggingHelper;
	};

	if (!canSuspend) exitWith
	{
		// Re-execute this with suspension
		_this spawn SAEF_NF_fnc_Hostage;
	};

	_params params
	[
		"_unit",
		"_explosives",
		"_vehicles"
	];

	waitUntil {
		sleep 0.1;
		(missionNamespace getVariable [_detonateVariable, false])
	};

	{
		if ((_x distance _unit) <= 5) then
		{
			"Shit! He's wired to blow... get out!" remoteExecCall ["hint", _x];
		};
	} forEach (["GetTrue", []] call RS_PLYR_fnc_Players);

	sleep 10;

	{
		_x setDamage 1;
	} forEach _explosives;

	{
		if (isNil _x) exitWith
		{
			["SAEF_NF_fnc_Hostage", 1, (format ["Vehicle [%1] no longer exists!", _x])] call RS_fnc_LoggingHelper;
		};

		private
		[
			"_vehicle"
		];

		_vehicle = (call compile _x);
		["DamageVehicle", [_vehicle], _scopedVariablePointer] remoteExecCall ["SAEF_NF_fnc_Hostage", 0, _vehicle];

	} forEach _vehicles;

	sleep 10;

	missionNamespace setVariable [_completeVariable, true, true];
};

if (toUpper(_type) == "HANDLEHOSTAGE") exitWith
{
	if (!isServer) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Hostage", 2, (format ["Type [%1] may only be executed by the server!", _type])] call RS_fnc_LoggingHelper;
	};

	if (!canSuspend) exitWith
	{
		// Re-execute this with suspension
		_this spawn SAEF_NF_fnc_Hostage;
	};

	_params params
	[
		"_unit"
	];

	waitUntil {
		sleep 0.1;
		((_unit getVariable ["ace_captives_ishandcuffed", false]) || !(alive _unit))
	};

	if (alive _unit) then
	{
		detach _unit;
		_unit enableAI "ANIM";
		_unit switchMove "";
		_unit disableAI "MOVE";
		_unit setCaptive false;
	};
};

// ----------------------------------- //
// ----- DAMAGE VEHICLES SECTION ----- //
// ----------------------------------- //

if (toUpper(_type) == "DAMAGEVEHICLE") exitWith
{
	_params params
	[
		"_vehicle"
	];
	
	private
	[
		"_vehicleClassname"
	];

	_vehicleClassname = typeOf _vehicle;

	private
	[
		"_hitTypes"
	];

	_hitTypes = [
		"HitEngine",
		"HitRFWheel", 
		"HitLFWheel", 
		"HitRBWheel", 
		"HitLBWheel"
	];

	{
		private
		[
			"_hitPoint"
		];

		_hitPoint = (getText (configFile >> "cfgVehicles" >> _vehicleClassname >> "HitPoints" >> _x >> "name"));
		_vehicle setHit [_hitPoint, 1];

	} forEach _hitTypes;
};

// ----------------------------------- //
// ----- ACE INTERACTION SECTION ----- //
// ----------------------------------- //

if (toUpper(_type) == "ACEACTION") exitWith
{
	if (!hasInterface) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Hostage", 2, (format ["Type [%1] may only be executed by a player!", _type])] call RS_fnc_LoggingHelper;
	};

	_params params
	[
		"_unitString"
	];

	if (isNil _unitString) exitWith
	{
		["SAEF_NF_fnc_Hostage", 1, (format ["Unit [%1] no longer exists!", _unitString])] call RS_fnc_LoggingHelper;
	};

	private
	[
		"_unit"
	];

	_unit = (call compile _unitString);

	// Add the action
	private
	[
		"_action"
	];

	_action = 
	[
		"saef_nf_hostage_action",  
		"Grab Intel", 
		"",
		{
			params ["_target", "_player", "_params"];

			_params params
			[
				"_completeVariable",
				"_intelVariable"
			];
			
			missionNamespace setVariable [_intelVariable, true, true];
		},
		{
			params ["_target", "_player", "_params"];

			_params params
			[
				"_completeVariable",
				"_intelVariable"
			];

			((missionNamespace getVariable [_completeVariable, false]) 
				&& !(missionNamespace getVariable [_intelVariable, false]))
		},
		{},
		[_completeVariable, _intelVariable], 
		[0,0,0], 
		3
	] call ace_interact_menu_fnc_createAction;

	// Map the action to the given object
	[_unit, 0, ["ACE_MainActions"], _action] call ace_interact_menu_fnc_addActionToObject;
};

// --------------------------------- //
// ----- SET VARIABLES SECTION ----- //
// --------------------------------- //

if (toUpper(_type) == "SETVARIABLES") exitWith
{
	if (!isServer) exitWith 
	{
		// Log a warning
		["SAEF_NF_fnc_Hostage", 2, (format ["Type [%1] may only be executed by the server!", _type])] call RS_fnc_LoggingHelper;
	};

	missionNamespace setVariable [_scopedVariablePointer, _params, true];
};

// --------------------------------- //
// ----- GET VARIABLES SECTION ----- //
// --------------------------------- //

if (toUpper(_type) == "GETDETONATEVARIABLE") exitWith
{
	/*
		Example of Usage:
			missionNamespace setVariable [(["GetDetonateVariable"] call SAEF_NF_fnc_Hostage), true, true];
	*/

	// Return the variable
	_detonateVariable
};

if (toUpper(_type) == "GETCOMPLETEVARIABLE") exitWith
{
	// Return the variable
	_completeVariable
};

if (toUpper(_type) == "GETINTELVARIABLE") exitWith
{
	// Return the variable
	_intelVariable
};

["SAEF_NF_fnc_Hostage", 1, (format ["Unrecognized type [%1] no execution occurred!", _type])] call RS_fnc_LoggingHelper;