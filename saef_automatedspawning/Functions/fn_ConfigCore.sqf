/**
	@namespace SAEF_AS
	@class ConfigCore
	@method SAEF_AS_fnc_ConfigCore
	@file fn_ConfigCore.sqf
	@summary ConfigCore methods: 3DENValidation, Validation

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["3DENValidation", [...]] call SAEF_AS_fnc_ConfigCore;```
**/

/*
	fn_ConfigCore.sqf

	Description:
		ConfigCore methods. Each method keeps the code of the function it replaced (SAEF_AS_fnc_ConfigCore3DENValidation, SAEF_AS_fnc_ConfigCoreValidation); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: 3DENValidation, Validation
			_params		// (Optional) The method's parameters
		] call SAEF_AS_fnc_ConfigCore;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_AS ConfigCore";

/*
	-- 3DENVALIDATION --
	Validates all the core modules
	Was SAEF_AS_fnc_ConfigCore3DENValidation.
*/
if (toUpper _type == "3DENVALIDATION") exitWith
{
	_params call
	{
		// Get all of our eden entities
		all3DENEntities params ["_objects","_groups","_triggers","_systems","_waypoints","_markers","_layers","_comments"];

		private
		[
			"_validArray",
			"_informationArray",
			"_collectedTags"
		];

		_validArray = [];
		_informationArray = [];
		_collectedTags = [];

		{
			_x params ["_logic"];

			if ((typeOf _logic) == "SAEF_ModuleSpawnAreaConfigCore") then
			{
				(_logic get3DENAttribute "SAEF_ModuleSpawnAreaConfigCore_Tag") params 
				[
					["_tag", "no_tag"]
				];

				_collectedTags pushBack _tag;

				(["Validation", [_logic, _tag]] call SAEF_AS_fnc_ConfigCore) params
				[
					"_configArray",
					"_valid",
					"_infoArray"
				];

				_validArray pushBack _valid;
				_informationArray = _informationArray + _infoArray;
			};
		} forEach _systems;

		// Validate the spawn area and hunter killer modules if we have any collected tags
		if (!(_collectedTags isEqualTo [])) then
		{
			{
				_x params ["_logic"];

				if ((typeOf _logic) in ["SAEF_ModuleSpawnArea", "SAEF_ModuleSpawnHunterKiller", "SAEF_ModuleSpawnHunterKillerPosition"]) then
				{
					(_logic get3DENAttribute (format ["%1_Tag", (typeOf _logic)])) params 
					[
						["_tag", "no_tag"]
					];

					if (!(_tag in _collectedTags)) then
					{
						_validArray pushBack false;
						_informationArray = _informationArray 
							+ [1, (format ["Module [%1 : %2] has a tag [%3] that is not configured by a core module!", (typeOf _logic), _logic, _tag])];
					};
				};
			} forEach _systems;
		};

		if (false in _validArray) then
		{
			private
			[
				"_errorStr"
			];

			_errorStr = "SAEF Spawn Configuration Errors:";

			{
				_x params
				[
					"_level",
					"_info"
				];

				if (_level == 1) then
				{
					_errorStr = _errorStr + "<br/>" + _info;
				};

				["ConfigCore3DENValidation", _level, _info] call RS_fnc_LoggingHelper;
			} forEach _informationArray;

			[_errorStr, 1] call BIS_fnc_3DENNotification;
		};
	};
};

/*
	-- VALIDATION --
	Validates the core module
	Was SAEF_AS_fnc_ConfigCoreValidation.
*/
if (toUpper _type == "VALIDATION") exitWith
{
	_params call
	{
		params
		[
			"_logic",
			"_tag"
		];

		// Check Logic Objects that are nearby or sync'd
		private
		[
			"_syncedObjects",
			"_infoArray",
			"_newConfigArray"
		];

		_syncedObjects = [_logic] call SAEF_AS_fnc_GetSynchronizedObjects;

		_infoArray = [];
		_newConfigArray = [["", []],["", []],["", []],["", []]];

		if (_syncedObjects isEqualTo []) exitWith
		{
			_infoArray pushBack [1, (format ["Cannot create configuration with no synchronised entities!"])];
			[_newConfigArray, false, _infoArray]
		};

		// Fetch information from sync'd objects
		private
		[
			"_failed"
			,"_configArray"
		];

		_failed = false;
		_configArray = [];

		{
			_x params ["_syncedObject"];

			private
			[
				"_childSyncedObjects"
			];

			_childSyncedObjects = [_syncedObject] call SAEF_AS_fnc_GetSynchronizedObjects;

			if (_childSyncedObjects isEqualTo []) exitWith
			{
				_failed = true;
				_infoArray pushBack [1, (format ["Synchronised object [%1: %2] has no child synchronised objects!", _syncedObject, (typeOf _syncedObject)])];
			};

			private
			[
				"_classnames"
			];

			_classnames = [];
			{
				_x params ["_object"];
				_classnames pushBack (typeOf (vehicle _object));

				// After we've gotten the classname we need to pull this object out of the array
				_childSyncedObjects = _childSyncedObjects - [_object];

				// If this isn't 3DEN then we need to delete these units
				if (!is3DEN) then
				{
					// If this is a vehicle we need to delete the crew
					{
						_x params ["_crew"];

						if (_crew != _object) then
						{
							deleteVehicle _crew;
						};
					} forEach crew _object;

					// Cleanup the object
					deleteVehicle _object;
				};

			} forEach _childSyncedObjects;

			switch (typeOf _syncedObject) do
			{
				case "SAEF_ModuleSpawnAreaConfigUnits":
				{
					_configArray pushBack [(format ["%1_units", _tag]), _classnames];
				};
				case "SAEF_ModuleSpawnAreaConfigLightVehicles":
				{
					_configArray pushBack [(format ["%1_lightvehicles", _tag]), _classnames];
				};
				case "SAEF_ModuleSpawnAreaConfigHeavyVehicles":
				{
					_configArray pushBack [(format ["%1_heavyvehicles", _tag]), _classnames];
				};
				case "SAEF_ModuleSpawnAreaConfigParaVehicles":
				{
					_configArray pushBack [(format ["%1_paravehicles", _tag]), _classnames];
				};
				default {};
			};
		} forEach _syncedObjects;

		private
		[
			"_valid"
		];

		_valid = true;

		// Exit out if synchronised object collection failed
		if (_failed) exitWith
		{
			_infoArray pushBack [1, (format ["Synchronised object processing failed!"])];
			[_newConfigArray, false, _infoArray]
		};

		{
			_x params
			[
				"_configName"
				,"_classnames"
			];

			switch _configName do
			{
				case (format ["%1_units", _tag]):
				{
					{
						_x params ["_classname"];

						// If our classname is not a man, this needs to be pulled out
						if (!(_classname isKindOf ["Man", configFile >> "CfgVehicles"])) then
						{
							_classnames = _classnames - [_classname];
						};
					} forEach _classnames;

					if (_classnames isEqualTo []) then
					{
						_valid = false;
						_infoArray pushBack [1, (format ["Unit classname validation removed all classnames (ensure at least one unit of type 'man' is synchronised)!"])];
					}
					else
					{
						_newConfigArray set [0, [_configName, _classnames]];
					};
				};
				case (format ["%1_lightvehicles", _tag]):
				{
					{
						_x params ["_classname"];

						// If our classname is not a vehicle, this needs to be pulled out
						if (!(_classname isKindOf ["LandVehicle", configFile >> "CfgVehicles"])) then
						{
							_classnames = _classnames - [_classname];
						};
					} forEach _classnames;

					if (_classnames isEqualTo []) then
					{
						_valid = false;
						_infoArray pushBack [1, (format ["Light vehicle classname validation removed all classnames (ensure at least one unit of type 'land vehicle' is synchronised)!"])];
					}
					else
					{
						_newConfigArray set [1, [_configName, _classnames]];
					};
				};
				case (format ["%1_heavyvehicles", _tag]):
				{
					{
						_x params ["_classname"];

						// If our classname is not a vehicle, this needs to be pulled out
						if (!(_classname isKindOf ["LandVehicle", configFile >> "CfgVehicles"])) then
						{
							_classnames = _classnames - [_classname];
						};
					} forEach _classnames;

					if (_classnames isEqualTo []) then
					{
						_valid = false;
						_infoArray pushBack [1, (format ["Heavy vehicle classname validation removed all classnames (ensure at least one unit of type 'land vehicle' is synchronised)!"])];
					}
					else
					{
						_newConfigArray set [2, [_configName, _classnames]];
					};
				};
				case (format ["%1_paravehicles", _tag]):
				{
					{
						_x params ["_classname"];

						// If our classname is not a plane or helicopter, this needs to be pulled out
						if (!((_classname isKindOf ["Helicopter", configFile >> "CfgVehicles"]) || (_classname isKindOf ["Plane", configFile >> "CfgVehicles"]))) then
						{
							_classnames = _classnames - [_classname];
						};
					} forEach _classnames;

					if (_classnames isEqualTo []) then
					{
						_valid = false;
						_infoArray pushBack [1, (format ["Paradrop vehicle classname validation removed all classnames (ensure at least one unit of type 'helicopter' or 'plane' is synchronised)!"])];
					}
					else
					{
						_newConfigArray set [3, [_configName, _classnames]];
					};
				};
				default {};
			};

			if (!_valid) exitWith {};
		} forEach _configArray;

		// Double check validation for our new configuration
		{
			_x params
			[
				"_configName", 
				"_classnames"
			];

			if (_configName == "") then
			{
				_valid = false;

				private
				[
					"_typeOfConfig"
				];

				_typeOfConfig = "";

				switch _forEachIndex do
				{
					case 0 :
					{
						_typeOfConfig = "Unit";
					};
					case 1 :
					{
						_typeOfConfig = "Light Vehicle";
					};
					case 2 :
					{
						_typeOfConfig = "Heavy Vehicle";
					};
					case 3 :
					{
						_typeOfConfig = "Paradrop Vehicle";
					};
					default {};
				};

				_infoArray pushBack [1, (format ["%1 configuration module is missing!", _typeOfConfig])];
			};
		} forEach _newConfigArray;

		// Exit out if our validation failed
		if (!_valid) exitWith
		{
			_infoArray pushBack [1, (format ["Validation for synchronised objects failed!"])];
			[_newConfigArray, false, _infoArray]
		};

		// Return our configuration
		[_newConfigArray, true, _infoArray]
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
