/**
	@namespace RS_INS
	@method RS_INS_fnc_SpawnInsurgent
	@file fn_SpawnInsurgent.sqf
	@summary Deprecated: use ["Spawn", [...]] call RS_INS_fnc_Insurgent. Spawns an Insurgent at given location
**/

/*
	fn_SpawnInsurgent.sqf

	Description:
		Deprecated alias for ["Spawn", _params] call RS_INS_fnc_Insurgent; kept so missions that call it keep working.
*/

["Spawn", _this] call RS_INS_fnc_Insurgent
