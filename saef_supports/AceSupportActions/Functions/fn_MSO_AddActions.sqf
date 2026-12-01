/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_MSO_AddActions
	@file fn_MSO_AddActions.sqf
	@summary Deprecated: use ["AddActions", [...]] call SAEF_ASA_fnc_MSO. 
**/

/*
	fn_MSO_AddActions.sqf

	Description:
		Deprecated alias for ["AddActions", _params] call SAEF_ASA_fnc_MSO; kept so missions that call it keep working.
*/

["AddActions", _this] call SAEF_ASA_fnc_MSO
