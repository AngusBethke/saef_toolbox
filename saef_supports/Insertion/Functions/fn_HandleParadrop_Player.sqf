/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HandleParadrop_Player
	@file fn_HandleParadrop_Player.sqf
	@summary Deprecated: use ["Player", [...]] call SAEF_ASA_INS_fnc_Paradrop. 
**/

/*
	fn_HandleParadrop_Player.sqf

	Description:
		Deprecated alias for ["Player", _params] call SAEF_ASA_INS_fnc_Paradrop; kept so missions that call it keep working.
*/

["Player", _this] call SAEF_ASA_INS_fnc_Paradrop
