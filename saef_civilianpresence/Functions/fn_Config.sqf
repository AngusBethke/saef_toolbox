/**
	@namespace SAEF_CIVP
	@class Config
	@method SAEF_CIVP_fnc_Config
	@file fn_Config.sqf
	@summary Reads CfgSAEFCivilianPresence: GetEntry, GetTerrain, GetPopulation, ClassifyBuilding, PowerModels, PowerKind, FindPower

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```private _terrain = ["GetTerrain"] call SAEF_CIVP_fnc_Config;```
**/

/*
	fn_Config.sqf

	Description:
		Reads the civilian presence config. The mission's description.ext (the framework's per-terrain
		entries) wins over the toolbox defaults, for every value on its own:

			missionConfigFile >> CfgSAEFCivilianPresence >> Terrains >> <worldName>
			missionConfigFile >> CfgSAEFCivilianPresence >> Terrains >> Default
			configFile        >> CfgSAEFCivilianPresence >> Terrains >> <worldName>
			configFile        >> CfgSAEFCivilianPresence >> Terrains >> Default

	How to Call:
		["GetTerrain"] call SAEF_CIVP_fnc_Config;						// this world's settings as a HashMap
		["GetPopulation", ["Mediterranean"]] call SAEF_CIVP_fnc_Config;	// unit classes
		["GetPopulation", ["Mediterranean", "vehicles"]] call SAEF_CIVP_fnc_Config;	// household cars
		["ClassifyBuilding", [_building, _roles]] call SAEF_CIVP_fnc_Config;	// "home", "workplace", ...
		["FindPower", [_position, 50, _roles]] call SAEF_CIVP_fnc_Config;		// power objects near a position
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Config";

/*
	--------------
	-- GETENTRY --
	--------------

	Returns the first existing config entry for the path below CfgSAEFCivilianPresence, looking through the
	given classes in order, mission config first. Returns configNull when none has it.
*/
if (toUpper _type == "GETENTRY") exitWith
{
	_params params [["_classPaths", [], [[]]], ["_entryName", "", [""]]];

	private _entry = configNull;
	{
		private _root = _x >> "CfgSAEFCivilianPresence";
		{
			private _class = _root;
			{ _class = _class >> _x } forEach _x;

			private _candidate = [_class >> _entryName, _class] select (_entryName == "");
			if (!isNull _candidate) exitWith { _entry = _candidate };
		} forEach _classPaths;

		if (!isNull _entry) exitWith {};
	} forEach [missionConfigFile, configFile];

	_entry
};

/*
	----------------
	-- GETTERRAIN --
	----------------

	Returns this terrain's civilian settings as a HashMap: population, locationTypes, towns, maxTownRadius,
	minTownRadius, generatorRadius, clusterRadius, gridClusterRadius, powerSearchRadius, roles (a HashMap of role to lower-case class-name keywords;
	powerGrid and powerGenerators hold exact class names).
*/
if (toUpper _type == "GETTERRAIN") exitWith
{
	_params params [["_world", worldName, [""]]];

	private _classPaths = [["Terrains", _world], ["Terrains", "Default"]];
	private _read = {
		params ["_name", "_default"];
		private _entry = ["GetEntry", [_classPaths, _name]] call SAEF_CIVP_fnc_Config;

		if (isNull _entry) exitWith { _default };
		if (isText _entry) exitWith { getText _entry };
		if (isNumber _entry) exitWith { getNumber _entry };
		if (isArray _entry) exitWith { getArray _entry };
		_default
	};

	private _roles = createHashMap;
	{
		private _entry = ["GetEntry", [[["Terrains", _world, "Roles"], ["Terrains", "Default", "Roles"]], _x]]
			call SAEF_CIVP_fnc_Config;
		_roles set [_x, (getArray _entry) apply { toLower _x }];
	} forEach ["ignore", "garage", "leisure", "workplace", "home", "outdoor", "powerGrid", "powerGenerators"];

	createHashMapFromArray
	[
		["population", ["population", "Default"] call _read],
		["locationTypes", ["locationTypes", ["NameCityCapital", "NameCity", "NameVillage"]] call _read],
		["towns", ["towns", []] call _read],
		["maxTownRadius", ["maxTownRadius", 600] call _read],
		["minTownRadius", ["minTownRadius", 75] call _read],
		["generatorRadius", ["generatorRadius", 200] call _read],
		["clusterRadius", ["clusterRadius", 40] call _read],
		["gridClusterRadius", ["gridClusterRadius", 400] call _read],
		["powerSearchRadius", ["powerSearchRadius", 2000] call _read],
		["roles", _roles]
	]
};

/*
	-------------------
	-- GETPOPULATION --
	-------------------

	Returns a population's unit classes (or its vehicles[] or dogs[]), skipping classes this modset doesn't
	have. Falls back to the Default population when the name is unknown or none of its classes exist; a
	population that lists no vehicles or dogs on purpose (vehicles[] = {}) gets none.
*/
if (toUpper _type == "GETPOPULATION") exitWith
{
	_params params [["_name", "Default", [""]], ["_entryName", "units", [""]]];

	private _entry = configNull;
	private _classesOf = {
		params ["_populationName"];
		_entry = ["GetEntry", [[["Populations", _populationName]], _entryName]] call SAEF_CIVP_fnc_Config;
		(getArray _entry) select { isClass (configFile >> "CfgVehicles" >> _x) }
	};

	private _classes = [_name] call _classesOf;
	private _noneOnPurpose = _entryName != "units" && { !isNull _entry } && { (getArray _entry) isEqualTo [] };
	if ((_classes isEqualTo []) && { _name != "Default" } && { !_noneOnPurpose }) then
	{
		[_scriptTag, 2, ["[GETPOPULATION] Population [%1] has no usable %2 classes, using Default", _name, _entryName]]
			call RS_fnc_LoggingHelper;
		_classes = ["Default"] call _classesOf;
	};

	_classes
};

/*
	-----------------
	-- POWERMODELS --
	-----------------

	Returns the power classes' models (file name, lower case, with .p3d) mapped to "grid" or "generator",
	from their config. Built once and cached in SAEF_CIVP_PowerModels.
*/
if (toUpper _type == "POWERMODELS") exitWith
{
	_params params [["_roles", createHashMap, [createHashMap]]];

	private _models = missionNamespace getVariable "SAEF_CIVP_PowerModels";
	if (!isNil "_models") exitWith { _models };

	_models = createHashMap;
	{
		_x params ["_kind", "_classes"];
		{
			private _model = toLower (getText (configFile >> "CfgVehicles" >> _x >> "model"));
			if (_model != "") then
			{
				_model = (_model splitString "\\/") select -1;
				if ((_model find ".p3d") < 0) then { _model = _model + ".p3d" };
				_models set [_model, _kind];
			};
		} forEach _classes;
	} forEach [["grid", _roles getOrDefault ["powerGrid", []]], ["generator", _roles getOrDefault ["powerGenerators", []]]];

	missionNamespace setVariable ["SAEF_CIVP_PowerModels", _models];
	_models
};

/*
	---------------
	-- POWERKIND --
	---------------

	Returns "grid" or "generator" when the object is one of the Roles powerGrid or powerGenerators classes,
	by class name or, for terrain objects without one, by the classes' models; otherwise "".
*/
if (toUpper _type == "POWERKIND") exitWith
{
	_params params [["_object", objNull, [objNull]], ["_roles", createHashMap, [createHashMap]]];

	if (isNull _object) exitWith { "" };

	private _className = toLower (typeOf _object);
	if (_className in (_roles getOrDefault ["powerGrid", []])) exitWith { "grid" };
	if (_className in (_roles getOrDefault ["powerGenerators", []])) exitWith { "generator" };

	(["PowerModels", [_roles]] call SAEF_CIVP_fnc_Config) getOrDefault [toLower ((getModelInfo _object) select 0), ""]
};

/*
	---------------
	-- FINDPOWER --
	---------------

	Returns the power objects within the radius (2D) of the position: terrain objects (all of them, matched
	by class or model, as many terrain objects have no class) and placed objects such as generators (by
	class). Checks every terrain object in range, so keep the radius to a few kilometres.
*/
if (toUpper _type == "FINDPOWER") exitWith
{
	_params params [["_position", [0, 0, 0], [[]]], ["_radius", 50, [0]], ["_roles", createHashMap, [createHashMap]]];

	private _classes = (_roles getOrDefault ["powerGrid", []]) + (_roles getOrDefault ["powerGenerators", []]);
	private _models = ["PowerModels", [_roles]] call SAEF_CIVP_fnc_Config;

	// Checked inline: a town's search area holds tens of thousands of terrain objects (trees, rocks, ...)
	private _terrainObjects = (nearestTerrainObjects [_position, [], _radius, false, true]) select {
		(toLower ((getModelInfo _x) select 0)) in _models || { (toLower (typeOf _x)) in _classes }
	};
	private _placed = (nearestObjects [_position, _classes, _radius, false, true])
		select { (["PowerKind", [_x, _roles]] call SAEF_CIVP_fnc_Config) != "" };

	private _found = _terrainObjects + _placed;
	_found arrayIntersect _found
};

/*
	----------------------
	-- CLASSIFYBUILDING --
	----------------------

	Returns the building's role: "power" (PowerKind), "garage", "leisure", "workplace", "home", or "" when
	it matches none or matches an ignore keyword. Homes, workplaces and leisure places must have building
	positions, so civilians can go inside, unless they match outdoor.
*/
if (toUpper _type == "CLASSIFYBUILDING") exitWith
{
	_params params [["_building", objNull, [objNull]], ["_roles", createHashMap, [createHashMap]]];

	if (isNull _building) exitWith { "" };

	private _className = toLower (typeOf _building);
	private _matches = { ((_roles getOrDefault [_this, []]) findIf { _x in _className }) >= 0 };

	if ((["PowerKind", [_building, _roles]] call SAEF_CIVP_fnc_Config) != "") exitWith { "power" };
	if ("ignore" call _matches) exitWith { "" };

	private _role = ["garage", "leisure", "workplace", "home"] select { _x call _matches } param [0, ""];
	// People go inside homes, and inside workplaces and leisure places unless they are outdoor ones
	private _needsInside = _role == "home" || { (_role in ["leisure", "workplace"]) && { !("outdoor" call _matches) } };
	if (_needsInside && { (_building buildingPos -1) isEqualTo [] }) exitWith { "" };

	_role
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
