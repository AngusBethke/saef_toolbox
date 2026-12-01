/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_InitQueueHandler
	@file fn_RnR_InitQueueHandler.sqf
	@summary Deprecated: use ["InitQueueHandler", [...]] call SAEF_VEH_fnc_RnR. Handles the initialisation queue for this toolset
**/

/*
	fn_RnR_InitQueueHandler.sqf

	Description:
		Deprecated alias for ["InitQueueHandler", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["InitQueueHandler", _this] call SAEF_VEH_fnc_RnR
