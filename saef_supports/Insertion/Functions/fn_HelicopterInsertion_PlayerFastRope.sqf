/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_PlayerFastRope
	@file fn_HelicopterInsertion_PlayerFastRope.sqf
	@summary Deprecated: use ["PlayerFastRope", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_PlayerFastRope.sqf

	Description:
		Deprecated alias for ["PlayerFastRope", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["PlayerFastRope", _this] call SAEF_ASA_INS_fnc_Helicopter
