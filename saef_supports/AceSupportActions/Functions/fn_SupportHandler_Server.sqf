/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_SupportHandler_Server
	@file fn_SupportHandler_Server.sqf
	@summary Deprecated: use ["Server", [...]] call SAEF_ASA_fnc_SupportHandler. 
**/

/*
	fn_SupportHandler_Server.sqf

	Description:
		Deprecated alias for ["Server", _params] call SAEF_ASA_fnc_SupportHandler; kept so missions that call it keep working.
*/

["Server", _this] call SAEF_ASA_fnc_SupportHandler
