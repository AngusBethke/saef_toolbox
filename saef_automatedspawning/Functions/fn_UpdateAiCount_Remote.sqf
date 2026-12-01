/**
	@namespace SAEF_AS
	@method SAEF_AS_fnc_UpdateAiCount_Remote
	@file fn_UpdateAiCount_Remote.sqf
	@summary Deprecated: use ["UpdateRemote", [...]] call SAEF_AS_fnc_AiCount. Returns the object for our current owner id (specifically for headless clients)
**/

/*
	fn_UpdateAiCount_Remote.sqf

	Description:
		Deprecated alias for ["UpdateRemote", _params] call SAEF_AS_fnc_AiCount; kept so missions that call it keep working.
*/

["UpdateRemote", _this] call SAEF_AS_fnc_AiCount
