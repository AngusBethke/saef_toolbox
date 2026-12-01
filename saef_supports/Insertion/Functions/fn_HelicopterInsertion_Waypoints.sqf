/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_Waypoints
	@file fn_HelicopterInsertion_Waypoints.sqf
	@summary Deprecated: use ["Waypoints", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_Waypoints.sqf

	Description:
		Deprecated alias for ["Waypoints", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["Waypoints", _this] call SAEF_ASA_INS_fnc_Helicopter
