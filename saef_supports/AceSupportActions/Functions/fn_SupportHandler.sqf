/**
	@namespace SAEF_ASA
	@class SupportHandler
	@method SAEF_ASA_fnc_SupportHandler
	@file fn_SupportHandler.sqf
	@summary SupportHandler methods: Player, Server

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Player", [...]] call SAEF_ASA_fnc_SupportHandler;```
**/

/*
	fn_SupportHandler.sqf

	Description:
		SupportHandler methods. Each method keeps the code of the function it replaced (SAEF_ASA_fnc_SupportHandler_Player, SAEF_ASA_fnc_SupportHandler_Server); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Player, Server
			_params		// (Optional) The method's parameters
		] call SAEF_ASA_fnc_SupportHandler;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_ASA SupportHandler";

/*
	-- PLAYER --
	(no summary)
	Was SAEF_ASA_fnc_SupportHandler_Player.
*/
if (toUpper _type == "PLAYER") exitWith
{
	_params call
	{
		params
		[
			"_variableTag",
			"_vehicleClassname",
			"_scripts",
			"_loadout",
			"_customCallsign"
		];

		private
		[
			"_vehicle"
		];

		// Get spawn position for the air support
		(missionNamespace getVariable ["SAEF_ASA_AirSupport_SpawnPos", [[0,0,0], 0]]) params
		[
			"_pos",
			"_dir"
		];

		// Create the vehicle
		_vehicle = createVehicle [_vehicleClassname, _pos, [], 0, "FLY"];

		// Adjust vehicle direction, position and height
		private
		[
			"_height"
		];

		_height = (_pos select 2);

		if ((_vehicle isKindOf "Plane") && (_height < 600)) then
		{
			_height = 600;
		};

		_vehicle setDir _dir;
		_vehicle setPosATL (_vehicle modelToWorld[0, 0, _height]);

		// Adjust vehicle velocity
		_vehicle setVelocityModelSpace [0, 80, 0];

		// Apply additional scripts to vehicle
		{
			_x params
			[
				"_params",
				"_script"
			];

			_params = [_vehicle] + _params;

			["Spawn", [_script, _params]] call RS_fnc_MissionScript;
		} forEach _scripts;

		// Get the callsign
		private
		[
			"_callsign"
		];

		_callsign = selectRandom ([_customCallsign] call SAEF_ASA_fnc_CustomCallsigns);

		// Handle Supports Progress (executes on server)
		["Server", [_vehicle, _variableTag, player, _pos, _callsign, _loadout]] remoteExec ["SAEF_ASA_fnc_SupportHandler", 2, false];

		// Move the player into the vehicle
		["VehicleInteraction", [_vehicle, _variableTag, _callsign, _loadout]] spawn SAEF_ASA_fnc_PlayerActions;
	};
};

/*
	-- SERVER --
	(no summary)
	Was SAEF_ASA_fnc_SupportHandler_Server.
*/
if (toUpper _type == "SERVER") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_variableTag",
			"_unit",
			"_startPos",
			"_callsign",
			["_pilotLoadout", ""]
		];

		[format ["%1 now on station and available for tasking...", _callsign]] remoteExecCall ["hint", 0, false];

		// Set global variable to handle exit from plane
		missionNamespace setVariable [(format ["%1_Finished", _variableTag]), false, true];

		// Wait until support is finished
		waitUntil {
			sleep 1;
			(missionNamespace getVariable [(format ["%1_Finished", _variableTag]), false])
		};

		// Create an AI unit to fly the aircraft away
		if (alive _vehicle) then
		{
			private
			[
				"_group",
				"_pilot",
				"_waypoint",
				"_unitClassname"
			];

			switch (side _unit) do
			{
				case WEST:
				{
					_unitClassname = "B_Soldier_F";
				};

				case EAST:
				{
					_unitClassname = "O_Soldier_F";
				};

				case INDEPENDENT:
				{
					_unitClassname = "I_soldier_F";
				};

				default
				{
					_unitClassname = "B_Soldier_F";
				};
			};

			// Make the pilot a captive (so that he doesn't get shot at when departing)
			_group = createGroup [(side _unit), true];
			_pilot = _group createUnit [_unitClassname, [0,0,0], [], 5, "NONE"];
			_pilot setCaptive true;

			// Push the pilot into the vehicle
			_pilot moveInDriver _vehicle;
			_pilot allowDamage false;
			_vehicle allowDamage false;

			// Give the AI the pilot loadout if we have one
			if (_pilotLoadout != "") then
			{
				["Spawn", [_pilotLoadout, [_pilot]]] call RS_fnc_MissionScript;
			};

			// Setup the vehicle and pilot to be deleted
			[_group, _vehicle, _startPos] spawn 
			{
				params
				[
					"_group",
					"_vehicle",
					"_startPos"
				];

				sleep 1;

				private
				[
					"_waypoint",
					"_control"
				];

				_waypoint = _group addWaypoint [_startPos, 0];
				_waypoint setWaypointType "MOVE"; 
				_waypoint setWaypointSpeed "NORMAL";
				_waypoint setWaypointBehaviour "CARELESS";

				_control = 1;
				waitUntil {
					sleep 1;
					_control = _control + 1;

					((((leader _group) distance2D _startPos) <= 200) || (_control >= 480))
				};

				// Delete the pilot and the vehicle
				{
					deleteVehicle _x;
				} forEach (units _group);
		
				deleteVehicle _vehicle;
			};
		}
		else
		{
			missionNamespace setVariable [(format ["%1_Timer_Penalty", _variableTag]), (missionNamespace getVariable [(format ["%1_Timer", _variableTag]), 0]), true];
		};

		// Set the variable for time remaining until support is accessable
		[
			true, 
			((missionNamespace getVariable [(format ["%1_Timer", _variableTag]), 0]) + (missionNamespace getVariable [(format ["%1_Timer_Penalty", _variableTag]), 0])), 
			(format ["%1_Available_Time", _variableTag])
		] call SAEF_ASA_fnc_TimeUntilGivenTime;

		// Sleep required time
		sleep ((missionNamespace getVariable [(format ["%1_Timer", _variableTag]), 0]) + (missionNamespace getVariable [(format ["%1_Timer_Penalty", _variableTag]), 0]));

		// Reset Time Penalty
		missionNamespace setVariable [(format ["%1_Timer_Penalty", _variableTag]), 0, true];

		// Re-enable the air support
		missionNamespace setVariable [(format ["%1_Available", _variableTag]), true, true];
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
