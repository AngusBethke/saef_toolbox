/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_PlayerSetup
	@file fn_RnR_PlayerSetup.sqf
	@summary Deprecated: use ["PlayerSetup", [...]] call SAEF_VEH_fnc_RnR. Setups the Rearm and Repair functionality for a given vehicle for the player
**/

/*
	fn_RnR_PlayerSetup.sqf

	Description:
		Deprecated alias for ["PlayerSetup", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["PlayerSetup", _this] call SAEF_VEH_fnc_RnR
