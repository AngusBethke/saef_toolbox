/**
	@namespace RS
	@method RS_fnc_RespawnPlayerInit
	@file fn_RespawnPlayerInit.sqf
	@summary Deprecated: use ["Init", [...]] call RS_fnc_RespawnPlayer. Adds player event handlers for respawn
**/

/*
	fn_RespawnPlayerInit.sqf

	Description:
		Deprecated alias for ["Init", _params] call RS_fnc_RespawnPlayer; kept so missions that call it keep working.
*/

["Init", _this] call RS_fnc_RespawnPlayer
