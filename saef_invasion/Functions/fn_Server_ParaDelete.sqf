/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_ParaDelete
	@file fn_Server_ParaDelete.sqf
	@summary Deprecated: use ["ParaDelete", [...]] call RS_INV_fnc_Server. Deletes the given parachute when it gets close to the ground
**/

/*
	fn_Server_ParaDelete.sqf

	Description:
		Deprecated alias for ["ParaDelete", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["ParaDelete", _this] call RS_INV_fnc_Server
