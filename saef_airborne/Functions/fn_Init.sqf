/**
	@namespace SAEF_ABN
	@class Airborne
	@method SAEF_ABN_fnc_Init
	@file fn_Init.sqf
	@summary Server: sets up airborne insertion and starts the mission's helicopter insertions

	@usage ```[] call SAEF_ABN_fnc_Init;```
**/

/*
	fn_Init.sqf

	Description:
		Sets up airborne insertion on the server (framework missions run it from SAEF_FMW_fnc_InitServer).
		Missions configure it in initMissionSetup.sqf:

		// Beacon paradrops and cargo drops (deployment beacons in saef_supports)
		missionNamespace setVariable ["SAEF_ABN_ParadropAircraft", ["RHS_C130J"], true];	// player paradrops
		missionNamespace setVariable ["SAEF_ABN_CargoAircraft", ["RHS_C130J"], true];		// cargo drops (default: paradrop's)
		missionNamespace setVariable ["SAEF_ABN_ParadropSide", WEST, true];
		missionNamespace setVariable ["SAEF_ABN_CargoItems", [									// the beacon's "Request" actions
			["B_supplyCrate_F", "Ammo Crate", [[[], "Scripts\Mission\FillCrate.sqf"]]]
		], true];

		// Helicopter insertions: [helicopter, deployment beacon, mode, repeat, allow damage, flight height];
		// everything after the beacon is optional. Mode "AUTO" (default) fast-ropes when the helicopter
		// can take ACE FRIES, else lands; "LAND"; "FASTROPE".
		missionNamespace setVariable ["SAEF_ABN_Helicopters", [
			["saef_heli_1", "saef_deploy_beacon_1", "FASTROPE"],
			["saef_heli_2", "saef_deploy_beacon_2", "LAND", true, true, 40]
		]];

		The invasion is started separately, see SAEF_ABN_fnc_Invasion.
*/

if (!isServer) exitWith {};

["Registry"] call SAEF_ABN_fnc_Flight;

{
	private _variable = _x;
	missionNamespace setVariable [_variable, (missionNamespace getVariable [_variable, []]), true];
} forEach ["SAEF_ABN_ParadropAircraft", "SAEF_ABN_CargoAircraft", "SAEF_ABN_CargoItems"];
private _paradropSide = missionNamespace getVariable ["SAEF_ABN_ParadropSide", civilian];
missionNamespace setVariable ["SAEF_ABN_ParadropSide", _paradropSide, true];

{
	_x params
	[
		["_helicopterName", "", [""]],
		["_beaconName", "", [""]],
		["_mode", "AUTO", [""]],
		["_repeat", true, [true]],
		["_allowDamage", true, [true]],
		["_flightHeight", 30, [0]]
	];

	private _helicopter = missionNamespace getVariable [_helicopterName, objNull];
	if ((isNull _helicopter) || {isNil _beaconName}) then
	{
		[
			"SAEF_ABN_fnc_Init", 1,
			["Helicopter insertion [%1] to beacon [%2]: one of them doesn't exist", _helicopterName, _beaconName]
		] call RS_fnc_LoggingHelper;
	}
	else
	{
		// The beacon's display name, as the mission named it in SAEF_ASA_DeploymentBeacons
		private _beacons = missionNamespace getVariable ["SAEF_ASA_DeploymentBeacons", []];
		private _index = _beacons findIf { (_x select 0) == _beaconName };
		private _displayName = if (_index >= 0) then { (_beacons select _index) select 1 } else { _beaconName };

		["Insertion", [_helicopter, _beaconName, _displayName, _repeat, _allowDamage, _flightHeight, _mode]]
			call SAEF_ABN_fnc_Helicopter;
	};
} forEach (missionNamespace getVariable ["SAEF_ABN_Helicopters", []]);
