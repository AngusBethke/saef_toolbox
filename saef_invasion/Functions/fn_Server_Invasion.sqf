/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_Invasion
	@file fn_Server_Invasion.sqf
	@summary Deprecated: use ["Invasion", [...]] call RS_INV_fnc_Server. Handles the spawning of the planes, and assigning units to those planes.
**/

/*
	fn_Server_Invasion.sqf

	Description:
		Deprecated alias for ["Invasion", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["Invasion", _this] call RS_INV_fnc_Server
