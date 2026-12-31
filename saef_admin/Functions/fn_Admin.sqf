/**
	@namespace RS
	@class Admin
	@method RS_fnc_Admin
	@file fn_Admin.sqf
	@summary Admin methods: 3denHelper, AddMissionAction, CheckAdmin, CheckTrigger, CheckTriggerSearchString, CreateRespawnPos, MissionMakerHelper, RunScriptOnServer

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["3denHelper", [...]] call RS_fnc_Admin;```
**/

/*
	fn_Admin.sqf

	Description:
		Admin methods. Each method keeps the code of the function it replaced (RS_fnc_Admin_3denHelper, RS_fnc_Admin_AddMissionAction, RS_fnc_Admin_CheckAdmin, RS_fnc_Admin_CheckTrigger, RS_fnc_Admin_CheckTrigger_SearchString, RS_fnc_Admin_CreateRespawnPos, RS_fnc_Admin_MissionMakerHelper, RS_fnc_Admin_RunScriptOnServer); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: 3denHelper, AddMissionAction, CheckAdmin, CheckTrigger, CheckTriggerSearchString, CreateRespawnPos, MissionMakerHelper, RunScriptOnServer
			_params		// (Optional) The method's parameters
		] call RS_fnc_Admin;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS Admin";

/*
	-- 3DENHELPER --
	Is called onSave in the 3den editor this checks a number of basic settings and returns errors if there are any.
	Was RS_fnc_Admin_3denHelper.
*/
if (toUpper _type == "3DENHELPER") exitWith
{
	_params call
	{
		private
		[
			"_errorStr"
		];

		// Get all of our eden entities
		all3DENEntities params ["_objects","_groups","_triggers","_systems","_waypoints","_markers","_layers","_comments"];

		// Declare our error string
		_errorStr = "";

		// Run the Mission Maker Helper
		_errorStr = _errorStr + (["MissionMakerHelper", [_objects, _markers, _systems]] call RS_fnc_Admin);

		// Run the Trigger Checker
		_errorStr = _errorStr + (["CheckTrigger", [_triggers]] call RS_fnc_Admin);

		// Evaluate our error string
		if (_errorStr != "") then
		{
			_errorStr = "Mission Saved<br/>Mission Errors Found! (This has also been logged to your .rpt file for your convenience)" + _errorStr;
			[_errorStr, 1] call BIS_fnc_3DENNotification;
		};

		/*
			END
		*/
	};
};

/*
	-- ADDMISSIONACTION --
	Generic function that gives ability to add additional mission functions to our Admin Utilities Ace Interaction Menu
	The action only shows while the optional condition returns true
	Was RS_fnc_Admin_AddMissionAction.
*/
if (toUpper _type == "ADDMISSIONACTION") exitWith
{
	_params call
	{
		params
		[
			"_parameters",
			"_script",
			"_desc",
			"_server",
			["_condition", {true}, [{}]]
		];

		private
		[
			"_params",
			"_script",
			"_desc",
			"_local",
			"_numFuncs",
			"_name",
			"_missionUtilsParent",
			"_action"
		];

		// Work out some name information
		_numFuncs = (missionNamespace getVariable "RS_Admin_MissionFunctionsCount");
		if (isNil "_numFuncs") then
		{
			_numFuncs = 0;
		};

		_name = format ["mission_func_%1", (_numFuncs + 1)];

		// Increment Mission Function Count
		missionNamespace setVariable ["RS_Admin_MissionFunctionsCount", (_numFuncs + 1), true];

		// Add our generic function 
		_missionUtilsParent = ["ACE_SelfActions", "SAEF_Tools", "SAEF_AdminUtils", "SAEF_AdminUtils_Mission"];

		_action = [_name, _desc, "",
			{
				params ["_target", "_player", "_params"];

				// Execution Code Block
				_server = (_params select 2);

				if (_server) then
				{
					["RunScriptOnServer", _params] spawn RS_fnc_Admin;
				}
				else
				{
					(_params select 0) execVM (_params select 1);
				};

				hint format ["Running Script %1 with these parameters %2", (_params select 1), (_params select 0)];
			}, 
			_condition, {}, [_parameters, _script, _server]
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _missionUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		/*
			END
		*/
	};
};

/*
	-- CHECKADMIN --
	Checks if the Player is an Admin. If so, marks them as an Admin.
	Was RS_fnc_Admin_CheckAdmin.
*/
if (toUpper _type == "CHECKADMIN") exitWith
{
	_params call
	{
		player setVariable ["RS_IsAdmin", false, true];
		missionNamespace setVariable ["RS_RunCheckAdmin", true, true];

		while {missionNamespace getVariable "RS_RunCheckAdmin"} do
		{
			// Broadcast only when admin status changes (this runs every minute for every player)
			[player, "RS_IsAdmin", ((serverCommandAvailable "#logout") || (isServer) || (player getVariable ["RS_AdminOverride", false]))] call RS_fnc_SetVariableIfChanged;

			sleep 60;
		};
	};
};

/*
	-- CHECKTRIGGER --
	Evaluates triggers for mistakes
	Was RS_fnc_Admin_CheckTrigger.
*/
if (toUpper _type == "CHECKTRIGGER") exitWith
{
	_params call
	{
		params
		[
			"_triggers"
		];

		private
		[
			"_errorStr"
		];

		if (_triggers isEqualTo []) then
		{
			["SAEF Toolbox Trigger Check", 3, "No Triggers Found..."] call RS_fnc_LoggingHelper;
		};

		_errorStr = "";
		{
			_executeInOnActivation = ["CheckTriggerSearchString", ["onActivation", true, ["execVM", "spawn", "call"]]] call RS_fnc_Admin;
			_executeInOnDeactivation = ["CheckTriggerSearchString", ["onDeactivation", true, ["execVM", "spawn", "call"]]] call RS_fnc_Admin;
			_ignoreCheck = ["CheckTriggerSearchString", ["text", false, ["IgnoreTriggerCheck"]]] call RS_fnc_Admin;
			_notServerOnly = !((_x get3DENAttribute "IsServerOnly") select 0);

			if ((_executeInOnActivation || _executeInOnDeactivation) && _notServerOnly && !_ignoreCheck) then
			{
				_text = format [
					"Trigger [%1] %2 is executing a script, but it is not server only! If you would like to ignore this trigger, add 'IgnoreTriggerCheck' to the trigger text.", 
					((_x get3DENAttribute "name") select 0),
					((_x get3DENAttribute "position") select 0)];

				["SAEF Toolbox Trigger Check", 2, _text] call RS_fnc_LoggingHelper;
				_errorStr = _errorStr + "<br/>[SAEF Toolbox Trigger Check] " + _text;
			};

		} forEach _triggers;

		_errorStr

		/*
			END
		*/
	};
};

/*
	-- CHECKTRIGGERSEARCHSTRING --
	Evaluates triggers for mistakes
	Was RS_fnc_Admin_CheckTrigger_SearchString.
*/
if (toUpper _type == "CHECKTRIGGERSEARCHSTRING") exitWith
{
	_params call
	{
		params
		[
			"_attribute",
			"_trim",
			"_strings"
		];

		private
		[
			"_code",
			"_condition"
		];

		_code = (_x get3DENAttribute _attribute) select 0;

		// Trimming the first 4 characters
		if (_trim) then 
		{
			if (_code != "") then
			{
				_code = [_code, 4] call BIS_fnc_trimString;
			};
		};

		_condition = false;

		{
			if ([_x, _code] call BIS_fnc_InString) then
			{
				_condition = true;
			};
		} forEach _strings;

		// Return the Condition
		_condition

		/*
			END
		*/
	};
};

/*
	-- CREATERESPAWNPOS --
	Adds Action to Player for Admin Utilities
	Was RS_fnc_Admin_CreateRespawnPos.
*/
if (toUpper _type == "CREATERESPAWNPOS") exitWith
{
	_params call
	{
		private
		[
			"_unit",
			"_side",
			"_marker",
			"_msg"
		];

		// Variable Decleration
		params [["_unit", objNull, [objNull]]];
		_side = side _unit;
		_marker = "";
		_msg = "";

		// Check callers side
		switch (_side) do 
		{
			case WEST : {
				_marker = "respawn_west";
			};
			case EAST : {
				_marker = "respawn_east";
			};
			case INDEPENDENT : {
				_marker = "respawn_guerrila";
			};
			case CIVILIAN : {
				_marker = "respawn_civilian";
			};
			default {
				_marker = "respawn";
			};
		};

		// Create marker and create appropriate message
		if ((markerPos _marker) isEqualTo [0,0,0]) then
		{
			createMarker [_marker, (getPos _unit)];
			_msg = format ["Creating Respawn Marker (%1) at given position %2", _marker, (getPos _unit)];
		}
		else
		{
			_msg = format ["Respawn Marker (%1) Already Exists", _marker];
		};

		// Display and Log Message
		hint (format ["[ADMIN UTILITIES] %1", _msg]);
		["ADMIN UTILITIES", 0, _msg] call RS_fnc_LoggingHelper;

		missionNamespace setVariable ["Admin_RespawnMarkerExists", true, true];

		/*
			END
		*/
	};
};

/*
	-- MISSIONMAKERHELPER --
	Hints out a bunch of useful information to the mission maker to let them know if something is missing.
	Was RS_fnc_Admin_MissionMakerHelper.
*/
if (toUpper _type == "MISSIONMAKERHELPER") exitWith
{
	_params call
	{
		params
		[
			"_objects",
			"_markers",
			"_systems"
		];

		private
		[
			"_errorStr",
			"_respawnMarkers"
		];

		// Default Variables
		_errorStr = "";

		// Check if there is a Respawn Marker
		_respawnMarkers = [];
		{
			_isPlayable = ((_x get3DENAttribute "ControlMP") select 0);
			if (_isPlayable) then
			{
				_side = (side _x);
				switch _side do 
				{
					case WEST : {
						_respawnMarkers pushbackUnique "respawn_west";
					};
					case EAST : {
						_respawnMarkers pushbackUnique "respawn_east";
					};
					case INDEPENDENT : {
						_respawnMarkers pushbackUnique "respawn_guerrila";
					};
					case CIVILIAN : {
						_respawnMarkers pushbackUnique "respawn_civilian";
					};
					default {
						_text = format ["Side [%1] not recognised!", _side];
						["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
					};
				};
			};
		} forEach _objects;

		private
		[
			"_allMapMarkers",
			"_missingResMarkers",
			"_defResFound"
		];

		// Get the names of our map Markers
		_allMapMarkers = [];
		{
			_allMapMarkers pushBack ((_x get3DENAttribute "markerName") select 0);
		} forEach _markers;

		// Test our respawn markers against the existing map markers
		_missingResMarkers = [];
		{
			if (!(_x in _allMapMarkers)) then
			{
				_missingResMarkers = _missingResMarkers + [_x];
			};
		} forEach _respawnMarkers;

		// Check if the default marker is present
		_defResFound = false;
		if ("respawn" in _allMapMarkers) then
		{
			_defResFound = true;
		};

		if (!_defResFound) then
		{
			_markerError = false;
			{
				_text = format ["The respawn marker '%1' is missing from your mission.", _x];
				["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
				_errorStr = _errorStr + "<br/>[SAEF Toolbox Mission Maker Helper] " + _text;

				_markerError = true;
			} forEach _missingResMarkers;

			if (_markerError) then
			{
				_errorStr = _errorStr + "<br/>Respawn will be broken in this scenario!<br/>";
			};
		};

		private
		[
			"_systemNames",
			"_requiredHeadlessClients"
		];

		_requiredHeadlessClients =
		[
			"HC1",
			"HC2",
			"HC3"
		];

		// Get all of our system names
		_systemNames = [];
		{
			if (((_x get3DENAttribute "itemClass") select 0) == "HeadlessClient_F") then
			{
				_systemNames pushBack ((_x get3DENAttribute "Name") select 0);
			};
		} forEach _systems;

		// Test if the Headless Client is present
		{
			if (!(_x in _systemNames)) then
			{
				_text = (format ["The headless client module [%1] is missing from your mission.", _x]);
				["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
				_errorStr = _errorStr + "<br/>[SAEF Toolbox Mission Maker Helper] " + _text;
			};
		} foreach _requiredHeadlessClients;

		// Look for a Virtual Spectator
		private
		[
			"_virtualSpectatorAttributes",
			"_virtualSpectators"
		];

		_virtualSpectatorAttributes =
		[
			["Allow3PPCamera", true],
			["AllowAI", true],
			["AllowFreeCamera", true],
			["ShowFocusInfo", false],
			["WhitelistedSides", []]
		];

		_virtualSpectators = [];
		{
			if (((_x get3DENAttribute "itemClass") select 0) == "VirtualSpectator_F") then
			{
				_virtualSpectators pushback _x;
			};
		} forEach _systems;

		// If we can't find one, log it
		if (_virtualSpectators isEqualTo []) then
		{
			_text = "The Virtual Spectator entity is missing from your mission.";
			["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
			_errorStr = _errorStr + "<br/>[SAEF Toolbox Mission Maker Helper] " + _text;
		};

		// Ensure the virtual spectator has the right attributes
		{
			private
			[
				"_virtualSpectator"
			];

			_virtualSpectator = _x;

			{
				_x params
				[
					"_virtualSpectatorAttribute",
					"_virtualSpectatorExpectedValue"
				];

				(_virtualSpectator get3DENAttribute _virtualSpectatorAttribute) params ["_virtualSpectatorActualValue"];

				if (!(_virtualSpectatorActualValue isEqualTo _virtualSpectatorExpectedValue)) then
				{
					_text = (format ["The Virtual Spectator attribute [%1] is currently [%2] but should be [%3]", _virtualSpectatorAttribute, _virtualSpectatorActualValue, _virtualSpectatorExpectedValue]);
					["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
					_errorStr = _errorStr + "<br/>[SAEF Toolbox Mission Maker Helper] " + _text;
				};
			} forEach _virtualSpectatorAttributes;
		} forEach _virtualSpectators;

		private
		[
			"_zeusFound"
		];

		// Look for a Zeus Module
		_zeusFound = false;
		{
			if (((_x get3DENAttribute "itemClass") select 0) == "ModuleCurator_F") then
			{
				_zeusFound = true;
			};
		} forEach _systems;

		// If we can't find one, log it
		if (!_zeusFound) then
		{
			_text = "The Zeus Game Master Module is missing from your mission.";
			["SAEF Toolbox Mission Maker Helper", 2, _text] call RS_fnc_LoggingHelper;
			_errorStr = _errorStr + "<br/>[SAEF Toolbox Mission Maker Helper] " + _text;
		};

		// Return our error string
		_errorStr

		/*
			END
		*/
	};
};

/*
	-- RUNSCRIPTONSERVER --
	Takes script and parameters and executes it on the server
	Was RS_fnc_Admin_RunScriptOnServer.
*/
if (toUpper _type == "RUNSCRIPTONSERVER") exitWith
{
	_params call
	{
		private
		[
			"_params",
			"_script"
		];

		params ["_params", ["_script", "", [""]]];

		[_params, _script] remoteExec ["execVM", 2, false];
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
