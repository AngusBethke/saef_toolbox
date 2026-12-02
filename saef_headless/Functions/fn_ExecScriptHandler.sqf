/**
	@namespace RS
	@class Headless
	@method RS_fnc_ExecScriptHandler
	@file fn_ExecScriptHandler.sqf
	@summary Runs a function on a headless client (the named one, or the least loaded), or on the server if none is connected
	@param any _params Parameters for the function
	@param string _script The function's name
	@param ?string _exec "spawn" (default) or "call"
	@param ?string _target A headless client's variable name ("HC1"), "" or "<any>" for the least-loaded one (default), "<no-target>" for the server
	@note Runs on the server only: a call on another machine (e.g. a trigger that isn't server-only) is ignored, so the function runs once.
	@usage ```[[_group, _area], "SAEF_AS_fnc_HunterKiller"] call RS_fnc_ExecScriptHandler;```
	@usage ```[["Switch", []], "RS_INS_fnc_Insurgent", "call", "HC1"] call RS_fnc_ExecScriptHandler;```
**/
/*
	fn_ExecScriptHandler.sqf

	Description:
		Runs a function on a headless client, or on the server if no headless client is connected. The target
		is picked by SAEF_HC_fnc_Headless (GetTarget), the same selection the distributed message queues use.

		For ongoing work spread over several headless clients (spawn waves), use a distributed message queue;
		this is for a one-off "run this on a headless client".

	How to call:
		[
			_params, 	// Parameters for the function
			_script,	// The function's name
			_exec,		// Optional: "spawn" (default) or "call"
			_target		// Optional: "HC1" etc., "" / "<any>" for the least-loaded client (default), "<no-target>" for the server
		] call RS_fnc_ExecScriptHandler;
*/

params
[
	"_params",
	["_script", "", [""]],
	["_exec", "spawn", [""]],
	["_target", "", [""]]
];

private _scriptTag = "RS_fnc_ExecScriptHandler";

// Only the server dispatches, so a call made on every machine (a global trigger) runs the function once
if (!isServer) exitWith
{
	[_scriptTag, 4, ["Ignored on a non-server machine: %1 %2", _script, _params]] call RS_fnc_LoggingHelper;
};

if (((toLower _script) find ".sqf") >= 0) exitWith
{
	[_scriptTag, 1, ["Script paths are not supported, pass a function name: [%1]", _script]] call RS_fnc_LoggingHelper;
};

private _machine = ["GetTarget", [_target]] call SAEF_HC_fnc_Headless;

[_scriptTag, 3, ["Executing [%1] (%2) on [%3] with %4", _script, _exec, _machine, _params]] call RS_fnc_LoggingHelper;

if (toUpper _exec == "CALL") then
{
	_params remoteExecCall [_script, _machine, false];
}
else
{
	_params remoteExec [_script, _machine, false];
};
