/**
	@namespace SAEF_CIVP
	@class Behaviour
	@method SAEF_CIVP_fnc_Behaviour
	@file fn_Behaviour.sqf
	@summary Steps a civilian agent's behaviour each tick: Update, NewTarget

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Update", [_residentId]] call SAEF_CIVP_fnc_Behaviour;```
**/

/*
	fn_Behaviour.sqf

	Description:
		Called by the manager's tick (every 5 seconds) for every agent. The agent walks to a point near
		its activity's place, stands there a while, then picks another point. When the resident's
		activity moves indoors (bedtime, rain, curfew), the agent walks home and goes inside.

		Walk radius around the place: work 15 m, leisure 20 m, visit 10 m, home 10 m.

		State, on the agent as SAEF_CIVP_Behaviour, a HashMap:
			activity	the activity the target was picked for
			place		the position of that activity's place
			target		where the agent is walking to (AGL)
			idleUntil	the time the agent stands until, 0 while walking
			lastPosition, stuckTicks	to pick a new target when the agent can't get anywhere

	How to Call:
		["Update", [_residentId]] call SAEF_CIVP_fnc_Behaviour;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Behaviour";
private _walkRadius = createHashMapFromArray [["work", 15], ["leisure", 20], ["visit", 10], ["home", 10]];

/*
	---------------
	-- NEWTARGET --
	---------------

	Sends the agent to a new point near the place and returns it (AGL).
*/
if (toUpper _type == "NEWTARGET") exitWith
{
	_params params [["_agent", objNull, [objNull]], ["_state", createHashMap, [createHashMap]], ["_radius", 10, [0]]];

	private _target = (ASLToAGL (_state get "place")) getPos [random _radius, random 360];
	_target set [2, 0];

	_agent setDestination [_target, "LEADER PLANNED", true];
	_state set ["target", _target];
	_state set ["idleUntil", 0];
	_state set ["stuckTicks", 0];
	_target
};

/*
	------------
	-- UPDATE --
	------------

	Steps the resident's agent once.
*/
if (toUpper _type == "UPDATE") exitWith
{
	_params params [["_id", "", [""]]];

	private _agent = ["Get", [_id]] call SAEF_CIVP_fnc_Agent;
	if (!alive _agent) exitWith {};

	private _resident = ["Get", [_id]] call SAEF_CIVP_fnc_Resident;
	(["Activity", [_resident]] call SAEF_CIVP_fnc_Resident) params ["_activity", "_place"];

	private _state = _agent getVariable ["SAEF_CIVP_Behaviour", createHashMap];
	_agent setVariable ["SAEF_CIVP_Behaviour", _state];

	private _goingIn = _activity in ["sleep", "indoors"];
	private _placePosition = _place get "position";
	if (_goingIn) then
	{
		// Head for the home's door when it has one
		private _building = (_resident get "home") get "building";
		if (!isNull _building) then
		{
			private _exit = _building buildingExit 0;
			if (_exit isNotEqualTo [0, 0, 0]) then { _placePosition = AGLToASL _exit };
		};
	};

	if ((_state getOrDefault ["activity", ""]) != _activity || { (_state getOrDefault ["place", []]) isNotEqualTo _placePosition }) then
	{
		_state set ["activity", _activity];
		_state set ["place", _placePosition];
		["NewTarget", [_agent, _state, [_walkRadius getOrDefault [_activity, 10], 0] select _goingIn]] call SAEF_CIVP_fnc_Behaviour;
	};

	private _distance = _agent distance2D (_state get "target");

	// Count the ticks the agent hasn't moved while it should be walking
	private _idleUntil = _state getOrDefault ["idleUntil", 0];
	private _moved = _agent distance2D (_state getOrDefault ["lastPosition", [0, 0, 0]]);
	_state set ["lastPosition", getPosASL _agent];
	_state set ["stuckTicks", [0, (_state getOrDefault ["stuckTicks", 0]) + 1] select (_moved < 0.5 && { _idleUntil == 0 })];
	private _stuck = (_state get "stuckTicks") >= 3;

	// Going in: at the door it goes inside; when it can't reach the door it goes once nobody sees it
	if (_goingIn) exitWith
	{
		if (_distance < 4) exitWith { ["Dematerialise", [_id, true]] call SAEF_CIVP_fnc_Agent };
		if (_stuck) then { ["Dematerialise", [_id, false]] call SAEF_CIVP_fnc_Agent };
	};

	if (_idleUntil > 0) exitWith
	{
		if (time >= _idleUntil) then
		{
			["NewTarget", [_agent, _state, _walkRadius getOrDefault [_activity, 10]]] call SAEF_CIVP_fnc_Behaviour;
		};
	};

	if (_distance < 3) exitWith
	{
		_state set ["idleUntil", time + 20 + random 70];
		_agent setDir (random 360);
	};

	// Not getting anywhere for three ticks: try another point
	if (_stuck) then
	{
		["NewTarget", [_agent, _state, _walkRadius getOrDefault [_activity, 10]]] call SAEF_CIVP_fnc_Behaviour;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
