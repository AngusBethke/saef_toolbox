/**
	@namespace SAEF_CIVP
	@class Resident
	@method SAEF_CIVP_fnc_Resident
	@file fn_Resident.sqf
	@summary Resident records and their daily schedule: Populate, Get, GetAll, GetByTown, Activity, Panic, Lose, LoseMany, MarkLost, Random, Hash

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```(["Activity", [_resident]] call SAEF_CIVP_fnc_Resident) params ["_activity", "_place"];```
**/

/*
	fn_Resident.sqf

	Description:
		Owns the resident records in SAEF_CIVP_Residents (resident id to HashMap). Every home holds as many
		residents as its Residents attribute. A resident is only a record until a player comes near; the
		manager then materialises it as an agent (SAEF_CIVP_fnc_Agent).

			id			"<town id>|<home index>|<resident index>", the same on every machine
			town		the town id
			home		the home's place record
			workplace	a workplace's place record, or an empty HashMap for residents without work
			unitClass	the civilian's unit class
			wake		the hour the resident gets up (5 to 8)
			bedtime		the hour the resident goes to bed (21 to 25, so 24.5 is 00:30)
			seed		the resident's own random seed, from the home's position
			insurgent	a sympathiser (SAEF_CIVP_fnc_Insurgency), only with Integrate Insurgency
			state		"alive", "driving", "dead", "evacuated" or "insurgent"
			panicUntil	shots were fired near its agent: it stays indoors until this time (Panic)

		SAEF_CIVP_ResidentsByTown maps a town id to its resident records, and every home keeps the ids of
		its residents (residentIds), so nothing has to walk the whole map.

		Everything random comes from the resident's seed, so the server builds the same residents as the
		headless client did and can take over when it leaves. Daily choices come from the seed and the
		current half hour, so a resident's plan holds for that half hour.

		Activities:
			sleep		between bedtime and wake, at home, not materialised
			indoors		inside (rain, night, curfew, threat, panic or just staying in), not materialised
			work		during work hours, around the workplace
			home		outside around the home
			leisure		around an open leisure place in the town
			visit		around another home in the town
			evacuate	threat 3: walking out to the town's evacuation target (place kind "evacuate")

		The server keeps the residents who died or left (SAEF_CIVP_Lost) so a failover doesn't bring
		them back.

	How to Call:
		["Populate"] call SAEF_CIVP_fnc_Resident;
		["Activity", [_resident]] call SAEF_CIVP_fnc_Resident;
		["Lose", [_residentId, "dead"]] call SAEF_CIVP_fnc_Resident;		// owner
		["LoseMany", [_residentIds, "evacuated"]] call SAEF_CIVP_fnc_Resident;	// owner
		["Panic", [_residentId]] call SAEF_CIVP_fnc_Resident;			// owner
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Resident";
private _modulus = 65537;
private _panicSeconds = 300;

/*
	------------
	-- RANDOM --
	------------

	A small deterministic generator (the ZX81 LCG, exact in Arma's floats). Returns [value 0-1, next seed].
*/
if (toUpper _type == "RANDOM") exitWith
{
	_params params [["_seed", 1, [0]]];

	private _next = ((floor (abs _seed)) * 75 + 74) mod _modulus;
	[_next / _modulus, _next]
};

/*
	----------
	-- HASH --
	----------

	Mixes a seed with small whole numbers (below 300: a half hour, a day, a month) into a new seed for
	Random. Each value moves the seed by a large step (about 65537 / golden ratio) and the sum is squared
	modulo 65537, so neighbouring half hours or days give unrelated rolls. Every product stays at or below
	2^24, so it is exact in Arma's floats.
*/
if (toUpper _type == "HASH") exitWith
{
	_params params [["_seed", 0, [0]], ["_values", [], [[]]]];

	private _steps = [40503, 25013, 52489];
	private _hash = (floor (abs _seed)) mod _modulus;
	{
		_hash = (_hash + (((floor (abs _x)) * (_steps select (_forEachIndex mod (count _steps)))) mod _modulus)) mod _modulus;
	} forEach _values;

	// _hash squared modulo 65537, with the multiplier split in two so no product passes 2^24
	private _high = floor (_hash / 256);
	private _low = _hash mod 256;
	private _product = ((((_hash * _high) mod _modulus) * 256) mod _modulus + ((_hash * _low) mod _modulus)) mod _modulus;
	_product
};

/*
	---------
	-- GET --
	---------

	Returns the resident's record, or an empty HashMap when there is no such resident.
*/
if (toUpper _type == "GET") exitWith
{
	_params params [["_id", "", [""]]];

	(["GetAll"] call SAEF_CIVP_fnc_Resident) getOrDefault [_id, createHashMap]
};

/*
	------------
	-- GETALL --
	------------

	Returns the HashMap of every resident record.
*/
if (toUpper _type == "GETALL") exitWith
{
	missionNamespace getVariable ["SAEF_CIVP_Residents", createHashMap]
};

/*
	---------------
	-- GETBYTOWN --
	---------------

	Returns the town's resident records (dead and gone ones included), or an empty array.
*/
if (toUpper _type == "GETBYTOWN") exitWith
{
	_params params [["_townId", "", [""]]];

	(missionNamespace getVariable ["SAEF_CIVP_ResidentsByTown", createHashMap]) getOrDefault [_townId, []]
};

/*
	--------------
	-- POPULATE --
	--------------

	Builds the residents of every town from its homes and gives them work, bedtimes and a unit class.
	Residents the server knows are dead or gone stay that way. Returns the number of residents.
*/
if (toUpper _type == "POPULATE") exitWith
{
	private _terrain = ["GetTerrain"] call SAEF_CIVP_fnc_Config;
	private _population = ["GetSetting", ["population", ""]] call SAEF_CIVP_fnc_Manager;
	if (_population == "") then { _population = _terrain getOrDefault ["population", "Default"] };
	private _unitClasses = ["GetPopulation", [_population]] call SAEF_CIVP_fnc_Config;

	private _lost = missionNamespace getVariable ["SAEF_CIVP_Lost", createHashMap];
	private _residents = createHashMap;
	private _byTown = createHashMap;

	{
		private _townId = _x;
		private _town = _y;
		private _townResidents = [];
		_byTown set [_townId, _townResidents];

		// One entry per free job, in workplace order, handed out to the residents who work
		private _jobs = [];
		{
			private _workplace = _x;
			for "_i" from 1 to (_workplace get "workers") do { _jobs pushBack _workplace };
		} forEach (_town get "workplaces");

		{
			private _home = _x;
			private _homeIndex = _forEachIndex;
			(_home get "position") params ["_x0", "_y0"];

			// What the household has: a TV, a radio, a dog
			private _homeSeed = ((floor _x0) * 3 + (floor _y0) * 5) mod 65537;
			{
				(["Random", [_homeSeed]] call SAEF_CIVP_fnc_Resident) params ["_value", "_next"];
				_home set [_x select 0, _value < (_x select 1)];
				_homeSeed = _next;
			} forEach [["tv", 0.5], ["radio", 0.3], ["dog", 0.15]];
			_home set ["residentIds", []];

			for "_i" from 0 to ((_home get "residents") - 1) do
			{
				private _id = format ["%1|%2|%3", _townId, _homeIndex, _i];
				private _seed = ((floor _x0) * 7 + (floor _y0) * 13 + _i * 101) mod 65537;

				private _rolls = [];
				for "_r" from 1 to 5 do
				{
					(["Random", [_seed]] call SAEF_CIVP_fnc_Resident) params ["_value", "_next"];
					_rolls pushBack _value;
					_seed = _next;
				};
				_rolls params ["_workRoll", "_wakeRoll", "_bedRoll", "_classRoll", "_sympathiserRoll"];

				private _workplace = createHashMap;
				if (_workRoll < 0.7 && { _jobs isNotEqualTo [] }) then { _workplace = _jobs deleteAt 0 };

				// The household's lights stay on until its last resident goes to bed
				_home set ["lightsOff", (_home getOrDefault ["lightsOff", 0]) max (21 + 4 * _bedRoll)];
				_home set ["wakeHour", (_home getOrDefault ["wakeHour", 24]) min (5 + 3 * _wakeRoll)];

				private _resident = createHashMapFromArray [
					["id", _id],
					["town", _townId],
					["home", _home],
					["workplace", _workplace],
					["unitClass", _unitClasses select (floor (_classRoll * (count _unitClasses)) min ((count _unitClasses) - 1))],
					["wake", 5 + 3 * _wakeRoll],
					["bedtime", 21 + 4 * _bedRoll],
					["seed", _seed],
					["insurgent", ["IsSympathiser", [_sympathiserRoll]] call SAEF_CIVP_fnc_Insurgency],
					["state", _lost getOrDefault [_id, "alive"]]
				];
				_residents set [_id, _resident];
				_townResidents pushBack _resident;
				(_home get "residentIds") pushBack _id;
			};
		} forEach (_town get "homes");
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);

	missionNamespace setVariable ["SAEF_CIVP_Residents", _residents];
	missionNamespace setVariable ["SAEF_CIVP_ResidentsByTown", _byTown];

	[_scriptTag, 0, ["[POPULATE] %1 residents from population %2 (%3 unit classes)", count _residents, _population, count _unitClasses]]
		call RS_fnc_LoggingHelper;

	count _residents
};

/*
	--------------
	-- ACTIVITY --
	--------------

	Returns [activity, place] for the resident at the current time: what the resident is doing and the
	place record it is doing it at.
*/
if (toUpper _type == "ACTIVITY") exitWith
{
	_params params [["_resident", createHashMap, [createHashMap]]];

	private _home = _resident get "home";
	private _town = ["Get", [_resident get "town"]] call SAEF_CIVP_fnc_Town;
	private _hour = dayTime;

	// True when the hour lies in [start, end), wrapping past midnight
	private _inHours = {
		params ["_hour", "_start", "_end"];
		if (_start <= _end) then { _hour >= _start && { _hour < _end } } else { _hour >= _start || { _hour < _end } }
	};

	// Threat first (SAEF_CIVP_fnc_Threat): an evacuation wakes everyone, a warzone or shelter keeps them in
	private _threat = _town getOrDefault ["threat", 0];
	if (_threat == 3) exitWith
	{
		private _target = _town getOrDefault ["evacuateTo", []];
		if (_target isEqualTo []) then
		{
			_target = ["EvacuationTarget", [_resident get "town"]] call SAEF_CIVP_fnc_Threat;
			_town set ["evacuateTo", _target];
		};
		["evacuate", createHashMapFromArray [["kind", "evacuate"], ["building", objNull], ["position", _target]]]
	};
	if (_threat >= 2) exitWith { ["indoors", _home] };

	// Shots close by: indoors until the panic passes, so the agent isn't materialised again straight away
	if ((_resident getOrDefault ["panicUntil", 0]) > time) exitWith { ["indoors", _home] };

	// Asleep outside [wake, bedtime); bedtime can lie past midnight
	private _awakeHour = [_hour, _hour + 24] select (_hour < (_resident get "wake"));
	if (_awakeHour >= (_resident get "bedtime")) exitWith { ["sleep", _home] };

	if (_threat == 1 && { [_hour, (_town get "curfew") select 0, (_town get "curfew") select 1] call _inHours }) exitWith { ["indoors", _home] };

	// This half hour's rolls, the same for the whole half hour and unrelated to the next one's
	private _slotSeed = ["Hash", [_resident get "seed", [floor (_hour * 2), date select 2, date select 1]]] call SAEF_CIVP_fnc_Resident;
	(["Random", [_slotSeed]] call SAEF_CIVP_fnc_Resident) params ["_outRoll", "_seed1"];
	(["Random", [_seed1]] call SAEF_CIVP_fnc_Resident) params ["_choiceRoll", "_seed2"];
	(["Random", [_seed2]] call SAEF_CIVP_fnc_Resident) params ["_placeRoll"];

	// Rain and the dark keep people inside
	private _outChance = 0.8 - (rain * 0.6);
	if (_hour >= 21 || { _hour < 6 }) then { _outChance = _outChance * 0.25 };

	if (_outRoll >= _outChance) exitWith { ["indoors", _home] };

	private _workplace = _resident get "workplace";
	private _working = false;
	if ((count _workplace) > 0) then
	{
		private _work = _town get "work";
		private _open = _workplace get "open";
		private _close = _workplace get "close";
		if (_open < 0 || { _close < 0 }) then { _open = _work select 0; _close = _work select 1 };
		_working = [_hour, _open, _close] call _inHours;
	};
	if (_working) exitWith { ["work", _workplace] };

	private _openLeisure = (_town get "leisure") select { [_hour, _x get "open", _x get "close"] call _inHours };
	private _homes = _town get "homes";

	if (_choiceRoll < 0.3 && { _openLeisure isNotEqualTo [] }) exitWith
	{
		["leisure", _openLeisure select (floor (_placeRoll * (count _openLeisure)) min ((count _openLeisure) - 1))]
	};

	if (_choiceRoll < 0.45 && { (count _homes) > 1 }) exitWith
	{
		["visit", _homes select (floor (_placeRoll * (count _homes)) min ((count _homes) - 1))]
	};

	["home", _home]
};

/*
	-----------
	-- PANIC --
	-----------

	Owner. Shots were fired near the resident's agent: it hides and then stays indoors for a while.
*/
if (toUpper _type == "PANIC") exitWith
{
	_params params [["_id", "", [""]]];

	private _resident = ["Get", [_id]] call SAEF_CIVP_fnc_Resident;
	if ((count _resident) > 0) then { _resident set ["panicUntil", time + _panicSeconds] };
};

/*
	----------
	-- LOSE --
	----------

	Owner. A resident died or left: updates its record here and tells the server, which keeps it.
*/
if (toUpper _type == "LOSE") exitWith
{
	_params params [["_id", "", [""]], ["_state", "dead", [""]]];

	["LoseMany", [[_id], _state]] call SAEF_CIVP_fnc_Resident;
};

/*
	--------------
	-- LOSEMANY --
	--------------

	Owner. Several residents died or left in the same way: one message to the server for all of them.
*/
if (toUpper _type == "LOSEMANY") exitWith
{
	_params params [["_ids", [], [[]]], ["_state", "dead", [""]]];

	if (_ids isEqualTo []) exitWith {};

	["MarkLost", [_ids, _state]] call SAEF_CIVP_fnc_Resident;
	if (!isServer) then { ["MarkLost", [_ids, _state]] remoteExecCall ["SAEF_CIVP_fnc_Resident", 2] };
};

/*
	--------------
	-- MARKLOST --
	--------------

	Records that residents died or left (one id or an array of ids). On the server they are kept for
	failover; on the owner it updates their records.
*/
if (toUpper _type == "MARKLOST") exitWith
{
	_params params [["_ids", [], ["", []]], ["_state", "dead", [""]]];

	if (_ids isEqualType "") then { _ids = [_ids] };

	private _lost = missionNamespace getVariable ["SAEF_CIVP_Lost", createHashMap];
	{
		if (isServer) then { _lost set [_x, _state] };

		private _resident = ["Get", [_x]] call SAEF_CIVP_fnc_Resident;
		if ((count _resident) > 0) then { _resident set ["state", _state] };
	} forEach _ids;
	if (isServer) then { missionNamespace setVariable ["SAEF_CIVP_Lost", _lost] };
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
