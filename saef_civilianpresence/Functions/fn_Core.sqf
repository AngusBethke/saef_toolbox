/**
	@namespace RS_CP
	@class Core
	@method RS_CP_fnc_Core
	@file fn_Core.sqf
	@summary Core methods: CreateUnit, Deactivation, DeleteUnit, GetObjects, HandleUnits, Init

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["CreateUnit", [...]] call RS_CP_fnc_Core;```
**/

/*
	fn_Core.sqf

	Description:
		Core methods. Each method keeps the code of the function it replaces; those functions
		(RS_CP_fnc_CoreCreateUnit, RS_CP_fnc_CoreDeactivation, RS_CP_fnc_CoreDeleteUnit, RS_CP_fnc_CoreGetObjects, RS_CP_fnc_CoreHandleUnits, RS_CP_fnc_CoreInit) still exist as deprecated aliases.

	How to Call:
		[
			_type,		// The method: CreateUnit, Deactivation, DeleteUnit, GetObjects, HandleUnits, Init
			_params		// (Optional) The method's parameters
		] call RS_CP_fnc_Core;
*/

#include "\A3\modules_F_Tacops\Ambient\CivilianPresence\defines.inc"

params ["_type", ["_params", []]];

private _scriptTag = "RS_CP Core";

/*
	-- CREATEUNIT --
	Handles the creation of units for civilian presence
	Was RS_CP_fnc_CoreCreateUnit.
*/
if (toUpper _type == "CREATEUNIT") exitWith
{
	_params call
	{
		/*
			fn_CorecreateUnit.sqf
			Description: Handles the creation of units for civilian presence

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_module", objNull, [objNull]],
		    ["_pos", [], [[]]]
		];

		// randomize position
		if (count _pos == 0) then 
		{
		    _pos = getPos selectRandom (_module getVariable ["#modulesUnit", []]);
		};

		private _posASL = (AGLtoASL _pos) vectorAdd [0, 0, 1.5];

		// Check if any player can see the point of creation
		private _seenBy = allplayers select {
		    _x distance _pos < 50 || {
		        (_x distance _pos < 150 && {
		            ([_x, "VIEW"] checkVisibility [eyePos _x, _posASL]) > 0.5
		        })
		    }
		};

		// terminate if any player can see the position
		if (count _seenBy > 0) exitwith 
		{
		    objNull
		};

		private _class = format["CivilianPresence_%1", selectRandom (_module getVariable ["#UnitTypes", []])];

		private _unit = if (_module getVariable ["#useAgents", true]) then 
		{
		    createAgent [_class, _pos, [], 0, "NONE"];
		} 
		else 
		{
		    (creategroup civilian) createUnit [_class, _pos, [], 0, "NONE"];
		};

		// Make backlink to the core module
		_unit setVariable ["#core", _module];

		_unit setBehaviour "CARELESS";
		_unit spawn (_module getVariable ["#onCreated", {}]);
		_unit execFSM "A3\modules_F_Tacops\Ambient\CivilianPresence\FSM\behavior.fsm";

		private _customClass = selectRandom (_module getVariable ["#unitTypesOverride", [""]]);
		[_unit, _customClass] spawn
		{
		    params
		    [
		        "_unit",
		        "_customClass"
		    ];

		    if (_customClass != "") then 
			{
		        _unit setUnitLoadout (getUnitloadout (configFile >> "Cfgvehicles" >> _customClass));

		        ([_unit, _customClass] call RS_CP_fnc_GetCompatiblefacesfromConfig) params ["_face", "_voice"];
		        [_unit, _face, _voice] remoteExecCall ["BIS_fnc_setIdentity", 0, true];
		    };
		};

		_unit
	};
};

/*
	-- DEACTIVATION --
	Disables the civilian presence handler
	Was RS_CP_fnc_CoreDeactivation.
*/
if (toUpper _type == "DEACTIVATION") exitWith
{
	_params call
	{
		/*
			fn_CoreDeactivation.sqf
			Description: Disables the civilian presence handler

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_moduleString", "", [""]]
		];

		private
		[
			"_module"	
		];

		{
			if ((_x getVariable ["SAEF_CivilianPresenceLogicName", ""]) == _moduleString) then
		    {
		        _module = _x;
		    };
		} forEach (entities "Logic");

		if (isNil "_module") exitWith
		{
		    ["RS Civilian Presence", 1, (format ["Civilian Presence %1 terminated. Logic entity given doesn't exist...", _moduleString])] call RS_fnc_loggingHelper;
		};

		if (is3DEN) exitwith {};

		["RS Civilian Presence", 3, (format ["Civilian Presence %1 de-activating...", _module])] call RS_fnc_loggingHelper;

		_module setVariable ['#active', false, true];
	};
};

/*
	-- DELETEUNIT --
	Attempts to delete a given unit
	Was RS_CP_fnc_CoreDeleteUnit.
*/
if (toUpper _type == "DELETEUNIT") exitWith
{
	_params call
	{
		/*
			fn_CoreDeleteUnit.sqf
			Description: Attempts to delete a given unit

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_module", objNull, [objNull]],
		    ["_unit", objNull, [objNull]]
		];

		if (isNull _unit) exitWith 
		{
		    false
		};

		private _seenBy = allplayers select {
		    _x distance _unit < 50 || {
		        (_x distance _unit < 150 && {
		            ([_x, "VIEW", _unit] checkVisibility [eyePos _x, eyePos _unit]) > 0.5
		        })
		    }
		};

		private _candelete = count _seenBy == 0;

		if (_candelete) then 
		{
		    _unit call (_module getVariable ["#onDeleted", {}]);
		    deletevehicle _unit;
		};

		_candelete
	};
};

/*
	-- GETOBJECTS --
	Returns linked objects
	Was RS_CP_fnc_CoreGetObjects.
*/
if (toUpper _type == "GETOBJECTS") exitWith
{
	_params call
	{
		/*
			fn_CoreGetobjects.sqf
			Description: Returns linked objects

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_module", objNull, [objNull]],
		    ["_objectType", "", [""]]
		];

		private
		[
		    "_objectsTemp"
		];

		if (_objectType == "") exitwith 
		{
		    []
		};

		private _objects = _module getVariable _objectType;

		if (isNil {_objects}) then
		{
		    private _area = _module getVariable ["#area", []];

		    if (count _area == 0) then 
			{
		        _area = [getPos _module];
		        _area append (_module getVariable ["objectarea", []]);

		        _module setVariable ["#area", _area];
		    };

		    _objectsTemp = (entities [["Logic"], []]) inAreaArray _area;

		    _objects = [];
		    {
		        if ((_x getVariable ["LogicType", ""]) == _objectType) then 
				{
		            _objects pushBack _x;
		        };
		    } forEach _objectsTemp;
		};

		_module setVariable [_objectType, _objects];

		_objects
	};
};

/*
	-- HANDLEUNITS --
	Monitor number of units and spawn / delete some as needed
	Was RS_CP_fnc_CoreHandleUnits.
*/
if (toUpper _type == "HANDLEUNITS") exitWith
{
	_params call
	{
		/*
			fn_CoreHandleUnits.sqf
			Description: Monitor number of units and spawn / delete some as needed

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_module", objNull, [objNull]]
		];

		["RS Civilian Presence", 3, (format ["Civilian Presence %1 handle units initialised...", _module])] call RS_fnc_loggingHelper;

		private _units = _module getVariable ["#units", []];
		private _maxunits = _module getVariable ["#unitCount", 0];
		private _active = false;

		while
		{
		    _active = _module getVariable ["#active", false];
		    _units = _units select {
		        !isNull _x && {
		            alive _x
		        }
		    };

		    (_active && _maxunits > 0) || (!_active && count _units > 0)
		}
		do
		{
		    if (_active) then 
			{
		        if (((count _units) < _maxunits) && ([civilian, (missionnamespace getVariable ["SAEF_CivilianPresence_MaxTotalUnitcount", 48])] call RS_CP_fnc_CheckAgainsttotalRunningAi)) then 
				{
		            private _unit = [_module] call RS_CP_fnc_CoreCreateUnit;
		            if (!isNull _unit) then 
					{
		                _units pushBack _unit
		            };
		        };
		    } 
			else 
			{
		        private _unit = selectRandom _units;
		        private _deleted = [_module, _unit] call RS_CP_fnc_CoreDeleteUnit;

		        if (_deleted) then 
				{
		            _units = _units - [_unit];
		        };
		    };

		    // Compact & store units array
		    _units = _units select {
		        !isNull _x && {
		            alive _x
		        }
		    };
		    _module setVariable ["#units", _units];

		    sleep 10;
		};

		// Mark the unit handling as terminated
		_module setVariable ["#unitHandlingRunning", false];
	};
};

/*
	-- INIT --
	Handles the civilian Presence initialisation
	Was RS_CP_fnc_CoreInit.
*/
if (toUpper _type == "INIT") exitWith
{
	_params call
	{
		/*
			fn_CoreInit.sqf
			Description: Handles the civilian Presence initialisation

			Originally Developed by Bohemia interactive
		*/

		params
		[
		    ["_moduleString", "", [""]],
		    ["_activated", true, [true]]
		];

		private
		[
			"_module"	
		];

		{
			if ((_x getVariable ["SAEF_CivilianPresenceLogicName", ""]) == _moduleString) then
		    {
		        _module = _x;
		    };
		} forEach (entities "Logic");

		if (isNil "_module") exitWith
		{
		    ["RS Civilian Presence", 1, (format ["Civilian Presence %1 terminated. Logic entity given doesn't exist...", _moduleString])] call RS_fnc_loggingHelper;
		};

		if (is3DEN) exitwith {};

		["RS Civilian Presence", 3, (format ["Civilian Presence %1 initialised...", _module])] call RS_fnc_loggingHelper;

		// Get unit and safespot modules in area
		private _modulesUnit = [_module, "ModuleCivilianPresenceUnit_F"] call RS_CP_fnc_CoreGetobjects;
		private _modulesSafeSpots = [_module, "ModuleCivilianPresenceSafeSpot_F"] call RS_CP_fnc_CoreGetobjects;

		// Check setup validity
		if (count _modulesUnit == 0 || count _modulesSafeSpots == 0) exitwith 
		{
		    ["RS Civilian Presence", 1, (format ["Civilian Presence %1 terminated. There neeeds to be at least 1 spawnpoint and 1 position module.", _module])] call RS_fnc_loggingHelper;
		};

		// flag module activity
		_module setVariable ["#active", _activated];

		// Check if continuous spawning thread is running and start it, if not
		private _unitHandlingRunning = _module getVariable ["#unitHandlingRunning", false];
		if (_activated && !_unitHandlingRunning) then 
		{
		    _module setVariable ["#unitHandlingRunning", true];

		    [_module] spawn RS_CP_fnc_CoreHandleUnits;
		};

		// Block sub-sequent executions
		if (_module getVariable ["#initialized", false]) exitwith {};
		_module setVariable ["#initialized", true];

		// Register module specific functions
		[
		    "\A3\modules_F_Tacops\Ambient\CivilianPresence\Functions\",
		    "bis_fnc_cp_",
		    [
		        "debug",
		        "getQueueDelay",
		        "main",
		        "addThreat",
		        "getSafespot"
		    ]
		]
		call bis_fnc_loadFunctions;

		_module setVariable ["#modulesUnit", _modulesUnit];
		_module setVariable ["#modulesSafeSpots", _modulesSafeSpots];

		{
		    private _safespot = _x;
		    private _safespotPos = getPos _safespot;
		    _safespotPos set [2, 0];

		    if (_safespot getVariable ["#useBuilding", false]) then 
			{
		        _building = nearestBuilding _safespotPos;

		        if (_building distance2D _safespotPos > 50) then 
				{
		            _building = objNull
		        };

		        if (!isNull _building && { count (_building buildingPos -1) > 0 }) then
		        {
		            _safespot setVariable ["#positions", (_building buildingPos -1) call BIS_fnc_arrayShuffle];
		        } 
				else 
				{
		            _safespot setVariable ["#positions", [_safespotPos]];
		        };
		    } 
			else 
			{
		        _safespot setVariable ["#positions", [_safespotPos]];
		    };
		} forEach _modulesSafeSpots;

		// try set unit types override from the variable
		if (!((missionnamespace getVariable ["SAEF_CivilianPresence_UnitTypes", []]) isEqualto [])) then 
		{
		    _module setVariable ["#unitTypesOverride", (missionnamespace getVariable ["SAEF_CivilianPresence_UnitTypes", []])];
		};

		// Prepare unit types
		private _cfgUnittypes = configFile >> "Cfgvehicles" >> "ModulecivilianPresence_F" >> "UnitTypes" >> worldName;
		if (isNull _cfgUnittypes) then 
		{
		    _cfgUnittypes = configFile >> "Cfgvehicles" >> "ModulecivilianPresence_F" >> "UnitTypes" >> "Other"
		};
		_module setVariable ["#unitTypes", getArray _cfgUnittypes];

		// Will let the handler spawn the units

		// Debug
		if (_module getVariable ["#debug", false]) then 
		{
		    private _paramsDraw3D = missionnamespace getVariable ["bis_fnc_ModuleCivilianPresence_paramsDraw3D", []];
		    private _handle = addMissionEventHandler ["Draw3D", {
		        ["debug"] call bis_fnc_cp_debug;
		    }];
		    _paramsDraw3D set [_handle, _module];
		    bis_fnc_modulecivilianPresence_paramsDraw3D = _paramsDraw3D;
		};
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
