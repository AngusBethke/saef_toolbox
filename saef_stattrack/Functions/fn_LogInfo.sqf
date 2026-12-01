/**
	@namespace RS_ST
	@method RS_ST_fnc_LogInfo
	@file fn_LogInfo.sqf
	@summary Deprecated: use ["Info", [...]] call RS_ST_fnc_StatLog. Formats and Logs all the relevant Stats
**/

/*
	fn_LogInfo.sqf

	Description:
		Deprecated alias for ["Info", _params] call RS_ST_fnc_StatLog; kept so missions that call it keep working.
*/

["Info", _this] call RS_ST_fnc_StatLog
