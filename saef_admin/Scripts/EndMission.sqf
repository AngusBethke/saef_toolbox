/*
	Moved to saef_toolbox from the SAEF Mission Framework (Scripts\Utility\EndMission.sqf).
*/

/*
	EndMission.sqf
	Description: Ends the mission for everyone on the server
*/

// Log stat track information
["Info", []] call RS_ST_fnc_StatLog;

// End the mission
["end1", BIS_fnc_endMission] remoteExecCall ["call", 0, true];