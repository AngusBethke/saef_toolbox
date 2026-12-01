/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_HandleFastRope
	@file fn_HelicopterInsertion_HandleFastRope.sqf
	@summary Deprecated: use ["HandleFastRope", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_HandleFastRope.sqf

	Description:
		Deprecated alias for ["HandleFastRope", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["HandleFastRope", _this] call SAEF_ASA_INS_fnc_Helicopter
