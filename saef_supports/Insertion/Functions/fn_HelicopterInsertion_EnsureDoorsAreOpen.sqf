/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_EnsureDoorsAreOpen
	@file fn_HelicopterInsertion_EnsureDoorsAreOpen.sqf
	@summary Deprecated: use ["EnsureDoorsAreOpen", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_EnsureDoorsAreOpen.sqf

	Description:
		Deprecated alias for ["EnsureDoorsAreOpen", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["EnsureDoorsAreOpen", _this] call SAEF_ASA_INS_fnc_Helicopter
