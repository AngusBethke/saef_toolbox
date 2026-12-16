/**
	@namespace SAEF_CIVP
	@class Agent
	@method SAEF_CIVP_fnc_Agent
	@file fn_Agent.sqf
	@summary Civilian agents: Materialise, Dematerialise, Get, GetAll

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```private _agent = ["Materialise", [_residentId]] call SAEF_CIVP_fnc_Agent;```
**/

/*
	fn_Agent.sqf

	Description:
		Turns resident records into agents and back, on the owner (sympathisers become AI units instead,
		see SAEF_CIVP_fnc_Insurgency). SAEF_CIVP_Agents maps resident id to
		agent. Agents are created out of sight, in a building of the place the resident is at, and are
		only removed when no player is close or looking, unless forced (a resident who walked indoors).

		Agent variables:
			SAEF_CIVP_ResidentId	the resident id
			SAEF_CIVP_Behaviour		the behaviour's state (SAEF_CIVP_fnc_Behaviour)

		Shots fired near an agent make its resident panic (SAEF_CIVP_fnc_Resident Panic): it hides, then
		stays indoors.

		Events (CBA, raised on the server):
			SAEF_CIVP_CivilianKilled	[agent, killer, instigator, town id]

	How to Call:
		["Materialise", [_residentId]] call SAEF_CIVP_fnc_Agent;
		["Dematerialise", [_residentId, false]] call SAEF_CIVP_fnc_Agent;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Agent";

/*
	------------
	-- GETALL --
	------------

	Returns the HashMap of resident id to agent on this machine.
*/
if (toUpper _type == "GETALL") exitWith
{
	private _agents = missionNamespace getVariable ["SAEF_CIVP_Agents", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Agents", _agents];
	_agents
};

/*
	---------
	-- GET --
	---------

	Returns the resident's agent, or objNull.
*/
if (toUpper _type == "GET") exitWith
{
	_params params [["_id", "", [""]]];

	(["GetAll"] call SAEF_CIVP_fnc_Agent) getOrDefault [_id, objNull]
};

/*
	------------
	-- HIDDEN --
	------------

	True when no player is within the given distance of the position (ASL) and none within 300 m can see it.
*/
if (toUpper _type == "HIDDEN") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_minimumDistance", 20, [0]], ["_ignore", objNull, [objNull]]];

	private _eye = _position vectorAdd [0, 0, 1.5];
	private _seenBy = (["GetTrue", [false, true]] call RS_PLYR_fnc_Players) findIf {
		private _distance = _x distance _position;
		_distance < _minimumDistance
			|| { _distance < 300 && { ([vehicle _x, "VIEW", _ignore] checkVisibility [eyePos _x, _eye]) > 0.2 } }
	};
	_seenBy < 0
};

/*
	-----------------
	-- MATERIALISE --
	-----------------

	Creates the resident's agent out of sight, at a building position of its activity's place, or of its
	home. Returns the agent, or objNull when the resident isn't alive or no spot is hidden.
*/
if (toUpper _type == "MATERIALISE") exitWith
{
	_params params [["_id", "", [""]]];

	private _resident = ["Get", [_id]] call SAEF_CIVP_fnc_Resident;
	if ((count _resident) == 0 || { (_resident get "state") != "alive" }) exitWith { objNull };

	private _existing = ["Get", [_id]] call SAEF_CIVP_fnc_Agent;
	if (alive _existing) exitWith { _existing };

	(["Activity", [_resident]] call SAEF_CIVP_fnc_Resident) params ["", "_place"];

	// Building positions (inside, out of sight) first, then the place itself
	private _candidates = [];
	{
		private _building = _x get "building";
		if (!isNull _building) then { _candidates append ((_building buildingPos -1) apply { AGLToASL _x }) };
	} forEach [_place, _resident get "home"];
	_candidates = _candidates call BIS_fnc_arrayShuffle;
	_candidates pushBack (_place get "position");

	private _spawnIndex = _candidates findIf { ["Hidden", [_x, 20]] call SAEF_CIVP_fnc_Agent };
	if (_spawnIndex < 0) exitWith { objNull };
	private _spawnPosition = _candidates select _spawnIndex;

	// Sympathisers are AI units, so saef_insurgency can arm them and take them over
	private _agent = objNull;
	if (_resident getOrDefault ["insurgent", false]) then
	{
		private _group = createGroup [civilian, true];
		_agent = _group createUnit [_resident get "unitClass", ASLToAGL _spawnPosition, [], 0, "CAN_COLLIDE"];
		_group setBehaviourStrong "CARELESS";
		_group setCombatMode "BLUE";
		["Arm", [_agent]] call SAEF_CIVP_fnc_Insurgency;
	}
	else
	{
		_agent = createAgent [_resident get "unitClass", ASLToAGL _spawnPosition, [], 0, "CAN_COLLIDE"];
	};
	_agent setPosASL _spawnPosition;
	_agent setDir (random 360);
	_agent forceWalk true;
	_agent setUnitPos "UP";
	_agent setVariable ["SAEF_CIVP_ResidentId", _id, true];

	_agent addEventHandler ["Killed", {
		params ["_unit", "_killer", "_instigator"];
		private _residentId = _unit getVariable ["SAEF_CIVP_ResidentId", ""];
		private _resident = ["Get", [_residentId]] call SAEF_CIVP_fnc_Resident;

		// A sympathiser who took up arms died as an insurgent, not as a civilian
		if ((_resident getOrDefault ["state", ""]) == "insurgent") exitWith {};

		private _townId = _resident getOrDefault ["town", ""];

		(["GetAll"] call SAEF_CIVP_fnc_Agent) deleteAt _residentId;
		["Lose", [_residentId, "dead"]] call SAEF_CIVP_fnc_Resident;

		["SAEF_CIVP_CivilianKilled", [_unit, _killer, _instigator, _townId]] call CBA_fnc_serverEvent;
	}];

	// Shots close by: run for cover, then stay in (SAEF_CIVP_fnc_Behaviour, SAEF_CIVP_fnc_Resident)
	_agent addEventHandler ["FiredNear", {
		params ["_unit"];
		["Panic", [_unit getVariable ["SAEF_CIVP_ResidentId", ""]]] call SAEF_CIVP_fnc_Resident;
	}];

	(["GetAll"] call SAEF_CIVP_fnc_Agent) set [_id, _agent];
	["AddToZeus", [[_agent]]] call SAEF_CIVP_fnc_Manager;
	_agent
};

/*
	-------------------
	-- DEMATERIALISE --
	-------------------

	Deletes the resident's agent. Unless forced, only when no player is within 30 m
	or looking at it, or every player is beyond spawn range. Returns true when the agent is gone.
*/
if (toUpper _type == "DEMATERIALISE") exitWith
{
	_params params [["_id", "", [""]], ["_force", false, [false]]];

	private _agents = ["GetAll"] call SAEF_CIVP_fnc_Agent;
	private _agent = _agents getOrDefault [_id, objNull];
	if (!alive _agent) exitWith { _agents deleteAt _id; true };

	private _position = getPosASL _agent;
	if (!_force) then
	{
		private _farRange = (["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager) + 150;
		private _far = ((["GetTrue", [false, true]] call RS_PLYR_fnc_Players) findIf { (_x distance _position) < _farRange }) < 0;
		_force = _far || { ["Hidden", [_position, 30, _agent]] call SAEF_CIVP_fnc_Agent };
	};
	if (!_force) exitWith { false };

	_agents deleteAt _id;
	deleteVehicle _agent;
	true
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
