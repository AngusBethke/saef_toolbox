/**
	@namespace RS
	@method RS_fnc_Admin_CheckAdmin
	@file fn_Admin_CheckAdmin.sqf
	@summary Deprecated: use ["CheckAdmin", [...]] call RS_fnc_Admin. Checks if the Player is an Admin. If so, marks them as an Admin.
**/

/*
	fn_Admin_CheckAdmin.sqf

	Description:
		Deprecated alias for ["CheckAdmin", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["CheckAdmin", _this] call RS_fnc_Admin
