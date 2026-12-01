/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreDeleteUnit
	@file fn_CoreDeleteUnit.sqf
	@summary Deprecated: use ["DeleteUnit", [...]] call RS_CP_fnc_Core. Attempts to delete a given unit
**/

/*
	fn_CoreDeleteUnit.sqf

	Description:
		Deprecated alias for ["DeleteUnit", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["DeleteUnit", _this] call RS_CP_fnc_Core
