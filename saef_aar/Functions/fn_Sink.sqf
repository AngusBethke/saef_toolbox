/**
	@namespace SAEF_AAR
	@class Sink
	@method SAEF_AAR_fnc_Sink
	@file fn_Sink.sqf
	@summary Sink methods: Open, Write, Attendance, Close, Mode, Rpt

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Write", [_json]] call SAEF_AAR_fnc_Sink;```
**/

/*
	fn_Sink.sqf

	Description:
		Where the after action report goes. With the server-only saef_aar extension loaded, each record is appended to
		<server>\aar\<session>.aar.jsonl and the attendance to <session>.attendance.json; closing gzips the replay.
		Without it, records go to the server RPT as "SAEF_AAR <session> <seq> <part>/<parts> <text>" lines under 1 KB
		(and the attendance as SAEF_AAR_ATT lines), which `saef aar extract` turns into the same files. Server only.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Sink";
private _extension = "saef_aar";
private _rptChunk = 900;		// characters per RPT line; the RPT cuts lines at about 1 KB

/*
	-- OPEN --
	Names the session and opens it in the extension, or falls back to the RPT
*/
if (toUpper _type == "OPEN") exitWith
{
	systemTimeUTC params ["_year", "_month", "_day", "_hour", "_minute", "_second"];
	private _pad = { if (_this < 10) then { format ["0%1", _this] } else { str _this } };
	private _session = format ["%1%2%3-%4%5%6_%7", _year, _month call _pad, _day call _pad, _hour call _pad, _minute call _pad, _second call _pad, missionName];

	missionNamespace setVariable ["SAEF_AAR_Session", _session];
	missionNamespace setVariable ["SAEF_AAR_RptSequence", 0];
	missionNamespace setVariable ["SAEF_AAR_SinkMode", "RPT"];

	private _version = _extension callExtension "version";
	if (_version == "") exitWith
	{
		[_scriptTag, 3, ["saef_aar extension not loaded: recording session %1 to the RPT", _session]] call RS_fnc_LoggingHelper;
	};

	(_extension callExtension ["open", [_session]]) params ["_result", "", "_error"];
	if (_error != 0 || {(_result find "OK") != 0}) exitWith
	{
		[_scriptTag, 2, ["saef_aar extension (%1) could not open session %2 (%3, error %4): recording to the RPT", _version, _session, _result, _error]] call RS_fnc_LoggingHelper;
	};

	missionNamespace setVariable ["SAEF_AAR_SinkMode", "EXTENSION"];
	[_scriptTag, 3, ["Recording session %1 through %2: %3", _session, _version, _result]] call RS_fnc_LoggingHelper;
};

/*
	-- MODE --
	EXTENSION or RPT
*/
if (toUpper _type == "MODE") exitWith
{
	missionNamespace getVariable ["SAEF_AAR_SinkMode", "RPT"]
};

/*
	-- WRITE --
	Appends one record (a JSON line). If the extension refuses, the rest of the session goes to the RPT.
*/
if (toUpper _type == "WRITE") exitWith
{
	_params params [["_line", "", [""]]];

	if (["Mode"] call SAEF_AAR_fnc_Sink == "EXTENSION") then
	{
		(_extension callExtension ["write", [_line]]) params ["_result", "", "_error"];
		if (_error == 0 && {_result == "OK"}) exitWith {};

		[_scriptTag, 1, ["saef_aar extension failed to write (%1, error %2): the rest of the session goes to the RPT", _result, _error]] call RS_fnc_LoggingHelper;
		missionNamespace setVariable ["SAEF_AAR_SinkMode", "RPT"];
		["Rpt", ["SAEF_AAR", _line]] call SAEF_AAR_fnc_Sink;
	}
	else
	{
		["Rpt", ["SAEF_AAR", _line]] call SAEF_AAR_fnc_Sink;
	};
};

/*
	-- ATTENDANCE --
	Writes the attendance (a JSON document); later writes replace earlier ones
*/
if (toUpper _type == "ATTENDANCE") exitWith
{
	_params params [["_json", "", [""]]];

	if (["Mode"] call SAEF_AAR_fnc_Sink == "EXTENSION") exitWith
	{
		(_extension callExtension ["attendance", [_json]]) params ["_result", "", "_error"];
		if (_error == 0 && {_result == "OK"}) exitWith {};

		[_scriptTag, 1, ["saef_aar extension failed to write the attendance (%1, error %2): logging it to the RPT", _result, _error]] call RS_fnc_LoggingHelper;
		["Rpt", ["SAEF_AAR_ATT", _json]] call SAEF_AAR_fnc_Sink;
	};

	["Rpt", ["SAEF_AAR_ATT", _json]] call SAEF_AAR_fnc_Sink;
};

/*
	-- CLOSE --
	Closes the session; the extension gzips the replay
*/
if (toUpper _type == "CLOSE") exitWith
{
	private _session = missionNamespace getVariable ["SAEF_AAR_Session", ""];

	if (["Mode"] call SAEF_AAR_fnc_Sink == "EXTENSION") exitWith
	{
		(_extension callExtension ["close", []]) params ["_result", "", "_error"];
		[_scriptTag, [1, 3] select (_error == 0), ["Closed session %1: %2 (error %3)", _session, _result, _error]] call RS_fnc_LoggingHelper;
	};

	diag_log text format ["SAEF_AAR_END %1", _session];
};

/*
	-- RPT --
	Logs a document as numbered RPT lines under 1 KB: "<prefix> <session> <seq> <part>/<parts> <text>"
*/
if (toUpper _type == "RPT") exitWith
{
	_params params [["_prefix", "SAEF_AAR", [""]], ["_text", "", [""]]];

	private _session = missionNamespace getVariable ["SAEF_AAR_Session", ""];
	private _sequence = (missionNamespace getVariable ["SAEF_AAR_RptSequence", 0]) + 1;
	missionNamespace setVariable ["SAEF_AAR_RptSequence", _sequence];

	// Count and cut by characters, not bytes, so a name with an accent isn't split in half
	forceUnicode 0;
	private _parts = ceil ((count _text) / _rptChunk) max 1;
	for "_part" from 0 to (_parts - 1) do
	{
		diag_log text format ["%1 %2 %3 %4/%5 %6", _prefix, _session, _sequence, _part + 1, _parts, _text select [_part * _rptChunk, _rptChunk]];
	};
	forceUnicode -1;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
