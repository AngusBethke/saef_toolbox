/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_AddToInitQueue
	@file fn_RnR_AddToInitQueue.sqf
	@summary Deprecated: use ["AddToInitQueue", [...]] call SAEF_VEH_fnc_RnR. Adds the given parameters to our queue variable for later initialisation
**/

/*
	fn_RnR_AddToInitQueue.sqf

	Description:
		Deprecated alias for ["AddToInitQueue", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["AddToInitQueue", _this] call SAEF_VEH_fnc_RnR
