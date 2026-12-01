/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_HandleLanding
	@file fn_HelicopterInsertion_HandleLanding.sqf
	@summary Deprecated: use ["HandleLanding", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_HandleLanding.sqf

	Description:
		Deprecated alias for ["HandleLanding", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["HandleLanding", _this] call SAEF_ASA_INS_fnc_Helicopter
