/**
	@namespace SAEF_AS
	@class AutomatedSpawning
	@method SAEF_AS_fnc_Recursive
	@file fn_Recursive.sqf
	@summary Respawns a group: once every unit in it is dead (or deleted), waits and re-queues its spawner.

	@param array _params					Parameters for function execution
	@param group _group						Group to watch (grpNull: the group is already gone, re-queue after _evalTime)
	@param string _script					Script/Function to be re-queued
	@param string _variable					Variable that must still be true for the group to be re-queued
	@param ?int _evalTime					How long to wait until re-queueing the message
	@param ?code _queueValidation			Condition passed to the Message Queue to evaluate message for processing
**/
/*
	fn_Recursive.sqf

	Description:
		Respawns a group. Each unit gets a Killed and a Deleted event handler on the machine that owns it (this
		one: the spawner calls this where it spawned the group), so nothing polls while the group lives. When the
		last unit is gone, this runs again with no group: it waits _evalTime, then re-queues the spawner if
		_variable is still true. If the group moves to another machine (a headless client drops, setGroupOwner),
		Killed would stop firing here, so this machine stands down and the new owner starts watching instead.

	How to Call:
		[
			"_params"						// Array: Parameters for function execution
			,"_group"						// Group: Group to watch
			,"_script"						// String: Script/Function to be re-queued
			,"_variable"					// String: Variable to evaluate after checks complete to determine whether or not to re-queue the message
			,"_evalTime"					// (Optional) Integer: How long to wait until re-queueing the message
			,"_queueValidation"				// (Optional) Code Block: Condition passed to the Message Queue to evaluate message for processing
		] spawn SAEF_AS_fnc_Recursive;
*/

params
[
	"_params"
	,"_group"
	,"_script"
	,"_variable"
	,["_evalTime", 120]
	,["_queueValidation", {true}]
];

private _living = if (isNull _group) then { [] } else { (units _group) select { alive _x } };

// The group is gone: wait, then re-queue the spawner if its variable is still set
if (_living isEqualTo []) exitWith
{
	[_script, 3, ["Group gone, re-queueing in [%1] seconds if [%2] is still set", _evalTime, _variable]] call RS_fnc_LoggingHelper;

	// How long we wait until validating whether or not the group needs to be re-spawned
	sleep _evalTime;

	// If our variable for running these spawns is still active, then we call the script again
	if (missionNamespace getVariable [_variable, false]) then
	{
		["Enqueue", ["SAEF_SpawnerQueue", _params, _script, _queueValidation]] call RS_MQ_fnc_Message;
	};
};

// One shared state per watch (arrays are passed by reference): [units left, what to run when none are, stood down]
private _state = [count _living, [_params, grpNull, _script, _variable, _evalTime, _queueValidation], false];

private _onGone = {
	params ["_unit"];

	private _state = _unit getVariable ["SAEF_AS_Recursive_State", []];
	if ((_state isEqualTo []) || {_state select 2}) exitWith {};

	// Count each unit once (a killed unit is often deleted later)
	_unit setVariable ["SAEF_AS_Recursive_State", []];

	_state set [0, (_state select 0) - 1];
	if ((_state select 0) == 0) then
	{
		(_state select 1) spawn SAEF_AS_fnc_Recursive;
	};
};

// The group moved to another machine: stand down here and let the new owner watch it (once, for the whole group)
private _onLocalityChange = {
	params ["_unit", "_isLocal"];

	if (_isLocal) exitWith {};

	private _state = _unit getVariable ["SAEF_AS_Recursive_State", []];
	if ((_state isEqualTo []) || {_state select 2}) exitWith {};

	_state set [2, true];

	private _requeueArgs = +(_state select 1);
	_requeueArgs set [1, group _unit];

	// The unit is now local to its new owner, so it addresses that machine
	_requeueArgs remoteExec ["SAEF_AS_fnc_Recursive", _unit];
};

{
	_x setVariable ["SAEF_AS_Recursive_State", _state];
	_x addEventHandler ["Killed", _onGone];
	_x addEventHandler ["Deleted", _onGone];
	_x addEventHandler ["Local", _onLocalityChange];
} forEach _living;

[_script, 3, ["Watching group [%1] (%2 units) for respawn", _group, count _living]] call RS_fnc_LoggingHelper;

/*
	END
*/
