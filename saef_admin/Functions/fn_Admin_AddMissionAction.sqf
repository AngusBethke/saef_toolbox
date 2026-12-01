/**
	@namespace RS
	@method RS_fnc_Admin_AddMissionAction
	@file fn_Admin_AddMissionAction.sqf
	@summary Deprecated: use ["AddMissionAction", [...]] call RS_fnc_Admin. Generic function that gives ability to add additional mission functions to our Admin Utilities Ace Interaction Menu
**/

/*
	fn_Admin_AddMissionAction.sqf

	Description:
		Deprecated alias for ["AddMissionAction", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["AddMissionAction", _this] call RS_fnc_Admin
