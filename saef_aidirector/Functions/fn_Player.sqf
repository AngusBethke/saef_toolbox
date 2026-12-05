/*
	fn_Player.sqf

	Description:
		Handles the settings and methods related to the players

	Player Conditions:
		VeryGood 	= 0.8+
		Good 		= 0.6
		Neutral 	= 0.4
		Bad 		= 0.2
		VeryBad 	= 0

	Ammo Statuses:
		Green 		= 0.8+
		Yellow 		= 0.6
		Orange 		= 0.4
		Red 		= 0.2
		Black 		= 0
*/

params
[
	"_type",
	["_params", []]
];

// Set the script tag
private
[
	"_scriptTag"
];

_scriptTag = "SAEF AID Player";

/*
	----------------------------
	-- GETOVERALLSTATUSFACTOR --
	----------------------------

	Gets the over status factor based on all player groups
*/
if (toUpper(_type) == "GETOVERALLSTATUSFACTOR") exitWith
{
	_params params
	[
		["_logStatus", false]
	];

	// Get player conditions
	private
	[
		"_playerGroups",
		"_statusFactor"
	];

	// Get the status factor of each group
	_playerGroups = (["GetAllPlayerGroups"] call SAEF_AID_fnc_Player);
	_statusFactor = 0;

	private
	[
		"_jsonResultArray"
	];

	_jsonResultArray = [];

	{
		(["GetGroupStatusFactor", [_x, true]] call SAEF_AID_fnc_Player) params
		[
			"_tStatusFactor",
			["_tJsonResult", ""]
		];

		_statusFactor = _statusFactor + _tStatusFactor;

		if (!(_tJsonResult isEqualTo [])) then
		{
			_jsonResultArray pushBack _tJsonResult;
		};
	} forEach _playerGroups;

	// Divide status factor by number of groups (no player groups, e.g. a server with no players: 0)
	_statusFactor = if (_playerGroups isEqualTo []) then { 0 } else { _statusFactor / (count _playerGroups) };

	private
	[
		"_jsonResult"
	];

	// Log the status using the JSON logger
	_jsonResult = "";
	if (_logStatus) then
	{
		_jsonResult = [
			"BuildItems", 
			[
				["OverallStatusFactor", _statusFactor], 
				["CurrentDifficulty", (["Get"] call SAEF_AID_fnc_Difficulty)], 
				["GroupStatusFactors", _jsonResultArray, true],
				["CreatedAI", (["GetAllWithTypeSeparationJson", [[["SML", "SmallArea"], ["MED", "MediumArea"], ["LRG", "LargeArea"]]]] call SAEF_AID_fnc_Track), true]
			]
		] call SAEF_LOG_fnc_JsonLogger;
	};

	// Return the status factor
	[_statusFactor, _jsonResult]
};

/*
	-------------------------------
	-- GETGROUPSTATUSFACTORATPOS --
	-------------------------------

	Gets the player status factor based on the group closest to the given position
*/
if (toUpper(_type) == "GETGROUPSTATUSFACTORATPOS") exitWith
{
	_params params
	[
		"_position",
		["_logStatus", false]
	];

	// Return the status factor
	(["GetGroupStatusFactor", [(["GetPlayerGroup", [_position]] call SAEF_AID_fnc_Player), _logStatus]] call SAEF_AID_fnc_Player)
};

/*
	--------------------------
	-- GETGROUPSTATUSFACTOR --
	--------------------------

	Gets the status factor based on the given
*/
if (toUpper(_type) == "GETGROUPSTATUSFACTOR") exitWith
{
	_params params
	[
		"_playerGroup",
		["_logStatus", false]
	];

	(["GetConditions", [_playerGroup, _logStatus]] call SAEF_AID_fnc_Player) params
	[
		"_condition",
		"_liveState",
		"_ammoState",
		["_tJsonResult", ""]
	];

	private
	[
		"_statusFactor"
	];

	_statusFactor = ((_condition + _liveState + _ammoState) / 3);

	// Log the status using the JSON logger
	_playerGroup params
	[
		"_groupId",
		"_units"
	];

	private
	[
		"_jsonResult"
	];

	// Log the conditions
	_jsonResult = "";
	if (_logStatus) then
	{
		_jsonResult = ["BuildItems", [["GroupId", _groupId], ["Size", (count _units)], ["StatusFactor", _statusFactor], ["Condition", _tJsonResult, true]]] call SAEF_LOG_fnc_JsonLogger;
	};

	// Return the status factor
	[_statusFactor, _jsonResult]
};

/*
	-------------------
	-- GETCONDITIONS --
	-------------------

	Gets the conditions for a specified player group
*/
if (toUpper(_type) == "GETCONDITIONS") exitWith
{
	_params params
	[
		"_playerGroup",
		["_logStatus", false]
	];

	_playerGroup params
	[
		"_groupId",
		"_units"
	];

	private
	[
		"_condition",
		"_liveState",
		"_ammoState"
	];

	_condition = 0;
	_liveState = 0;
	_ammoState = 0;

	{
		(["GetCondition", [_x]] call SAEF_AID_fnc_Player) params
		[
			"_tCondition",
			"_tLiveState",
			"_tAmmoState"
		];

		_condition = _condition + _tCondition;
		_liveState = _liveState + _tLiveState;
		_ammoState = _ammoState + _tAmmoState;
	} forEach _units;

	// Adjust the variables to be factors at a squad level
	_condition = (_condition / (count _units));
	_liveState = (_liveState / (count _units));
	_ammoState = (_ammoState / (count _units));

	private
	[
		"_jsonResult"
	];

	// Log the conditions
	_jsonResult = "";
	if (_logStatus) then
	{
		_jsonResult = ["BuildItems", [["GeneralCondition", _condition], ["LiveState", _liveState], ["AmmoState", _ammoState]]] call SAEF_LOG_fnc_JsonLogger;
	};

	// Return our altered conditions
	[_condition, _liveState, _ammoState, _jsonResult]
};

/*
	------------------
	-- GETCONDITION --
	------------------

	Gets the condition for a specified player
*/
if (toUpper(_type) == "GETCONDITION") exitWith
{
	_params params
	[
		"_unit"
	];

	private _condition = 0;
	private _liveState = 0;
	private _ammoStatus = 0;

	// If the unit is alive
	if (alive _unit) then
	{
		if (isPlayer _unit) then
		{
			// Check if this unit is unconscious - will be zero if they're unconscious
			if (!(_unit getVariable ["ACE_isUnconscious", false])) then
			{
				// Lower the condition by 0.05 per open wound, but not below 0.05 while the unit is conscious
				_condition = (1 - ((["CountOpenWounds", [_unit]] call SAEF_AID_fnc_Player) * 0.05)) max 0.05;
			};
		}
		else
		{
			// If this is AI, then we check their general damage
			_condition = 1 - (damage _unit);
		};
		
		// If this player is alive, easy set
		_liveState = 1;

		// Check this player's ammo
		_ammoStatus = ["CheckPlayerAmmo", [_unit]] call SAEF_AID_fnc_Player;
	};

	// Return our conditions
	[_condition, _liveState, _ammoStatus]
};

/*
	---------------------
	-- COUNTOPENWOUNDS --
	---------------------

	The number of open wounds on a unit. ACE keeps ace_medical_openWounds as a hashmap of body part to a list of
	[classID, amountOf, bleeding, damage], where amountOf is how many wounds of that kind are open (it drops as they
	are bandaged). Older ACE kept a flat array with one entry per wound.
*/
if (toUpper(_type) == "COUNTOPENWOUNDS") exitWith
{
	_params params
	[
		["_unit", objNull, [objNull]]
	];

	private _openWounds = _unit getVariable ["ace_medical_openWounds", createHashMap];

	if (_openWounds isEqualType []) exitWith { count _openWounds };

	private _count = 0;
	{
		{
			_x params ["", ["_amountOf", 0]];
			_count = _count + (_amountOf max 0);
		} forEach _y;
	} forEach _openWounds;

	_count
};

/*
	---------------------
	-- CHECKPLAYERAMMO --
	---------------------

	Checks the players ammo and returns a factor based on ammo count
*/
if (toUpper(_type) == "CHECKPLAYERAMMO") exitWith
{
	_params params
	[
		"_unit"
	];

	(["GetWeaponsAndAmmo", [_unit]] call SAEF_AID_fnc_Player) params 
	[
		"_currentWeapon",
		"_currentLauncher",
		"_currentPistol"
	];

	(["GetAmmoSetup"] call SAEF_AID_fnc_Difficulty) params
	[
		"_primaryWeaponAmmo",
		"_secondaryWeaponAmmo",
		"_launcherWeaponAmmo"
	];

	// Get the ammo factor for each weapon
	private
	[
		"_primaryWeaponAmmoFactor",
		"_secondaryWeaponAmmoFactor",
		"_launcherWeaponAmmoFactor",
		"_ammoFactor"
	];

	_primaryWeaponAmmoFactor = ["GetWeaponAmmoFactor", [_currentWeapon, _primaryWeaponAmmo]] call SAEF_AID_fnc_Player;
	_secondaryWeaponAmmoFactor = ["GetWeaponAmmoFactor", [_currentPistol, _secondaryWeaponAmmo]] call SAEF_AID_fnc_Player;
	_launcherWeaponAmmoFactor = ["GetWeaponAmmoFactor", [_currentLauncher, _launcherWeaponAmmo]] call SAEF_AID_fnc_Player;

	_ammoFactor = ((_primaryWeaponAmmoFactor + _secondaryWeaponAmmoFactor + _launcherWeaponAmmoFactor) / 3);

	// Return our ammo factor
	_ammoFactor
};

/*
	-------------------------
	-- GETWEAPONAMMOFACTOR --
	-------------------------

	Gets the weapons ammo factor
*/
if (toUpper(_type) == "GETWEAPONAMMOFACTOR") exitWith
{
	_params params
	[
		"_currentWeapon",
		"_weaponAmmo"
	];

	// If we don't have this weapon, the ammo factor is automatically 1
	if (_currentWeapon isEqualTo []) exitWith
	{
		1
	};

	_currentWeapon params
	[
		"_weaponClassName",
		"_weaponCurrentAmmo"
	];

	private
	[
		"_weaponAmmoFactor"
	];

	[_scriptTag, 4, ["[GETWEAPONAMMOFACTOR] Weapon [%1], current ammo [%2], recommended ammo [%3]", _weaponClassName, _weaponCurrentAmmo, _weaponAmmo]] call RS_fnc_LoggingHelper;

	_weaponAmmoFactor = (_weaponCurrentAmmo / _weaponAmmo);

	if (_weaponAmmoFactor > 1) then
	{
		_weaponAmmoFactor = 1;
	};

	// Return the weapon ammo factor
	_weaponAmmoFactor
};

/*
	-----------------------
	-- GETWEAPONSANDAMMO --
	-----------------------

	Gets the players weapons and ammo
*/
if (toUpper(_type) == "GETWEAPONSANDAMMO") exitWith
{
	_params params
	[
		"_unit"
	];

	// Get unit loadout
	(getUnitLoadout _unit) params
	[
		["_weapon", []],
		["_launcher", []],
		["_pistol", []],
		["_uniform", []],
		["_vest", []],
		["_backpack", []],
		["_helmet", ""],
		["_goggles", ""],
		["_binoculars", []],
		["_linkedItems", []]
	];

	private
	[
		"_currentWeapon",
		"_currentLauncher",
		"_currentPistol"
	];

	_currentWeapon = ["GetWeaponSetup", [_weapon]] call SAEF_AID_fnc_Player;
	_currentLauncher = ["GetWeaponSetup", [_launcher]] call SAEF_AID_fnc_Player;
	_currentPistol = ["GetWeaponSetup", [_pistol]] call SAEF_AID_fnc_Player;

	
	if (!(_currentWeapon isEqualTo [])) then
	{
		_currentWeapon = (["GetAmmoFromContainer", [_uniform, _currentWeapon]] call SAEF_AID_fnc_Player);
		_currentWeapon = (["GetAmmoFromContainer", [_vest, _currentWeapon]] call SAEF_AID_fnc_Player);
		_currentWeapon = (["GetAmmoFromContainer", [_backpack, _currentWeapon]] call SAEF_AID_fnc_Player);
	};
	
	if (!(_currentLauncher isEqualTo [])) then
	{
		_currentLauncher = (["GetAmmoFromContainer", [_uniform, _currentLauncher]] call SAEF_AID_fnc_Player);
		_currentLauncher = (["GetAmmoFromContainer", [_vest, _currentLauncher]] call SAEF_AID_fnc_Player);
		_currentLauncher = (["GetAmmoFromContainer", [_backpack, _currentLauncher]] call SAEF_AID_fnc_Player);
	};
	
	if (!(_currentPistol isEqualTo [])) then
	{
		_currentPistol = (["GetAmmoFromContainer", [_uniform, _currentPistol]] call SAEF_AID_fnc_Player);
		_currentPistol = (["GetAmmoFromContainer", [_vest, _currentPistol]] call SAEF_AID_fnc_Player);
		_currentPistol = (["GetAmmoFromContainer", [_backpack, _currentPistol]] call SAEF_AID_fnc_Player);
	};

	// Return our weapons and their ammo
	[
		_currentWeapon,
		_currentLauncher,
		_currentPistol
	]
};

/*
	--------------------
	-- GETWEAPONSETUP --
	--------------------

	Gets the weapon setup from given weapon
*/
if (toUpper(_type) == "GETWEAPONSETUP") exitWith
{
	_params params
	[
		"_weapon"
	];

	if (_weapon isEqualTo []) exitWith 
	{
		[]
	};

	private
	[
		"_weaponParams",
		"_magazineParams",
		"_currentWeapon"
	];

	_weaponParams =
	[
		"_weaponClassName",
		"_weaponMuzzleAttachment",
		"_weaponSideAttachment",
		"_weaponOpticAttachment",
		"_weaponMagazinePrimary",
		"_weaponMagazineSecondary",
		"_weaponBipodAttachment"
	];

	_magazineParams = 
	[
		"_magazineClassName",
		"_magazineAmmoCount"
	];

	_currentWeapon = [];

	_weapon params _weaponParams;

	// Add the classname to the weapon
	_currentWeapon pushBack _weaponClassName;

	// Add the ammo count to the weapon
	if (!(_weaponMagazinePrimary isEqualTo [])) then
	{
		_weaponMagazinePrimary params _magazineParams;
		_currentWeapon pushBack _magazineAmmoCount;
		_currentWeapon pushBack [_magazineClassName];
	}
	else
	{
		_currentWeapon pushBack 0;
	};

	// Return the weapon
	_currentWeapon
};

/*
	---------------------------
	-- GETPLAYERLAUNCHERTYPE --
	---------------------------

	Determines whether a group of players has a specific launcher type
*/
if (toUpper(_type) == "GETPLAYERLAUNCHERTYPE") exitWith
{
	_params params
	[
		"_position"
	];

	(["GetPlayerGroup", [_position]] call SAEF_AID_fnc_Player) params
	[
		"_groupId",
		"_units",
		"_groupLength",
		"_groupCenter",
		"_averageDirection"
	];

	private
	[
		"_hasAntiAir",
		"_hasAntiTank"
	];

	_hasAntiAir = false;
	_hasAntiTank = false;

	{
		private
		[
			"_unit"
		];

		_unit = _x;

		(["GetWeaponsAndAmmo", [_unit]] call SAEF_AID_fnc_Player) params 
		[
			"_currentWeapon",
			"_currentLauncher",
			"_currentPistol"
		];

		if (!(_currentLauncher isEqualTo [])) then
		{
			_currentLauncher params
			[
				"_weaponClassname",
				"_weaponAmmo",
				"_weaponMagazines"
			];

			{
				if (_x isKindOf ["CA_LauncherMagazine", configFile >> "CfgMagazines"]) exitWith
				{
					if (_x isKindOf ["Titan_AA", configFile >> "CfgMagazines"]) then
					{
						_hasAntiAir = true;
					}
					else
					{
						_hasAntiTank = true;
					};
				};
			} forEach _weaponMagazines;
		};
	} forEach _units;

	// Return launcher status
	[
		_hasAntiAir,
		_hasAntiTank
	]
};

/*
	--------------------------
	-- GETAMMOFROMCONTAINER --
	--------------------------

	Gets the ammo for a weapon from the container
*/
if (toUpper(_type) == "GETAMMOFROMCONTAINER") exitWith
{
	_params params
	[
		"_container",
		"_weapon"
	];

	_weapon params
	[
		"_weaponClassName",
		"_weaponCurrentAmmo",
		["_weaponMagazines", []]
	];

	if (_container isEqualTo []) exitWith 
	{
		[_weaponClassName, _weaponCurrentAmmo, _weaponMagazines]
	};

	private _containerItemParams = 
	[
		"_containerItemClassName",
		"_containerItemCount",
		["_containerItemAmmoCount", 0]
	];

	_container params
	[
		"_containerClassName",
		"_containerItems"
	];

	private _compatibleMagazines = ["GetCompatibleMagazines", [_weaponClassName]] call SAEF_AID_fnc_Player;

	{
		_x params _containerItemParams;

		if ((_containerItemAmmoCount > 0) && {(toLower _containerItemClassName) in _compatibleMagazines}) then
		{
			_weaponCurrentAmmo = _weaponCurrentAmmo + (_containerItemCount * _containerItemAmmoCount);
			_weaponMagazines pushBackUnique (toLower _containerItemClassName);
		};
	} forEach _containerItems;

	// Return weapon
	[_weaponClassName, _weaponCurrentAmmo, _weaponMagazines]
};

/*
	----------------------------
	-- GETCOMPATIBLEMAGAZINES --
	----------------------------

	A weapon's compatible magazines (lower case), cached per weapon for the mission: the director checks every
	player's containers on every tick, and the list never changes.
*/
if (toUpper(_type) == "GETCOMPATIBLEMAGAZINES") exitWith
{
	_params params
	[
		["_weaponClassName", "", [""]]
	];

	private _cache = missionNamespace getVariable "SAEF_AID_CompatibleMagazines";
	if (isNil "_cache") then
	{
		_cache = createHashMap;
		missionNamespace setVariable ["SAEF_AID_CompatibleMagazines", _cache];
	};

	private _key = toLower _weaponClassName;
	if !(_key in _cache) then
	{
		_cache set [_key, ((compatibleMagazines _weaponClassName) apply { toLower _x })];
	};

	_cache get _key
};

/*
	--------------------
	-- GETPLAYERGROUP --
	--------------------

	Gets the closest player group (players within 69 meters of one another) to the given position
*/
if (toUpper(_type) == "GETPLAYERGROUP") exitWith
{
	_params params
	[
		"_position"
	];

	private
	[
		"_playerGroups",
		"_closestDistance",
		"_selectedGroup"
	];

	_playerGroups = ["GetAllPlayerGroups"] call SAEF_AID_fnc_Player;
	_closestDistance = 999999;

	{
		_x params
		[
			"_groupId",
			"_units",
			"_groupLength",
			"_groupCenter",
			"_averageDirection"
		];

		{
			private
			[
				"_distance"
			];

			_distance = (_x distance _position);

			if (_distance < _closestDistance) then
			{
				_closestDistance = _distance;
				_selectedGroup = [_groupId, _units, _groupLength, _groupCenter, _averageDirection];
			};
		} forEach _units;
	} forEach _playerGroups;

	// Return the selected group
	_selectedGroup
};

/*
	------------------------
	-- GETALLPLAYERGROUPS --
	------------------------

	Gets all player groups (players within 69 meters of one another), each as
	[groupId, units, groupLength (the widest spread), groupCenter, averageDirection].
	The result is cached for SAEF_AID_PlayerGroupsCacheTime seconds (default 5), because every spawn asks for it.
	Callers get a copy, so changing it can't corrupt the cache.
*/
if (toUpper(_type) == "GETALLPLAYERGROUPS") exitWith
{
	(missionNamespace getVariable ["SAEF_AID_PlayerGroupsCache", [-1, []]]) params ["_cachedAt", "_cachedGroups"];

	if ((_cachedAt >= 0) && {time < (_cachedAt + (missionNamespace getVariable ["SAEF_AID_PlayerGroupsCacheTime", 5]))}) exitWith
	{
		+_cachedGroups
	};

	private _players = (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

	// Singleplayer debug
	if (isServer && hasInterface) then
	{
		_players = allUnits select { (side _x) == (side player) };
	};

	private _playerGroups = [];

	{
		private _units = _x;

		private _highestDistance = 0;
		private _lowest = [99999999999, 99999999999, 99999999999];
		private _highest = [-99999999999, -99999999999, -99999999999];
		private _directionVector = [0, 0, 0];

		{
			private _unit = _x;
			private _position = getPosATL _unit;

			{
				_lowest set [_forEachIndex, (_lowest select _forEachIndex) min _x];
				_highest set [_forEachIndex, (_highest select _forEachIndex) max _x];
			} forEach _position;

			// Headings are averaged as unit vectors, so 350 and 10 average to 0, not 180
			private _direction = getDir _unit;
			_directionVector = _directionVector vectorAdd [sin _direction, cos _direction, 0];

			{
				_highestDistance = _highestDistance max (_unit distance _x);
			} forEach _units;
		} forEach _units;

		private _groupCenter = (_lowest vectorAdd _highest) vectorMultiply 0.5;

		_directionVector params ["_east", "_north"];
		private _averageDirection = if ((_east == 0) && (_north == 0)) then { 0 } else { ((_east atan2 _north) + 360) mod 360 };

		_playerGroups pushBack [(_forEachIndex + 1), _units, _highestDistance, _groupCenter, _averageDirection];
	} forEach (["GroupPlayers", [_players]] call SAEF_AID_fnc_Player);

	missionNamespace setVariable ["SAEF_AID_PlayerGroupsCache", [time, _playerGroups]];

	// Return a copy of the player groups
	+_playerGroups
};

/*
	------------------
	-- GROUPPLAYERS --
	------------------

	Splits units into groups: units within 69 m of any member of a group (directly or through a chain of members)
	are in that group.

	["GroupPlayers", [allPlayers]] call SAEF_AID_fnc_Player;	// [[unit, unit], [unit]]
*/
if (toUpper(_type) == "GROUPPLAYERS") exitWith
{
	_params params
	[
		["_players", [], [[]]]
	];

	private _remaining = +_players;
	private _groups = [];

	while {_remaining isNotEqualTo []} do
	{
		private _group = [_remaining deleteAt 0];

		// The group grows as members are found; each new member pulls in the units near it
		private _index = 0;
		while {_index < (count _group)} do
		{
			private _member = _group select _index;
			private _near = _remaining select { (_x distance _member) <= 69 };

			_remaining = _remaining - _near;
			_group append _near;
			_index = _index + 1;
		};

		_groups pushBack _group;
	};

	_groups
};

/*
	---------------------------
	-- PLAYERGROUPSFIRSTPASS --
	---------------------------

	Deprecated: use GroupPlayers. Kept so existing callers keep working.
*/
if (toUpper(_type) == "PLAYERGROUPSFIRSTPASS") exitWith
{
	_params params
	[
		["_players", [], [[]]]
	];

	[_players, []]
};

/*
	----------------------------
	-- PLAYERGROUPSSECONDPASS --
	----------------------------

	Deprecated: use GroupPlayers. Kept so existing callers keep working.
*/
if (toUpper(_type) == "PLAYERGROUPSSECONDPASS") exitWith
{
	_params params
	[
		["_players", [], [[]]]
	];

	[(["GroupPlayers", [_players]] call SAEF_AID_fnc_Player)]
};

// Log warning if type is not recognised
[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;