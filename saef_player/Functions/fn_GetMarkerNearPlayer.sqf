/**
	@namespace RS_PLYR
	@method RS_PLYR_fnc_GetMarkerNearPlayer
	@file fn_GetMarkerNearPlayer.sqf
	@summary Deprecated: use ["GetMarkerNear", [...]] call RS_PLYR_fnc_Players. Locates a marker within certain thresholds based on a given tag
**/

/*
	fn_GetMarkerNearPlayer.sqf

	Description:
		Deprecated alias for ["GetMarkerNear", _params] call RS_PLYR_fnc_Players; kept so missions that call it keep working.
*/

["GetMarkerNear", _this] call RS_PLYR_fnc_Players
