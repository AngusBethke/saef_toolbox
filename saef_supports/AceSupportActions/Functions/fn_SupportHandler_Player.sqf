/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_SupportHandler_Player
	@file fn_SupportHandler_Player.sqf
	@summary Deprecated: use ["Player", [...]] call SAEF_ASA_fnc_SupportHandler. 
**/

/*
	fn_SupportHandler_Player.sqf

	Description:
		Deprecated alias for ["Player", _params] call SAEF_ASA_fnc_SupportHandler; kept so missions that call it keep working.
*/

["Player", _this] call SAEF_ASA_fnc_SupportHandler
