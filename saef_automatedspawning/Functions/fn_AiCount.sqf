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
		AiCount methods. Each method keeps the code of the function it replaced (SAEF_AS_fnc_EvaluateAiCount, SAEF_AS_fnc_UpdateAiCount, SAEF_AS_fnc_UpdateAiCount_Remote); see MIGRATION.md.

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
			["SAEF_AS_fnc_AiCount (Evaluate)", 1, "This must be called from the server!"] call RS_fnc_LoggingHelper;
		};

		params
		[
			"_target"
		];

		private
		[
			"_count"
		];

		// The AI per machine, counted in one pass over allUnits at most once a second (the distributed handler
		// evaluates every headless client for every message)
		private _cache = missionNamespace getVariable ["SAEF_AS_AiCountCache", [-1, createHashMap]];
		_cache params ["_countedAt", "_counts"];
		if ((diag_tickTime - _countedAt) > 1) then
		{
			_counts = createHashMap;
			{
				private _owner = owner _x;
				_counts set [_owner, (_counts getOrDefault [_owner, 0]) + 1];
			} forEach allUnits;
			missionNamespace setVariable ["SAEF_AS_AiCountCache", [diag_tickTime, _counts]];
		};

		// Staged (queued but not yet spawned) plus spawned AI
		_count = (_target getVariable ["SAEF_AI_StagedAICount", 0]) + (_counts getOrDefault [owner _target, 0]);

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

		// Only the server (the distributed handler) reads it
		_target setVariable ["SAEF_AI_StagedAICount", _count];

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
			["SAEF_AS_fnc_AiCount (UpdateRemote)", 1, "This must be executed on the server!"] call RS_fnc_LoggingHelper;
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
		["Update", [_target, _count, false]] call SAEF_AS_fnc_AiCount;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
