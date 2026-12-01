/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_PlaneCleanup
	@file fn_Server_PlaneCleanup.sqf
	@summary Deprecated: use ["PlaneCleanup", [...]] call RS_INV_fnc_Server. Cleans up the plane when it gets to the end position
**/

/*
	fn_Server_PlaneCleanup.sqf

	Description:
		Deprecated alias for ["PlaneCleanup", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["PlaneCleanup", _this] call RS_INV_fnc_Server
