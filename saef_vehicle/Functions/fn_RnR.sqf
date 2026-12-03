/**
	@namespace SAEF_VEH
	@class RnR
	@method SAEF_VEH_fnc_RnR
	@file fn_RnR.sqf
	@summary RnR methods: ActionRearm, ActionRespawn, AddToInitQueue, GlobalRename, InitQueueHandler, PlayerSetup, Rearm, Respawn, Setup

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["ActionRearm", [...]] call SAEF_VEH_fnc_RnR;```
**/

/*
	fn_RnR.sqf

	Description:
		RnR methods. Each method keeps the code of the function it replaced (SAEF_VEH_fnc_RnR_ActionRearm, SAEF_VEH_fnc_RnR_ActionRespawn, SAEF_VEH_fnc_RnR_AddToInitQueue, SAEF_VEH_fnc_RnR_GlobalRename, SAEF_VEH_fnc_RnR_InitQueueHandler, SAEF_VEH_fnc_RnR_PlayerSetup, SAEF_VEH_fnc_RnR_Rearm, SAEF_VEH_fnc_RnR_Respawn, SAEF_VEH_fnc_RnR_Setup); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: ActionRearm, ActionRespawn, AddToInitQueue, GlobalRename, InitQueueHandler, PlayerSetup, Rearm, Respawn, Setup
			_params		// (Optional) The method's parameters
		] call SAEF_VEH_fnc_RnR;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_VEH RnR";

/*
	-- ACTIONREARM --
	Adds action to refuel and rearm the given vehicle within 5m distance from given object
	Was SAEF_VEH_fnc_RnR_ActionRearm.
*/
if (toUpper _type == "ACTIONREARM") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_objString",
			"_vehType",
			["_additionalScripts", []]
		];

		private
		[
			"_logName"
		];

		_logName = "SAEF RnR: Action - Rearm";

		if (isNil _vehString) exitWith
		{
			[_logName, 2, (format ["Vehicle [%1] does not exist!", _vehString])] call RS_fnc_LoggingHelper;
		};

		if (isNil _objString) exitWith
		{
			[_logName, 2, (format ["Object [%1] does not exist!", _objString])] call RS_fnc_LoggingHelper;
		};

		private
		[
			"_vehicle",
			"_object",
			"_name",
			"_text"
		];

		_vehicle = (call compile _vehString);
		_object = (call compile _objString);

		_name = format["RepairVehicle_%1", (vehicleVarName _vehicle)];
		_text = format ["Repair %1", getText (configFile >> "CfgVehicles" >> _vehType >> "displayName")];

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

				["Rearm", _params] spawn SAEF_VEH_fnc_RnR;
			},
			{
				params ["_target", "_player", "_params"];

				_params params
				[
					"_vehicle",
					"_object",
					"_vehType",
					"_additionalScripts"
				];

				(((_vehicle distance _object) < 5) && !(isEngineOn _vehicle))
			},
			{},
			[_vehicle, _object, _vehType, _additionalScripts], 
			[0,0,0], 
			3
		] call ace_interact_menu_fnc_createAction;

		// Map the action to the given object
		[_vehicle, 0, ["ACE_MainActions"], _action] call ace_interact_menu_fnc_addActionToObject;

		[_logName, 0, (format ["Registering action [%1] for rearming vehicle [%2]", _name, _vehString])] call RS_fnc_LoggingHelper;
	};
};

/*
	-- ACTIONRESPAWN --
	Adds action to respawn given vehicle within 5m distance from given object
	Was SAEF_VEH_fnc_RnR_ActionRespawn.
*/
if (toUpper _type == "ACTIONRESPAWN") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_objString",
			"_vehType",
			["_additionalScripts", []]
		];

		private
		[
			"_logName"
		];

		_logName = "SAEF RnR: Action - Respawn";

		if (isNil _objString) exitWith
		{
			[_logName, 2, (format ["Object [%1] does not exist!", _objString])] call RS_fnc_LoggingHelper;
		};

		private
		[
			"_object",
			"_name",
			"_text",
			"_action"
		];

		_object = (call compile _objString);

		_name = format["RespawnVehicle_%1", _vehString];
		_text = format ["Respawn %1", getText (configFile >> "CfgVehicles" >> _vehType >> "displayName")];

		// Remove the Action
		[player, 1, ["ACE_SelfActions", _name]] call ace_interact_menu_fnc_removeActionFromObject;

		// Respawn Action
		_action = 
		[
			_name, 
			_text, 
			"",
			{
				params ["_target", "_player", "_params"];

				["Respawn", _params] spawn SAEF_VEH_fnc_RnR;
			},
			{
				params ["_target", "_player", "_params"];
				_params params
				[
					"_vehString",
					"_object",
					"_vehType",
					"_additionalScripts"
				];

				((player distance _object) < 7.5)
			},
			{}, 
			[_vehString, _object, _vehType, _additionalScripts]
		] call ace_interact_menu_fnc_createAction;

		// Map the Action to the Player
		[player, 1, ["ACE_SelfActions"], _action, true] call ace_interact_menu_fnc_addActionToObject;

		[_logName, 0, (format ["Registering action [%1] for respawning vehicle [%2]", _name, _vehString])] call RS_fnc_LoggingHelper;
	};
};

/*
	-- ADDTOINITQUEUE --
	Adds the given parameters to our queue variable for later initialisation
	Was SAEF_VEH_fnc_RnR_AddToInitQueue.
*/
if (toUpper _type == "ADDTOINITQUEUE") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_objString",
			"_vehType"
		];

		// Add to the initialisation queue for player collection
		private
		[
			"_initQueue"
		];

		_initQueue = missionNamespace getVariable ["SAEF_RnR_InitQueue", []];
		_initQueue pushBack [_vehString, _objString];
		missionNamespace setVariable ["SAEF_RnR_InitQueue", _initQueue, true];

		// Create the vehicle setup
		private
		[
			"_variable"
		];

		_variable = (format ["SAEF_RnR_Vehicle_%1", _vehString]);
		missionNamespace setVariable [_variable, _this, true];
	};
};

/*
	-- GLOBALRENAME --
	Handles global renaming of vehicle
	Was SAEF_VEH_fnc_RnR_GlobalRename.
*/
if (toUpper _type == "GLOBALRENAME") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_vehVarName",
			["_isGlobal", false]
		];

		_vehicle setVehicleVarName _vehVarName;
		(call compile (format["%1 = _vehicle;", _vehVarName]));

		// Recursive call that will globally execute this function if the parameter is not set
		if (!_isGlobal) then
		{
			["GlobalRename", [_vehicle, _vehVarName, true]] remoteExecCall ["SAEF_VEH_fnc_RnR", 0, _vehicle];
		};
	};
};

/*
	-- INITQUEUEHANDLER --
	Handles the initialisation queue for this toolset
	Was SAEF_VEH_fnc_RnR_InitQueueHandler.
*/
if (toUpper _type == "INITQUEUEHANDLER") exitWith
{
	_params call
	{
		missionNamespace setVariable ["SAEF_RnR_InitQueueHandler", true, true];

		// Start-up delay
		sleep 10;

		while {(missionNamespace getVariable ["SAEF_RnR_InitQueueHandler", false])} do
		{
			private
			[
				"_initQueue"
			];

			_initQueue = missionNamespace getVariable ["SAEF_RnR_InitQueue", []];

			if (!(_initQueue isEqualTo [])) then
			{
				{
					_x params
					[
						"_vehString",
						"_objString"
					];

					private
					[
						"_checkVar"
					];

					_checkVar = (format ["SAEF_RnR_Vehicle_%1_Checked", _vehString]);

					{
						_x params ["_player"];

						if (!(_player getVariable [_checkVar, false])) then
						{
							_player setVariable [_checkVar, true, true];

							private
							[
								"_uid",
								"_queueName"
							];

							_uid = getPlayerUID _player;
							_queueName = (format ["SAEF_RnRQueue_%1", _uid]);

							["Enqueue", [_queueName, ["PlayerSetup", [_vehString, _objString]], "SAEF_VEH_fnc_RnR"]] remoteExecCall ["RS_MQ_fnc_Message", _player, false];
						};
					} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);
				} forEach _initQueue;
			};

			sleep 60;
		};
	};
};

/*
	-- PLAYERSETUP --
	Setups the Rearm and Repair functionality for a given vehicle for the player
	Was SAEF_VEH_fnc_RnR_PlayerSetup.
*/
if (toUpper _type == "PLAYERSETUP") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_objString"
		];

		private
		[
			"_logName"
		];

		_logName = "SAEF RnR: Player Setup";

		private
		[
			"_classLock",
			"_classLockVariable",
			"_add"
		];

		_classLockVariable = (format ["SAEF_RnR_Vehicle_%1_ClassLock", _vehString]);
		_classLock = missionNamespace getVariable [_classLockVariable, []];

		_add = true;
		if (!(_classLock isEqualTo [])) then
		{
			_add = false;

			{
				_class = _x;
				if ((typeOf player) == _class) then
				{
					_add = true;
				};
			} forEach _classLock;
		};

		if (_add) then
		{
			private
			[
				"_variable"
			];

			_variable = (format ["SAEF_RnR_Vehicle_%1", _vehString]);

			(missionNamespace getVariable [_variable, []]) params
			[
				["_tVehString", ""],
				["_tObjString", ""],
				["_tVehType", ""]
			];

			if ((_tVehString == "") || (_tObjString == "") || (_tVehType == "")) exitWith
			{
				// We cannot do anything with no saved variables
				[_logName, 1, (format ["Variable [%1] missing configuration [_tVehString: %2, _tObjString: %3, _tVehType: %4]", _variable, _tVehString, _tObjString, _tVehType])] call RS_fnc_LoggingHelper;
			};

			if (isNil _tObjString) exitWith
			{
				// We cannot do anything if the respawn position is gone
				[_logName, 1, (format ["Object [%1] must Exist!", _tObjString])] call RS_fnc_LoggingHelper;
			};

			// Source any additional scripts
			private
			[
				"_additionalScriptsVariable",
				"_additionalScripts"
			];

			_additionalScriptsVariable = (format ["SAEF_RnR_Vehicle_%1_AdditionalScripts", _vehString]);
			_additionalScripts = missionNamespace getVariable [_additionalScriptsVariable, []];

			// Setup the actions
			["ActionRearm", [_tVehString, _tObjString, _tVehType, _additionalScripts]] call SAEF_VEH_fnc_RnR;
			["ActionRespawn", [_tVehString, _tObjString, _tVehType, _additionalScripts]] call SAEF_VEH_fnc_RnR;
		};
	};
};

/*
	-- REARM --
	Rearms the given vehicle
	Was SAEF_VEH_fnc_RnR_Rearm.
*/
if (toUpper _type == "REARM") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_object",
			"_vehType",
			["_additionalScripts", []]
		];

		hint format ["Vehicle: Refuel, Repair and Rearm Started"];

		private
		[
			"_control",
			"_count"
		];

		_control = 30;
		_count = 1;

		while {!(isEngineOn _vehicle) && (_count < _control)} do
		{
			sleep 1;
			_count = _count + 1;
		};

		if (_count >= _control) then
		{
			_vehicle setFuel 1;
			_vehicle setDamage 0;
			_vehicle setVehicleAmmoDef 1;

			// Run any addition scripts if needed
			if (!(_additionalScripts isEqualTo [])) then
			{
				{
					_x params
					[
						"_params",
						"_script"
					];

					// Add the vehicle object to our parameters
					_params = [_vehicle] + _params;

					// Execute the script
					["Spawn", [_script, _params]] call RS_fnc_MissionScript;
				} forEach _additionalScripts;
			};

			hint format ["Vehicle: Refuel, Repair and Rearm Completed"];
		}
		else
		{
			hint format ["Vehicle: Refuel, Repair and Rearm Cancelled"];
		};
	};
};

/*
	-- RESPAWN --
	Respawns the Vehicle
	Was SAEF_VEH_fnc_RnR_Respawn.
*/
if (toUpper _type == "RESPAWN") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_object",
			"_vehType",
			["_additionalScripts", []]
		];

		private
		[
			"_exit",
			"_vehVarName",
			"_vehicle"
		];

		hint format ["Vehicle: Respawn Starting..."];

		_exit = false;
		_vehVarName = _vehString;

		// If it exists already we need to handle some stuff
		if (!(isNil _vehString)) then
		{
			_vehicle = (call compile _vehString);

			if (isEngineOn _vehicle) exitWith 
			{
				_exit = true;
				hint format ["Vehicle: Cannot respawn while the engine is running!"];
			};

			if (canMove _vehicle) exitWith 
			{
				_exit = true;
				hint format ["Vehicle: Cannot respawn while it is still functional!"];
			};

			hint format ["Vehicle: Respawning..."];

			// Reset the variable name
			_vehVarName = vehicleVarName _vehicle;
			_vehicle setVehicleVarName "";
			[_vehicle, ""] remoteExecCall ["setVehicleVarName", 0, _vehicle];

			sleep 5;
		};

		if (_exit) exitWith {};

		// Create the new Vehicle
		_vehicle = _vehType createVehicle (getPos _object);
		_vehicle setDir (getDir _object);

		// Run any addition scripts if needed
		if (!(_additionalScripts isEqualTo [])) then
		{
			{
				_x params
				[
					"_params",
					"_script"
				];

				// Add the vehicle object to our parameters
				_params = [_vehicle] + _params;

				// Execute the script
				["Spawn", [_script, _params]] call RS_fnc_MissionScript;
			} forEach _additionalScripts;
		};

		// Re-set the vehicle varname
		["GlobalRename", [_vehicle, _vehVarName]] call SAEF_VEH_fnc_RnR;

		// Reset the queue variable (this will automatically re-add the actions to all the players)
		private
		[
			"_checkVar"
		];

		_checkVar = (format ["SAEF_RnR_Vehicle_%1_Checked", _vehString]);

		{
			_x params ["_player"];
			_player setVariable [_checkVar, false, true];
		} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

		hint format ["Vehicle: Respawn Complete..."];

		/*
			END
		*/
	};
};

/*
	-- SETUP --
	Setups the Rearm and Repair functionality for a given vehicle
	Was SAEF_VEH_fnc_RnR_Setup.
*/
if (toUpper _type == "SETUP") exitWith
{
	_params call
	{
		params
		[
			"_vehString",
			"_objString"
		];

		private
		[
			"_logName"
		];

		_logName = "SAEF RnR: Setup";

		if (isNil _vehString) exitWith
		{
			// Vehicle is required for initial setup
			[_logName, 1, (format ["Vehicle [%1] is required for initial setup!", _vehString])] call RS_fnc_LoggingHelper;
		};

		if (isNil _objString) exitWith
		{
			// Object is required for initial setup
			[_logName, 1, (format ["Object [%1] is required for initial setup!", _objString])] call RS_fnc_LoggingHelper;
		};

		private
		[
			"_vehicle",
			"_object"
		];

		_vehicle = (call compile _vehString);
		_object = (call compile _objString);

		// Run any addition scripts if needed
		private
		[
			"_additionalScriptsVariable",
			"_additionalScripts"
		];

		_additionalScriptsVariable = (format ["SAEF_RnR_Vehicle_%1_AdditionalScripts", _vehString]);
		_additionalScripts = missionNamespace getVariable [_additionalScriptsVariable, []];

		if (!(_additionalScripts isEqualTo [])) then
		{
			{
				_x params
				[
					"_params",
					"_script"
				];

				// Add the vehicle object to our parameters
				_params = [_vehicle] + _params;

				// Execute the script
				["Spawn", [_script, _params]] call RS_fnc_MissionScript;
			} forEach _additionalScripts;
		};

		// Throw the initialisation into the queue
		["Enqueue", ["SAEF_RnRQueue", ["AddToInitQueue", [(vehicleVarName _vehicle), (vehicleVarName _object), (typeOf _vehicle)]], "SAEF_VEH_fnc_RnR"]] call RS_MQ_fnc_Message;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
