/**
	@namespace RS_ST
	@method RS_ST_fnc_LogOnEnd
	@file fn_LogOnEnd.sqf
	@summary Deprecated: use ["OnEnd", [...]] call RS_ST_fnc_StatLog. Event Handler for Logging StatTrack information onMissionEnd
**/

/*
	fn_LogOnEnd.sqf

	Description:
		Deprecated alias for ["OnEnd", _params] call RS_ST_fnc_StatLog; kept so missions that call it keep working.
*/

["OnEnd", _this] call RS_ST_fnc_StatLog
