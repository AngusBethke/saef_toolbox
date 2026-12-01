/**
	@namespace RS
	@method RS_fnc_Admin_CreateRespawnPos
	@file fn_Admin_CreateRespawnPos.sqf
	@summary Deprecated: use ["CreateRespawnPos", [...]] call RS_fnc_Admin. Adds Action to Player for Admin Utilities
**/

/*
	fn_Admin_CreateRespawnPos.sqf

	Description:
		Deprecated alias for ["CreateRespawnPos", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["CreateRespawnPos", _this] call RS_fnc_Admin
