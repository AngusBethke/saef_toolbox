/**
	@namespace RS
	@method RS_fnc_Admin_MissionMakerHelper
	@file fn_Admin_MissionMakerHelper.sqf
	@summary Deprecated: use ["MissionMakerHelper", [...]] call RS_fnc_Admin. Hints out a bunch of useful information to the mission maker to let them know if something is missing.
**/

/*
	fn_Admin_MissionMakerHelper.sqf

	Description:
		Deprecated alias for ["MissionMakerHelper", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["MissionMakerHelper", _this] call RS_fnc_Admin
