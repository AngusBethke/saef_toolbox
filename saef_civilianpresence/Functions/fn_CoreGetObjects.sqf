/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreGetObjects
	@file fn_CoreGetObjects.sqf
	@summary Deprecated: use ["GetObjects", [...]] call RS_CP_fnc_Core. Returns linked objects
**/

/*
	fn_CoreGetObjects.sqf

	Description:
		Deprecated alias for ["GetObjects", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["GetObjects", _this] call RS_CP_fnc_Core
