/**
	@namespace SAEF_VEH
	@method SAEF_VEH_fnc_RnR_Respawn
	@file fn_RnR_Respawn.sqf
	@summary Deprecated: use ["Respawn", [...]] call SAEF_VEH_fnc_RnR. Respawns the Vehicle
**/

/*
	fn_RnR_Respawn.sqf

	Description:
		Deprecated alias for ["Respawn", _params] call SAEF_VEH_fnc_RnR; kept so missions that call it keep working.
*/

["Respawn", _this] call SAEF_VEH_fnc_RnR
