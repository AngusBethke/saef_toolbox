/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreInit
	@file fn_CoreInit.sqf
	@summary Deprecated: use ["Init", [...]] call RS_CP_fnc_Core. Handles the civilian Presence initialisation
**/

/*
	fn_CoreInit.sqf

	Description:
		Deprecated alias for ["Init", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["Init", _this] call RS_CP_fnc_Core
