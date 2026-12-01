/**
	@namespace SAEF_AS
	@method SAEF_AS_fnc_ConfigCore3DENValidation
	@file fn_ConfigCore3DENValidation.sqf
	@summary Deprecated: use ["3DENValidation", [...]] call SAEF_AS_fnc_ConfigCore. Validates all the core modules
**/

/*
	fn_ConfigCore3DENValidation.sqf

	Description:
		Deprecated alias for ["3DENValidation", _params] call SAEF_AS_fnc_ConfigCore; kept so missions that call it keep working.
*/

["3DENValidation", _this] call SAEF_AS_fnc_ConfigCore
