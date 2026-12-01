/**
	@namespace SAEF_AS
	@method SAEF_AS_fnc_ConfigCoreValidation
	@file fn_ConfigCoreValidation.sqf
	@summary Deprecated: use ["Validation", [...]] call SAEF_AS_fnc_ConfigCore. Validates the core module
**/

/*
	fn_ConfigCoreValidation.sqf

	Description:
		Deprecated alias for ["Validation", _params] call SAEF_AS_fnc_ConfigCore; kept so missions that call it keep working.
*/

["Validation", _this] call SAEF_AS_fnc_ConfigCore
