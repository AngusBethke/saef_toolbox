/**
	@namespace RS_PLYR
	@method RS_PLYR_fnc_GetClosestPlayer
	@file fn_GetClosestPlayer.sqf
	@summary Deprecated: use ["GetClosest", [...]] call RS_PLYR_fnc_Players. Returns the closest player position within a given radius
**/

/*
	fn_GetClosestPlayer.sqf

	Description:
		Deprecated alias for ["GetClosest", _params] call RS_PLYR_fnc_Players; kept so missions that call it keep working.
*/

["GetClosest", _this] call RS_PLYR_fnc_Players
