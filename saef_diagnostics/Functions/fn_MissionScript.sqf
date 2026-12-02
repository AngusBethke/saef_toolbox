/**
	@namespace RS
	@class Helpers
	@method RS_fnc_MissionScript
	@file fn_MissionScript.sqf
	@summary Runs a mission script by path, compiling it once per machine instead of on every call (execVM)

	@param string _type		The method: Spawn, Call, Compile or Clear
	@param ?array _params	The method's parameters: [_path, _arguments] for Spawn and Call, [_path] for Compile
	@return any				Spawn: the script handle; Call: the script's result; Compile: the code
	@usage ```private _handle = ["Spawn", ["Loadouts\Core.sqf", [_unit]]] call RS_fnc_MissionScript;```
**/
/*
	fn_MissionScript.sqf

	Description:
		Runs a mission script by path. execVM reads, preprocesses and compiles the file on every call; scripts
		the toolbox runs per unit (Loadouts\Core.sqf, the loadout and init scripts named in spawn configs) are
		compiled once per machine here and the cached code is run.

		The cache lives for the mission, like CfgFunctions: editing a mission file needs a mission restart, or
		["Clear"] from the debug console.

	How to Call:
		private _handle = ["Spawn", ["Loadouts\Core.sqf", [_unit]]] call RS_fnc_MissionScript;	// like execVM
		private _result = ["Call", [_path, _arguments]] call RS_fnc_MissionScript;
		private _code = ["Compile", [_path]] call RS_fnc_MissionScript;
		["Clear"] call RS_fnc_MissionScript;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_fnc_MissionScript";

/*
	-- COMPILE --
	Returns the compiled code for a mission script, compiling it on first use. A missing file logs an error once
	and gives empty code, so a per-unit caller doesn't retry (and log) for every unit.
*/
if (toUpper _type == "COMPILE") exitWith
{
	_params params [["_path", "", [""]]];

	private _cache = missionNamespace getVariable "SAEF_MissionScript_Cache";
	if (isNil "_cache") then
	{
		_cache = createHashMap;
		missionNamespace setVariable ["SAEF_MissionScript_Cache", _cache];
	};

	private _key = toLower _path;
	private _code = _cache get _key;
	if (isNil "_code") then
	{
		if (fileExists _path) then
		{
			_code = compileScript [_path];
			[_scriptTag, 4, ["Compiled [%1]", _path]] call RS_fnc_LoggingHelper;
		}
		else
		{
			_code = {};
			[_scriptTag, 1, ["Mission script [%1] does not exist", _path]] call RS_fnc_LoggingHelper;
		};

		_cache set [_key, _code];
	};

	_code
};

/*
	-- SPAWN --
	Runs a mission script scheduled, like execVM, and returns its script handle.
*/
if (toUpper _type == "SPAWN") exitWith
{
	_params params [["_path", "", [""]], ["_arguments", []]];

	_arguments spawn (["Compile", [_path]] call RS_fnc_MissionScript)
};

/*
	-- CALL --
	Runs a mission script in the caller's context and returns its result.
*/
if (toUpper _type == "CALL") exitWith
{
	_params params [["_path", "", [""]], ["_arguments", []]];

	_arguments call (["Compile", [_path]] call RS_fnc_MissionScript)
};

/*
	-- CLEAR --
	Forgets every compiled script on this machine, so edited mission files are read again.
*/
if (toUpper _type == "CLEAR") exitWith
{
	missionNamespace setVariable ["SAEF_MissionScript_Cache", nil];
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
