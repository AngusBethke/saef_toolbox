/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_GlobalRename
	@file fn_RnR_GlobalRename.sqf
	@summary Deprecated: use ["GlobalRename", [...]] call SAEF_VEH_fnc_RnR. Handles global renaming of vehicle
**/

/*
	fn_RnR_GlobalRename.sqf

	Description:
		Deprecated alias for ["GlobalRename", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["GlobalRename", _this] call SAEF_VEH_fnc_RnR
