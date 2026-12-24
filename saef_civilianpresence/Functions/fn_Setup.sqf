/**
	@namespace SAEF_CIVP
	@class Setup
	@method SAEF_CIVP_fnc_Setup
	@file fn_Setup.sqf
	@summary Eden: generates the civilian setup modules (Generate, Furnish, Clear, Survey, Towns, AssignBuildings, IsExcluded, ExclusionAreas, AreaSize, Spread, PlaceTown, PowerClusters, PlacePower)

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Generate"] call SAEF_CIVP_fnc_Setup;``` (Eden: Tools > Generate SAEF civilian setup)
**/

/*
	fn_Setup.sqf

	Description:
		Builds a mission's civilian setup inside the Eden Editor, from every Civilian Setup module and the
		terrain config (SAEF_CIVP_fnc_Config). Everything goes into a "Civilian Presence" layer:

			Civilian Presence
				Power					one Power Station module per cluster of power objects whose
										supply area reaches a town (PlacePower)
				<Town>					the Town module (its area fits the town's buildings), and a Home,
										Workplace or Leisure module on each building of that role

		Generating again only adds towns that have no Town module yet, so hand edits are kept. Clear deletes
		the whole layer. One Ctrl+Z undoes either.

	How to Call:
		["Generate"] call SAEF_CIVP_fnc_Setup;	// Eden; Tools > Generate SAEF civilian setup
		["Survey"] call SAEF_CIVP_fnc_Setup;	// Eden; logs building classes per role, copies them to the clipboard
		["Furnish"] call SAEF_CIVP_fnc_Setup;	// Eden; ZEI interiors in the buildings of the place modules
		["Clear"] call SAEF_CIVP_fnc_Setup;		// Eden; Tools > Clear SAEF civilian setup
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Setup";
private _rootLayerName = "Civilian Presence";
private _powerLayerName = "Power";

/*
	------------------
	-- SETUPMODULES --
	------------------

	Returns every Civilian Setup module in Eden as [position, radius, limitToAO, homesPerTown, otherHouses];
	radius 0 becomes the whole map.
*/
if (toUpper _type == "SETUPMODULES") exitWith
{
	((all3DENEntities select 3) select { (typeOf _x) == "SAEF_ModuleCivilianSetup" }) apply {
		private _radius = (_x get3DENAttribute "SAEF_ModuleCivilianSetup_Radius") param [0, 0];
		if (_radius <= 0) then { _radius = worldSize * 1.5 };

		[
			((_x get3DENAttribute "position") param [0, [0, 0, 0]]),
			_radius,
			(_x get3DENAttribute "SAEF_ModuleCivilianSetup_LimitToAO") param [0, false],
			(_x get3DENAttribute "SAEF_ModuleCivilianSetup_HomesPerTown") param [0, 20],
			(_x get3DENAttribute "SAEF_ModuleCivilianSetup_OtherHouses") param [0, 0]
		]
	}
};

/*
	-----------
	-- TOWNS --
	-----------

	Returns the towns inside a setup module's radius as [name, [x, y], maxRadius]: the terrain config's
	towns when it lists any, otherwise the map's locations of its location types. With limitToAO only towns
	inside a territory AO marker (mkr_ao_) count.
*/
if (toUpper _type == "TOWNS") exitWith
{
	_params params ["_centre", "_radius", "_limitToAO", "_terrain"];

	private _maxRadius = _terrain get "maxTownRadius";
	private _towns = (_terrain get "towns") apply {
		_x params ["_name", "_townX", "_townY", ["_townRadius", _maxRadius]];
		[_name, [_townX, _townY], _townRadius]
	};

	if (_towns isEqualTo []) then
	{
		_towns = (nearestLocations [_centre, _terrain get "locationTypes", worldSize * 1.5]) apply {
			[text _x, (locationPosition _x) select [0, 2], _maxRadius]
		};
	};

	_towns = _towns select { ((_x select 1) distance2D _centre) <= _radius };

	if (_limitToAO) then
	{
		private _aoAreas = (["MarkersNamed", ["mkr_ao_"]] call SAEF_SH_fnc_Territory) apply {
			["MarkerArea", [_x]] call SAEF_SH_fnc_Territory
		};

		if (_aoAreas isEqualTo []) then
		{
			[_scriptTag, 2, "[TOWNS] Only Towns in the AO is ticked, but the mission has no mkr_ao_ markers"]
				call RS_fnc_LoggingHelper;
		};

		_towns = _towns select {
			private _position = (_x select 1) + [0];
			(_aoAreas findIf { _position inArea _x }) >= 0
		};
	};

	_towns
};

/*
	-----------------
	-- ISEXCLUDED --
	-----------------

	True when the building lies in the area of a Civilian Exclusion module (areas as ExclusionAreas gives
	them). Those buildings are left alone (no modules, no damage, no interiors), e.g. houses soldiers have
	taken over.
*/
if (toUpper _type == "ISEXCLUDED") exitWith
{
	_params params [["_building", objNull, [objNull]], ["_areas", [], [[]]]];

	(_areas findIf { _building inArea _x }) >= 0
};

/*
	--------------------
	-- EXCLUSIONAREAS --
	--------------------

	Eden. Returns every Civilian Exclusion module's area as [centre, a, b, angle, isRectangle].
*/
if (toUpper _type == "EXCLUSIONAREAS") exitWith
{
	((all3DENEntities select 3) select { (typeOf _x) == "SAEF_ModuleCivilianExclusion" }) apply {
		(["AreaSize", [_x, [15, 15]]] call SAEF_CIVP_fnc_Setup) params ["_a", "_b"];
		[
			(_x get3DENAttribute "position") param [0, [0, 0, 0]],
			_a, _b,
			((_x get3DENAttribute "rotation") param [0, [0, 0, 0]]) select 2,
			(_x get3DENAttribute "isRectangle") param [0, false]
		]
	}
};

/*
	--------------
	-- AREASIZE --
	--------------

	Eden. Returns a module's area as [a, b], or the default when it can't be read. The modules' areas have no
	height, so Eden keeps them in "size2"; setting "size3" on them returns true but changes nothing
	(https://feedback.bistudio.com/T188361).
*/
if (toUpper _type == "AREASIZE") exitWith
{
	_params params ["_module", "_default"];

	private _size = (_module get3DENAttribute "size2") param [0, []];
	if ((count _size) < 2) then { _size = (_module get3DENAttribute "size3") param [0, _default] };

	_size select [0, 2]
};

/*
	---------------------
	-- ASSIGNBUILDINGS --
	---------------------

	Gives every building near the towns to its nearest town and sorts it by role. Buildings in a Civilian Exclusion
	module's area are skipped (IsExcluded). Returns, per town in the same order, a HashMap of role to buildings
	plus "radius": the distance that covers the town's homes, workplaces and leisure places.
*/
if (toUpper _type == "ASSIGNBUILDINGS") exitWith
{
	_params params ["_towns", "_terrain"];

	private _roles = _terrain get "roles";
	private _exclusions = ["ExclusionAreas"] call SAEF_CIVP_fnc_Setup;
	// Keyed by world position: objects can't be HashMap keys. Value: [building, town index, distance]
	private _nearestTown = createHashMap;

	{
		_x params ["", "_position", "_maxRadius"];
		private _townIndex = _forEachIndex;
		{
			private _key = str (getPosWorld _x);
			private _distance = _x distance2D _position;
			private _current = _nearestTown getOrDefault [_key, [objNull, -1, 1e10]];
			if (_distance < (_current select 2)) then { _nearestTown set [_key, [_x, _townIndex, _distance]] };
		} forEach (nearestObjects [_position + [0], ["House", "Building"], _maxRadius, true]);
	} forEach _towns;

	private _result = _towns apply {
		createHashMapFromArray [["home", []], ["workplace", []], ["leisure", []], ["garage", []], ["radius", 0]]
	};

	{
		_y params ["_building", "_townIndex", "_distance"];
		private _role = ["ClassifyBuilding", [_building, _roles]] call SAEF_CIVP_fnc_Config;
		if (_role != "" && { ["IsExcluded", [_building, _exclusions]] call SAEF_CIVP_fnc_Setup }) then { _role = "" };

		if (_role in ["home", "workplace", "leisure", "garage"]) then
		{
			private _town = _result select _townIndex;
			(_town get _role) pushBack _building;

			if (_role != "garage") then { _town set ["radius", (_town get "radius") max _distance] };
		};
	} forEach _nearestTown;

	_result
};

/*
	------------
	-- SPREAD --
	------------

	Picks up to count positions spread evenly: the one nearest the centre first, then each time the one
	farthest from all picked so far. Returns their indices, in the order picked.
*/
if (toUpper _type == "SPREAD") exitWith
{
	_params params [["_positions", [], [[]]], ["_count", 0, [0]], ["_centre", [0, 0], [[]]]];

	if (_positions isEqualTo [] || { _count <= 0 }) exitWith { [] };

	private _nearestIndex = 0;
	{
		if ((_x distance2D _centre) < ((_positions select _nearestIndex) distance2D _centre)) then { _nearestIndex = _forEachIndex };
	} forEach _positions;

	private _picked = [_nearestIndex];
	private _gaps = _positions apply { _x distance2D (_positions select _nearestIndex) };

	while { (count _picked) < (_count min (count _positions)) } do
	{
		private _farthest = 0;
		{ if (_x > (_gaps select _farthest)) then { _farthest = _forEachIndex } } forEach _gaps;
		if ((_gaps select _farthest) <= 0) exitWith {};

		_picked pushBack _farthest;
		private _new = _positions select _farthest;
		{ _gaps set [_forEachIndex, _x min ((_positions select _forEachIndex) distance2D _new)] } forEach +_gaps;
	};

	_picked
};

/*
	---------------
	-- PLACETOWN --
	---------------

	Places one town's layer: the Town module sized to its buildings and a module on each home, workplace
	and leisure place. A home with a garage within 20 m gets the Garage attribute. With homesPerTown above
	0 only that many homes are kept, spread evenly (Spread); the rest get a Civilian Damage module in a
	"Damaged Houses" sub-layer when otherHouses asks for it (1 damaged, 2 one in three destroyed,
	3 destroyed). Returns the Town module; the buildings' "home" list becomes the homes placed.
*/
if (toUpper _type == "PLACETOWN") exitWith
{
	_params params ["_rootLayer", "_town", "_buildings", "_terrain", ["_homesPerTown", 0, [0]], ["_otherHouses", 0, [0]]];
	_town params ["_name", "_position"];

	private _layer = _rootLayer add3DENLayer _name;

	private _homes = _buildings get "home";
	private _otherHomes = [];
	if (_homesPerTown > 0 && { (count _homes) > _homesPerTown }) then
	{
		private _keep = ["Spread", [_homes apply { getPosATL _x }, _homesPerTown, _position]] call SAEF_CIVP_fnc_Setup;
		{ if !(_forEachIndex in _keep) then { _otherHomes pushBack _x } } forEach _homes;
		_homes = _keep apply { _homes select _x };
		_buildings set ["home", _homes];
	};
	private _radius = ((_buildings get "radius") + 25) max (_terrain get "minTownRadius");

	private _townModule = create3DENEntity ["Logic", "SAEF_ModuleCivilianTown", _position + [0]];
	_townModule set3DENAttribute ["size2", [_radius, _radius]];	// not size3, see AreaSize
	_townModule set3DENAttribute ["SAEF_ModuleCivilianTown_TownName", _name];
	_townModule set3DENLayer _layer;

	private _place = {
		params ["_building", "_moduleClass"];
		private _module = create3DENEntity ["Logic", _moduleClass, ((getPosATL _building) select [0, 2]) + [0]];
		_module set3DENLayer _layer;
		_module
	};

	private _garages = +(_buildings get "garage");
	{
		private _home = [_x, "SAEF_ModuleCivilianHome"] call _place;
		private _building = _x;
		private _garageIndex = _garages findIf { (_x distance2D _building) <= 20 };

		if (_garageIndex >= 0) then
		{
			_home set3DENAttribute ["SAEF_ModuleCivilianHome_Garage", true];
			_garages deleteAt _garageIndex;
		};
	} forEach _homes;

	if (_otherHouses > 0 && { _otherHomes isNotEqualTo [] }) then
	{
		private _damageLayer = _layer add3DENLayer "Damaged Houses";
		{
			(getPosATL _x) params ["_bx", "_by"];
			private _destroyed = _otherHouses == 3 || { _otherHouses == 2 && { (((floor _bx) + (floor _by)) mod 3) == 0 } };

			private _module = [_x, "SAEF_ModuleCivilianDamage"] call _place;
			_module set3DENAttribute ["SAEF_ModuleCivilianDamage_State", [1, 2] select _destroyed];
			_module set3DENLayer _damageLayer;
		} forEach _otherHomes;
	};

	{
		private _workplace = [_x, "SAEF_ModuleCivilianWorkplace"] call _place;
		private _workers = (round ((count (_x buildingPos -1)) / 3)) max 1 min 6;
		_workplace set3DENAttribute ["SAEF_ModuleCivilianWorkplace_Workers", _workers];
	} forEach (_buildings get "workplace");

	{
		[_x, "SAEF_ModuleCivilianLeisure"] call _place;
	} forEach (_buildings get "leisure");

	_townModule
};

/*
	-------------------
	-- POWERCLUSTERS --
	-------------------

	Eden. Finds the power objects (Config FindPower) within the search radius of the towns and groups the
	ones within the cluster radius of each other, grid (gridClusterRadius) and generators (clusterRadius)
	apart. Returns [kind ("grid" or
	"generator"), centre, members, reach] each; reach is the farthest member from the centre.
*/
if (toUpper _type == "POWERCLUSTERS") exitWith
{
	_params params ["_roles", "_clusterRadius", "_gridClusterRadius", "_townModules", "_searchRadius"];

	private _objects = [];
	{
		private _size = ["AreaSize", [_x, [200, 200]]] call SAEF_CIVP_fnc_Setup;
		_objects append (["FindPower", [getPosATL _x, _searchRadius + ((_size select 0) max (_size select 1)), _roles]] call SAEF_CIVP_fnc_Config);
	} forEach _townModules;
	_objects = _objects arrayIntersect _objects;

	[_scriptTag, 0, ["[POWERCLUSTERS] %1 power objects within %2 m of %3 towns", count _objects, _searchRadius, count _townModules]]
		call RS_fnc_LoggingHelper;

	private _clusters = [];		// [kind, members]
	{
		private _object = _x;
		private _kind = ["PowerKind", [_object, _roles]] call SAEF_CIVP_fnc_Config;
		private _linkRadius = [_clusterRadius, _gridClusterRadius] select (_kind == "grid");

		// Single linkage: the object joins every cluster it is near, and those clusters become one
		private _near = [];
		{
			_x params ["_clusterKind", "_members"];
			if (_clusterKind == _kind && { (_members findIf { (_x distance2D _object) <= _linkRadius }) >= 0 }) then
			{
				_near pushBack _forEachIndex;
			};
		} forEach _clusters;

		private _merged = [_object];
		{ _merged append ((_clusters select _x) select 1) } forEach _near;
		reverse _near;		// highest index first, so the others don't shift
		{ _clusters deleteAt _x } forEach _near;
		_clusters pushBack [_kind, _merged];
	} forEach _objects;

	_clusters apply {
		_x params ["_kind", "_members"];
		private _sum = [0, 0, 0];
		{ _sum = _sum vectorAdd (getPosATL _x) } forEach _members;
		private _centre = (_sum vectorMultiply (1 / (count _members))) select [0, 2];

		private _reach = 0;
		{ _reach = _reach max (_x distance2D _centre) } forEach _members;

		[_kind, _centre, _members, _reach]
	}
};

/*
	----------------
	-- PLACEPOWER --
	----------------

	Places a Power Station module on each power cluster (PowerClusters, so within the search radius of the
	towns), in the Power layer. A grid station supplies half way to the nearest other grid cluster (the
	whole map when there is none), a generator the terrain's generatorRadius; the module's area shows it.
	Its cluster radius covers the cluster's objects. Clusters that already have a station module are skipped.
	Returns the number of stations placed.
*/
if (toUpper _type == "PLACEPOWER") exitWith
{
	_params params ["_rootLayer", "_townModules", "_terrain"];

	if (_townModules isEqualTo []) exitWith { 0 };

	private _clusterRadius = _terrain get "clusterRadius";
	private _clusters = ["PowerClusters", [_terrain get "roles", _clusterRadius, _terrain get "gridClusterRadius", _townModules,
		_terrain get "powerSearchRadius"]] call SAEF_CIVP_fnc_Setup;
	[_scriptTag, 0, ["[PLACEPOWER] %1 power clusters on the map (%2 grid), checking %3 towns",
		count _clusters, { (_x select 0) == "grid" } count _clusters, count _townModules]] call RS_fnc_LoggingHelper;
	private _placed = 0;
	private _gridCentres = (_clusters select { (_x select 0) == "grid" }) apply { _x select 1 };
	private _stations = (all3DENEntities select 3) select { (typeOf _x) == "SAEF_ModuleCivilianPowerStation" };
	private _powerLayer = -1;

	{
		_x params ["_kind", "_centre", "_members", "_reach"];

		private _radius = _terrain get "generatorRadius";
		if (_kind == "grid") then
		{
			private _nearest = worldSize * 2;
			{ if (_x isNotEqualTo _centre) then { _nearest = _nearest min (_x distance2D _centre) } } forEach _gridCentres;
			_radius = round (_nearest / 2);
		};

		private _hasStation = (_stations findIf { (_x distance2D _centre) <= (_reach + _clusterRadius) }) >= 0;

		private _models = [];
		{ _models pushBackUnique ([typeOf _x, (getModelInfo _x) select 0] select ((typeOf _x) == "")) } forEach _members;
		[_scriptTag, 0, ["[PLACEPOWER] %1 cluster at %2: %3 objects (%4), reach %5 m, supply radius %6 m%7",
			_kind, _centre apply { round _x }, count _members, _models joinString ", ", round _reach, _radius,
			["", ", already has a station"] select _hasStation]] call RS_fnc_LoggingHelper;

		if (!_hasStation) then
		{
			if (_powerLayer < 0) then { _powerLayer = _rootLayer add3DENLayer _powerLayerName };

			private _station = create3DENEntity ["Logic", "SAEF_ModuleCivilianPowerStation", _centre + [0]];
			_station set3DENAttribute ["size2", [_radius, _radius]];	// not size3, see AreaSize
			_station set3DENAttribute ["SAEF_ModuleCivilianPowerStation_ClusterRadius", ceil (_reach + 10)];
			_station set3DENLayer _powerLayer;
			_stations pushBack _station;
			_placed = _placed + 1;
		};
	} forEach _clusters;

	_placed
};

/*
	---------------
	-- ROOTLAYER --
	---------------

	Returns the "Civilian Presence" layer, creating it when the mission has none (-1 outside Eden).
*/
if (toUpper _type == "ROOTLAYER") exitWith
{
	_params params [["_create", true, [true]]];

	private _existing = (all3DENEntities select 6) select {
		((_x get3DENAttribute "Name") param [0, ""]) == _rootLayerName
	};

	if (_existing isNotEqualTo []) exitWith { _existing select 0 };
	if (!_create) exitWith { -1 };

	-1 add3DENLayer _rootLayerName
};

/*
	--------------
	-- GENERATE --
	--------------

	Fills every Civilian Setup module's radius. Towns that already have a Town module of the same name are
	skipped. Power stations are placed for every town, old and new, so generating again also adds the
	stations that are missing.
*/
if (toUpper _type == "GENERATE") exitWith
{
	if (!is3DEN) exitWith
	{
		[_scriptTag, 1, "[GENERATE] Only works in the Eden Editor"] call RS_fnc_LoggingHelper;
	};

	private _setups = ["SetupModules"] call SAEF_CIVP_fnc_Setup;
	if (_setups isEqualTo []) exitWith
	{
		["Place a Civilian Setup module first", 1] call BIS_fnc_3DENNotification;
	};

	private _terrain = ["GetTerrain"] call SAEF_CIVP_fnc_Config;
	private _existingNames = ((all3DENEntities select 3) select { (typeOf _x) == "SAEF_ModuleCivilianTown" }) apply {
		(_x get3DENAttribute "SAEF_ModuleCivilianTown_TownName") param [0, ""]
	};

	// Each town takes the homes and other-houses settings of the first setup module that reaches it
	private _towns = [];
	private _townSettings = [];
	{
		_x params ["_centre", "_radius", "_limitToAO", "_homesPerTown", "_otherHouses"];
		{
			private _town = _x;
			private _isNew = !((_town select 0) in _existingNames)
				&& { (_towns findIf { (_x select 0) == (_town select 0) }) < 0 };
			if (_isNew) then
			{
				_towns pushBack _town;
				_townSettings pushBack [_homesPerTown, _otherHouses];
			};
		} forEach (["Towns", [_centre, _radius, _limitToAO, _terrain]] call SAEF_CIVP_fnc_Setup);
	} forEach _setups;

	private _assigned = ["AssignBuildings", [_towns, _terrain]] call SAEF_CIVP_fnc_Setup;
	private _homeCount = 0;
	private _townModules = [];
	private _stationCount = 0;

	collect3DENHistory
	{
		private _rootLayer = ["RootLayer"] call SAEF_CIVP_fnc_Setup;

		{
			private _buildings = _assigned select _forEachIndex;
			if ((_buildings get "home") isEqualTo []) then
			{
				[_scriptTag, 3, ["[GENERATE] %1 has no homes, skipped", _x select 0]] call RS_fnc_LoggingHelper;
			}
			else
			{
				(_townSettings select _forEachIndex) params ["_homesPerTown", "_otherHouses"];
				_townModules pushBack (["PlaceTown", [_rootLayer, _x, _buildings, _terrain, _homesPerTown, _otherHouses]] call SAEF_CIVP_fnc_Setup);
				_homeCount = _homeCount + count (_buildings get "home");
			};
		} forEach _towns;

		private _allTowns = (all3DENEntities select 3) select { (typeOf _x) == "SAEF_ModuleCivilianTown" };
		_stationCount = ["PlacePower", [_rootLayer, _allTowns, _terrain]] call SAEF_CIVP_fnc_Setup;
	};

	[_scriptTag, 0, ["[GENERATE] Placed %1 new towns with %2 homes, and %3 power stations", count _townModules, _homeCount, _stationCount]]
		call RS_fnc_LoggingHelper;
	[format ["Civilian setup: %1 new towns, %2 homes, %3 power stations", count _townModules, _homeCount, _stationCount], 0]
		call BIS_fnc_3DENNotification;
};

/*
	------------
	-- SURVEY --
	------------

	Logs every building class in the Civilian Setup modules' towns with the role it would get and how many
	there are, and copies the list to the clipboard, so the terrain config's keywords can be tuned.
	Unclassified classes with building positions are the ones worth a look.
*/
if (toUpper _type == "SURVEY") exitWith
{
	if (!is3DEN) exitWith {};

	private _terrain = ["GetTerrain"] call SAEF_CIVP_fnc_Config;
	private _roles = _terrain get "roles";
	private _counts = createHashMap;	// class -> [role, count, has building positions]

	{
		_x params ["_centre", "_radius", "_limitToAO"];
		{
			_x params ["", "_position", "_maxRadius"];
			{
				private _className = typeOf _x;
				if (_className in _counts) then
				{
					private _entry = _counts get _className;
					_entry set [1, (_entry select 1) + 1];
				}
				else
				{
					private _role = ["ClassifyBuilding", [_x, _roles]] call SAEF_CIVP_fnc_Config;
					_counts set [_className, [_role, 1, (_x buildingPos -1) isNotEqualTo []]];
				};
			} forEach (nearestObjects [_position + [0], ["House", "Building"], _maxRadius, true]);
		} forEach (["Towns", [_centre, _radius, _limitToAO, _terrain]] call SAEF_CIVP_fnc_Setup);
	} forEach (["SetupModules"] call SAEF_CIVP_fnc_Setup);

	private _lines = (keys _counts) apply {
		(_counts get _x) params ["_role", "_count", "_enterable"];
		format ["%1,%2,%3,%4", [_role, "-"] select (_role == ""), _x, _count, ["", "enterable"] select _enterable]
	};
	_lines sort true;

	copyToClipboard (_lines joinString endl);
	{ [_scriptTag, 0, ["[SURVEY] %1", _x]] call RS_fnc_LoggingHelper } forEach _lines;
	[format ["Surveyed %1 building classes; the list is on the clipboard", count _lines], 0] call BIS_fnc_3DENNotification;
};

/*
	-------------
	-- FURNISH --
	-------------

	Furnishes the buildings of every Home, Workplace and Leisure module with ZEI civilian interiors (simple
	objects), in an "Interiors" sub-layer per town. Towns that already have one are skipped, so a
	re-run only furnishes new towns. ZEI only has civilian templates for vanilla and Global Mobilization
	buildings; CUP and IFA buildings come furnished. At mission start the server clears a building's
	furniture when it becomes a ruin (SAEF_CIVP_fnc_Events BuildingChanged).
*/
if (toUpper _type == "FURNISH") exitWith
{
	if (!is3DEN) exitWith {};

	if (isNil "ZEI_fnc_createTemplate") exitWith
	{
		["ZEI isn't loaded: add the ZEI mod to furnish civilian buildings", 1] call BIS_fnc_3DENNotification;
	};

	private _rootLayer = ["RootLayer", [false]] call SAEF_CIVP_fnc_Setup;
	if (_rootLayer < 0) exitWith
	{
		["Generate a SAEF civilian setup first", 1] call BIS_fnc_3DENNotification;
	};

	private _placeClasses = ["SAEF_ModuleCivilianHome", "SAEF_ModuleCivilianWorkplace", "SAEF_ModuleCivilianLeisure"];
	private _layerName = { (_this get3DENAttribute "Name") param [0, ""] };
	private _furnishedTowns = 0;
	private _objectCount = 0;

	collect3DENHistory {
		{
			private _townLayer = _x;
			private _contents = get3DENLayerEntities _townLayer;
			private _hasInteriors = (_contents findIf { _x isEqualType 0 && { (_x call _layerName) == "Interiors" } }) >= 0;

			if (!_hasInteriors && { (_townLayer call _layerName) != _powerLayerName }) then
			{
				private _before = all3DENEntities select 0;
				{
					if (!(_x isEqualType 0) && { (typeOf _x) in _placeClasses }) then
					{
						private _building = (nearestObjects [getPosATL _x, ["House", "Building"], 15])
							select { (_x buildingPos -1) isNotEqualTo [] } param [0, objNull];
						if (!isNull _building) then { [_building, "civ", false, false, false, 1] call ZEI_fnc_createTemplate };
					};
				} forEach _contents;

				private _new = (all3DENEntities select 0) - _before;
				if (_new isNotEqualTo []) then
				{
					private _interiors = _townLayer add3DENLayer "Interiors";
					{ _x set3DENLayer _interiors } forEach _new;
					_furnishedTowns = _furnishedTowns + 1;
					_objectCount = _objectCount + (count _new);
				};
			};
		} forEach ((get3DENLayerEntities _rootLayer) select { _x isEqualType 0 });
	};

	[format ["Furnished %1 towns with %2 interior objects", _furnishedTowns, _objectCount], 0] call BIS_fnc_3DENNotification;
	[_scriptTag, 0, ["[FURNISH] Furnished %1 towns with %2 interior objects", _furnishedTowns, _objectCount]] call RS_fnc_LoggingHelper;
};

/*
	-----------
	-- CLEAR --
	-----------

	Deletes the "Civilian Presence" layer, its sub-layers and everything in them.
*/
if (toUpper _type == "CLEAR") exitWith
{
	if (!is3DEN) exitWith {};

	private _rootLayer = ["RootLayer", [false]] call SAEF_CIVP_fnc_Setup;
	if (_rootLayer < 0) exitWith {};

	private _clearLayer = {
		params ["_layer"];
		private _contents = get3DENLayerEntities _layer;
		{ [_x] call _clearLayer } forEach (_contents select { _x isEqualType 0 });
		delete3DENEntities (_contents select { !(_x isEqualType 0) });
		remove3DENLayer _layer;
	};

	collect3DENHistory { [_rootLayer] call _clearLayer };
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
