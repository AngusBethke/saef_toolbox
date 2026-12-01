/**
	@namespace SAEF_AS
	@method SAEF_AS_fnc_EvaluateAiCount
	@file fn_EvaluateAiCount.sqf
	@summary Deprecated: use ["Evaluate", [...]] call SAEF_AS_fnc_AiCount. Returns the number of local AI on a given target object
**/

/*
	fn_EvaluateAiCount.sqf

	Description:
		Deprecated alias for ["Evaluate", _params] call SAEF_AS_fnc_AiCount; kept so missions that call it keep working.
*/

["Evaluate", _this] call SAEF_AS_fnc_AiCount
