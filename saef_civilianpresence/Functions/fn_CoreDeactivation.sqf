/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreDeactivation
	@file fn_CoreDeactivation.sqf
	@summary Deprecated: use ["Deactivation", [...]] call RS_CP_fnc_Core. Disables the civilian presence handler
**/

/*
	fn_CoreDeactivation.sqf

	Description:
		Deprecated alias for ["Deactivation", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["Deactivation", _this] call RS_CP_fnc_Core
