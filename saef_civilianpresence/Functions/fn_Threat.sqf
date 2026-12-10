/**
	@namespace SAEF_CIVP
	@class Threat
	@method SAEF_CIVP_fnc_Threat
	@file fn_Threat.sqf
	@summary Town threat levels: Report, Incident, Raise, Set, Decay, CheckCombat, EvacuationTarget

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Set", ["Kavala", 2]] call SAEF_CIVP_fnc_Threat;```
**/

/*
	fn_Threat.sqf

	Description:
		Every town has a live threat level, never below the Civilian Presence module's minimum:

			0	None				normal life
			1	Curfew				indoors during the town's curfew hours
			2	Shelter in place	everyone indoors, people outside run home
			3	Evacuate			everyone leaves for the nearest town below 3; a resident who gets
								beyond spawn range of every player is gone for good
			4	Active warzone		everyone hides in the nearest building

		From level 2, sympathisers out in the town take up arms (SAEF_CIVP_fnc_Insurgency), when the
		master module integrates insurgency.

		What raises it (incidents within 150 m of the town's area):
			shot			1, or 2 after 5 shots within 2 minutes
			explosion		2 (explosives, shells, rockets, a vehicle destroyed)
			death			3 (anyone killed)
			civilianDeath	3
			3 deaths within 5 minutes, or AI of two sides in combat in the town at once: 4
			AI of one side in combat in the town (checked every 30 seconds): 2

		It drops one level after 10 minutes without an incident.

		Any machine can Report an incident; the owner (who runs the towns) handles it as an Incident.
		Changes raise the CBA event SAEF_CIVP_ThreatChanged [town id, old level, new level] everywhere,
		which keeps the server's copy up to date.

	How to Call:
		["Report", [_positionASL, "explosion"]] call SAEF_CIVP_fnc_Threat;	// any machine
		["Set", [_townId, 3]] call SAEF_CIVP_fnc_Threat;					// owner, from mission code
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Threat";
private _quietSeconds = 600;
private _incidentLevels = createHashMapFromArray [["shot", 1], ["explosion", 2], ["death", 3], ["civilianDeath", 3]];

/*
	------------
	-- REPORT --
	------------

	Any machine. Sends an incident to the owner when it is near a town (SAEF_CIVP_TownAreas, published by
	the server with the 150 m margin).
*/
if (toUpper _type == "REPORT") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_kind", "shot", [""]]];

	private _areas = missionNamespace getVariable ["SAEF_CIVP_TownAreas", []];
	if ((_areas findIf { _position inArea (_x select 1) }) < 0) exitWith {};

	private _ownerId = missionNamespace getVariable ["SAEF_CIVP_OwnerId", 2];
	if (missionNamespace getVariable ["SAEF_CIVP_Running", false]) exitWith
	{
		["Incident", [_position, _kind]] call SAEF_CIVP_fnc_Threat;
	};

	["Incident", [_position, _kind]] remoteExecCall ["SAEF_CIVP_fnc_Threat", _ownerId];
};

/*
	--------------
	-- INCIDENT --
	--------------

	Owner. Records the incident against every town it is near and raises their threat.
*/
if (toUpper _type == "INCIDENT") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_kind", "shot", [""]]];

	if !(missionNamespace getVariable ["SAEF_CIVP_Running", false]) exitWith {};

	{
		private _townId = _x select 0;
		if (_position inArea (_x select 1)) then
		{
			private _town = ["Get", [_townId]] call SAEF_CIVP_fnc_Town;
			private _incidents = (_town getOrDefault ["incidents", []]) select { (time - (_x select 0)) < 300 };
			_incidents pushBack [time, _kind];
			_town set ["incidents", _incidents];
			_town set ["lastIncident", time];

			private _count = {
				params ["_kinds", "_seconds"];
				{ (_x select 1) in _kinds && { (time - (_x select 0)) < _seconds } } count _incidents
			};

			private _level = _incidentLevels getOrDefault [_kind, 1];
			if (_kind == "shot" && { ([["shot"], 120] call _count) >= 5 }) then { _level = 2 };
			if (([["death", "civilianDeath"], 300] call _count) >= 3) then { _level = 4 };

			["Raise", [_townId, _level, _kind]] call SAEF_CIVP_fnc_Threat;
		};
	} forEach (missionNamespace getVariable ["SAEF_CIVP_TownAreas", []]);
};

/*
	-----------
	-- RAISE --
	-----------

	Owner. Raises the town's threat to the level, when that is higher than it is now.
*/
if (toUpper _type == "RAISE") exitWith
{
	_params params [["_townId", "", [""]], ["_level", 0, [0]], ["_reason", "", [""]]];

	private _town = ["Get", [_townId]] call SAEF_CIVP_fnc_Town;
	if ((count _town) == 0) exitWith {};

	if (_level > (_town get "threat")) then
	{
		["Set", [_townId, _level, _reason]] call SAEF_CIVP_fnc_Threat;
	};
};

/*
	---------
	-- SET --
	---------

	Owner, or mission code on the owner. Sets the town's threat (0-4, never below the minimum), picks where
	to evacuate to at level 3, and tells every machine.
*/
if (toUpper _type == "SET") exitWith
{
	_params params [["_townId", "", [""]], ["_level", 0, [0]], ["_reason", "", [""]]];

	private _town = ["Get", [_townId]] call SAEF_CIVP_fnc_Town;
	if ((count _town) == 0) exitWith
	{
		[_scriptTag, 2, ["[SET] No town [%1]", _townId]] call RS_fnc_LoggingHelper;
	};

	private _minimum = ["GetSetting", ["minimumThreat", 0]] call SAEF_CIVP_fnc_Manager;
	private _old = _town get "threat";
	private _new = ((round _level) max _minimum) min 4;
	if (_new == _old) exitWith {};

	_town set ["threat", _new];
	if (_new >= 2) then { ["Activate", [_townId]] call SAEF_CIVP_fnc_Insurgency };
	if (_new == 3) then
	{
		_town set ["evacuateTo", ["EvacuationTarget", [_townId]] call SAEF_CIVP_fnc_Threat];
	};

	[_scriptTag, 3, ["[SET] %1: threat %2 -> %3 (%4)", _townId, _old, _new, _reason]] call RS_fnc_LoggingHelper;
	["PublishState"] call SAEF_CIVP_fnc_Power;
	["SAEF_CIVP_ThreatChanged", [_townId, _old, _new]] call CBA_fnc_globalEvent;
};

/*
	-----------
	-- DECAY --
	-----------

	Owner, every tick. Drops each town one level after 10 quiet minutes.
*/
if (toUpper _type == "DECAY") exitWith
{
	private _minimum = ["GetSetting", ["minimumThreat", 0]] call SAEF_CIVP_fnc_Manager;

	{
		if ((_y get "threat") > _minimum && { (time - (_y getOrDefault ["lastIncident", 0])) >= _quietSeconds }) then
		{
			_y set ["lastIncident", time];
			["Set", [_x, (_y get "threat") - 1, "quiet"]] call SAEF_CIVP_fnc_Threat;
		};
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);
};

/*
	-----------------
	-- CHECKCOMBAT --
	-----------------

	Owner, every 30 seconds. AI groups (not led by players) in combat inside an active town: one side
	raises it to 2, two or more sides to 4. Either counts as an incident, so the town doesn't calm down
	while the fight goes on.
*/
if (toUpper _type == "CHECKCOMBAT") exitWith
{
	_params params [["_townIds", [], [[]]]];

	private _areas = createHashMapFromArray (missionNamespace getVariable ["SAEF_CIVP_TownAreas", []]);
	private _fighting = allGroups select {
		private _leader = leader _x;
		alive _leader && { !(isPlayer _leader) } && { (side _x) != civilian } && { (behaviour _leader) == "COMBAT" }
	};
	if (_fighting isEqualTo []) exitWith {};

	{
		private _area = _areas getOrDefault [_x, []];
		if (_area isNotEqualTo []) then
		{
			private _sides = [];
			{ _sides pushBackUnique (side _x) } forEach (_fighting select { (getPosASL (leader _x)) inArea _area });

			if (_sides isNotEqualTo []) then
			{
				private _town = ["Get", [_x]] call SAEF_CIVP_fnc_Town;
				_town set ["lastIncident", time];
				["Raise", [_x, [2, 4] select ((count _sides) > 1), "combat"]] call SAEF_CIVP_fnc_Threat;
			};
		};
	} forEach _townIds;
};

/*
	----------------------
	-- EVACUATIONTARGET --
	----------------------

	Returns where the town's residents flee to (ASL): the nearest other town below threat 3, or 2 km away
	from the town when there is none.
*/
if (toUpper _type == "EVACUATIONTARGET") exitWith
{
	_params params [["_townId", "", [""]]];

	private _towns = ["GetAll"] call SAEF_CIVP_fnc_Town;
	private _centre = ((_towns get _townId) get "area") select 0;

	private _target = [];
	private _nearest = 1e10;
	{
		private _otherCentre = (_y get "area") select 0;
		private _distance = _centre distance2D _otherCentre;
		if (_x != _townId && { (_y get "threat") < 3 } && { _distance < _nearest }) then
		{
			_nearest = _distance;
			_target = _otherCentre;
		};
	} forEach _towns;

	if (_target isEqualTo []) then
	{
		_target = AGLToASL (_centre getPos [2000, random 360]);
	};

	_target
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
