/**
	@namespace RS
	@method RS_fnc_Admin_CheckTrigger
	@file fn_Admin_CheckTrigger.sqf
	@summary Deprecated: use ["CheckTrigger", [...]] call RS_fnc_Admin. Evaluates triggers for mistakes
**/

/*
	fn_Admin_CheckTrigger.sqf

	Description:
		Deprecated alias for ["CheckTrigger", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["CheckTrigger", _this] call RS_fnc_Admin
