/**
	@namespace RS
	@method RS_fnc_Handler_WaveRespawn_PenaltyHandler
	@file fn_Handler_WaveRespawn_PenaltyHandler.sqf
	@summary Deprecated: use ["WaveRespawnPenaltyHandler", [...]] call RS_fnc_RespawnHandler. Handles the wave respawn penalty functionality
**/

/*
	fn_Handler_WaveRespawn_PenaltyHandler.sqf

	Description:
		Deprecated alias for ["WaveRespawnPenaltyHandler", _params] call RS_fnc_RespawnHandler; kept so missions that call it keep working.
*/

["WaveRespawnPenaltyHandler", _this] call RS_fnc_RespawnHandler
