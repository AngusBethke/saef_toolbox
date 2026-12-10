/**
	@namespace SAEF_AAR
	@class Attendance
	@method SAEF_AAR_fnc_Attendance
	@file fn_Attendance.sqf
	@summary Attendance methods: Start, Sweep, Connected, Disconnected, Player, LinkEntity, Add, Write

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Add", [_uid, "kills"]] call SAEF_AAR_fnc_Attendance;```
**/

/*
	fn_Attendance.sqf

	Description:
		Who played: every player's UID and name, when they joined and left, the replay numbers their bodies had, and
		their kills, deaths, downs, treatments, revives and objectives. It is written to its own file
		(<session>.attendance.json) for the website's admin section, because UIDs don't belong in the public replay.
		Counts from the moment players connect, before time 0, so early joiners are listed too. Server only.

		Times in the file are seconds from time 0 (negative before it); "missionTime" in the header is time 0 in
		mission time.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Attendance";

private _sweepSeconds = 60;			// players already connected when the mission starts raise no PlayerConnected
private _writeSeconds = 300;		// a crash or a server restart keeps the attendance up to the last write

/*
	-- START --
	Lists the players already connected, then sweeps and saves on timers
*/
if (toUpper _type == "START") exitWith
{
	missionNamespace setVariable ["SAEF_AAR_Attendance", createHashMap];

	["Sweep"] call SAEF_AAR_fnc_Attendance;

	[{
		params ["", "_handle"];
		if (["Ended"] call SAEF_AAR_fnc_Recorder) exitWith { [_handle] call CBA_fnc_removePerFrameHandler };
		["Sweep"] call SAEF_AAR_fnc_Attendance;
	}, _sweepSeconds] call CBA_fnc_addPerFrameHandler;

	[{
		params ["", "_handle"];
		if (["Ended"] call SAEF_AAR_fnc_Recorder) exitWith { [_handle] call CBA_fnc_removePerFrameHandler };
		["Write"] call SAEF_AAR_fnc_Attendance;
	}, _writeSeconds] call CBA_fnc_addPerFrameHandler;
};

/*
	-- SWEEP --
	Adds any connected player the attendance doesn't have as present
*/
if (toUpper _type == "SWEEP") exitWith
{
	{
		private _uid = getPlayerUID _x;
		private _player = ["Player", [_uid, name _x]] call SAEF_AAR_fnc_Attendance;
		if (!isNil "_player" && {!(_player get "present")}) then
		{
			["Connected", [0, _uid, name _x]] call SAEF_AAR_fnc_Attendance;
		};
	} forEach (allPlayers select { !(_x isKindOf "HeadlessClient_F") });
};

/*
	-- CONNECTED --
	PlayerConnected: a player joined (or rejoined)
*/
if (toUpper _type == "CONNECTED") exitWith
{
	_params params ["", ["_uid", "", [""]], ["_name", "", [""]], "", ["_owner", 0, [0]]];

	if (_owner == 2) exitWith {};		// the server itself

	private _player = ["Player", [_uid, _name]] call SAEF_AAR_fnc_Attendance;
	if (isNil "_player") exitWith {};
	if (_player get "present") exitWith {};

	_player set ["name", _name];
	_player set ["present", true];
	(_player get "joined") pushBack time;

	["Write", [createHashMapFromArray [["k", "join"], ["name", _name]]]] call SAEF_AAR_fnc_Recorder;
};

/*
	-- DISCONNECTED --
	PlayerDisconnected: a player left
*/
if (toUpper _type == "DISCONNECTED") exitWith
{
	_params params ["", ["_uid", "", [""]], ["_name", "", [""]]];

	private _player = ["Player", [_uid, _name]] call SAEF_AAR_fnc_Attendance;
	if (isNil "_player") exitWith {};
	if !(_player get "present") exitWith {};

	_player set ["present", false];
	(_player get "left") pushBack time;

	["Write", [createHashMapFromArray [["k", "leave"], ["name", _name]]]] call SAEF_AAR_fnc_Recorder;
};

/*
	-- PLAYER --
	The attendance entry for a UID, created on first sight; nil for headless clients and the like
*/
if (toUpper _type == "PLAYER") exitWith
{
	_params params [["_uid", "", [""]], ["_name", "", [""]]];

	private _lowerName = toLower _name;
	if (_uid == "" || {"headlessclient" in _lowerName} || {"waypoint machine" in _lowerName}) exitWith { nil };

	private _attendance = missionNamespace getVariable ["SAEF_AAR_Attendance", createHashMap];
	private _player = _attendance get _uid;
	if (!isNil "_player") exitWith { _player };

	_player = createHashMapFromArray [
		["uid", _uid],
		["name", _name],
		["present", false],
		["joined", []],
		["left", []],
		["ids", []],
		["kills", 0],
		["friendlyKills", 0],
		["civilianKills", 0],
		["deaths", 0],
		["downs", 0],
		["treatments", 0],
		["revives", 0],
		["objectives", 0]
	];
	_attendance set [_uid, _player];

	_player
};

/*
	-- LINKENTITY --
	Remembers a replay number as one of the player's bodies, so the website can match the replay to the attendance
*/
if (toUpper _type == "LINKENTITY") exitWith
{
	_params params [["_uid", "", [""]], ["_id", -1, [0]], ["_name", "", [""]]];

	private _player = ["Player", [_uid, _name]] call SAEF_AAR_fnc_Attendance;
	if (isNil "_player") exitWith {};

	(_player get "ids") pushBackUnique _id;
};

/*
	-- ADD --
	Adds to one of a player's counts (kills, friendlyKills, civilianKills, deaths, downs, treatments, revives, objectives)
*/
if (toUpper _type == "ADD") exitWith
{
	_params params [["_uid", "", [""]], ["_counter", "", [""]], ["_amount", 1, [0]]];

	private _player = (missionNamespace getVariable ["SAEF_AAR_Attendance", createHashMap]) get _uid;
	if (isNil "_player") exitWith {};

	_player set [_counter, (_player getOrDefault [_counter, 0]) + _amount];
};

/*
	-- WRITE --
	Hands the attendance to the output as one JSON document, times converted to seconds from time 0
*/
if (toUpper _type == "WRITE") exitWith
{
	private _toReplayTime = { _this apply { ["Time", [_x]] call SAEF_AAR_fnc_Recorder } };

	private _players = values (missionNamespace getVariable ["SAEF_AAR_Attendance", createHashMap]) apply
	{
		private _player = +_x;
		_player deleteAt "present";
		_player set ["joined", (_x get "joined") call _toReplayTime];
		_player set ["left", (_x get "left") call _toReplayTime];
		_player
	};

	private _document = createHashMapFromArray [
		["v", 1],
		["session", missionNamespace getVariable ["SAEF_AAR_Session", ""]],
		["mission", missionName],
		["title", briefingName],
		["world", toLower worldName],
		["started", ["Started"] call SAEF_AAR_fnc_Recorder],
		["missionTime", missionNamespace getVariable ["SAEF_AAR_StartTime", 0]],
		["written", systemTimeUTC],
		["players", _players]
	];

	["Attendance", [toJSON _document]] call SAEF_AAR_fnc_Sink;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
