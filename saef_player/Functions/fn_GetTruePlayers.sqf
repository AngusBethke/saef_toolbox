/**
	@namespace RS_PLYR
	@method RS_PLYR_fnc_GetTruePlayers
	@file fn_GetTruePlayers.sqf
	@summary Deprecated: use ["GetTrue", [...]] call RS_PLYR_fnc_Players. Returns an array of "true" players
**/

/*
	fn_GetTruePlayers.sqf

	Description:
		Deprecated alias for ["GetTrue", _params] call RS_PLYR_fnc_Players; kept so missions that call it keep working.
*/

["GetTrue", _this] call RS_PLYR_fnc_Players
