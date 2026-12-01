/**
	@namespace RS
	@method RS_fnc_Admin_3denHelper
	@file fn_Admin_3denHelper.sqf
	@summary Deprecated: use ["3denHelper", [...]] call RS_fnc_Admin. Is called onSave in the 3den editor this checks a number of basic settings and returns errors if there are any.
**/

/*
	fn_Admin_3denHelper.sqf

	Description:
		Deprecated alias for ["3denHelper", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["3denHelper", _this] call RS_fnc_Admin
