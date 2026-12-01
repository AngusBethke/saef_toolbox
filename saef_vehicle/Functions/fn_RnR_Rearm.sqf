/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_Rearm
	@file fn_RnR_Rearm.sqf
	@summary Deprecated: use ["Rearm", [...]] call SAEF_VEH_fnc_RnR. Rearms the given vehicle
**/

/*
	fn_RnR_Rearm.sqf

	Description:
		Deprecated alias for ["Rearm", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["Rearm", _this] call SAEF_VEH_fnc_RnR
