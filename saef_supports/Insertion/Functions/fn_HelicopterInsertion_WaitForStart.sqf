/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_WaitForStart
	@file fn_HelicopterInsertion_WaitForStart.sqf
	@summary Deprecated: use ["WaitForStart", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_WaitForStart.sqf

	Description:
		Deprecated alias for ["WaitForStart", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["WaitForStart", _this] call SAEF_ASA_INS_fnc_Helicopter
