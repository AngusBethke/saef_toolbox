/**
	@namespace RS
	@method RS_fnc_RespawnPlayerHandler
	@file fn_RespawnPlayerHandler.sqf
	@summary Deprecated: use ["Handler", [...]] call RS_fnc_RespawnPlayer. Allows an admin user to forcefully respawn players
**/

/*
	fn_RespawnPlayerHandler.sqf

	Description:
		Deprecated alias for ["Handler", _params] call RS_fnc_RespawnPlayer; kept so missions that call it keep working.
*/

["Handler", _this] call RS_fnc_RespawnPlayer
