/**
	@namespace RS_MQ
	@class Message
	@method RS_MQ_fnc_Message
	@file fn_Message.sqf
	@summary Message queue methods: Enqueue, Handler, Executer, Dequeue (and the internal Store, Flush, Own, Queue)

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Enqueue", [_queueName, _params, "SAEF_AS_fnc_Spawner"]] call RS_MQ_fnc_Message;```
**/

/*
	fn_Message.sqf

	Description:
		Message queue methods. A queue is owned by the machine that runs its Handler: the messages are a local
		array on that machine, and nothing about a queue's contents is broadcast. The only shared fact is who
		owns a queue (RS_MQ_Owner_<queue>, the owner's clientOwner, broadcast once when its Handler starts).

		Enqueue works from any machine: on the owner it adds the message locally, elsewhere it sends it to the
		owner with remoteExecCall. A message enqueued before its queue has an owner waits on the enqueuing
		machine and is sent on (Flush) once the owner is known.

		The Handler takes messages first in, first out and removes each before it runs, so a message runs once.

		A message is [id, params, script, queue, validation, validationRequeueDelay]. The script is a function
		name, code, or a mission script path ending in .sqf.

	How to Call:
		["Enqueue", [_queueName, _params, _script, _validation, _target, _evaluationParameterIndex, _updateFunction, _validationRequeueDelay]] call RS_MQ_fnc_Message;
		["Handler", [_queueName, _timeout]] spawn RS_MQ_fnc_Message;		// on the machine that should own the queue
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_MQ Message";

/*
	-- QUEUE --
	Internal: returns this machine's local message array for a queue (creating it). _store selects the store:
	"Queues" (queues this machine owns) or "Pending" (messages waiting for their queue to get an owner).
*/
if (toUpper _type == "QUEUE") exitWith
{
	_params params [["_queueName", "", [""]], ["_store", "Queues", [""]]];

	private _variable = format ["RS_MQ_%1", _store];
	private _queues = missionNamespace getVariable _variable;
	if (isNil "_queues") then
	{
		_queues = createHashMap;
		missionNamespace setVariable [_variable, _queues];
	};

	private _messages = _queues get _queueName;
	if (isNil "_messages") then
	{
		_messages = [];
		_queues set [_queueName, _messages];
	};

	_messages
};

/*
	-- ENQUEUE --
	Adds a message to the given queue, on whichever machine owns it.
	_target, _evaluationParameterIndex and _updateFunction are set by the distributed handler: the update
	function runs here (on the enqueuing machine) once, so a target's staged count is only counted once.
*/
if (toUpper _type == "ENQUEUE") exitWith
{
	_params params
	[
		["_queueName", "", [""]]
		,"_params"
		,"_script"
		,["_validation", {true}, [{}]]
		,["_target", objNull]
		,["_evaluationParameterIndex", 0]
		,["_updateFunction", {}, [{}]]
		,["_validationRequeueDelay", 60, [0]]
	];

	// Need to update via our update function to correctly distribute
	if ((_target isEqualType objNull) && {!isNull _target}) then
	{
		[_target, (_params select _evaluationParameterIndex)] call _updateFunction;
	};

	["Store", [_queueName, _params, _script, _validation, _validationRequeueDelay]] call RS_MQ_fnc_Message;
};

/*
	-- STORE --
	Internal: puts a message on its queue: locally on the owner, sent to the owner from anywhere else, or held
	locally (and flushed later) while the queue has no owner yet.
*/
if (toUpper _type == "STORE") exitWith
{
	// (the message's own parameters are _messageParams: _params is the whole Store call, forwarded as is)
	_params params ["_queueName", "_messageParams", "_script", "_validation", "_validationRequeueDelay"];

	private _owner = missionNamespace getVariable [format ["RS_MQ_Owner_%1", _queueName], -1];

	// Owned by another machine: send it there
	if ((_owner >= 0) && {_owner != clientOwner}) exitWith
	{
		["Store", _params] remoteExecCall ["RS_MQ_fnc_Message", _owner, false];
	};

	// No owner yet: hold it here until the queue's Handler starts somewhere
	if (_owner < 0) exitWith
	{
		(["Queue", [_queueName, "Pending"]] call RS_MQ_fnc_Message) pushBack [_messageParams, _script, _validation, _validationRequeueDelay];

		if !(missionNamespace getVariable [format ["RS_MQ_Flushing_%1", _queueName], false]) then
		{
			missionNamespace setVariable [format ["RS_MQ_Flushing_%1", _queueName], true];
			["Flush", [_queueName]] spawn RS_MQ_fnc_Message;
		};
	};

	// Ours: add it to the local queue with the next id
	private _countVariable = format ["RS_MQ_MessageCount_%1", _queueName];
	private _messageId = (missionNamespace getVariable [_countVariable, 0]) + 1;
	missionNamespace setVariable [_countVariable, _messageId];

	(["Queue", [_queueName]] call RS_MQ_fnc_Message) pushBack [_messageId, _messageParams, _script, _queueName, _validation, _validationRequeueDelay];

	["RS Message Enqueue", 4, ["Message [%2: %3] added to queue [%1]", _queueName, _messageId, _script]] call RS_fnc_LoggingHelper;
};

/*
	-- FLUSH --
	Internal (spawned): waits until a queue has an owner, then sends the messages held here to it. On the owner
	itself the Handler takes them over when it starts.
*/
if (toUpper _type == "FLUSH") exitWith
{
	_params params ["_queueName"];

	private _ownerVariable = format ["RS_MQ_Owner_%1", _queueName];
	waitUntil {
		sleep 1;
		(missionNamespace getVariable [_ownerVariable, -1]) >= 0
	};

	missionNamespace setVariable [format ["RS_MQ_Flushing_%1", _queueName], false];

	private _owner = missionNamespace getVariable [_ownerVariable, -1];
	if (_owner == clientOwner) exitWith {};

	private _pending = ["Queue", [_queueName, "Pending"]] call RS_MQ_fnc_Message;
	while {_pending isNotEqualTo []} do
	{
		(_pending deleteAt 0) params ["_messageParams", "_script", "_validation", "_validationRequeueDelay"];
		["Store", [_queueName, _messageParams, _script, _validation, _validationRequeueDelay]] remoteExecCall ["RS_MQ_fnc_Message", _owner, false];
	};
};

/*
	-- DEQUEUE --
	Removes a message (by its id) from this machine's copy of the given queue. The Handler already removes each
	message before running it; this is for removing a message that should not run.
*/
if (toUpper _type == "DEQUEUE") exitWith
{
	_params params ["_messageId", "", "", ["_queueName", "", [""]]];

	private _messages = ["Queue", [_queueName]] call RS_MQ_fnc_Message;
	private _index = _messages findIf {(_x select 0) isEqualTo _messageId};
	if (_index >= 0) then
	{
		_messages deleteAt _index;
	};
};

/*
	-- EXECUTER --
	Runs one message: checks its validation, then runs its script and waits for it. A message that fails
	validation goes back on its queue after its validationRequeueDelay.
*/
if (toUpper _type == "EXECUTER") exitWith
{
	_params params
	[
		"_messageId"
		,"_params"
		,"_script"
		,"_queueName"
		,["_validation", {true}]
		,["_validationRequeueDelay", 60]
	];

	private _logName = "RS Message Executer";
	[_logName, 4, ["Message Handler processing queue [%1] for message [%2: %3] starting...", _queueName, _messageId, _script]] call RS_fnc_LoggingHelper;

	if !(_params call _validation) exitWith
	{
		[_logName, 2, ["Message Handler processing queue [%1] for message [%2: %3] failed validation, will be added back into the queue in %4 seconds...", _queueName, _messageId, _script, _validationRequeueDelay]] call RS_fnc_LoggingHelper;

		[_queueName, _params, _script, _validation, _validationRequeueDelay] spawn
		{
			params ["_queueName", "_params", "_script", "_validation", "_validationRequeueDelay"];

			sleep _validationRequeueDelay;

			["Store", [_queueName, _params, _script, _validation, _validationRequeueDelay]] call RS_MQ_fnc_Message;
		};
	};

	// Resolve the script: a mission script path, code, or a function name (no runtime compile)
	private _handle = scriptNull;
	if ((_script isEqualType "") && {((toLower _script) find ".sqf") >= 0}) then
	{
		_handle = ["Spawn", [_script, _params]] call RS_fnc_MissionScript;
	}
	else
	{
		private _code = if (_script isEqualType {}) then { _script } else { missionNamespace getVariable _script };

		if (isNil "_code") then
		{
			[_logName, 1, ["Function not Found! Queue [%1] message [%2: %3] will not be processed...", _queueName, _messageId, _script]] call RS_fnc_LoggingHelper;
		}
		else
		{
			_handle = _params spawn _code;
		};
	};

	waitUntil {
		sleep 0.1;
		((scriptDone _handle) || (isNull _handle))
	};

	[_logName, 4, ["Message Handler processing queue [%1] for message [%2: %3] complete...", _queueName, _messageId, _script]] call RS_fnc_LoggingHelper;
};

/*
	-- OWN --
	Internal: makes this machine the owner of a queue for a handler that is starting (the message Handler or
	the distributed handler). Returns the queue's local message array, with any messages held here for it
	taken over, or nil if a handler for the queue already runs on this machine.
*/
if (toUpper _type == "OWN") exitWith
{
	_params params [["_queueName", "", [""]], ["_logName", "RS Message Handler", [""]]];

	private _queueProcessVariable = format ["%1_MessageHandler_Run", _queueName];
	private _runningHere = format ["RS_MQ_Running_%1", _queueName];

	if (missionNamespace getVariable [_runningHere, false]) exitWith
	{
		[_logName, 1, ["Message Handler already running for queue [%1], to stop processing toggle variable [%2] to false.", _queueName, _queueProcessVariable]] call RS_fnc_LoggingHelper;
		nil
	};

	missionNamespace setVariable [_runningHere, true];
	missionNamespace setVariable [_queueProcessVariable, true, true];

	// Become the owner, then take over messages held here while the queue had none
	private _messages = ["Queue", [_queueName]] call RS_MQ_fnc_Message;
	missionNamespace setVariable [format ["RS_MQ_Owner_%1", _queueName], clientOwner, true];

	private _pending = ["Queue", [_queueName, "Pending"]] call RS_MQ_fnc_Message;
	while {_pending isNotEqualTo []} do
	{
		(_pending deleteAt 0) params ["_messageParams", "_script", "_validation", "_validationRequeueDelay"];
		["Store", [_queueName, _messageParams, _script, _validation, _validationRequeueDelay]] call RS_MQ_fnc_Message;
	};

	[_logName, 0, ["Starting Message Handler for queue [%1], to stop processing toggle variable [%2] to false.", _queueName, _queueProcessVariable]] call RS_fnc_LoggingHelper;

	_messages
};

/*
	-- HANDLER --
	Runs a queue on this machine, which becomes its owner. Takes over any messages held here for it, then runs
	messages first in, first out, waiting up to _timeout seconds for each before starting the next.
*/
if (toUpper _type == "HANDLER") exitWith
{
	_params params
	[
		["_queueName", "", [""]],
		["_timeout", 5, [0]]
	];

	private _logName = "RS Message Handler";
	private _queueProcessVariable = format ["%1_MessageHandler_Run", _queueName];

	private _messages = ["Own", [_queueName, _logName]] call RS_MQ_fnc_Message;
	if (isNil "_messages") exitWith {};

	private _pollTime = 1;
	while {missionNamespace getVariable [_queueProcessVariable, false]} do
	{
		if (_messages isNotEqualTo []) then
		{
			// Remove the message before it runs, so it can't run twice
			private _message = _messages deleteAt 0;
			private _handle = ["Executer", _message] spawn RS_MQ_fnc_Message;

			if (_timeout > 0) then
			{
				private _deadline = diag_tickTime + _timeout;
				waitUntil {
					sleep 0.1;
					((scriptDone _handle) || (diag_tickTime >= _deadline))
				};

				if !(scriptDone _handle) then
				{
					[_logName, 2, ["Message Handler processing queue [%1] for message [%2] took longer than [%3] seconds, check later logs for message completion.", _queueName, (_message select 0), _timeout]] call RS_fnc_LoggingHelper;
				};
			}
			else
			{
				sleep 0.1;
			};
		}
		else
		{
			if (_pollTime >= 30) then
			{
				_pollTime = 0;
				[_logName, 4, ["Message Handler for queue [%1] polling for messages...", _queueName]] call RS_fnc_LoggingHelper;
			};

			_pollTime = _pollTime + 1;
			sleep 1;
		};
	};

	missionNamespace setVariable [format ["RS_MQ_Running_%1", _queueName], false];
	[_logName, 3, ["Ending Message Handler for queue [%1]", _queueName]] call RS_fnc_LoggingHelper;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
