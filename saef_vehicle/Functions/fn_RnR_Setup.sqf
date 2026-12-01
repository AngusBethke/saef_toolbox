/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_Setup
	@file fn_RnR_Setup.sqf
	@summary Deprecated: use ["Setup", [...]] call SAEF_VEH_fnc_RnR. Setups the Rearm and Repair functionality for a given vehicle
**/

/*
	fn_RnR_Setup.sqf

	Description:
		Deprecated alias for ["Setup", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["Setup", _this] call SAEF_VEH_fnc_RnR
