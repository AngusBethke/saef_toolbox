/**
	@namespace RS
	@method RS_fnc_Admin_CheckTrigger_SearchString
	@file fn_Admin_CheckTrigger_SearchString.sqf
	@summary Deprecated: use ["CheckTriggerSearchString", [...]] call RS_fnc_Admin. Evaluates triggers for mistakes
**/

/*
	fn_Admin_CheckTrigger_SearchString.sqf

	Description:
		Deprecated alias for ["CheckTriggerSearchString", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["CheckTriggerSearchString", _this] call RS_fnc_Admin
