/**
	@namespace SAEF_AS
	@class AiCount
	@method SAEF_AS_fnc_AiCount
	@file fn_AiCount.sqf
	@summary AiCount methods: Evaluate, Update, UpdateRemote

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Evaluate", [...]] call SAEF_AS_fnc_AiCount;```
**/

/*
	fn_AiCount.sqf

	Description:
		AiCount methods. Each method keeps the code of the function it replaces; those functions
		(SAEF_AS_fnc_EvaluateAiCount, SAEF_AS_fnc_UpdateAiCount, SAEF_AS_fnc_UpdateAiCount_Remote) still exist as deprecated aliases.

	How to Call:
		[
			_type,		// The method: Evaluate, Update, UpdateRemote
			_params		// (Optional) The method's parameters
		] call SAEF_AS_fnc_AiCount;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_AS AiCount";

/*
	-- EVALUATE --
	Returns the number of local AI on a given target object
	Was SAEF_AS_fnc_EvaluateAiCount.
*/
if (toUpper _type == "EVALUATE") exitWith
{
	_params call
	{
		if (!isServer) exitWith
		{
			["SAEF_AS_fnc_EvaluateAiCount", 1, "This must be called from the server!"] call RS_fnc_LoggingHelper;
		};

		params
		[
			"_target"
		];

		private
		[
			"_count"
		];

		// Count the AI
		_count = _target getVariable ["SAEF_AI_StagedAICount", 0];
		{
			if ((owner _x) == (owner _target)) then
			{
				_count = _count + 1;
			};
		} forEach allUnits;

		// Return the AI count
		_count
	};
};

/*
	-- UPDATE --
	Updates the staged AI count so that we don't accidentally offload all AI to one headless
	Was SAEF_AS_fnc_UpdateAiCount.
*/
if (toUpper _type == "UPDATE") exitWith
{
	_params call
	{
		params
		[
			"_target",
			"_updateCount",
			["_addition", true]
		];

		private
		[
			"_count"
		];

		// Update the AI count
		_count = _target getVariable ["SAEF_AI_StagedAICount", 0];

		if (_addition) then
		{
			_count = _count + _updateCount;
		}
		else
		{
			_count = _count - _updateCount;
		};

		if (_count < 0) then
		{
			_count = 0;
		};

		_target setVariable ["SAEF_AI_StagedAICount", _count, true];

		// Return the AI count
		_count
	};
};

/*
	-- UPDATEREMOTE --
	Returns the object for our current owner id (specifically for headless clients)
	Was SAEF_AS_fnc_UpdateAiCount_Remote.
*/
if (toUpper _type == "UPDATEREMOTE") exitWith
{
	_params call
	{
		if (!isServer) exitWith
		{
			["SAEF_AS_fnc_UpdateAiCount_Remote", 1, "This must be executed on the server!"] call RS_fnc_LoggingHelper;
		};

		params
		[
			"_clientId",
			"_count"
		];

		private
		[
			"_target"
		];

		{
			if ((owner _x) == _clientId) then
			{
				_target = _x;
			};
		} forEach (entities "HeadlessClient_F");

		// We need to update the staged ai count
		[_target, _count, false] call SAEF_AS_fnc_UpdateAiCount;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
