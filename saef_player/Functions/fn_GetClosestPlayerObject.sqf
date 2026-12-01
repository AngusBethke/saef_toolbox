/**
	@namespace RS_PLYR
	@method RS_PLYR_fnc_GetClosestPlayerObject
	@file fn_GetClosestPlayerObject.sqf
	@summary Deprecated: use ["GetClosestObject", [...]] call RS_PLYR_fnc_Players. Returns the closest player object
**/

/*
	fn_GetClosestPlayerObject.sqf

	Description:
		Deprecated alias for ["GetClosestObject", _params] call RS_PLYR_fnc_Players; kept so missions that call it keep working.
*/

["GetClosestObject", _this] call RS_PLYR_fnc_Players
