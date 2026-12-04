/**
	@namespace RS_ST
	@class StatLog
	@method RS_ST_fnc_StatLog
	@file fn_StatLog.sqf
	@summary StatLog methods: Info, OnEnd

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Info", [...]] call RS_ST_fnc_StatLog;```
**/

/*
	fn_StatLog.sqf

	Description:
		StatLog methods. Each method keeps the code of the function it replaced (RS_ST_fnc_LogInfo, RS_ST_fnc_LogOnEnd); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Info, OnEnd
			_params		// (Optional) The method's parameters
		] call RS_ST_fnc_StatLog;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_ST StatLog";

/*
	-- INFO --
	Formats and Logs all the relevant Stats
	Was RS_ST_fnc_LogInfo.
*/
if (toUpper _type == "INFO") exitWith
{
	// The stats live on the server: a client (an admin's End Mission action) asks the server to log them
	if (!isServer) exitWith
	{
		["Info", _params] remoteExecCall ["RS_ST_fnc_StatLog", 2];
	};

	_params call
	{
		params
		[
			["_type", "Default"]
		];

		private
		[
			"_formattedAttendees",
			"_info"
		];

		_formattedAttendees = [];

		{
			_formattedAttendees pushBack (text _x);
		} forEach (missionNamespace getVariable ["ST_MissionAttendees", []]);

		// Format the Text with all the Information from StatTrack
		_info = format ["Total Player Count: %1 || Total Player Casualties: %2 || Total Enemies Killed: %3 || Friendly Fire Incidents: %4 || Mission Attendees: %5 || Civilian Casualties (by Player): %6", 
							(missionNamespace getVariable "ST_TotalPlayerCount"),
							(missionNamespace getVariable "ST_Casualties"),
							(missionNamespace getVariable "ST_KillCount"),
							(missionNamespace getVariable "ST_FriendlyFire"),
							(_formattedAttendees),
							(missionNamespace getVariable "ST_CivKillCount")];

		// Log StatTrack info to the .rpt
		["StatTrack", 0, _info] call RS_fnc_LoggingHelper;

		_adminExists = false;
		_hint = false;
		_admin = objNull;

		if (_type == "OnDeath") then
		{
			_hint = false;
		}
		else
		{
			_hint = true;
		};

		if (_hint) then
		{
			// If an admin exists, copy StatTrack info to his clipboard
			{
				if (!isNil{_x getVariable "RS_IsAdmin"}) then
				{
					if (_x getVariable "RS_IsAdmin") then
					{
						_admin = _x;
						_adminExists = true;
					};
				};
			} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

			if (_adminExists) then
			{
				["StatTrack information has been logged to Server.rpt"] remoteExec ["hint", _admin, false];
			};
		};

		/*
			END
		*/
	};
};

/*
	-- ONEND --
	Event Handler for Logging StatTrack information onMissionEnd
	Was RS_ST_fnc_LogOnEnd.
*/
if (toUpper _type == "ONEND") exitWith
{
	_params call
	{
		_endHandler = addMissionEventHandler ["Ended",{ ["Info", []] call RS_ST_fnc_StatLog }];

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
