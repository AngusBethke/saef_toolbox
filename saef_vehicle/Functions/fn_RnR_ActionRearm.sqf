/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_ActionRearm
	@file fn_RnR_ActionRearm.sqf
	@summary Deprecated: use ["ActionRearm", [...]] call SAEF_VEH_fnc_RnR. Adds action to refuel and rearm the given vehicle within 5m distance from given object
**/

/*
	fn_RnR_ActionRearm.sqf

	Description:
		Deprecated alias for ["ActionRearm", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["ActionRearm", _this] call SAEF_VEH_fnc_RnR
