/**
	@namespace SAEF_EW
	@class Tasks
	@method SAEF_EW_fnc_Tasks
	@file fn_Tasks.sqf
	@summary Optional tasks to destroy enemy EW assets: Track, Tick, HasTask, Destination

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Track", [[radar_1], "Enemy radar", "Destroy the radar.", east]] call SAEF_EW_fnc_Tasks;``` (server)
**/

/*
	fn_Tasks.sqf

	Description:
		Enemy jammers, radars, counter-missile batteries, guns and drone teams are tracked here. When a player hostile
		to one comes within SAEF_EW_TaskDistance, the players' side gets an optional task to destroy it, unless the
		mission already has a task there (any open task whose destination is within 100 m) or the object has the
		variable SAEF_EW_NoTask set. The task succeeds when every tracked object is dead. A distance of 0 turns these
		tasks off.

	How to Call:
		["Track", [_objects, _title, _description, _ownerSide]] call SAEF_EW_fnc_Tasks;	// server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Tasks";

/*
	-- TRACK --
	Server: remembers objects that should get an optional task, and starts the five-second check.
*/
if (toUpper _type == "TRACK") exitWith
{
	_params params [["_objects", [], [[]]], ["_title", "", [""]], ["_description", "", [""]], ["_side", sideUnknown, [west]]];

	if (!isServer) exitWith { ["Track", _params] remoteExecCall ["SAEF_EW_fnc_Tasks", 2]; };

	_objects = _objects select { !isNull _x };
	if (_objects isEqualTo []) exitWith {};

	private _candidates = missionNamespace getVariable ["SAEF_EW_TaskCandidates", []];
	_candidates pushBack [_objects, _title, _description, _side, false];
	missionNamespace setVariable ["SAEF_EW_TaskCandidates", _candidates];

	if !(missionNamespace getVariable ["SAEF_EW_TasksRunning", false]) then
	{
		missionNamespace setVariable ["SAEF_EW_TasksRunning", true];
		[{ ["Tick"] call SAEF_EW_fnc_Tasks; }, 5] call CBA_fnc_addPerFrameHandler;
	};
};

/*
	-- TICK --
	Server: creates the task for each tracked asset a hostile player has come close to.
*/
if (toUpper _type == "TICK") exitWith
{
	if (SAEF_EW_TaskDistance <= 0) exitWith {};

	{
		_x params ["_objects", "_title", "_description", "_side", "_done"];

		private _alive = _objects select { alive _x && {!(_x getVariable ["SAEF_EW_NoTask", false])} };

		if (!_done && {_alive isNotEqualTo []}) then
		{
			private _object = _alive select 0;
			private _player = ["NearestEnemyPlayer", [getPosASL _object, _side, SAEF_EW_TaskDistance]] call SAEF_EW_fnc_Core;

			if (!isNull _player) then
			{
				_x set [4, true];

				if !(["HasTask", [_player, _object]] call SAEF_EW_fnc_Tasks) then
				{
					[
						"Create",
						[
							side group _player,
							[_description, format ["Optional: %1", _title], ""],
							_object,
							"destroy",
							[[_objects], {
								params ["", "_objects"];
								[(_objects findIf { alive _x }) < 0, false, false]
							}]
						]
					] call SAEF_TSK_fnc_Handle;

					[
						_scriptTag,
						3,
						format ["Optional task [%1] created at %2", _title, mapGridPosition _object]
					] call RS_fnc_LoggingHelper;
				};
			};
		};
	} forEach (missionNamespace getVariable ["SAEF_EW_TaskCandidates", []]);
};

/*
	-- HASTASK --
	True if the player already has an open task whose destination is within 100 m of the object.
*/
if (toUpper _type == "HASTASK") exitWith
{
	_params params ["_player", "_object"];

	(([_player] call BIS_fnc_tasksUnit) findIf {
		!([_x] call BIS_fnc_taskCompleted)
		&& {
			private _destination = ["Destination", [_x]] call SAEF_EW_fnc_Tasks;
			(_destination isNotEqualTo []) && {(_destination distance2D _object) < 100}
		}
	}) > -1
};

/*
	-- DESTINATION --
	A task's destination as a position, or [] when it has none. Tasks can point at an object, [object, precise] or a
	position.
*/
if (toUpper _type == "DESTINATION") exitWith
{
	_params params ["_taskId"];

	private _destination = [_taskId] call BIS_fnc_taskDestination;

	if (_destination isEqualType objNull) exitWith { [[], getPosASL _destination] select (!isNull _destination) };
	if !(_destination isEqualType []) exitWith { [] };
	if ((count _destination) > 0 && {(_destination select 0) isEqualType objNull}) exitWith
	{
		_destination params ["_target"];
		[[], getPosASL _target] select (!isNull _target)
	};
	if ((count _destination) >= 2 && {(_destination select 0) isEqualType 0}) exitWith { _destination };

	[]
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
