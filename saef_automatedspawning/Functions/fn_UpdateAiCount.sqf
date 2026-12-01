/**
	@namespace SAEF_AS
	@method SAEF_AS_fnc_UpdateAiCount
	@file fn_UpdateAiCount.sqf
	@summary Deprecated: use ["Update", [...]] call SAEF_AS_fnc_AiCount. Updates the staged AI count so that we don't accidentally offload all AI to one headless
**/

/*
	fn_UpdateAiCount.sqf

	Description:
		Deprecated alias for ["Update", _params] call SAEF_AS_fnc_AiCount; kept so missions that call it keep working.
*/

["Update", _this] call SAEF_AS_fnc_AiCount
