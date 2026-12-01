/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_SpawnExtraAI
	@file fn_Server_SpawnExtraAI.sqf
	@summary Deprecated: use ["SpawnExtraAI", [...]] call RS_INV_fnc_Server. Spawns some extra AI to populate the planes (makes them feel less empty)
**/

/*
	fn_Server_SpawnExtraAI.sqf

	Description:
		Deprecated alias for ["SpawnExtraAI", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["SpawnExtraAI", _this] call RS_INV_fnc_Server
