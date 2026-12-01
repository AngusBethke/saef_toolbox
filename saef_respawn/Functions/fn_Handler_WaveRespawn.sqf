/**
	@namespace RS
	@method RS_fnc_Handler_WaveRespawn
	@file fn_Handler_WaveRespawn.sqf
	@summary Deprecated: use ["WaveRespawn", [...]] call RS_fnc_RespawnHandler. Handles the wave respawn functionality, enables respawn after x players are dead or an absolute timeout is reached as well as takes into account certain penalty parameters
**/

/*
	fn_Handler_WaveRespawn.sqf

	Description:
		Deprecated alias for ["WaveRespawn", _params] call RS_fnc_RespawnHandler; kept so missions that call it keep working.
*/

["WaveRespawn", _this] call RS_fnc_RespawnHandler
