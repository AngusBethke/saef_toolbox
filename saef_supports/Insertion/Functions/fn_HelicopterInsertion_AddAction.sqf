/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_AddAction
	@file fn_HelicopterInsertion_AddAction.sqf
	@summary Deprecated: use ["AddAction", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_AddAction.sqf

	Description:
		Deprecated alias for ["AddAction", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["AddAction", _this] call SAEF_ASA_INS_fnc_Helicopter
