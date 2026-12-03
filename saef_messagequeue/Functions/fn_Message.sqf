/**
	@namespace RS_MQ
	@class Message
	@method RS_MQ_fnc_Message
	@file fn_Message.sqf
	@summary Message methods: Dequeue, Enqueue, Executer, Handler

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Dequeue", [...]] call RS_MQ_fnc_Message;```
**/

/*
	fn_Message.sqf

	Description:
		Message methods. Each method keeps the code of the function it replaced (RS_MQ_fnc_MessageDequeue, RS_MQ_fnc_MessageEnqueue, RS_MQ_fnc_MessageExecuter, RS_MQ_fnc_MessageHandler); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Dequeue, Enqueue, Executer, Handler
			_params		// (Optional) The method's parameters
		] call RS_MQ_fnc_Message;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_MQ Message";

/*
	-- DEQUEUE --
	Removes a message from the given queue
	Was RS_MQ_fnc_MessageDequeue.
*/
if (toUpper _type == "DEQUEUE") exitWith
{
	_params call
	{
		params
		[
			"_messageId"
			,"_params"
			,"_script"
			,"_queueName"
			,"_validation"
		];

		private
		[
			"_messages"
			,"_logName"
		];

		_messages = missionNamespace getVariable [_queueName, []];
		_logName = "RS Message Dequeue";

		// Remove the given message from the queue
		_messages = _messages - [_this];

		missionNamespace setVariable [_queueName, _messages, true];

		[_logName, 4, (format ["Message [%2: %3] removed from queue [%1]", _queueName, _messageId, _script])] call RS_fnc_LoggingHelper;

		/*
			END
		*/
	};
};

/*
	-- ENQUEUE --
	Adds a message to the given queue
	Was RS_MQ_fnc_MessageEnqueue.
*/
if (toUpper _type == "ENQUEUE") exitWith
{
	_params call
	{
		params
		[
			"_queueName"
			,"_params"
			,"_script"
			,["_validation", {true}]
			,["_target", objNull]
			,["_evaluationParameterIndex", 0]
			,["_updateFunction", {}]
			,["_validationRequeueDelay", 60]
		];

		// Need to update via our update function to correctly distribute
		if (!isNull _target) then
		{
			[_target, (_params select _evaluationParameterIndex)] call _updateFunction;
		};

		private
		[
			"_messages"
			,"_messageCount"
			,"_logName"
		];

		_messages = missionNamespace getVariable [_queueName, []];
		_messageCount = missionNamespace getVariable [(format ["%1_MessageCount", _queueName]), 0];
		_logName = "RS Message Enqueue";

		// Add a new message to the queue
		_messageCount = _messageCount + 1;
		_messages pushback
		[
			_messageCount				// Unique message id
			,_params					// Params for the script
			,_script					// The script to execute
			,_queueName					// The name of the queue that this message is being added to
			,_validation				// Optional: The custom validation code block that can be used to ignore processing until a condition is met
			,_validationRequeueDelay	// Optional: The requeue delay for validation failure (in case we'd prefer not to check it again only in 60 seconds)
		];

		missionNamespace setVariable [_queueName, _messages, true];
		missionNamespace setVariable [(format ["%1_MessageCount", _queueName]), _messageCount, true];

		[_logName, 4, (format ["Message [%2: %3] added to queue [%1]", _queueName, _messageCount, _script])] call RS_fnc_LoggingHelper;

		/*
			END
		*/
	};
};

/*
	-- EXECUTER --
	Executes all given messages
	Was RS_MQ_fnc_MessageExecuter.
*/
if (toUpper _type == "EXECUTER") exitWith
{
	_params call
	{
		params
		[
			"_messageId"
			,"_params"
			,"_script"
			,"_queueName"
			,"_validation"
			,["_validationRequeueDelay", 60]
		];

		private
		[
			"_logName"
			,"_condition"
			,"_handle"
			,"_code"
		];

		// We are starting the processing
		_logName = "RS Message Executer";
		[_logName, 4, (format ["Message Handler processing queue [%1] for message [%2: %3] starting...", _queueName, _messageId, _script])] call RS_fnc_LoggingHelper;

		// Evaluate our custom validation condition
		_condition = _params call _validation;

		// Remove the message from the queue (this is so that we don't process the same message twice)
		["Dequeue", _this] call RS_MQ_fnc_Message;

		// If we pass validation, execute the script
		if (_condition) then
		{
			// Run the message
			if ([".SQF", toUpper(_script)] call BIS_fnc_InString) then
			{
				_handle = ["Spawn", [_script, _params]] call RS_fnc_MissionScript;

				// Wait for message completion
				waitUntil {
					sleep 0.1;
					((scriptDone _handle) || (isNull _handle))
				};
			}
			else
			{
				if (!isNil _script) then
				{
					_code = (call compile _script);
					_handle = _params spawn _code;

					// Wait for message completion
					waitUntil {
						sleep 0.1;
						((scriptDone _handle) || (isNull _handle))
					};
				}
				else
				{
					[_logName, 1, (format ["Function not Found! Queue [%1] message [%2: %3] will not be processed...", _queueName, _messageId, _script])] call RS_fnc_LoggingHelper;
				};
			};

			[_logName, 4, (format ["Message Handler processing queue [%1] for message [%2: %3] complete...", _queueName, _messageId, _script])] call RS_fnc_LoggingHelper;
		}
		else
		{
			// If validation fails, requeue the message after 60 seconds
			[_logName, 2, (format ["Message Handler processing queue [%1] for message [%2: %3] failed validation, will be added back into the queue in 60 seconds...", _queueName, _messageId, _script])] call RS_fnc_LoggingHelper;
	
			[_queueName, _params, _script, _validation] spawn {
				params
				[
					"_queueName"
					,"_params"
					,"_script"
					,"_validation"
				];

				sleep 60;
		
				["Enqueue", [_queueName, _params, _script, _validation]] call RS_MQ_fnc_Message;
			};
		};

		/*
			END
		*/
	};
};

/*
	-- HANDLER --
	Handles message execution
	Was RS_MQ_fnc_MessageHandler.
*/
if (toUpper _type == "HANDLER") exitWith
{
	_params call
	{
		params
		[
			"_queueName",
			["_timeout", 5]
		];

		private
		[
			"_logName"
			,"_queueProcessVariable"
			,"_pollTime"
			,"_messages"
		];

		_logName = "RS Message Handler";
		_queueProcessVariable = format ["%1_MessageHandler_Run", _queueName];

		if (missionNamespace getVariable [_queueProcessVariable, false]) exitWith
		{
			[_logName, 1, (format ["Message Handler already running for queue [%1], to stop processing toggle variable [%2] to false.", _queueName, _queueProcessVariable])] call RS_fnc_LoggingHelper;
		};

		missionNamespace setVariable [_queueProcessVariable, true, true];
		[_logName, 0, (format ["Starting Message Handler for queue [%1], to stop processing toggle variable [%2] to false.", _queueName, _queueProcessVariable])] call RS_fnc_LoggingHelper;

		_pollTime = 1;
		while {missionNamespace getVariable [_queueProcessVariable, false]} do
		{
			// Fetch our Messages from the queue
			_messages = missionNamespace getVariable [_queueName, []];

			if (!(_messages isEqualTo [])) then
			{
				// Process our messages
				{
					_x params 
					[
						"_messageId"
						,"_params"
						,"_script"
						,"_queueName"
						,"_validation"
					];

					private
					[
						"_handle"
					];

					_handle = ["Executer", _x] spawn RS_MQ_fnc_Message;

					// Check for message completion
					if (_timeout > 0) then
					{
						private
						[
							"_control"
						];

						_control = 0;
						waitUntil {
							sleep 0.1;
							_control = _control + 1;
							((scriptDone _handle) || (isNull _handle) || (_control == (_timeout * 10)));
						};

						// If message takes longer than the specified timeout log a warning
						if (_control == (_timeout * 10)) then
						{
							[_logName, 2, (format ["Message Handler processing queue [%1] for message [%2] took longer than [%3] seconds, check later logs for message completion.", _queueName, _messageId, _timeout])] call RS_fnc_LoggingHelper;
						};
					}
					else
					{
						sleep 0.1;
					};
				} forEach _messages;
			}
			else
			{
				if (_pollTime >= 30) then
				{
					_pollTime = 0;
					[_logName, 3, (format ["Message Handler for queue [%1] polling for messages...", _queueName])] call RS_fnc_LoggingHelper;
				};
			};

			_pollTime = _pollTime + 1;
			sleep 1;
		};

		[_logName, 3, (format ["Ending Message Handler for queue [%1]", _queueName])] call RS_fnc_LoggingHelper;

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
