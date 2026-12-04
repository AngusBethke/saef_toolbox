/**
	@namespace SAEF_ASA_INS
	@class Helicopter
	@method SAEF_ASA_INS_fnc_Helicopter
	@file fn_Helicopter.sqf
	@summary Helicopter methods: Insertion, AddAction, EnsureDoorsAreOpen, HandleFastRope, HandleLanding, HandleRecursion, NoPlayersInVehicle, PlayerFastRope, WaitForStart, Waypoints

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Insertion", [...]] call SAEF_ASA_INS_fnc_Helicopter;```
**/

/*
	fn_Helicopter.sqf

	Description:
		Helicopter methods. Each method keeps the code of the function it replaced (SAEF_ASA_INS_fnc_HelicopterInsertion, SAEF_ASA_INS_fnc_HelicopterInsertion_AddAction, SAEF_ASA_INS_fnc_HelicopterInsertion_EnsureDoorsAreOpen, SAEF_ASA_INS_fnc_HelicopterInsertion_HandleFastRope, SAEF_ASA_INS_fnc_HelicopterInsertion_HandleLanding, SAEF_ASA_INS_fnc_HelicopterInsertion_HandleRecursion, SAEF_ASA_INS_fnc_HelicopterInsertion_NoPlayersInVehicle, SAEF_ASA_INS_fnc_HelicopterInsertion_PlayerFastRope, SAEF_ASA_INS_fnc_HelicopterInsertion_WaitForStart, SAEF_ASA_INS_fnc_HelicopterInsertion_Waypoints); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Insertion, AddAction, EnsureDoorsAreOpen, HandleFastRope, HandleLanding, HandleRecursion, NoPlayersInVehicle, PlayerFastRope, WaitForStart, Waypoints
			_params		// (Optional) The method's parameters
		] call SAEF_ASA_INS_fnc_Helicopter;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_ASA_INS Helicopter";

/*
	-- INSERTION --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion.
*/
if (toUpper _type == "INSERTION") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_waypointObjectString",
			"_deploymentLocationName",
			["_repeatInsertion", false],
			["_allowDamage", true],
			["_flightHeight", 30],
			["_mode", "AUTO", [""]]		// "AUTO": fast-rope when the helicopter can take FRIES, else land; "LAND"; "FASTROPE"
		];

		// Is this a helicopter
		private
		[
			"_isHelicopter",
			"_canDeployFastRope"
		];

		_isHelicopter = (_vehicle isKindOf "Helicopter");
		_canDeployFastRope = false;

		if (_isHelicopter) then
		{
			[_vehicle] call ace_fastroping_fnc_equipFRIES;

			if ([_vehicle] call ace_fastroping_fnc_canPrepareFRIES) then
			{
				_canDeployFastRope = true;
				["SAEF Helicopter Insertion", 0, (format ["Equipped vehicle [%1] with FRIES", _vehicle])] call RS_fnc_LoggingHelper;
			}
			else
			{
				["SAEF Helicopter Insertion", 2, (format ["Cannot equip vehicle [%1] with FRIES", _vehicle])] call RS_fnc_LoggingHelper;
			};
		};

		// The mission can ask for a landing even where fast-roping is possible
		if (toUpper _mode == "LAND") then
		{
			_canDeployFastRope = false;
		};

		if ((toUpper _mode == "FASTROPE") && !_canDeployFastRope) then
		{
			["SAEF Helicopter Insertion", 2, (format ["Vehicle [%1] can't fast-rope (no FRIES), it will land instead", _vehicle])] call RS_fnc_LoggingHelper;
		};

		// Crew the vehicle
		private
		[
			"_crew"
		];

		_crew = (crew _vehicle);

		if (_crew isEqualTo []) then
		{
			createVehicleCrew _vehicle;
			_crew = (crew _vehicle);
		};

		// Mark vehicle for damage 
		_vehicle allowDamage _allowDamage;

		// Set crew behaviour
		{
			_x params ["_crewMember"];

			_crewMember allowFleeing 0;
			_crewMember allowDamage _allowDamage;
			_crewMember disableAI "PATH";

			if (_isHelicopter) then
			{
				_crewMember flyInHeight _flightHeight;
			};
		} forEach _crew;

		["SAEF Helicopter Insertion", 4, (format ["Crew created for vehicle [%1]", _vehicle])] call RS_fnc_LoggingHelper;

		// Get a non-pilot crew member
		private
		[
			"_maybeNotPilot"
		];

		_maybeNotPilot = _crew select 0;

		if ((count _crew) > 1) then
		{
			_maybeNotPilot = (_crew select 1);
		};

		// Add the handlers for starting the insertion
		["AddAction", [_vehicle, _deploymentLocationName]] remoteExecCall ["SAEF_ASA_INS_fnc_Helicopter", 0, _vehicle];
		["WaitForStart", [_vehicle, _waypointObjectString, _maybeNotPilot, _canDeployFastRope]] spawn SAEF_ASA_INS_fnc_Helicopter;
		["EnsureDoorsAreOpen", [_vehicle]] spawn SAEF_ASA_INS_fnc_Helicopter;

		// If this is a repeating script then we need to execute another handler
		if (_repeatInsertion) then
		{
			["HandleRecursion", _this] spawn SAEF_ASA_INS_fnc_Helicopter;
		};
	};
};

/*
	-- ADDACTION --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_AddAction.
*/
if (toUpper _type == "ADDACTION") exitWith
{
	_params call
	{
		// Only player clients should be executing this
		if (!hasInterface) exitWith {};

		params
		[
			"_vehicle",
			"_deploymentLocationName"
		];

		private
		[
			"_variableName"
		];

		_variableName = (format ["SAEF_ASA_INS_AceAction_%1", (vehicleVarName _vehicle)]);

		// We're only going to add this action if we haven't done so already
		if (!(player getVariable [_variableName, false])) then
		{
			// Set up some variables
			private
			[
				"_name",
				"_text"
			];

			_name = format ["SAEF_ASA_INS_StartInsertion_%1", (vehicleVarName _vehicle)];
			_text = format ["Start the Insertion: %1", _deploymentLocationName];

			// Add the action
			private
			[
				"_action"
			];

			_action = 
			[
				_name,  
				_text, 
				"",
				{
					params ["_target", "_player", "_params"];

					_target setVariable ["SAEF_ASA_INS_StartInsertion", true, true];
				},
				{
					params ["_target", "_player", "_params"];

					// Has the insertion started already? 
					!(_target getVariable ["SAEF_ASA_INS_StartInsertion", false])
				},
				{},
				[], 
				[0,0,0], 
				3
			] call ace_interact_menu_fnc_createAction;

			// Map the action to the given object
			[_vehicle, 1, ["ACE_SelfActions"], _action] call ace_interact_menu_fnc_addActionToObject;

			// Mark that this action has been added
			player setVariable [_variableName, true, true];
		};
	};
};

/*
	-- ENSUREDOORSAREOPEN --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_EnsureDoorsAreOpen.
*/
if (toUpper _type == "ENSUREDOORSAREOPEN") exitWith
{
	_params call
	{
		params
		[
			"_vehicle"
		];

		private
		[
			"_animationSources",
			"_doors"
		];

		_animationSources = configProperties [configfile >> "CfgVehicles" >> (typeOf _vehicle) >> "AnimationSources"];
		_doors = [];

		{
			private
			[
				"_name"
			];

			_name = configName _x;
			_text = getText (_x >> "source");

			if (["door", _text] call BIS_fnc_inString) then
			{
				_doors pushBack _name;
			};
		} forEach _animationSources;

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] doors: %2", _vehicle, _doors])] call RS_fnc_LoggingHelper;

		if (!(_doors isEqualTo [])) then
		{
			while {alive _vehicle} do
			{
				_height = (getPosATL _vehicle) select 2;

				if (_height <= 20) then
				{
					if (!(_vehicle getVariable ["SAEF_ASA_INS_DoorsOpen", false])) then
					{
						{
							_vehicle animateDoor [_x, 1];
						} forEach _doors;

						_vehicle setVariable ["SAEF_ASA_INS_DoorsOpen", true, true];
					};
				}
				else
				{
					if (_vehicle getVariable ["SAEF_ASA_INS_DoorsOpen", false]) then
					{
						{
							_vehicle animateDoor [_x, 0];
						} forEach _doors;

						_vehicle setVariable ["SAEF_ASA_INS_DoorsOpen", false, true];
					};
				};

				sleep 5;
			};
		};
	};
};

/*
	-- HANDLEFASTROPE --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_HandleFastRope.
*/
if (toUpper _type == "HANDLEFASTROPE") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_position",
			"_maybeNotPilot",
			"_landingPad"
		];

		// Wait until the helicopter is on approach
		waitUntil {
			sleep 5;
			((_vehicle getVariable ['SAEF_ASA_INS_HelicopterOnApproach', false]) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Wait until the helicopter is in position
		waitUntil {
			sleep 5;
			(((_vehicle distance2D _position) <= 150) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Get the helicopter to land
		_vehicle land "GET OUT";
		_vehicle landAt _landingPad;

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] ordered to land...", _vehicle])] call RS_fnc_LoggingHelper;

		// Wait until the helicopter is below 20m
		waitUntil {
			sleep 0.1;
			(((_vehicle distance _landingPad) <= 5) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Stop the ai from reacting
		doStop (driver _vehicle);
		(driver _vehicle) disableAI "ALL";

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] driver [%2] movement disabled...", _vehicle, (driver _vehicle)])] call RS_fnc_LoggingHelper;

		// Wait until fries can be prepared
		waitUntil {
			sleep 0.1;
			(([_vehicle] call ace_fastroping_fnc_canPrepareFRIES) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Prepare fries
		[_vehicle] call ace_fastroping_fnc_prepareFRIES;

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] preparing fries...", _vehicle])] call RS_fnc_LoggingHelper;

		// Deploy the ropes
		[_vehicle, objNull, "ACE_rope36"] call ace_fastroping_fnc_deployRopes;

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] maybe not driver [%2] deploying ropes...", _vehicle, objNull])] call RS_fnc_LoggingHelper;

		sleep 5;

		// Get deployable units from helicopter
		private
		[
			"_deployableUnits"
		];
		_deployableUnits = [];

		{
			_x params ["_crewMember"];

			if ("cargo" in (assignedVehicleRole _crewMember)) then
			{
				_deployableUnits pushBack _crewMember;
			};
		} forEach (crew _vehicle);

		// Kick off the fast rope
		{
			_x params ["_unit"];

			if (isPlayer _unit) then
			{
				// Distribute action to all players to allow them to fast rope
				["PlayerFastRope", [_vehicle, _forEachIndex]] remoteExec ["SAEF_ASA_INS_fnc_Helicopter", _unit, false];
			}
			else
			{
				["PlayerFastRope", [_vehicle, _forEachIndex, _unit]] spawn SAEF_ASA_INS_fnc_Helicopter;
			};
		} forEach _deployableUnits;

		["SAEF Helicopter Insertion", 4, (format ["Units %1 deployed from vehicle [%2]...", _deployableUnits, _vehicle])] call RS_fnc_LoggingHelper;

		// Wait until all the units are out of the helicopter
		waitUntil {
			sleep 0.1;
			(({(!(alive _x) || ((vehicle _x) != _vehicle))} count _deployableUnits) == (count _deployableUnits))
		};

		// Delay for last unit deployment
		sleep 10;

		// Allow it to leave
		_vehicle land "NONE";
		(driver _vehicle) enableAI "ALL";
		(driver _vehicle) doMove (getPos _vehicle);

		// Cut the ropes and set the variable
		[_vehicle] call ace_fastroping_fnc_cutRopes;
		_vehicle setVariable ["SAEF_ASA_INS_FastRopeComplete", true, true];

		["SAEF Helicopter Insertion", 4, (format ["Ropes cut, deployment complete for vehicle [%1]...", _vehicle])] call RS_fnc_LoggingHelper;
	};
};

/*
	-- HANDLELANDING --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_HandleLanding.
*/
if (toUpper _type == "HANDLELANDING") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_position",
			"_maybeNotPilot",
			"_landingPad"
		];

		// Wait until the helicopter is on approach
		waitUntil {
			sleep 5;
			((_vehicle getVariable ['SAEF_ASA_INS_HelicopterOnApproach', false]) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Wait until the helicopter is in position
		waitUntil {
			sleep 5;
			(((_vehicle distance2D _position) <= 150) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		// Get the helicopter to land
		_vehicle land "GET OUT";
		_vehicle landAt _landingPad;

		["SAEF Helicopter Insertion", 4, (format ["Vehicle [%1] ordered to land...", _vehicle])] call RS_fnc_LoggingHelper;

		// Wait until everyone is out
		waitUntil {
			sleep 5;
			((["NoPlayersInVehicle", [_vehicle]] call SAEF_ASA_INS_fnc_Helicopter) || !(alive _vehicle))
		};

		if (!(alive _vehicle)) exitWith {};

		_vehicle land "NONE";
	};
};

/*
	-- HANDLERECURSION --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_HandleRecursion.
*/
if (toUpper _type == "HANDLERECURSION") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_waypointObjectString",
			"_deploymentLocationName",
			["_repeatInsertion", false],
			["_allowDamage", true],
			["_flightHeight", 30],
			["_mode", "AUTO", [""]]
		];

		private
		[
			"_startPosition",
			"_landingPadName",
			"_landingPad"
		];

		_startPosition = position _vehicle;

		// Create a landing pad if one doesn't exist already
		_landingPadName = format ["%1_Start_LandingPad", (vehicleVarName _vehicle)];
		_landingPad = objNull;

		if (isNil _landingPadName) then
		{
			_landingPad = createVehicle ["Land_HelipadEmpty_F", _startPosition, [], 0, "CAN_COLLIDE"];
			["GlobalRename", [_landingPad, _landingPadName]] call SAEF_VEH_fnc_RnR;
		}
		else
		{
			_landingPad = (missionNamespace getVariable [_landingPadName, objNull]);
			_landingPad setPos _startPosition;
		};

		// Wait until the vehicle has deployed
		waitUntil {
			sleep 5;
			((_vehicle getVariable ["SAEF_ASA_INS_InsertionComplete", false]) && ((_vehicle distance2D _startPosition) <= 150))
		};

		// Get the helicopter to land
		_vehicle land "LAND";
		_vehicle landAt _landingPad;

		// Wait until the vehicle has deployed
		waitUntil {
			sleep 1;
			((_vehicle getVariable ["SAEF_ASA_INS_InsertionComplete", false]) && ((_vehicle distance _startPosition) <= 5))
		};

		// Turn off the engine
		_vehicle engineOn false;
		_vehicle land "NONE";

		// Reset vehicle variables
		_vehicle setVariable ["SAEF_ASA_INS_StartInsertion", nil, true];
		_vehicle setVariable ["SAEF_ASA_INS_InsertionComplete", nil, true];
		_vehicle setVariable ["SAEF_ASA_INS_FastRopeComplete", nil, true];
		_vehicle setVariable ["SAEF_ASA_INS_HelicopterOnApproach", nil, true];

		// Start up insertion again
		["Insertion", _this] call SAEF_ASA_INS_fnc_Helicopter;
	};
};

/*
	-- NOPLAYERSINVEHICLE --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_NoPlayersInVehicle.
*/
if (toUpper _type == "NOPLAYERSINVEHICLE") exitWith
{
	_params call
	{
		params
		[
			"_vehicle"
		];

		// Get deployable units from helicopter
		private
		[
			"_deployableUnits"
		];
		_deployableUnits = [];

		{
			_x params ["_crewMember"];

			if ("cargo" in (assignedVehicleRole _crewMember) && (isPlayer _crewMember)) then
			{
				_deployableUnits pushBack _crewMember;
			};
		} forEach (crew _vehicle);

		// Return deployable units
		if (_deployableUnits isEqualTo []) exitWith
		{
			true
		};

		false
	};
};

/*
	-- PLAYERFASTROPE --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_PlayerFastRope.
*/
if (toUpper _type == "PLAYERFASTROPE") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_index",
			["_unit", player]
		];

		sleep _index;

		[_unit, _vehicle] call ace_fastroping_fnc_fastRope;
	};
};

/*
	-- WAITFORSTART --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_WaitForStart.
*/
if (toUpper _type == "WAITFORSTART") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_waypointObjectString",
			"_maybeNotPilot",
			"_canDeployFastRope"
		];

		waitUntil {
			sleep 1;
			(_vehicle getVariable ["SAEF_ASA_INS_StartInsertion", false])
		};

		// Create the waypoints
		["Waypoints", [_vehicle, _maybeNotPilot, _waypointObjectString, _canDeployFastRope]] call SAEF_ASA_INS_fnc_Helicopter;

		// Tune up vehicle fuel
		_vehicle setFuel 1;

		// Enable path for all crew members
		{
			_x params ["_crewMember"];

			_crewMember enableAI "PATH";
		} forEach (crew _vehicle);
	};
};

/*
	-- WAYPOINTS --
	(no summary)
	Was SAEF_ASA_INS_fnc_HelicopterInsertion_Waypoints.
*/
if (toUpper _type == "WAYPOINTS") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_maybeNotPilot",
			"_waypointObjectString",
			"_canDeployFastRope"
		];

		if (isNil _waypointObjectString) exitWith
		{
			["SAEF Helicopter Insertion", 1, (format ["Object [%1] does not exist! Cannot generate waypoints!", _waypointObjectString])] call RS_fnc_LoggingHelper;
		};

		private
		[
			"_waypointObject",
			"_waypoints"
		];

		_waypointObject = missionNamespace getVariable [_waypointObjectString, objNull];
		_waypoints =
		[
			[
				_waypointObject getRelPos [600, 180],
				false
			],
			[
				_waypointObject getRelPos [300, 180],
				true
			],
			[
				(getPos _waypointObject),
				true
			]
		];

		// Create insertion waypoints
		private
		[
			"_inverseWaypoints"
		];

		_inverseWaypoints = [[(position _vehicle), false]];

		{
			_x params 
			[
				"_position",
				"_limited"
			];

			// Is last waypoint
			private
			[
				"_isLastWaypoint",
				"_isFirstWaypoint"
			];

			_isFirstWaypoint = (_forEachIndex == 0);
			_isLastWaypoint = (_forEachIndex == ((count _waypoints) - 1));

			// Add to our inverse waypoints
			if (!_isLastWaypoint) then
			{
				_inverseWaypoints = [[_position, _limited]] + _inverseWaypoints;
			};

			// Create the waypoint
			private
			[
				"_waypoint"
			];

			_waypoint = (group _maybeNotPilot) addWaypoint [_position, _forEachIndex];
			_waypoint setWaypointBehaviour "CARELESS";

			if (_limited) then
			{
				_waypoint setWaypointSpeed "LIMITED";
			}
			else
			{
				_waypoint setWaypointSpeed "NORMAL";
			};

			// Waypoint statements run on every machine: only the group's owner broadcasts
			if (_isFirstWaypoint) then
			{
				_waypoint setWaypointStatements ["true", "if (local this) then { (vehicle this) setVariable ['SAEF_ASA_INS_HelicopterOnApproach', true, true]; };"];
			};

			if (_isLastWaypoint) then
			{
				private
				[
					"_height"
				];

				_height = (_position select 2);

				if (_canDeployFastRope) then
				{
					_waypoint setWaypointType "MOVE";
					_waypoint setWaypointStatements ["(vehicle this) getVariable ['SAEF_ASA_INS_FastRopeComplete', false]", "if (local this) then { (vehicle this) setVariable ['SAEF_ASA_INS_InsertionComplete', true, true]; };"];
					_height = 15;
				}
				else
				{
					_waypoint setWaypointType "TR UNLOAD";
					_waypoint setWaypointStatements ["(['NoPlayersInVehicle', [(vehicle this)]] call SAEF_ASA_INS_fnc_Helicopter)", "if (local this) then { (vehicle this) setVariable ['SAEF_ASA_INS_InsertionComplete', true, true]; };"];
					_height = 1.5;
				};

				// Create a landing pad if one doesn't exist already
				private
				[
					"_landingPadName"
				];

				_landingPadName = format ["%1_LandingPad", (vehicleVarName _vehicle)];

				if (isNil _landingPadName) then
				{
					private
					[
						"_landingPad"
					];

					_landingPad = createVehicle ["Land_HelipadEmpty_F", [(_position select 0), (_position select 1), _height], [], 0, "CAN_COLLIDE"];
					["GlobalRename", [_landingPad, _landingPadName]] call SAEF_VEH_fnc_RnR;
				}
				else
				{
					private
					[
						"_landingPad"
					];

					_landingPad = (missionNamespace getVariable [_landingPadName, objNull]);
					_landingPad setPos [(_position select 0), (_position select 1), _height];
				};

				if (_canDeployFastRope) then
				{
					["HandleFastRope", [_vehicle, _position, _maybeNotPilot, (missionNamespace getVariable [_landingPadName, objNull])]] spawn SAEF_ASA_INS_fnc_Helicopter;
				}
				else
				{
					["HandleLanding", [_vehicle, _position, _maybeNotPilot, (missionNamespace getVariable [_landingPadName, objNull])]] spawn SAEF_ASA_INS_fnc_Helicopter;
				};
			}
			else
			{
				_waypoint setWaypointType "MOVE";
			};
		} forEach _waypoints;

		// Create inverse waypoints
		{
			_x params 
			[
				"_position",
				"_limited"
			];

			// Is last waypoint
			private
			[
				"_isLastWaypoint"
			];
	
			_isLastWaypoint = (_forEachIndex == ((count _inverseWaypoints) - 1));

			private
			[
				"_waypoint"
			];

			_waypoint = (group _maybeNotPilot) addWaypoint [_position, _forEachIndex];
			_waypoint setWaypointBehaviour "CARELESS";
			_waypoint setWaypointType "MOVE";
	
			if (_limited) then
			{
				_waypoint setWaypointSpeed "LIMITED";
			}
			else
			{
				_waypoint setWaypointSpeed "NORMAL";
			};

			if (_isLastWaypoint) then
			{
				_waypoint setWaypointScript "A3\functions_f\waypoints\fn_wpLand.sqf";
			};
		} forEach _inverseWaypoints;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
