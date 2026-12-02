/*
	fn_Init.sqf

	Description:
		Initialises paradrop variables for running of the handler, and starts the helicopter insertions a
		mission lists in SAEF_ASA_INS_Helicopters (in initMissionSetup.sqf):

		missionNamespace setVariable ["SAEF_ASA_INS_Helicopters", [
			// [helicopter, deployment beacon, mode, repeat, allow damage, flight height]; all after the beacon optional
			["saef_heli_1", "saef_deploy_beacon_1", "FASTROPE"],
			["saef_heli_2", "saef_deploy_beacon_2", "LAND", true, true, 40]
		]];

		Each helicopter is placed in Eden (a crew is created if it has none). Players board it, and anyone
		aboard starts the run with the "Start the Insertion" self-action. It flies to the beacon wherever it
		is at that moment, lands or holds a hover for fast-roping (mode "AUTO", the default, fast-ropes when
		the helicopter can take ACE FRIES), flies back to where it started and, with repeat on (the default),
		waits for the next run. Several helicopters can fly to several beacons at the same time.
*/

// We only want the server to handle this
if (!isServer) exitWith {};

missionNamespace setVariable ["SAEF_ASA_INS_ParadropVehicles", (missionNamespace getVariable ["SAEF_ASA_INS_ParadropVehicles", []]), true];
missionNamespace setVariable ["SAEF_ASA_INS_HeavyParadropVehicles", (missionNamespace getVariable ["SAEF_ASA_INS_HeavyParadropVehicles", []]), true];
missionNamespace setVariable ["SAEF_ASA_INS_ParadropVehicle_Side", (missionNamespace getVariable ["SAEF_ASA_INS_ParadropVehicle_Side", CIVILIAN]), true];
missionNamespace setVariable ["SAEF_ASA_INS_ParadropCargoItems", (missionNamespace getVariable ["SAEF_ASA_INS_ParadropCargoItems", []]), true];

// Create our message queue
["SAEF_ASA_INS_Queue"] call RS_MQ_fnc_CreateQueue;

// Helicopter insertions listed by the mission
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
		["SAEF_ASA_INS_fnc_Init", 1, ["Helicopter insertion [%1] to beacon [%2]: one of them doesn't exist", _helicopterName, _beaconName]] call RS_fnc_LoggingHelper;
	}
	else
	{
		// The beacon's display name, as the mission named it in SAEF_ASA_DeploymentBeacons
		private _beacons = missionNamespace getVariable ["SAEF_ASA_DeploymentBeacons", []];
		private _index = _beacons findIf { (_x select 0) == _beaconName };
		private _displayName = if (_index >= 0) then { (_beacons select _index) select 1 } else { _beaconName };

		["Insertion", [_helicopter, _beaconName, _displayName, _repeat, _allowDamage, _flightHeight, _mode]] call SAEF_ASA_INS_fnc_Helicopter;
	};
} forEach (missionNamespace getVariable ["SAEF_ASA_INS_Helicopters", []]);
