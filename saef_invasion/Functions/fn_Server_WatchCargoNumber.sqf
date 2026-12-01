/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_WatchCargoNumber
	@file fn_Server_WatchCargoNumber.sqf
	@summary Deprecated: use ["WatchCargoNumber", [...]] call RS_INV_fnc_Server. Watches the Cargo Number of the planes, if it exceeds x players, the plane is no longer allowed to carry players
**/

/*
	fn_Server_WatchCargoNumber.sqf

	Description:
		Deprecated alias for ["WatchCargoNumber", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["WatchCargoNumber", _this] call RS_INV_fnc_Server
