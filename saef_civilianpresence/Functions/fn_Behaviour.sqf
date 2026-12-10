/**
	@namespace SAEF_CIVP
	@class Behaviour
	@method SAEF_CIVP_fnc_Behaviour
	@file fn_Behaviour.sqf
	@summary Steps a civilian agent's behaviour each tick: Update, NewTarget, NearestShelter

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

		Walk radius around the place: work 15 m, leisure 20 m, visit 10 m, home 10 m, evacuate 30 m.

		Threat (SAEF_CIVP_fnc_Threat): from level 2 agents run. Shots fired within about 70 m (the
		resident's panicUntil, SAEF_CIVP_fnc_Resident Panic) or level 4 send them into the nearest building
		with a door, where they go inside; the resident then stays indoors until the panic passes.
		Evacuating agents walk to the evacuation target and are gone for good once no player is within
		spawn range, or once they reach it out of sight. One with a parked household car walks to it, gets
		in and drives off instead (SAEF_CIVP_fnc_Vehicle).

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
private _walkRadius = createHashMapFromArray [["work", 15], ["leisure", 20], ["visit", 10], ["home", 10], ["evacuate", 30]];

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
	--------------------
	-- NEARESTSHELTER --
	--------------------

	Returns the nearest building within 60 m that has a door, or objNull.
*/
if (toUpper _type == "NEARESTSHELTER") exitWith
{
	_params params [["_agent", objNull, [objNull]]];

	private _buildings = (nearestObjects [_agent, ["House"], 60]) select { (_x buildingExit 0) isNotEqualTo [0, 0, 0] };
	_buildings param [0, objNull]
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
	private _threat = (["Get", [_resident get "town"]] call SAEF_CIVP_fnc_Town) getOrDefault ["threat", 0];

	private _state = _agent getVariable ["SAEF_CIVP_Behaviour", createHashMap];
	_agent setVariable ["SAEF_CIVP_Behaviour", _state];

	// Civilians stay on their feet, even under fire (setUnitPos isn't documented for agents, so check)
	if ((stance _agent) in ["PRONE", "CROUCH"]) then
	{
		_agent setUnitPos "UP";
		_agent playActionNow "PlayerStand";
	};

	// Shots close by or a warzone: into the nearest building. Running whenever it isn't safe.
	private _panicking = (_resident getOrDefault ["panicUntil", 0]) > time;
	if ((_panicking || { _threat >= 4 }) && { _activity != "evacuate" }) then { _activity = "hide" };

	private _running = _panicking || { _threat >= 2 };
	_agent forceWalk !_running;
	_agent forceSpeed ([-1, _agent getSpeed "FAST"] select _running);

	// Evacuating with a household car: walk to it, get in, drive off (SAEF_CIVP_fnc_Vehicle)
	private _car = objNull;
	if (_activity == "evacuate") then
	{
		_car = ["HouseholdCar", [_resident]] call SAEF_CIVP_fnc_Vehicle;
		if (!isNull _car) then { _activity = "toCar" };
	};

	if (_activity == "toCar" && { (vehicle _agent) isEqualTo _car }) exitWith
	{
		["StartDriving", [_id, _car, _place get "position"]] call SAEF_CIVP_fnc_Vehicle;
	};

	private _goingIn = _activity in ["sleep", "indoors", "hide"];
	private _placePosition = [_place get "position", getPosASL _car] select (_activity == "toCar");
	if (_goingIn) then
	{
		if (_activity == "hide" && { (_state getOrDefault ["activity", ""]) == "hide" }) exitWith
		{
			_placePosition = _state get "place";
		};

		// Head for the door of home, or of the nearest building when hiding
		private _building = (_resident get "home") get "building";
		if (_activity == "hide") then
		{
			private _shelter = ["NearestShelter", [_agent]] call SAEF_CIVP_fnc_Behaviour;
			if (!isNull _shelter) then { _building = _shelter };
		};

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
		["NewTarget", [_agent, _state, [_walkRadius getOrDefault [_activity, 10], 0] select (_goingIn || { _activity == "toCar" })]] call SAEF_CIVP_fnc_Behaviour;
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

	// At the car: get in (the action plays the animation; after two tries it just sits in)
	if (_activity == "toCar") exitWith
	{
		if (_distance < 6) then
		{
			private _tries = (_state getOrDefault ["getInTries", 0]) + 1;
			_state set ["getInTries", _tries];
			if (_tries > 2) then { _agent moveInDriver _car } else { _agent action ["GetInDriver", _car] };
		};
	};

	// Evacuating: gone for good once beyond every player's spawn range, or out of sight at the target
	if (_activity == "evacuate") exitWith
	{
		private _range = ["GetSetting", ["spawnRange", 600]] call SAEF_CIVP_fnc_Manager;
		private _nearPlayer = ((["GetTrue", [false, true]] call RS_PLYR_fnc_Players) findIf { (_x distance _agent) < _range }) >= 0;

		if (!_nearPlayer) exitWith
		{
			["Dematerialise", [_id, true]] call SAEF_CIVP_fnc_Agent;
			["Lose", [_id, "evacuated"]] call SAEF_CIVP_fnc_Resident;
		};

		if (_distance < 30 || { _stuck }) then
		{
			if (["Dematerialise", [_id, false]] call SAEF_CIVP_fnc_Agent) exitWith
			{
				["Lose", [_id, "evacuated"]] call SAEF_CIVP_fnc_Resident;
			};

			// Stuck in plain sight: try another way out
			if (_stuck) then { ["NewTarget", [_agent, _state, _walkRadius get "evacuate"]] call SAEF_CIVP_fnc_Behaviour };
		};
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
