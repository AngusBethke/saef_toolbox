/**
	@namespace RS_INS
	@method RS_INS_fnc_SpawnInsurgents
	@file fn_SpawnInsurgents.sqf
	@summary Deprecated: use ["SpawnMany", [...]] call RS_INS_fnc_Insurgent. Spawns Insurgents within a given area
**/

/*
	fn_SpawnInsurgents.sqf

	Description:
		Deprecated alias for ["SpawnMany", _params] call RS_INS_fnc_Insurgent; kept so missions that call it keep working.
*/

["SpawnMany", _this] call RS_INS_fnc_Insurgent
