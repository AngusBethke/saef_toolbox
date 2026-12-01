/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion
	@file fn_HelicopterInsertion.sqf
	@summary Deprecated: use ["Insertion", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion.sqf

	Description:
		Deprecated alias for ["Insertion", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["Insertion", _this] call SAEF_ASA_INS_fnc_Helicopter
