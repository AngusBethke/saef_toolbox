/**
	@namespace SAEF_CIVP
	@class Ambience
	@method SAEF_CIVP_fnc_Ambience
	@file fn_Ambience.sqf
	@summary Town ambience: house lights, TVs, radios, street lamps and dogs

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Start"] spawn SAEF_CIVP_fnc_Ambience;```
**/

/*
	fn_Ambience.sqf

	Description:
		Lights, TVs and radios are local, so every player's machine runs its own ambience for the towns
		near its camera, from household data it asks the owner for (SendHouseholds, refreshed every
		minute), the published town state (SAEF_CIVP_TownState, [threat, powered]) and the power zones
		(SAEF_CIVP_fnc_Power GetZones):

			house lights	on while the household is awake and it is dark; each household goes to bed at
							its own time (its latest resident's bedtime), so lights go out one by one
			TVs				a flickering blue light in the evening until bedtime, in some households
			radios			music or chatter during the day within 40 m, in some households
			street lamps	belong to the power stations: when a station's power changes, the lamps in its
							supply area follow the power where each one stands, spreading outwards from
							the station (Lamps, SwitchLamps)

		A house or lamp without power (SAEF_CIVP_fnc_Power IsPoweredAt) has none of these, so a station
		going down darkens its whole supply area at once, apart from what a working generator still
		covers. Nor does a town at threat 3 or more, or a household whose residents are all dead or gone.

		Dogs are agents the owner keeps near players for households with a dog (UpdateDogs); players hear
		them bark at night or when the town is uneasy.

		Sounds come from CfgSAEFCivilianPresence >> Ambience (radioSounds, tvSounds, barkSounds), keeping only
		files that exist.

	How to Call:
		["Start"] spawn SAEF_CIVP_fnc_Ambience;					// every player, from SAEF_CIVP_fnc_Events
		["UpdateDogs", [_activeTownIds]] call SAEF_CIVP_fnc_Ambience;	// owner, every tick
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Ambience";
private _maxDogs = 8;

/*
	--------------------
	-- SENDHOUSEHOLDS --
	--------------------

	Owner. Sends a town's households to a client: [building, position ASL, lightsOff, wake, tv, radio,
	occupied] each.
*/
if (toUpper _type == "SENDHOUSEHOLDS") exitWith
{
	_params params [["_townId", "", [""]], ["_clientId", 0, [0]]];

	// A household is occupied while one of its residents is still about
	private _occupied = {
		params ["_home"];
		((_home getOrDefault ["residentIds", []]) findIf {
			((["Get", [_x]] call SAEF_CIVP_fnc_Resident) getOrDefault ["state", ""]) in ["alive", "driving"]
		}) >= 0
	};

	private _households = ((["Get", [_townId]] call SAEF_CIVP_fnc_Town) getOrDefault ["homes", []]) apply {
		[
			_x get "building", _x get "position", _x getOrDefault ["lightsOff", 23], _x getOrDefault ["wakeHour", 6],
			_x getOrDefault ["tv", false], _x getOrDefault ["radio", false], [_x] call _occupied
		]
	};

	["ReceiveHouseholds", [_townId, _households]] remoteExecCall ["SAEF_CIVP_fnc_Ambience", _clientId];
};

/*
	-----------------------
	-- RECEIVEHOUSEHOLDS --
	-----------------------

	Client. Keeps a town's households.
*/
if (toUpper _type == "RECEIVEHOUSEHOLDS") exitWith
{
	_params params [["_townId", "", [""]], ["_households", [], [[]]]];

	(missionNamespace getVariable ["SAEF_CIVP_Households", createHashMap]) set [_townId, [time, _households]];
};

/*
	------------
	-- SOUNDS --
	------------

	Returns the existing sound files of an Ambience entry (radioSounds, tvSounds, barkSounds).
*/
if (toUpper _type == "SOUNDS") exitWith
{
	_params params [["_entryName", "", [""]]];

	(getArray (["GetEntry", [[["Ambience"]], _entryName]] call SAEF_CIVP_fnc_Config)) select { fileExists _x }
};

/*
	-----------
	-- START --
	-----------

	Client, spawned. Runs the ambience loop: a refresh every 10 seconds, TV flicker every half second.
*/
if (toUpper _type == "START") exitWith
{
	if (!hasInterface || { missionNamespace getVariable ["SAEF_CIVP_AmbienceRunning", false] }) exitWith {};
	missionNamespace setVariable ["SAEF_CIVP_AmbienceRunning", true];
	missionNamespace setVariable ["SAEF_CIVP_Households", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Lights", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_LampState", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Lamps", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_LampZones", []];

	// Lamps switch as soon as a station's power changes, not at the next refresh
	"SAEF_CIVP_PowerZones" addPublicVariableEventHandler { ["Lamps"] spawn SAEF_CIVP_fnc_Ambience };

	private _sounds = createHashMap;
	{ _sounds set [_x, ["Sounds", [_x]] call SAEF_CIVP_fnc_Ambience] } forEach ["radioSounds", "tvSounds", "barkSounds"];
	missionNamespace setVariable ["SAEF_CIVP_Sounds", _sounds];

	private _lastRefresh = -10;
	while { missionNamespace getVariable ["SAEF_CIVP_AmbienceRunning", false] } do
	{
		if ((time - _lastRefresh) >= 10) then
		{
			["Refresh"] call SAEF_CIVP_fnc_Ambience;
			_lastRefresh = time;
		};

		{
			_y params ["_kind", "_light"];
			if (_kind == "tv") then
			{
				_light setLightBrightness (0.04 + random 0.12);
				_light setLightColor [0.4 + random 0.2, 0.5 + random 0.2, 1];
			};
		} forEach (missionNamespace getVariable ["SAEF_CIVP_Lights", createHashMap]);

		sleep 0.5;
	};
};

/*
	-----------
	-- LAMPS --
	-----------

	Client. Street lamps are run by the power stations, not the towns: when the published zones change,
	the lamps in the supply area of every station whose power changed are switched (SwitchLamps). At
	mission start only stations that start off are visited.
*/
if (toUpper _type == "LAMPS") exitWith
{
	private _zones = ["GetZones"] call SAEF_CIVP_fnc_Power;
	private _applied = missionNamespace getVariable ["SAEF_CIVP_LampZones", []];
	if (_zones isEqualTo _applied) exitWith {};
	missionNamespace setVariable ["SAEF_CIVP_LampZones", +_zones];

	{
		_x params ["_position", "_radius", "_powered"];

		private _before = _applied findIf { (_x select 0) isEqualTo _position };
		private _wasPowered = true;
		if (_before >= 0) then { _wasPowered = (_applied select _before) select 2 };

		if (_powered isNotEqualTo _wasPowered) then
		{
			["SwitchLamps", [_position, _radius]] spawn SAEF_CIVP_fnc_Ambience;
		};
	} forEach _zones;
};

/*
	---------------
	-- HASLIGHTS --
	---------------

	Returns true when objects of the class have lights of their own (config Reflectors), such as street
	lamps, wooden poles with a lamp and fuel station roofs. Cached per class.
*/
if (toUpper _type == "HASLIGHTS") exitWith
{
	_params params [["_className", "", [""]]];

	private _known = missionNamespace getVariable "SAEF_CIVP_LightClasses";
	if (isNil "_known") then
	{
		_known = createHashMap;
		missionNamespace setVariable ["SAEF_CIVP_LightClasses", _known];
	};

	if (_className in _known) exitWith { _known get _className };

	private _hasLights = _className != "" && { (count (configFile >> "CfgVehicles" >> _className >> "Reflectors")) > 0 };
	_known set [_className, _hasLights];
	_hasLights
};

/*
	-----------------
	-- SWITCHLAMPS --
	-----------------

	Client, spawned. Switches the lamps of a station's supply area outwards from the station, one 500 m
	band every half second, so an outage (or the power coming back) spreads across the grid instead of
	happening all at once, and a map-wide station never looks up every lamp in one go. Each lamp follows
	the power where it stands at that moment (IsPoweredAt), so an overlapping working station keeps it lit.
	Lamps are street lamps and any other object with lights (HasLights: lamp poles, fuel station roofs),
	found once per 500 m cell.
*/
if (toUpper _type == "SWITCHLAMPS") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_radius", 0, [0]]];

	private _cellSize = 500;
	private _lamps = missionNamespace getVariable ["SAEF_CIVP_Lamps", createHashMap];
	private _lampState = missionNamespace getVariable ["SAEF_CIVP_LampState", createHashMap];

	_position params ["_px", "_py"];
	private _firstX = floor (((_px - _radius) max 0) / _cellSize);
	private _lastX = floor (((_px + _radius) min (worldSize - 1)) / _cellSize);
	private _firstY = floor (((_py - _radius) max 0) / _cellSize);
	private _lastY = floor (((_py + _radius) min (worldSize - 1)) / _cellSize);

	// [distance from the station, cell] for every cell that reaches into the supply area, nearest first
	private _cells = [];
	for "_cellX" from _firstX to _lastX do
	{
		for "_cellY" from _firstY to _lastY do
		{
			private _distance = [(_cellX + 0.5) * _cellSize, (_cellY + 0.5) * _cellSize] distance2D _position;
			if (_distance <= (_radius + (_cellSize * 0.71))) then { _cells pushBack [_distance, [_cellX, _cellY]] };
		};
	};
	_cells sort true;

	private _band = 0;
	{
		_x params ["_distance", "_cell"];

		if (floor (_distance / _cellSize) > _band) then
		{
			_band = floor (_distance / _cellSize);
			sleep 0.5;
		};

		private _cellKey = str _cell;
		if !(_cellKey in _lamps) then
		{
			private _cellCentre = [((_cell select 0) + 0.5) * _cellSize, ((_cell select 1) + 0.5) * _cellSize, 0];
			_lamps set [_cellKey, (nearestObjects [_cellCentre, ["Lamps_base_F", "Static"], _cellSize * 0.71, true]) select {
				(getPosWorld _x) params ["_lampX", "_lampY"];
				[floor (_lampX / _cellSize), floor (_lampY / _cellSize)] isEqualTo _cell
					&& { ["HasLights", [typeOf _x]] call SAEF_CIVP_fnc_Ambience }
			}];
		};

		private _zones = ["GetZones"] call SAEF_CIVP_fnc_Power;
		{
			private _lampPowered = ["IsPoweredAt", [getPosASL _x, _zones]] call SAEF_CIVP_fnc_Power;
			private _lampKey = str (getPosWorld _x);
			if ((_lampState getOrDefault [_lampKey, true]) isNotEqualTo _lampPowered) then
			{
				_x switchLight (["OFF", "AUTO"] select _lampPowered);
				_lampState set [_lampKey, _lampPowered];
			};
		} forEach (_lamps get _cellKey);
	} forEach _cells;
};

/*
	-------------
	-- REFRESH --
	-------------

	Client. Asks for households of nearby towns, switches street lamps with the power (Lamps), and turns
	house lights, TVs and radios on and off.
*/
if (toUpper _type == "REFRESH") exitWith
{
	private _camera = AGLToASL (positionCameraToWorld [0, 0, 0]);
	private _households = missionNamespace getVariable ["SAEF_CIVP_Households", createHashMap];
	private _townState = ["GetState"] call SAEF_CIVP_fnc_Power;
	private _zones = ["GetZones"] call SAEF_CIVP_fnc_Power;
	private _lights = missionNamespace getVariable ["SAEF_CIVP_Lights", createHashMap];
	private _sounds = missionNamespace getVariable ["SAEF_CIVP_Sounds", createHashMap];
	private _ownerId = missionNamespace getVariable ["SAEF_CIVP_OwnerId", 2];

	(date call BIS_fnc_sunriseSunsetTime) params ["_sunrise", "_sunset"];
	private _hour = dayTime;
	private _dark = _hour >= (_sunset - 0.5) || { _hour < (_sunrise + 0.5) };

	["Lamps"] call SAEF_CIVP_fnc_Ambience;

	private _wanted = createHashMap;
	{
		_x params ["_townId", "_area"];
		(_area params ["_centre", "_a", "_b"]);
		private _reach = (_a max _b) + 1000;

		if ((_camera distance2D _centre) < _reach) then
		{
			if ((time - ((_households getOrDefault [_townId, [-100]]) select 0)) > 60) then
			{
				_households set [_townId, [time, (_households getOrDefault [_townId, [0, []]]) select 1]];
				["SendHouseholds", [_townId, clientOwner]] remoteExecCall ["SAEF_CIVP_fnc_Ambience", _ownerId];
			};

			(_townState getOrDefault [_townId, [0, true]]) params ["_threat"];

			if (_threat < 3) then
			{
				{
					_x params ["_building", "_position", "_lightsOff", "_wake", "_tv", "_radio", "_occupied"];
					if (_occupied && { (_camera distance _position) < 400 } && { ["IsPoweredAt", [_position, _zones]] call SAEF_CIVP_fnc_Power }) then
					{
						private _awake = ([_hour, _hour + 24] select (_hour < _wake)) < _lightsOff;
						private _key = str _position;

						if (_awake && { _dark }) then { _wanted set [_key + "|light", ["light", _building, _position]] };
						if (_awake && { _tv } && { _hour >= 18 || { _hour < 2 } }) then { _wanted set [_key + "|tv", ["tv", _building, _position]] };

						if (_radio && { _awake } && { _threat < 2 } && { _hour >= 7 } && { _hour < 20 } && { (_camera distance _position) < 40 }) then
						{
							["Play", [_sounds getOrDefault ["radioSounds", []], _position, 40, _key + "|radio"]] call SAEF_CIVP_fnc_Ambience;
						};
					};
				} forEach ((_households getOrDefault [_townId, [0, []]]) select 1);
			};
		};
	} forEach (["GetAreas"] call SAEF_CIVP_fnc_Town);

	// Lights out that aren't wanted, new ones in
	{
		if !(_x in _wanted) then
		{
			deleteVehicle ((_lights get _x) select 1);
			_lights deleteAt _x;
		};
	} forEach (keys _lights);

	{
		if !(_x in _lights) then
		{
			_y params ["_kind", "_building", "_position"];
			private _lightPosition = ASLToAGL _position;
			if (!isNull _building) then
			{
				private _positions = _building buildingPos -1;
				if (_positions isNotEqualTo []) then { _lightPosition = _positions select ([0, (count _positions) - 1] select (_kind == "tv")) };
			};

			private _light = "#lightpoint" createVehicleLocal (_lightPosition vectorAdd [0, 0, 1.2]);
			_light setLightDayLight false;
			_light setLightUseFlare false;
			_light setLightAttenuation [0.5, 0, 0, 4, 6, 12];
			if (_kind == "tv") then
			{
				_light setLightColor [0.5, 0.6, 1];
				_light setLightAmbient [0.1, 0.15, 0.3];
				_light setLightBrightness 0.1;
				["Play", [_sounds getOrDefault ["tvSounds", []], _position, 20, _x]] call SAEF_CIVP_fnc_Ambience;
			}
			else
			{
				_light setLightColor [1, 0.75, 0.45];
				_light setLightAmbient [0.3, 0.2, 0.1];
				_light setLightBrightness 0.15;
			};
			_lights set [_x, [_kind, _light]];
		};
	} forEach _wanted;

	// Dogs bark at night, or when the town is uneasy
	{
		private _dog = _x;
		private _townId = _dog getVariable ["SAEF_CIVP_DogTown", ""];
		private _threat = (_townState getOrDefault [_townId, [0, true]]) select 0;
		if ((_camera distance _dog) < 80 && { _dark || { _threat >= 1 } } && { (random 1) < 0.5 }) then
		{
			["Play", [_sounds getOrDefault ["barkSounds", []], getPosASL _dog, 150, str _dog]] call SAEF_CIVP_fnc_Ambience;
		};
	} forEach ((agents apply { agent _x }) select { _x getVariable ["SAEF_CIVP_Dog", false] });
};

/*
	----------
	-- PLAY --
	----------

	Client. Plays a random sound of the list at the position for this machine only, at most every 30
	seconds per key.
*/
if (toUpper _type == "PLAY") exitWith
{
	_params params [["_files", [], [[]]], ["_position", [0, 0, 0], [[]]], ["_distance", 40, [0]], ["_key", "", [""]]];

	if (_files isEqualTo []) exitWith {};

	private _played = missionNamespace getVariable ["SAEF_CIVP_SoundsPlayed", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_SoundsPlayed", _played];
	if ((time - (_played getOrDefault [_key, -100])) < 30) exitWith {};
	_played set [_key, time];

	playSound3D [selectRandom _files, objNull, true, _position, 1, 1, _distance, 0, true];
};

/*
	----------------
	-- UPDATEDOGS --
	----------------

	Owner, every tick. Keeps a dog in the yard of households with one within 150 m of a player, up to
	eight, and removes dogs nobody is near.
*/
if (toUpper _type == "UPDATEDOGS") exitWith
{
	_params params [["_activeTowns", [], [[]]]];

	private _dogs = missionNamespace getVariable ["SAEF_CIVP_Dogs", createHashMap];
	missionNamespace setVariable ["SAEF_CIVP_Dogs", _dogs];
	private _players = ["GetTrue", [false, true]] call RS_PLYR_fnc_Players;

	{
		private _dog = _y;
		private _nearest = 1e10;
		{ _nearest = _nearest min (_x distance _dog) } forEach _players;
		if (!alive _dog || { _nearest > 250 && { ["Hidden", [getPosASL _dog, 50, _dog]] call SAEF_CIVP_fnc_Agent } }) then
		{
			deleteVehicle _dog;
			_dogs deleteAt _x;
		};
	} forEach +_dogs;

	// Looked up once; a population without dogs keeps its empty list
	private _dogClasses = missionNamespace getVariable "SAEF_CIVP_DogClasses";
	if (isNil "_dogClasses") then
	{
		private _population = ["GetSetting", ["population", ""]] call SAEF_CIVP_fnc_Manager;
		if (_population == "") then { _population = (["GetTerrain"] call SAEF_CIVP_fnc_Config) getOrDefault ["population", "Default"] };
		_dogClasses = ["GetPopulation", [_population, "dogs"]] call SAEF_CIVP_fnc_Config;
		missionNamespace setVariable ["SAEF_CIVP_DogClasses", _dogClasses];
	};
	if (_dogClasses isEqualTo []) exitWith {};

	{
		private _townId = _x;
		{
			private _home = _x;
			private _key = str (_home get "position");
			if ((count _dogs) < _maxDogs && { _home getOrDefault ["dog", false] } && { !(_key in _dogs) }
				&& { (_players findIf { (_x distance (_home get "position")) < 150 }) >= 0 }) then
			{
				private _position = (ASLToAGL (_home get "position")) getPos [6 + random 6, random 360];
				if (["Hidden", [AGLToASL _position, 30]] call SAEF_CIVP_fnc_Agent) then
				{
					private _dog = createAgent [selectRandom _dogClasses, _position, [], 0, "NONE"];
					_dog setVariable ["SAEF_CIVP_Dog", true, true];
					_dog setVariable ["SAEF_CIVP_DogTown", _townId, true];
					_dogs set [_key, _dog];
				};
			};
		} forEach ((["Get", [_townId]] call SAEF_CIVP_fnc_Town) get "homes");
	} forEach _activeTowns;
};

/*
	------------
	-- REMOVE --
	------------

	Owner, on Stop. Deletes every dog.
*/
if (toUpper _type == "REMOVE") exitWith
{
	{ deleteVehicle _y } forEach (missionNamespace getVariable ["SAEF_CIVP_Dogs", createHashMap]);
	missionNamespace setVariable ["SAEF_CIVP_Dogs", createHashMap];
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
