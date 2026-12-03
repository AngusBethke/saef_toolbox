/**
	@namespace RS_DIAG
	@class Diagnostics
	@method RS_fnc_LoggingHelper
	@file fn_LoggingHelper.sqf
	@summary Writes a tagged message to the RPT if its level is within RS_Global_LogLevel (default 2, WARNING)

	@param string _tag				The leading tag of the message (usually the function name)
	@param int _level				0 ALWAYS, 1 ERROR, 2 WARNING, 3 INFO, 4 DEBUG, 5 VERBOSE
	@param string|array _message	The message, or a format array (["Unit [%1] spawned", _unit]) that is only
									formatted when the message is actually logged
	@param ?bool _onServer			Also log it on the server (when called on a client)

	@note A message is logged when its level is at or below RS_Global_LogLevel. ALWAYS (0) is always logged.
	@usage ```["SAEF_AS_fnc_Spawner", 4, ["Spawned group [%1] at [%2]", _group, _position]] call RS_fnc_LoggingHelper;```
**/
/*
	fn_LoggingHelper.sqf

	Description:
		Writes a tagged message to the RPT if its level is within RS_Global_LogLevel (default 2, WARNING).
		A message is logged when its level is at or below the global level:

		Log Levels:
			ALWAYS		= 0		(always logged: start-up and status lines)
			ERROR		= 1
			WARNING		= 2		(the default RS_Global_LogLevel)
			INFO		= 3
			DEBUG		= 4
			VERBOSE		= 5

		The message can be a string, or a format array that is only formatted when the message is logged,
		so a filtered-out debug line costs nothing:
			["SAEF_AS_fnc_Spawner", 4, ["Spawned group [%1] at [%2]", _group, _position]] call RS_fnc_LoggingHelper;

	How to call:
		[
			"_tag"			// The leading tag of the message
			,"_level"		// The level we are logging at
			,"_message"		// The message to log: a string, or a format array
			,"_onServer"	// (Optional) Do we want to log this on the server as well?
		] call RS_fnc_LoggingHelper;
*/

params
[
	 "_tag"
	,"_level"
	,"_message"
	,["_onServer", false]
];

private _levelTags = ["ALWAYS", "ERROR", "WARNING", "INFO", "DEBUG", "VERBOSE"];

if (!(_level isEqualType 0) || {(_level < 0) || {_level >= (count _levelTags)}}) exitWith
{
	["RS_fnc_LoggingHelper", 1, (format ["Level type [%1] not recognised! Message: %2", _level, _message])] call RS_fnc_LoggingHelper;
};

if (_level > (missionNamespace getVariable ["RS_Global_LogLevel", 2])) exitWith {};

private _levelTag = _levelTags select _level;

// A format array is only formatted now that we know the message is logged
private _text = if ((_message isEqualType []) && {(_message isNotEqualTo []) && {(_message select 0) isEqualType ""}}) then
{
	format _message
}
else
{
	_message
};

diag_log text (format ["[%1] [%2] %3", _tag, _levelTag, _text]);

// On a client, also log it on the server, with who logged it
if (_onServer && !isServer) then
{
	[text (format ["[%1] [%2] [%3] %4", _tag, _levelTag, player, _text])] remoteExec ["diag_log", 2, false];
};
