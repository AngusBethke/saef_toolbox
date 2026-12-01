/**
	@namespace RS
	@method RS_fnc_Handler_TimedRespawn
	@file fn_Handler_TimedRespawn.sqf
	@summary Deprecated: use ["TimedRespawn", [...]] call RS_fnc_RespawnHandler. Handles the timed respawn functionality (i.e. Enable the respawn every x seconds)
**/

/*
	fn_Handler_TimedRespawn.sqf

	Description:
		Deprecated alias for ["TimedRespawn", _params] call RS_fnc_RespawnHandler; kept so missions that call it keep working.
*/

["TimedRespawn", _this] call RS_fnc_RespawnHandler
