/**
	@namespace RS_ST
	@method RS_ST_fnc_TrackDeaths
	@file fn_TrackDeaths.sqf
	@summary Deprecated: use ["Deaths", [...]] call RS_ST_fnc_StatTracker. If a player is killed, increase the casualty counter
**/

/*
	fn_TrackDeaths.sqf

	Description:
		Deprecated alias for ["Deaths", _params] call RS_ST_fnc_StatTracker; kept so missions that call it keep working.
*/

["Deaths", _this] call RS_ST_fnc_StatTracker
