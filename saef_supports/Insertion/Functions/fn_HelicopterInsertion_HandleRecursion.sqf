/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_HandleRecursion
	@file fn_HelicopterInsertion_HandleRecursion.sqf
	@summary Deprecated: use ["HandleRecursion", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_HandleRecursion.sqf

	Description:
		Deprecated alias for ["HandleRecursion", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["HandleRecursion", _this] call SAEF_ASA_INS_fnc_Helicopter
