/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreCreateUnit
	@file fn_CoreCreateUnit.sqf
	@summary Deprecated: use ["CreateUnit", [...]] call RS_CP_fnc_Core. Handles the creation of units for civilian presence
**/

/*
	fn_CoreCreateUnit.sqf

	Description:
		Deprecated alias for ["CreateUnit", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["CreateUnit", _this] call RS_CP_fnc_Core
