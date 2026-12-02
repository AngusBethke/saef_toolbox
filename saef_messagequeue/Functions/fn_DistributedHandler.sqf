/**
	@namespace RS_MQ
	@class MessageQueue
	@method RS_MQ_fnc_DistributedHandler
	@file fn_DistributedHandler.sqf
	@summary Routes a distributed queue's messages to the least-loaded headless client (or the server)

	@param string _queueName
	@param array _evaluationInformation [parameter function, evaluation function, update function]; each a function name or code

**/

/*
	fn_DistributedHandler.sqf

	Description:
		Owns a distributed queue on the server and routes each of its messages to the queue of the headless
		client with the lowest evaluation (by default its AI count), or to <queue>_Server when no headless
		client is connected. The headless clients are re-read every cycle, so one that joins later gets work and
		one that leaves stops getting it. Each headless client's queue (<queue>_<name>) is created the first time
		that client is seen.

	Author:
		Angus Bethke a.k.a. Rabid Squirrel

	How to Call:
		[
			_queueName,
			_evaluationInformation (optional)	// [parameter, evaluation, update]: function names or code
		] spawn RS_MQ_fnc_DistributedHandler;
*/

params
[
	"_queueName",
	["_evaluationInformation", ["SAEF_AS_fnc_EvaluationParameter", {["Evaluate", _this] call SAEF_AS_fnc_AiCount}, {["Update", _this] call SAEF_AS_fnc_AiCount}]]
];

private _logName = "RS Distributed Handler";
private _queueProcessVariable = format ["%1_MessageHandler_Run", _queueName];

if (!isServer) exitWith
{
	[_logName, 1, ["Only the server may run a distributed queue! Cannot run queue [%1]", _queueName]] call RS_fnc_LoggingHelper;
};

// Each entry is a function name or code
_evaluationInformation params
[
	["_evaluationParameterFunction", ""],
	["_evaluationFunction", ""],
	["_updateFunction", ""]
];

private _missing = [_evaluationParameterFunction, _evaluationFunction, _updateFunction] select { (_x isEqualType "") && {isNil _x} };
if (_missing isNotEqualTo []) exitWith
{
	[_logName, 1, ["Function(s) %1 not found while trying to initialise queue [%2], queue will not be initialised!", _missing, _queueName]] call RS_fnc_LoggingHelper;
};

private _toCode = { if (_this isEqualType "") then { missionNamespace getVariable _this } else { _this } };
private _evaluationParameterCode = _evaluationParameterFunction call _toCode;
private _evaluationCode = _evaluationFunction call _toCode;
private _updateCode = _updateFunction call _toCode;

private _messages = ["Own", [_queueName, _logName]] call RS_MQ_fnc_Message;
if (isNil "_messages") exitWith {};

private _serverQueue = format ["%1_Server", _queueName];
private _createdQueues = [];
private _pollTime = 1;

while {missionNamespace getVariable [_queueProcessVariable, false]} do
{
	if (_messages isNotEqualTo []) then
	{
		// The connected headless clients, read once per cycle
		private _targets = (entities "HeadlessClient_F") select { isPlayer _x };

		{
			private _targetQueue = format ["%1_%2", _queueName, (vehicleVarName _x)];
			if !(_targetQueue in _createdQueues) then
			{
				[_targetQueue, (vehicleVarName _x), false] call RS_MQ_fnc_CreateQueue;
				_createdQueues pushBack _targetQueue;
			};
		} forEach _targets;

		missionNamespace setVariable [format ["%1_Targets", _queueName], (_targets apply { vehicleVarName _x })];

		while {_messages isNotEqualTo []} do
		{
			(_messages deleteAt 0) params ["_messageId", "_params", "_script", "", "_validation", ["_validationRequeueDelay", 60]];

			// The target with the lowest evaluation (compares numbers only, never the objects)
			private _bestTarget = objNull;
			private _bestWeight = 1000000000;
			{
				private _weight = [_x] call _evaluationCode;
				if (_weight < _bestWeight) then
				{
					_bestWeight = _weight;
					_bestTarget = _x;
				};
			} forEach _targets;

			if (isNull _bestTarget) then
			{
				if (_targets isNotEqualTo []) then
				{
					[_logName, 2, ["No headless client for queue [%1] could be evaluated. Falling back to server for message execution.", _queueName]] call RS_fnc_LoggingHelper;
				};

				["Store", [_serverQueue, _params, _script, _validation, _validationRequeueDelay]] call RS_MQ_fnc_Message;
			}
			else
			{
				private _evaluationParameterIndex = [_script] call _evaluationParameterCode;
				private _targetQueue = format ["%1_%2", _queueName, (vehicleVarName _bestTarget)];

				[_logName, 4, ["Message [%1: %2] on queue [%3] routed to [%4]", _messageId, _script, _queueName, _targetQueue]] call RS_fnc_LoggingHelper;

				["Enqueue", [_targetQueue, _params, _script, _validation, _bestTarget, _evaluationParameterIndex, _updateCode, _validationRequeueDelay]] call RS_MQ_fnc_Message;
			};
		};
	}
	else
	{
		if (_pollTime >= 30) then
		{
			_pollTime = 0;
			[_logName, 4, ["Message Handler for queue [%1] polling for messages...", _queueName]] call RS_fnc_LoggingHelper;
		};
	};

	_pollTime = _pollTime + 1;
	sleep 1;
};

missionNamespace setVariable [format ["RS_MQ_Running_%1", _queueName], false];
[_logName, 3, ["Ending Message Handler for queue [%1]", _queueName]] call RS_fnc_LoggingHelper;
