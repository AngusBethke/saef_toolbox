/**
	@namespace SAEF_AAR
	@class Tasks
	@method SAEF_AAR_fnc_Tasks
	@file fn_Tasks.sqf
	@summary Tasks methods: Start, Tick, Ids, Destination, Title

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Start"] call SAEF_AAR_fnc_Tasks;```
**/

/*
	fn_Tasks.sqf

	Description:
		Writes a "task" record whenever a task appears or changes state, with where it is and which players were near.
		The BIS task framework raises no event when a task changes (Eden triggers and modules set the state), so the
		tasks are polled every few seconds. Players within reach of a task that succeeds get an objective in the
		attendance. Server only.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Tasks";

private _pollSeconds = 5;
private _nearMetres = 150;		// players this close to a task's destination were there for it

/*
	-- START --
	Records the tasks as they stand at time 0, then polls them
*/
if (toUpper _type == "START") exitWith
{
	missionNamespace setVariable ["SAEF_AAR_TaskStates", createHashMap];

	["Tick"] call SAEF_AAR_fnc_Tasks;

	[{
		params ["", "_handle"];

		if (["Ended"] call SAEF_AAR_fnc_Recorder) exitWith
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
		};

		["Tick"] call SAEF_AAR_fnc_Tasks;
	}, _pollSeconds] call CBA_fnc_addPerFrameHandler;
};

/*
	-- TICK --
	Writes every task whose state differs from the last poll
*/
if (toUpper _type == "TICK") exitWith
{
	private _states = missionNamespace getVariable ["SAEF_AAR_TaskStates", createHashMap];

	{
		private _taskId = _x;
		private _state = toUpper ([_taskId] call BIS_fnc_taskState);
		if (_states getOrDefault [_taskId, ""] == _state) then { continue };

		_states set [_taskId, _state];

		private _record = createHashMapFromArray [
			["k", "task"],
			["task", _taskId],
			["title", ["Title", [_taskId]] call SAEF_AAR_fnc_Tasks],
			["state", _state]
		];

		private _destination = ["Destination", [_taskId]] call SAEF_AAR_fnc_Tasks;
		if (_destination isNotEqualTo []) then
		{
			private _near = allPlayers select { alive _x && {_x distance2D _destination <= _nearMetres} && {!(_x isKindOf "HeadlessClient_F")} };
			_record set ["at", ["At", [_destination]] call SAEF_AAR_fnc_Entity];
			_record set ["near", _near apply { ["Id", [_x]] call SAEF_AAR_fnc_Entity }];

			if (_state == "SUCCEEDED") then
			{
				{
					["Add", [getPlayerUID _x, "objectives"]] call SAEF_AAR_fnc_Attendance;
				} forEach _near;
			};
		};

		["Write", [_record]] call SAEF_AAR_fnc_Recorder;
	} forEach (["Ids"] call SAEF_AAR_fnc_Tasks);
};

/*
	-- IDS --
	Every task the BIS task framework knows: it keeps each in a missionNamespace variable named "@<task id>"
	(BIS_fnc_taskVar), possibly with suffixes after a dot
*/
if (toUpper _type == "IDS") exitWith
{
	private _ids = [];
	{
		if ((_x select [0, 1]) != "@") then { continue };

		private _taskId = ((_x select [1]) splitString ".") param [0, ""];
		if (_taskId != "" && {[_taskId] call BIS_fnc_taskExists}) then
		{
			_ids pushBackUnique _taskId;
		};
	} forEach allVariables missionNamespace;

	_ids
};

/*
	-- DESTINATION --
	The task's position as [x, y, z], or [] when it has none
*/
if (toUpper _type == "DESTINATION") exitWith
{
	_params params [["_taskId", "", [""]]];

	private _destination = [_taskId] call BIS_fnc_taskDestination;
	if (_destination isEqualType [] && {count _destination == 2} && {(_destination # 0) isEqualType objNull}) then
	{
		_destination = _destination # 0;		// [object, precise]
	};

	if (_destination isEqualType objNull) exitWith
	{
		[getPosASL _destination, []] select (isNull _destination)
	};

	if (_destination isEqualType [] && {count _destination >= 2} && {(_destination # 0) isEqualType 0}) exitWith
	{
		_destination
	};

	[]
};

/*
	-- TITLE --
	The task's title as players see it
*/
if (toUpper _type == "TITLE") exitWith
{
	_params params [["_taskId", "", [""]]];

	private _title = ([_taskId] call BIS_fnc_taskDescription) param [1, ""];
	if (_title isEqualType []) then
	{
		_title = _title param [0, ""];
	};

	[str _title, _title] select (_title isEqualType "")
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
