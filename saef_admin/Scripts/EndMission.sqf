/*
	Moved to saef_toolbox from the SAEF Mission Framework (Scripts\Utility\EndMission.sqf).
*/

/*
	EndMission.sqf
	Description: Ends the mission for everyone on the server
*/

// Log stat track information
["Info", []] call RS_ST_fnc_StatLog;

// End the mission: remote-execute the function by name, not its code through "call"
["end1"] remoteExecCall ["BIS_fnc_endMission", 0, true];