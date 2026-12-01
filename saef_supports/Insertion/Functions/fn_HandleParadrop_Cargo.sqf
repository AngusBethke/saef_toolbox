/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HandleParadrop_Cargo
	@file fn_HandleParadrop_Cargo.sqf
	@summary Deprecated: use ["Cargo", [...]] call SAEF_ASA_INS_fnc_Paradrop. 
**/

/*
	fn_HandleParadrop_Cargo.sqf

	Description:
		Deprecated alias for ["Cargo", _params] call SAEF_ASA_INS_fnc_Paradrop; kept so missions that call it keep working.
*/

["Cargo", _this] call SAEF_ASA_INS_fnc_Paradrop
