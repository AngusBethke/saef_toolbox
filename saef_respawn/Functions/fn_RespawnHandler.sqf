/**
	@namespace RS
	@class RespawnHandler
	@method RS_fnc_RespawnHandler
	@file fn_RespawnHandler.sqf
	@summary RespawnHandler methods: TimedRespawn, WaveRespawn, WaveRespawnPenaltyHandler, GetPenaltyTime, WaveRespawnPlayerPenaltyTime

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["TimedRespawn", [...]] call RS_fnc_RespawnHandler;```
**/

/*
	fn_RespawnHandler.sqf

	Description:
		RespawnHandler methods. Each method keeps the code of the function it replaced (RS_fnc_Handler_TimedRespawn, RS_fnc_Handler_WaveRespawn, RS_fnc_Handler_WaveRespawn_PenaltyHandler, RS_fnc_Handler_WaveRespawn_Player_PenaltyTime); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: TimedRespawn, WaveRespawn, WaveRespawnPenaltyHandler, WaveRespawnPlayerPenaltyTime
			_params		// (Optional) The method's parameters
		] call RS_fnc_RespawnHandler;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS RespawnHandler";

/*
	-- TIMEDRESPAWN --
	Handles the timed respawn functionality (i.e. Enable the respawn every x seconds)
	Was RS_fnc_Handler_TimedRespawn.
*/
if (toUpper _type == "TIMEDRESPAWN") exitWith
{
	_params call
	{
		params
		[
			["_waitTime", 600],
			["_holdTime", 30]
		];

		missionNamespace setVariable ["SAEF_Respawn_RunTimedRespawn", true, true];
		missionNamespace setVariable ["SAEF_Respawn_TimedRespawn_WaitTime", _waitTime, true];

		// Make sure the user knows this has been initialised
		[
			"RS_fnc_RespawnHandler (TimedRespawn)", 
			0, 
			["Initiating Timed Respawn Handler | Time between respawns is: %1 seconds | Time spawns are allowed for is: %2 seconds | To disable use variable [SAEF_Respawn_RunTimedRespawn]", _waitTime, _holdTime]
		] call RS_fnc_LoggingHelper;

		// Immediately disable spawns
		missionNamespace setVariable ["RespawnEnabled", false, true];

		while {(missionNamespace getVariable ["SAEF_Respawn_RunTimedRespawn", false])} do
		{
			// Wait given seconds
			sleep _waitTime;

			// Allow tracking of respawn time left: one broadcast of when the countdown ends ([end time] on
			// CBA_missionTime); clients work out the seconds left themselves
			missionNamespace setVariable ["SAEF_Respawn_TimedRespawn_RespawnTimeLeft", [CBA_missionTime + _waitTime], true];

			// Enable spawns
			missionNamespace setVariable ["RespawnEnabled", true, true];

			// Hold spawn open for given seconds
			sleep _holdTime;

			// Disable spawns
			missionNamespace setVariable ["RespawnEnabled", false, true];
		};

		// De-allocate variables
		missionNamespace setVariable ["SAEF_Respawn_RunTimedRespawn", nil, true];
		missionNamespace setVariable ["SAEF_Respawn_TimedRespawn_WaitTime", nil, true];
	};
};

/*
	-- WAVERESPAWN --
	Handles the wave respawn functionality, enables respawn after x players are dead or an absolute timeout is reached as well as takes into account certain penalty parameters
	Was RS_fnc_Handler_WaveRespawn.
*/
if (toUpper _type == "WAVERESPAWN") exitWith
{
	_params call
	{
		params
		[
			["_minTime", 300],
			["_maxTime", 900],
			["_holdTime", 30],
			["_playerThresholdForRespawn", 5],
			["_penaltyTime", 0],
			["_classSpecificPenalties", []]
		];

		/* ----- Start of Validation Section ----- */
		if (_minTime > _maxTime) exitWith
		{
			[
				"RS_fnc_RespawnHandler (WaveRespawn)", 
				1, 
				["Given min time [%1] cannot be larger than given max time [%2]!", _minTime, _maxTime]
			] call RS_fnc_LoggingHelper;
		};
		/* ----- End of Validation Section ----- */

		missionNamespace setVariable ["SAEF_Respawn_RunWaveRespawn", true, true];
		missionNamespace setVariable ["SAEF_Respawn_RunWaveRespawn_PenaltyHandler", true, true];
		missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", 0, true];
		missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_MinTime", _minTime, true];

		// Start up the penalty handler
		["WaveRespawnPenaltyHandler", [_penaltyTime, _classSpecificPenalties]] spawn RS_fnc_RespawnHandler;

		// Make sure the user knows this has been initialised
		[
			"RS_fnc_RespawnHandler (WaveRespawn)", 
			0, 
			["Initiating Wave Respawn Handler | To disable use variable [SAEF_Respawn_RunWaveRespawn] | Given parameters: %1", (_this - [_classSpecificPenalties])]
		] call RS_fnc_LoggingHelper;

		// Immediately disable spawns
		missionNamespace setVariable ["RespawnEnabled", false, true];

		// Main Handler Loop
		private _respawnTime = _minTime;
		while {(missionNamespace getVariable ["SAEF_Respawn_RunWaveRespawn", false])} do
		{
			private _countWaitingPlayers = 0;

			{
				if (_x getVariable ["SAEF_Respawn_AwaitingRespawn", false]) then
				{
					_countWaitingPlayers = _countWaitingPlayers + 1;
				};
			} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

			// If we have players awaiting respawn
			if (_countWaitingPlayers > 0) then
			{
				// If we've hit the end of the respawn countdown or we've hit the player threshold
				if ((_respawnTime <= 0) || (_countWaitingPlayers >= _playerThresholdForRespawn)) then
				{
					// Reset our respawn time
					_respawnTime = _minTime;
					[missionNamespace, "SAEF_Respawn_WaveRespawn_RespawnTimeLeft", 0] call RS_fnc_SetVariableIfChanged;

					// Take the penalty and reset it in one unscheduled step (isNil runs its code unscheduled), so a death
					// the EntityKilled handler adds in between can't be wiped
					private _currentPenaltyTime = 0;
					isNil
					{
						_currentPenaltyTime = missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", 0];
						missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", 0, true];
					};

					// Shorten the penalty if necessary
					_currentPenaltyTime = _currentPenaltyTime min (_maxTime - _minTime);

					// Allow tracking of penalty time left: one broadcast of when it ends ([end time])
					missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyRespawnTimeLeft", [CBA_missionTime + _currentPenaltyTime], true];

					// Now we wait out the total penalty time
					sleep _currentPenaltyTime;

					// Enable spawns
					missionNamespace setVariable ["RespawnEnabled", true, true];

					// Hold spawn open for given seconds
					sleep _holdTime;

					// Disable spawns
					missionNamespace setVariable ["RespawnEnabled", false, true];
				}
				else 
				{
					// Else we de-crement the respawn time
					_respawnTime = _respawnTime - 1;

					// Broadcast only on a change: the penalty when one is added, and the countdown's end time when it
					// starts or drifts by more than a second (not every tick)
					[missionNamespace, "SAEF_Respawn_WaveRespawn_PenaltyRespawnTimeLeft", (missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", 0])] call RS_fnc_SetVariableIfChanged;

					private _respawnEnd = CBA_missionTime + _respawnTime;
					private _publishedEnd = missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_RespawnTimeLeft", 0];
					if (!(_publishedEnd isEqualType []) || {abs ((_publishedEnd select 0) - _respawnEnd) > 1}) then
					{
						missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_RespawnTimeLeft", [_respawnEnd], true];
					};
				};

				// We need to re-evaluate every second
				sleep 1;
			}
			else
			{
				// Reset our respawn time
				_respawnTime = _minTime;

				[missionNamespace, "SAEF_Respawn_WaveRespawn_PenaltyRespawnTimeLeft", (missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", 0])] call RS_fnc_SetVariableIfChanged;
				[missionNamespace, "SAEF_Respawn_WaveRespawn_RespawnTimeLeft", _respawnTime] call RS_fnc_SetVariableIfChanged;
			};

			// We run in 10 second cycles when not having to evaluate every second
			if (_countWaitingPlayers <= 0) then
			{
				sleep 10;
			};
		};

		// De-allocate variables
		missionNamespace setVariable ["SAEF_Respawn_RunWaveRespawn", nil, true];
		missionNamespace setVariable ["SAEF_Respawn_RunWaveRespawn_PenaltyHandler", nil, true];
		missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyTime", nil, true];
		missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_MinTime", nil, true];
	};
};

/*
	-- WAVERESPAWNPENALTYHANDLER --
	Server: adds a player's penalty time (the base time, raised for their class) to the next wave each time a player
	dies, from one EntityKilled handler. The handler removes itself once wave respawn or the penalty handler is off.
	Was RS_fnc_Handler_WaveRespawn_PenaltyHandler.
*/
if (toUpper _type == "WAVERESPAWNPENALTYHANDLER") exitWith
{
	_params params
	[
		["_penaltyTime", 0, [0]],
		["_classSpecificPenalties", [], [[]]]
	];

	if (!isServer) exitWith
	{
		[_scriptTag, 1, "[WaveRespawnPenaltyHandler] Must run on the server"] call RS_fnc_LoggingHelper;
	};

	// Make sure the user knows this has been initialised
	[
		"RS_fnc_RespawnHandler (WaveRespawn)", 
		0, 
		["Initiating Wave Respawn Penalty Handler | With a base penalty time of: %1 seconds | To disable use variable [SAEF_Respawn_RunWaveRespawn_PenaltyHandler]", _penaltyTime]
	] call RS_fnc_LoggingHelper;

	missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltySettings", [_penaltyTime, _classSpecificPenalties]];

	// One handler, even if wave respawn is started again
	if ((missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_PenaltyHandlerId", -1]) >= 0) exitWith {};

	private _handlerId = addMissionEventHandler ["EntityKilled",
	{
		params ["_unit"];

		if !((missionNamespace getVariable ["SAEF_Respawn_RunWaveRespawn", false]) && (missionNamespace getVariable ["SAEF_Respawn_RunWaveRespawn_PenaltyHandler", false])) exitWith
		{
			removeMissionEventHandler ["EntityKilled", _thisEventHandler];
			missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyHandlerId", -1];
		};

		if (!isPlayer _unit) exitWith {};

		(missionNamespace getVariable ["SAEF_Respawn_WaveRespawn_PenaltySettings", [0, []]]) params ["_penaltyTime", "_classSpecificPenalties"];

		// Server-side, so two deaths at once both count
		[
			"SAEF_Respawn_WaveRespawn_PenaltyTime",
			(["GetPenaltyTime", [_unit, _penaltyTime, _classSpecificPenalties]] call RS_fnc_RespawnHandler),
			true,
			true
		] call RS_ST_fnc_Incrementer;
	}];

	missionNamespace setVariable ["SAEF_Respawn_WaveRespawn_PenaltyHandlerId", _handlerId];
};

/*
	-- GETPENALTYTIME --
	A unit's wave respawn penalty: the base time, multiplied by 1 plus the multiplier of every class it is a kind of.
	["GetPenaltyTime", [_unit, 30, [["B_medic_F", 1]]]] call RS_fnc_RespawnHandler;	// 60 for a medic
*/
if (toUpper _type == "GETPENALTYTIME") exitWith
{
	_params params
	[
		["_unit", objNull, [objNull]],
		["_penaltyTime", 0, [0]],
		["_classSpecificPenalties", [], [[]]]
	];

	private _multiplier = 1;
	{
		_x params ["_class", "_penaltyMultiplier"];

		if (_unit isKindOf _class) then
		{
			_multiplier = _multiplier + _penaltyMultiplier;
		};
	} forEach _classSpecificPenalties;

	_penaltyTime * _multiplier
};

/*
	-- WAVERESPAWNPLAYERPENALTYTIME --
	Deprecated: the penalty handler adds penalties on the server now. Kept so old callers still add their penalty.
	Was RS_fnc_Handler_WaveRespawn_Player_PenaltyTime.
*/
if (toUpper _type == "WAVERESPAWNPLAYERPENALTYTIME") exitWith
{
	private _penaltyTime = player getVariable ["SAEF_Respawn_WaveRespawn_Player_PenaltyTime", 0];
	["SAEF_Respawn_WaveRespawn_PenaltyTime", _penaltyTime, true, true] remoteExecCall ["RS_ST_fnc_Incrementer", 2];
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
