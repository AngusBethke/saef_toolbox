/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_SpawnPlane
	@file fn_Server_SpawnPlane.sqf
	@summary Deprecated: use ["SpawnPlane", [...]] call RS_INV_fnc_Server. Spawns the plane we need to conduct the air drops
**/

/*
	fn_Server_SpawnPlane.sqf

	Description:
		Deprecated alias for ["SpawnPlane", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["SpawnPlane", _this] call RS_INV_fnc_Server
