/**
	@namespace SAEF_AAR
	@class Recorder
	@method SAEF_AAR_fnc_Recorder
	@file fn_Recorder.sqf
	@summary Recorder methods: Init, WaitForStart, Start, Started, Ended, Time, Write, End

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Write", [createHashMapFromArray [["k", "note"]]]] call SAEF_AAR_fnc_Recorder;```
**/

/*
	fn_Recorder.sqf

	Description:
		The after action report session on the server. Opens the output, waits for the first player to enter the area
		of operations (the AAR Start module), then stamps every record with the seconds since that moment.
		Server only.

	How to Call:
		["Init"] call SAEF_AAR_fnc_Recorder;		// post-init (SAEF_AAR_fnc_Core)
		["Write", [_record]] call SAEF_AAR_fnc_Recorder;	// _record: hashmap with at least "k"; "t" is added here
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Recorder";

/*
	-- INIT --
	Opens the output and starts waiting for the players to reach the area of operations
*/
if (toUpper _type == "INIT") exitWith
{
	if (!isServer) exitWith {};

	missionNamespace setVariable ["SAEF_AAR_Started", false];
	missionNamespace setVariable ["SAEF_AAR_Ended", false];
	missionNamespace setVariable ["SAEF_AAR_StartTime", 0];
	missionNamespace setVariable ["SAEF_AAR_NextId", 0];
	missionNamespace setVariable ["SAEF_AAR_Sampled", []];

	["Open"] call SAEF_AAR_fnc_Sink;
	["Init"] call SAEF_AAR_fnc_Events;
	["WaitForStart"] call SAEF_AAR_fnc_Recorder;
};

/*
	-- WAITFORSTART --
	Checks every second for a player inside the AAR Start area. Without the module, recording starts once
	players are in the mission (a warning tells the mission maker to place one).
*/
if (toUpper _type == "WAITFORSTART") exitWith
{
	[{
		params ["", "_handle"];

		if (["Started"] call SAEF_AAR_fnc_Recorder || {["Ended"] call SAEF_AAR_fnc_Recorder}) exitWith
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
		};

		private _players = allPlayers select { alive _x && !(_x isKindOf "HeadlessClient_F") };
		if (_players isEqualTo []) exitWith {};

		private _area = missionNamespace getVariable ["SAEF_AAR_StartArea", []];
		if (_area isEqualTo []) exitWith
		{
			if (time < 10) exitWith {};		// give the module time to register

			["SAEF AAR Recorder", 2, ["No AAR Start module in this mission: recording from now (place one over the area of operations)"]] call RS_fnc_LoggingHelper;
			["Start", [objNull]] call SAEF_AAR_fnc_Recorder;
		};

		private _first = _players findIf { (getPosASL _x) inArea _area };
		if (_first < 0) exitWith {};

		["Start", [_players select _first]] call SAEF_AAR_fnc_Recorder;
	}, 1] call CBA_fnc_addPerFrameHandler;
};

/*
	-- START --
	Time 0: writes the start record and starts sampling positions and watching tasks
*/
if (toUpper _type == "START") exitWith
{
	_params params [["_firstPlayer", objNull, [objNull]]];

	if (["Started"] call SAEF_AAR_fnc_Recorder) exitWith {};

	missionNamespace setVariable ["SAEF_AAR_StartTime", time];
	missionNamespace setVariable ["SAEF_AAR_Started", true];

	private _record = createHashMapFromArray [
		["k", "start"],
		["v", 1],
		["mission", missionName],
		["title", briefingName],
		["world", toLower worldName],
		["worldSize", worldSize],
		["sample", missionNamespace getVariable ["SAEF_AAR_SampleSeconds", 1]],
		["date", date],
		["utc", systemTimeUTC],
		["missionTime", round time]
	];

	private _area = missionNamespace getVariable ["SAEF_AAR_StartArea", []];
	if (_area isNotEqualTo []) then
	{
		_area params ["_center", "_a", "_b", "_angle", "_isRectangle"];
		_record set ["ao", [round (_center # 0), round (_center # 1), _a, _b, _angle, _isRectangle]];
	};

	if (!isNull _firstPlayer) then
	{
		_record set ["firstIn", name _firstPlayer];
	};

	["Write", [_record]] call SAEF_AAR_fnc_Recorder;

	[_scriptTag, 3, ["Recording started at mission time %1 (%2 entered the area of operations)", time, _firstPlayer]] call RS_fnc_LoggingHelper;

	["Start"] call SAEF_AAR_fnc_Sampler;
	["Start"] call SAEF_AAR_fnc_Tasks;
};

/*
	-- STARTED --
	True once time 0 has passed
*/
if (toUpper _type == "STARTED") exitWith
{
	missionNamespace getVariable ["SAEF_AAR_Started", false]
};

/*
	-- ENDED --
	True once the session has been closed
*/
if (toUpper _type == "ENDED") exitWith
{
	missionNamespace getVariable ["SAEF_AAR_Ended", false]
};

/*
	-- TIME --
	Seconds since time 0, to a tenth; a mission time given as the parameter is converted instead of now
*/
if (toUpper _type == "TIME") exitWith
{
	_params params [["_missionTime", time, [0]]];

	(round ((_missionTime - (missionNamespace getVariable ["SAEF_AAR_StartTime", 0])) * 10)) / 10
};

/*
	-- WRITE --
	Stamps a record with the time and hands it to the output. Records before time 0 or after the end are dropped.
*/
if (toUpper _type == "WRITE") exitWith
{
	_params params [["_record", createHashMap, [createHashMap]]];

	if (!(["Started"] call SAEF_AAR_fnc_Recorder) || {["Ended"] call SAEF_AAR_fnc_Recorder}) exitWith {};

	_record set ["t", ["Time"] call SAEF_AAR_fnc_Recorder];
	["Write", [toJSON _record]] call SAEF_AAR_fnc_Sink;
};

/*
	-- END --
	Writes the end record and the attendance, and closes the output (the extension gzips the replay). Runs once.
*/
if (toUpper _type == "END") exitWith
{
	_params params [["_ending", "", [""]]];

	if (["Ended"] call SAEF_AAR_fnc_Recorder) exitWith {};

	["Write", [createHashMapFromArray [
		["k", "end"],
		["ending", _ending],
		["missionTime", round time]
	]]] call SAEF_AAR_fnc_Recorder;

	missionNamespace setVariable ["SAEF_AAR_Ended", true];

	["Write"] call SAEF_AAR_fnc_Attendance;
	["Close"] call SAEF_AAR_fnc_Sink;

	[_scriptTag, 3, ["Recording ended (%1)", _ending]] call RS_fnc_LoggingHelper;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
