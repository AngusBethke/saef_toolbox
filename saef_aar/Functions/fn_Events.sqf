/**
	@namespace SAEF_AAR
	@class Events
	@method SAEF_AAR_fnc_Events
	@file fn_Events.sqf
	@summary Events methods: Init, Killed, Unconscious, Treatment, Respawned

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Init"] call SAEF_AAR_fnc_Events;```
**/

/*
	fn_Events.sqf

	Description:
		Turns what happens in the mission into replay records: kills, downs and wake-ups (ACE), treatment (forwarded
		from the medic's machine by SAEF_AAR_fnc_Core), respawns, joins and leaves, and the mission's end. Each record
		carries where it happened ("at"). Players' kills, deaths, downs, treatments and revives are also counted for
		the attendance. Server only.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Events";

// A wake-up counts as a revive by the last medic who treated the patient within this many seconds
private _reviveWindowSeconds = 300;

/*
	-- INIT --
	Adds the mission and CBA event handlers
*/
if (toUpper _type == "INIT") exitWith
{
	addMissionEventHandler ["EntityKilled", { ["Killed", _this] call SAEF_AAR_fnc_Events }];
	addMissionEventHandler ["EntityRespawned", { ["Respawned", _this] call SAEF_AAR_fnc_Events }];
	addMissionEventHandler ["PlayerConnected", { ["Connected", _this] call SAEF_AAR_fnc_Attendance }];
	addMissionEventHandler ["PlayerDisconnected", { ["Disconnected", _this] call SAEF_AAR_fnc_Attendance }];
	addMissionEventHandler ["Ended", { params [["_ending", "", [""]]]; ["End", [_ending]] call SAEF_AAR_fnc_Recorder }];
	addMissionEventHandler ["MPEnded", { ["End", ["MPEnded"]] call SAEF_AAR_fnc_Recorder }];

	["ace_unconscious", { ["Unconscious", _this] call SAEF_AAR_fnc_Events }] call CBA_fnc_addEventHandler;
	["SAEF_AAR_Treatment", { ["Treatment", _this] call SAEF_AAR_fnc_Events }] call CBA_fnc_addEventHandler;

	["Start"] call SAEF_AAR_fnc_Attendance;
};

/*
	-- KILLED --
	A unit or vehicle was destroyed: who by, with what, from how far, and whether it was friendly fire or a civilian
*/
if (toUpper _type == "KILLED") exitWith
{
	_params params ["_killed", "_killer", "_instigator"];

	if !(["Started"] call SAEF_AAR_fnc_Recorder) exitWith {};
	if !(_killed isKindOf "AllVehicles") exitWith {};		// buildings and props

	// The instigator is whoever pulled the trigger; ACE's last damage source covers bleeding out and the like
	private _by = [_instigator, _killer] select (isNull _instigator);
	if (isNull _by || {_by == _killed}) then
	{
		private _aceSource = _killed getVariable ["ace_medical_lastInstigator", _killed getVariable ["ace_medical_lastDamageSource", objNull]];
		if (!isNull _aceSource) then { _by = _aceSource };
	};

	private _id = ["Id", [_killed]] call SAEF_AAR_fnc_Entity;
	private _side = _killed getVariable ["SAEF_AAR_Side", "empty"];
	private _record = createHashMapFromArray [
		["k", "kill"],
		["id", _id],
		["at", ["At", [_killed]] call SAEF_AAR_fnc_Entity]
	];

	private _isCivilian = _side == "civ" && {_killed isKindOf "CAManBase"};
	private _isFriendly = false;

	if (!isNull _by && {_by != _killed}) then
	{
		private _byId = ["Id", [_by]] call SAEF_AAR_fnc_Entity;
		private _bySide = _by getVariable ["SAEF_AAR_Side", "empty"];
		_isFriendly = _bySide == _side && {_side in ["west", "east", "guer"]};

		private _weapon = if (_by isKindOf "CAManBase" && {isNull objectParent _by}) then
		{
			getText (configFile >> "CfgWeapons" >> currentWeapon _by >> "displayName")
		}
		else
		{
			getText (configOf (vehicle _by) >> "displayName")
		};

		_record set ["by", _byId];
		_record set ["weapon", _weapon];
		_record set ["dist", round (_killed distance _by)];

		private _byUid = _by getVariable ["SAEF_AAR_Uid", ""];
		if (_byUid != "") then
		{
			private _counter = switch (true) do
			{
				case _isCivilian: { "civilianKills" };
				case _isFriendly: { "friendlyKills" };
				default { "kills" };
			};
			["Add", [_byUid, _counter]] call SAEF_AAR_fnc_Attendance;
		};
	};

	if (_isFriendly) then { _record set ["ff", true] };
	if (_isCivilian) then { _record set ["civ", true] };

	["Write", [_record]] call SAEF_AAR_fnc_Recorder;

	private _uid = _killed getVariable ["SAEF_AAR_Uid", ""];
	if (_uid != "") then
	{
		["Add", [_uid, "deaths"]] call SAEF_AAR_fnc_Attendance;
	};
};

/*
	-- UNCONSCIOUS --
	ACE knocked a unit out ("down", with what hit it last) or it came round ("wake", with the medic who revived it)
*/
if (toUpper _type == "UNCONSCIOUS") exitWith
{
	_params params ["_unit", "_isUnconscious"];

	if !(["Started"] call SAEF_AAR_fnc_Recorder) exitWith {};
	if (!alive _unit) exitWith {};

	private _id = ["Id", [_unit]] call SAEF_AAR_fnc_Entity;
	private _uid = _unit getVariable ["SAEF_AAR_Uid", ""];
	private _record = createHashMapFromArray [
		["k", ["wake", "down"] select _isUnconscious],
		["id", _id],
		["at", ["At", [_unit]] call SAEF_AAR_fnc_Entity]
	];

	if (_isUnconscious) then
	{
		private _source = _unit getVariable ["ace_medical_lastInstigator", _unit getVariable ["ace_medical_lastDamageSource", objNull]];
		if (!isNull _source && {_source != _unit}) then
		{
			_record set ["by", ["Id", [_source]] call SAEF_AAR_fnc_Entity];
		};

		if (_uid != "") then { ["Add", [_uid, "downs"]] call SAEF_AAR_fnc_Attendance };
	}
	else
	{
		(_unit getVariable ["SAEF_AAR_LastMedic", [objNull, -1e6]]) params ["_medic", "_treatedAt"];
		if (!isNull _medic && {_medic != _unit} && {time - _treatedAt <= _reviveWindowSeconds}) then
		{
			_record set ["medic", ["Id", [_medic]] call SAEF_AAR_fnc_Entity];

			private _medicUid = _medic getVariable ["SAEF_AAR_Uid", ""];
			if (_medicUid != "") then { ["Add", [_medicUid, "revives"]] call SAEF_AAR_fnc_Attendance };
		};
	};

	["Write", [_record]] call SAEF_AAR_fnc_Recorder;
};

/*
	-- TREATMENT --
	A successful ACE treatment (sent by the medic's machine)
*/
if (toUpper _type == "TREATMENT") exitWith
{
	_params params [["_medic", objNull, [objNull]], ["_patient", objNull, [objNull]], ["_bodyPart", "", [""]], ["_className", "", [""]]];

	if !(["Started"] call SAEF_AAR_fnc_Recorder) exitWith {};
	if (isNull _medic || {isNull _patient}) exitWith {};

	["Write", [createHashMapFromArray [
		["k", "treat"],
		["medic", ["Id", [_medic]] call SAEF_AAR_fnc_Entity],
		["patient", ["Id", [_patient]] call SAEF_AAR_fnc_Entity],
		["what", _className],
		["part", toLower _bodyPart],
		["at", ["At", [_patient]] call SAEF_AAR_fnc_Entity]
	]]] call SAEF_AAR_fnc_Recorder;

	if (_medic == _patient) exitWith {};

	_patient setVariable ["SAEF_AAR_LastMedic", [_medic, time]];

	private _medicUid = _medic getVariable ["SAEF_AAR_Uid", ""];
	if (_medicUid != "") then { ["Add", [_medicUid, "treatments"]] call SAEF_AAR_fnc_Attendance };
};

/*
	-- RESPAWNED --
	A player (or unit) respawned: the new body gets a new number, linked to the old one
*/
if (toUpper _type == "RESPAWNED") exitWith
{
	_params params ["_unit", "_corpse"];

	if !(["Started"] call SAEF_AAR_fnc_Recorder) exitWith {};

	private _record = createHashMapFromArray [
		["k", "respawn"],
		["id", ["Id", [_unit]] call SAEF_AAR_fnc_Entity],
		["at", ["At", [_unit]] call SAEF_AAR_fnc_Entity]
	];

	private _previous = if (isNull _corpse) then { -1 } else { _corpse getVariable ["SAEF_AAR_Id", -1] };
	if (_previous >= 0) then { _record set ["prev", _previous] };

	["Write", [_record]] call SAEF_AAR_fnc_Recorder;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
