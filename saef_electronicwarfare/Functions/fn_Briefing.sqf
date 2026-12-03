/**
	@namespace SAEF_EW
	@class Briefing
	@method SAEF_EW_fnc_Briefing
	@file fn_Briefing.sqf
	@summary The "Threat environment" briefing page: Init, Note, Publish, Show

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Note", ["SKY", "FPV"]] call SAEF_EW_fnc_Briefing;``` (server)
**/

/*
	fn_Briefing.sqf

	Description:
		Every EW module and function adds a line to the players' "Threat environment" briefing page (N1): what is in
		the sky (drone kinds), on the ground (air defence, parked-vehicle strikes) and on the radio (direction finding,
		jamming). Lines are grouped and never repeated, and the page updates if something is added during the mission.

		A mission can write the whole page itself with SAEF_EW_BriefingText, or add its own lines with
		SAEF_EW_BriefingExtra (both missionNamespace strings, set on the server before the briefing is published).

	How to Call:
		["Note", [_category, _textOrDroneKind]] call SAEF_EW_fnc_Briefing;	// server; category "SKY", "GROUND" or "RADIO"
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Briefing";

/*
	-- INIT --
	Server: publishes the page a few seconds in, once the modules have added their lines.
*/
if (toUpper _type == "INIT") exitWith
{
	[{
		missionNamespace setVariable ["SAEF_EW_BriefingPublished", true];
		["Publish"] call SAEF_EW_fnc_Briefing;
	}, [], 5] call CBA_fnc_waitAndExecute;
};

/*
	-- NOTE --
	Server: adds a line under a category. A drone kind ("SPOTTER", "FPV", "GRENADE", "LOITER") adds its standard line.
*/
if (toUpper _type == "NOTE") exitWith
{
	_params params [["_category", "GROUND", [""]], ["_text", "", [""]]];

	if (!isServer) exitWith { ["Note", _params] remoteExecCall ["SAEF_EW_fnc_Briefing", 2]; };

	private _kinds = createHashMapFromArray [
		["SPOTTER", "Enemy spotter drones watch the area. If one keeps you in sight, expect artillery and attack drones to follow. Get under cover, or shoot it down."],
		["FPV", "FPV attack drones are hunting here and go for vehicles first. Listen for them, keep moving, and shoot them down or jam them."],
		["GRENADE", "Drones are dropping grenades from above. Stay under cover where you can, and watch the sky when you stop."],
		["LOITER", "Loitering munitions circle high overhead and dive on vehicles and guns."]
	];
	_text = _kinds getOrDefault [toUpper _text, _text];

	private _notes = missionNamespace getVariable ["SAEF_EW_BriefingNotes", createHashMap];
	private _lines = _notes getOrDefault [toUpper _category, []];
	if (_text in _lines) exitWith {};

	_lines pushBack _text;
	_notes set [toUpper _category, _lines];
	missionNamespace setVariable ["SAEF_EW_BriefingNotes", _notes];

	// After the first publish, a new line updates the page (once for a burst of lines)
	if ((missionNamespace getVariable ["SAEF_EW_BriefingPublished", false]) && {!(missionNamespace getVariable ["SAEF_EW_BriefingPending", false])}) then
	{
		missionNamespace setVariable ["SAEF_EW_BriefingPending", true];
		[{
			missionNamespace setVariable ["SAEF_EW_BriefingPending", false];
			["Publish"] call SAEF_EW_fnc_Briefing;
		}, [], 2] call CBA_fnc_waitAndExecute;
	};
};

/*
	-- PUBLISH --
	Server: builds the page and shows it on every machine, including players who join later.
*/
if (toUpper _type == "PUBLISH") exitWith
{
	private _text = missionNamespace getVariable ["SAEF_EW_BriefingText", ""];

	if (_text == "") then
	{
		private _notes = missionNamespace getVariable ["SAEF_EW_BriefingNotes", createHashMap];
		private _sections = [];

		{
			_x params ["_category", "_heading"];
			private _lines = _notes getOrDefault [_category, []];
			if (_lines isNotEqualTo []) then
			{
				_sections pushBack (format ["<font size='16'>%1</font><br/>", _heading] + ((_lines apply { format ["- %1", _x] }) joinString "<br/>"));
			};
		} forEach [["SKY", "In the sky"], ["GROUND", "On the ground"], ["RADIO", "On the radio"]];

		_text = _sections joinString "<br/><br/>";
	};

	private _extra = missionNamespace getVariable ["SAEF_EW_BriefingExtra", ""];
	if (_extra != "") then { _text = [_text, _extra] joinString "<br/><br/>"; };

	if (_text == "") exitWith {};

	["Show", [_text]] remoteExecCall ["SAEF_EW_fnc_Briefing", 0, "SAEF_EW_Briefing"];
};

/*
	-- SHOW --
	Player: writes the page into the briefing (or updates it), and puts it back after a respawn.
*/
if (toUpper _type == "SHOW") exitWith
{
	_params params ["_text"];

	if (!hasInterface) exitWith {};

	missionNamespace setVariable ["SAEF_EW_BriefingShown", _text];

	[{ !isNull player }, {
		private _text = missionNamespace getVariable ["SAEF_EW_BriefingShown", ""];
		// allDiaryRecords: [index, title, text, icon, task, taskState, showTitle, record]
		private _existing = (player allDiaryRecords "Diary") select { (_x select 1) == "Threat environment" };

		if (_existing isEqualTo []) then
		{
			player createDiaryRecord ["Diary", ["Threat environment", _text]];
		}
		else
		{
			player setDiaryRecordText [["Diary", (_existing select 0) select 7], ["Threat environment", _text]];
		};

		if !(missionNamespace getVariable ["SAEF_EW_BriefingRespawn", false]) then
		{
			missionNamespace setVariable ["SAEF_EW_BriefingRespawn", true];
			player addEventHandler ["Respawn", {
				["Show", [missionNamespace getVariable ["SAEF_EW_BriefingShown", ""]]] call SAEF_EW_fnc_Briefing;
			}];
		};
	}] call CBA_fnc_waitUntilAndExecute;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
