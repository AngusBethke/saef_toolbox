/**
	@namespace SAEF_ABN
	@class Invasion
	@method SAEF_ABN_fnc_Invasion
	@file fn_Invasion.sqf
	@summary Invasion methods: Start, End, BeaconsOpen, BoardingOpen, JoinLate, AddBoardAction, AAGuns, AAGun, AAFire, AmbientWave, AddToZeus

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Start"] spawn SAEF_ABN_fnc_Invasion;```
**/

/*
	fn_Invasion.sqf

	Description:
		A mass airborne drop at the start of a mission: every player is put on a plane flying in a lane of the
		drop corridor, with anti-aircraft fire, searchlights and ambient planes dropping empty parachutes around
		them. Late joiners board the next plane from a board object. How they jump comes from the aircraft's
		profile (CfgSAEFAirborneAircraft): a C-47 uses the IFA3 static line, a modern transport ACE parachutes.

		The mission configures it in initMissionSetup.sqf (everything after the route markers is optional):

		missionNamespace setVariable ["SAEF_ABN_Invasion", [
			"LIB_C47_Skytrain",									// aircraft
			INDEPENDENT,										// aircraft side
			["airborne_start", "airborne_drop", "airborne_end"],	// corridor markers: start, drop zone, end
			4,													// player seats per aircraft
			[5, 500],											// lanes across the corridor, and metres between them
			"June 6th, 1944",									// text on the black screen while boarding
			["LIB_US_rifleman"],								// AI that fill the seats players don't take ([] for none)
			[													// AA: [marker prefix, classes, fire (false: only watch the sky)]
				["AntiAirGun_Spawn_", ["LIB_FlaK_30", "LIB_FlaK_38"], true],
				["SpotLight_Spawn_", ["LIB_GER_SearchLight"], false]
			],
			WEST,												// AA side
			[2, 8, 7200],										// ambient streams (30 s apart), planes per wave,
																// seconds until the invasion ends by itself (0: never)
			["invasion_airdrop_radio_1"],						// objects with a "Board Aircraft" action for late joiners
			[true, true, true],									// flak, misdrop, hide the HUD until landing
			[]													// flares and missiles, for modern invasions (below)
		], true];

		Flares and missiles: the aircraft drop flares, and missile teams on the ground sometimes fire at them. It is a
		show, aimed at the flares (see fn_Flares.sqf). Leave it out for wars without guided missiles.
			[
				"MissileTeam_Spawn_",							// marker prefix of the missile teams
				["rhs_vdv_aa"],									// their classes: soldiers or crewed launchers
				0.3,											// chance that a drop of flares draws a missile
				"M_Titan_AA"									// the missile's ammo class
			]

		Framework missions get a "Start Invasion" admin action. Elsewhere, start it on the server (a server-only
		trigger): ["Start"] spawn SAEF_ABN_fnc_Invasion;
		With headless clients connected, all of its AI (planes, crews, AI jumpers, guns and missile teams) lives on
		them, each on the one with the fewest AI at that moment.
		The AA fire and ambient planes run for the whole mission by default, up to the ambient timeout. End the invasion
		earlier (on the server, for example when the first objective is taken) with: ["End"] call SAEF_ABN_fnc_Invasion;

		The planes of a deployment beacon fly at the same height as the invasion's, so beacons stay closed until the
		invasion has ended. Give a mission with beacons a board object too: late joiners and respawned players use it
		until then.

	How to Call:
		[
			_type,		// The method: Start, End, BeaconsOpen, BoardingOpen, JoinLate, AddBoardAction, AAGuns, AAGun, AAFire,
						// AmbientWave, AddToZeus
			_params		// (Optional) The method's parameters
		] call SAEF_ABN_fnc_Invasion;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Invasion";

/*
	-- CONFIG --
	Internal: the mission's SAEF_ABN_Invasion, with defaults filled in.
*/
if (toUpper _type == "CONFIG") exitWith
{
	(missionNamespace getVariable ["SAEF_ABN_Invasion", []]) params
	[
		["_className", "LIB_C47_Skytrain", [""]],
		["_side", independent, [independent]],
		["_markers", ["airborne_start", "airborne_drop", "airborne_end"], [[]], 3],
		["_seats", 4, [0]],
		["_lanes", [5, 500], [[]], 2],
		["_screenText", "", [""]],
		["_fillers", [], [[]]],
		["_antiAir", [], [[]]],
		["_antiAirSide", west, [west]],
		["_ambient", [0, 8, 7200], [[]], [2, 3]],
		["_boardObjects", [], [[]]],
		["_effects", [false, false, false], [[]], 3],
		["_flares", [], [[]], [0, 2, 3, 4]]
	];

	[
		_className, _side, _markers, _seats, _lanes, _screenText,
		_fillers, _antiAir, _antiAirSide, _ambient, _boardObjects, _effects, _flares
	]
};

/*
	-- CREATEFLIGHT --
	Internal: creates and starts an invasion flight in the lane (0 to lanes - 1). Returns the flight id.
	Lanes sit side by side across the corridor, each drop point scattered up to 100 m along it.
*/
if (toUpper _type == "CREATEFLIGHT") exitWith
{
	_params params [["_lane", 0, [0]]];

	(["Config"] call SAEF_ABN_fnc_Invasion) params
	[
		"_className", "_side", "_markers", "_seats", "_lanes", "_screenText", "_fillers", "", "", "", "", "_effects"
	];
	_markers params ["_startMarker", "_dropMarker", "_endMarker"];
	_lanes params ["_laneCount", "_laneSpacing"];
	_effects params ["_flak", "_misdrop", "_hideHud"];

	private _heading = (markerPos _startMarker) getDir (markerPos _endMarker);
	private _offset = (_lane - ((_laneCount - 1) / 2)) * _laneSpacing;
	private _shift = {
		params ["_marker", ["_scatter", 0]];
		((markerPos _marker) getPos [_offset, _heading + 90]) getPos [(random (2 * _scatter)) - _scatter, _heading]
	};

	private _id = ["Create",
	[
		"INVASION",
		_className,
		_side,
		[[_startMarker] call _shift, [_dropMarker, 100] call _shift, [_endMarker] call _shift],
		[],
		_seats,
		createHashMapFromArray
		[
			["screenText", _screenText],
			["fillers", _fillers],
			["flak", _flak],
			["misdrop", _misdrop],
			["hideHud", _hideHud],
			["flares", ["FlareOptions"] call SAEF_ABN_fnc_Invasion]
		]
	]] call SAEF_ABN_fnc_Flight;

	["Start", [_id]] call SAEF_ABN_fnc_Flight;
	_id
};

/*
	-- FLAREOPTIONS --
	Internal: the flares option of an invasion or ambient flight, from the config: [missile chance, missile ammo], or []
	for none.
*/
if (toUpper _type == "FLAREOPTIONS") exitWith
{
	private _flares = (["Config"] call SAEF_ABN_fnc_Invasion) select 12;
	if (_flares isEqualTo []) exitWith { [] };

	_flares params ["", "", ["_missileChance", 0.3, [0]], ["_missileAmmo", "M_Titan_AA", [""]]];
	[_missileChance, _missileAmmo]
};

/*
	-- START --
	Starts the invasion once: AA guns, ambient waves, and a plane in a lane for every few players, each player
	booked on one (except those already in the air). Ends it after the ambient timeout. Server only; re-spawns
	itself when called unscheduled.
*/
if (toUpper _type == "START") exitWith
{
	if (!isServer) exitWith
	{
		[_scriptTag, 1, "Start must run on the server"] call RS_fnc_LoggingHelper;
	};

	if (!canSuspend) exitWith
	{
		["Start", _params] spawn SAEF_ABN_fnc_Invasion;
	};

	if (missionNamespace getVariable ["SAEF_ABN_Invasion_Started", false]) exitWith {};
	if (missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false]) exitWith {};
	missionNamespace setVariable ["SAEF_ABN_Invasion_Started", true, true];	// hides the admin action

	(["Config"] call SAEF_ABN_fnc_Invasion) params
	[
		"", "", "", "_seats", "_lanes", "", "", "_antiAir", "_antiAirSide", "_ambient", "_boardObjects", "", "_flares"
	];
	_lanes params ["_laneCount"];
	_ambient params ["_waves", "_planesPerWave", ["_timeout", 7200]];

	// The AA and ambient planes are meant to last the mission; the timeout is a backstop
	if (_timeout > 0) then
	{
		[_timeout] spawn
		{
			params ["_timeout"];
			sleep _timeout;
			["End"] call SAEF_ABN_fnc_Invasion;
		};
	};

	["AAGuns", [_antiAir, _antiAirSide]] spawn SAEF_ABN_fnc_Invasion;

	if !(_flares isEqualTo []) then
	{
		_flares params ["_prefix", "_classes"];
		["LaunchSites", [_prefix, _classes, _antiAirSide]] spawn SAEF_ABN_fnc_Flares;
	};

	for "_wave" from 0 to (_waves - 1) do
	{
		[_wave, _planesPerWave] spawn
		{
			params ["_wave", "_planesPerWave"];
			sleep (5 + 30 * _wave);
			["AmbientWave", [_planesPerWave]] call SAEF_ABN_fnc_Invasion;
		};
	};

	{
		private _object = missionNamespace getVariable [_x, objNull];
		if (!isNull _object) then
		{
			["AddBoardAction", [_object]] remoteExecCall ["SAEF_ABN_fnc_Invasion", 0, _object];
		};
	} forEach _boardObjects;

	sleep 5;

	// Anyone under a parachute or in an aircraft has jumped already, and can't be moved into another one
	private _players = (["GetTrue", []] call RS_PLYR_fnc_Players) select {
		private _vehicle = objectParent _x;
		(isNull _vehicle) || {!(_vehicle isKindOf "Air")} || {isTouchingGround _vehicle}
	};
	private _planeCount = ceil ((count _players) / (_seats max 1));

	[_scriptTag, 3, ["Starting the invasion: %1 players in %2 planes", count _players, _planeCount]]
		call RS_fnc_LoggingHelper;

	for "_plane" from 0 to (_planeCount - 1) do
	{
		private _id = ["CreateFlight", [_plane mod _laneCount]] call SAEF_ABN_fnc_Invasion;

		for "_seat" from 1 to _seats do
		{
			if !(_players isEqualTo []) then
			{
				["Board", [_id, _players deleteAt (floor random (count _players))]] call SAEF_ABN_fnc_Flight;
			};
		};

		sleep 2;	// lets the plane count for the headless client that gets it
	};
};

/*
	-- END --
	Ends the invasion: the AA fire, flares and ambient waves stop, and once the planes in the air have left, the
	deployment beacons open (SAEF_ABN_Invasion_Ended). Server only.
*/
if (toUpper _type == "END") exitWith
{
	if (!isServer) exitWith
	{
		[_scriptTag, 1, "End must run on the server"] call RS_fnc_LoggingHelper;
	};

	if (missionNamespace getVariable ["SAEF_ABN_Invasion_Ended", false]) exitWith {};
	missionNamespace setVariable ["SAEF_ABN_Invasion_Stop", true, true];

	[_scriptTag] spawn
	{
		params ["_scriptTag"];

		private _timeout = time + 600;
		waitUntil {
			sleep 5;
			(((values (["Registry"] call SAEF_ABN_fnc_Flight)) findIf { (_x get "kind") in ["INVASION", "AMBIENT"] }) < 0)
				|| {time > _timeout}
		};

		missionNamespace setVariable ["SAEF_ABN_Invasion_Ended", true, true];
		[_scriptTag, 3, "The invasion has ended, deployment beacons are open"] call RS_fnc_LoggingHelper;
	};
};

/*
	-- BEACONSOPEN --
	Returns whether deployment beacons can be used: not before or during an invasion, because their planes would cross
	its lanes. Any machine.
*/
if (toUpper _type == "BEACONSOPEN") exitWith
{
	((missionNamespace getVariable ["SAEF_ABN_Invasion", []]) isEqualTo [])
		|| {missionNamespace getVariable ["SAEF_ABN_Invasion_Ended", false]}
};

/*
	-- BOARDINGOPEN --
	Returns whether late joiners can still board an invasion plane: until the invasion ends, or for the whole mission
	when it has no deployment beacon to use instead. Any machine.
*/
if (toUpper _type == "BOARDINGOPEN") exitWith
{
	!(missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false])
		|| {(missionNamespace getVariable ["SAEF_ASA_DeploymentMovementObjects", []]) isEqualTo []}
};

/*
	-- JOINLATE --
	Boards a late joiner on an invasion plane that still has a seat, or sends a new one. Server only.
	["JoinLate", [player]] remoteExecCall ["SAEF_ABN_fnc_Invasion", 2];
*/
if (toUpper _type == "JOINLATE") exitWith
{
	_params params [["_unit", objNull, [objNull]]];

	if (!isServer) exitWith
	{
		[_scriptTag, 1, "JoinLate must run on the server"] call RS_fnc_LoggingHelper;
	};

	if !(["BoardingOpen"] call SAEF_ABN_fnc_Invasion) exitWith
	{
		["Notify", ["The invasion is over. Please use the deployment beacon."]]
			remoteExecCall ["SAEF_ABN_fnc_Passenger", _unit];
	};

	private _id = ["Find", ["INVASION", []]] call SAEF_ABN_fnc_Flight;
	if (_id == "") then
	{
		(["Config"] call SAEF_ABN_fnc_Invasion) params ["", "", "", "", "_lanes"];
		// The next lane each time, so planes sent together don't share one
		private _flightCount = missionNamespace getVariable ["SAEF_ABN_FlightCounter", 0];
		_id = ["CreateFlight", [_flightCount mod (_lanes select 0)]] call SAEF_ABN_fnc_Invasion;
	};

	if !(["Board", [_id, _unit]] call SAEF_ABN_fnc_Flight) then
	{
		["Notify", ["No aircraft can take you right now. Please try again in a moment."]]
			remoteExecCall ["SAEF_ABN_fnc_Passenger", _unit];
	};
};

/*
	-- ADDBOARDACTION --
	Adds the "Board Aircraft" action for late joiners to the object. Runs on every machine (JIP keyed to the
	object).
*/
if (toUpper _type == "ADDBOARDACTION") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (!hasInterface) exitWith {};

	// A radio's action point sits lower on the object
	private _actionPosition = [[0,0,0], [0,0,-1]] select (_object isKindOf "Vysilacka");

	private _action =
	[
		"SAEF_ABN_BoardAircraft",
		"Board Aircraft",
		"",
		{
			["JoinLate", [player]] remoteExecCall ["SAEF_ABN_fnc_Invasion", 2];
		},
		{ ["BoardingOpen"] call SAEF_ABN_fnc_Invasion },
		{},
		[],
		_actionPosition,
		5
	] call ace_interact_menu_fnc_createAction;

	[_object, 0, [], _action] call ace_interact_menu_fnc_addActionToObject;
};

/*
	-- AAGUNS --
	Puts an AA gun or searchlight on every marker with each prefix, spread over the headless clients. Server only.
	Must be spawned.
*/
if (toUpper _type == "AAGUNS") exitWith
{
	_params params [["_antiAir", [], [[]]], ["_side", west, [west]]];

	{
		_x params [["_prefix", "", [""]], ["_classes", [], [[]]], ["_doFire", true, [true]]];

		{
			[["AAGun", [_x, selectRandom _classes, _side, _doFire]], "SAEF_ABN_fnc_Invasion"] call RS_fnc_ExecScriptHandler;
			sleep 2;	// lets the gun count for the headless client that gets it
		} forEach (allMapMarkers select { (_x find _prefix) == 0 });
	} forEach _antiAir;
};

/*
	-- AAGUN --
	Internal, on the machine that will own the gun: spawns it on the marker and sets it firing (or watching) into the
	sky until SAEF_ABN_Invasion_Stop.
*/
if (toUpper _type == "AAGUN") exitWith
{
	_params params [["_marker", "", [""]], ["_className", "", [""]], ["_side", west, [west]], ["_doFire", true, [true]]];

	([markerPos _marker, markerDir _marker, _className, _side] call BIS_fnc_spawnVehicle)
		params ["_gun", "_crew", "_group"];

	_gun setVariable ["acex_headless_blacklist", true, true];
	{
		_x setSkill 1;
		_x setVariable ["acex_headless_blacklist", true, true];
	} forEach (units _group);

	["AAFire", [_crew select 0, _doFire]] spawn SAEF_ABN_fnc_Invasion;
	["AddToZeus", [_group]] spawn SAEF_ABN_fnc_Invasion;
};

/*
	-- ADDTOZEUS --
	Internal, on the machine that created the group: gives it and its vehicles to every Zeus, if the mission adds
	spawned units to Zeus ("Add Units to Zeus" in the DynaSpawn settings). Must be spawned.
*/
if (toUpper _type == "ADDTOZEUS") exitWith
{
	_params params [["_group", grpNull, [grpNull]]];

	if !(missionNamespace getVariable ["SAEF_DynaSpawn_AddToZeus", false]) exitWith {};

	sleep 2;	// the server needs to know the units, and who sits in what, before it can add them
	[_group] remoteExec ["RS_DS_fnc_AddGroupToZeus", 2];
};

/*
	-- AAFIRE --
	Has the gunner fire (or look) at random points 300 m above them every five seconds. Must be spawned.
*/
if (toUpper _type == "AAFIRE") exitWith
{
	_params params [["_gunner", objNull, [objNull]], ["_doFire", true, [true]]];

	while { (alive _gunner) && {!(missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false])} } do
	{
		(getPosASL _gunner) params ["_posX", "_posY", "_posZ"];
		private _target = [_posX + 50 - random 100, _posY + 50 - random 100, _posZ + 300];

		if (_doFire) then
		{
			(vehicle _gunner) setVehicleAmmo 1;
			(vehicle _gunner) doSuppressiveFire _target;
		}
		else
		{
			_gunner doWatch (ASLToAGL _target);
		};

		sleep 5;
	};
};

/*
	-- AMBIENTWAVE --
	Flies waves of planes spread across a 3 km band of the corridor, each dropping empty parachutes over the
	drop zone, until SAEF_ABN_Invasion_Stop. A new wave starts when the last one is gone. Must be spawned.
*/
if (toUpper _type == "AMBIENTWAVE") exitWith
{
	_params params [["_planeCount", 8, [0]]];

	(["Config"] call SAEF_ABN_fnc_Invasion) params ["_className", "_side", "_markers"];
	_markers params ["_startMarker", "_dropMarker", "_endMarker"];

	private _bandWidth = 3000;
	private _heading = (markerPos _startMarker) getDir (markerPos _endMarker);
	private _shift = {
		params ["_marker", "_offset"];
		((markerPos _marker) getPos [_offset, _heading + 90]) getPos [50 - random 100, _heading]
	};

	while { !(missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false]) } do
	{
		private _flights = [];

		for "_i" from 1 to _planeCount do
		{
			private _offset = (_bandWidth / 2) - ((_bandWidth / _planeCount) * _i);
			private _dropDistance = 300 + random 100;

			private _id = ["Create",
			[
				"AMBIENT",
				_className,
				_side,
				[_startMarker, _dropMarker, _endMarker] apply { [_x, _offset] call _shift },
				[],
				0,
				createHashMapFromArray
				[
					["closeDistance", _dropDistance], ["redDistance", _dropDistance],
					["greenDistance", _dropDistance], ["dummies", true],
					["flares", ["FlareOptions"] call SAEF_ABN_fnc_Invasion]
				]
			]] call SAEF_ABN_fnc_Flight;

			["Start", [_id]] call SAEF_ABN_fnc_Flight;
			_flights pushBack _id;
			sleep 2;
		};

		waitUntil {
			sleep 10;
			private _registry = ["Registry"] call SAEF_ABN_fnc_Flight;
			(_flights findIf { _x in _registry }) < 0
		};
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
