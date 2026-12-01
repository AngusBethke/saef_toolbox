/**
	@namespace RS_ST
	@method RS_ST_fnc_TrackPlayers
	@file fn_TrackPlayers.sqf
	@summary Deprecated: use ["Players", [...]] call RS_ST_fnc_StatTracker. Log players who have joined the server, with their names and UID
**/

/*
	fn_TrackPlayers.sqf

	Description:
		Deprecated alias for ["Players", _params] call RS_ST_fnc_StatTracker; kept so missions that call it keep working.
*/

["Players", _this] call RS_ST_fnc_StatTracker
