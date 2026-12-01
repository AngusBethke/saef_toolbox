/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_ActionRespawn
	@file fn_RnR_ActionRespawn.sqf
	@summary Deprecated: use ["ActionRespawn", [...]] call SAEF_VEH_fnc_RnR. Adds action to respawn given vehicle within 5m distance from given object
**/

/*
	fn_RnR_ActionRespawn.sqf

	Description:
		Deprecated alias for ["ActionRespawn", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["ActionRespawn", _this] call SAEF_VEH_fnc_RnR
