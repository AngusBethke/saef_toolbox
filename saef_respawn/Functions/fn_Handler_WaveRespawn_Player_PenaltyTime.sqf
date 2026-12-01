/**
	@namespace RS
	@method RS_fnc_Handler_WaveRespawn_Player_PenaltyTime
	@file fn_Handler_WaveRespawn_Player_PenaltyTime.sqf
	@summary Deprecated: use ["WaveRespawnPlayerPenaltyTime", [...]] call RS_fnc_RespawnHandler. Handles the wave respawn player penalty
**/

/*
	fn_Handler_WaveRespawn_Player_PenaltyTime.sqf

	Description:
		Deprecated alias for ["WaveRespawnPlayerPenaltyTime", _params] call RS_fnc_RespawnHandler; kept so missions that call it keep working.
*/

["WaveRespawnPlayerPenaltyTime", _this] call RS_fnc_RespawnHandler
