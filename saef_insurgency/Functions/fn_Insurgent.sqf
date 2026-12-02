/**
	@namespace RS_INS
	@class Insurgent
	@method RS_INS_fnc_Insurgent
	@file fn_Insurgent.sqf
	@summary Insurgent methods: Spawn, SpawnMany, Switch, SwitchIndividual

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Spawn", [...]] call RS_INS_fnc_Insurgent;```
**/

/*
	fn_Insurgent.sqf

	Description:
		Insurgent methods. Each method keeps the code of the function it replaced (RS_INS_fnc_SpawnInsurgent, RS_INS_fnc_SpawnInsurgents, RS_INS_fnc_SwitchToInsurgent, RS_INS_fnc_SwitchToInsurgent_Individual); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Spawn, SpawnMany, Switch, SwitchIndividual
			_params		// (Optional) The method's parameters
		] call RS_INS_fnc_Insurgent;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_INS Insurgent";

/*
	-- SPAWN --
	Spawns an Insurgent at given location
	Was RS_INS_fnc_SpawnInsurgent.
*/
if (toUpper _type == "SPAWN") exitWith
{
	_params call
	{
		params
		[
			 "_loc"
			,"_pos"
			,"_rad"
			,"_class"
			,"_loadout"
		];

		private
		[
			"_group"
		];

		// Spawns the Group
		if (_loc isEqualTo []) then
		{
			_group = [_pos, "PAT", [_class], CIVILIAN, _rad, _pos, false] call RS_DS_fnc_DynaSpawn;
		}
		else
		{
			_group = [_loc, "PAT", [_class], CIVILIAN, _rad, _pos, false] call RS_DS_fnc_DynaSpawn;
		};

		// Group Specific Settings
		{
			// Add gear
			_script = ["Spawn", [_loadout, [_x, true]]] call RS_fnc_MissionScript;
			waitUntil {
				sleep 1;
				((scriptDone _script) || (isNull _script))
			};

			// Add weapons
			[_x] call RS_INS_fnc_AddWeapons;

			// Misc
			_x doMove ([((getPos _x) select 0) + 5, (getPos _x) select 1, (getPos _x) select 2]);
			_x enableFatigue false;
			_x setVariable ["RS_Insurgency_IsInsurgent", true, true];
		} forEach units _group;
	};
};

/*
	-- SPAWNMANY --
	Spawns Insurgents within a given area
	Was RS_INS_fnc_SpawnInsurgents.
*/
if (toUpper _type == "SPAWNMANY") exitWith
{
	_params call
	{
		params
		[
			 "_pos"
			,"_rad"
			,"_cnt"
			,"_cls"
			,"_ldt"
		];

		private
		[
			"_spnArr"
		];

		_spnArr = [];

		// Derive Spawn Points Based on Number of Buildings
		_buildings = nearestObjects [_pos, ["building"], _rad];

		{
			if ((_x buildingPos 0) isEqualTo [0,0,0]) then
			{
				_buildings = _buildings - [_x];
			};
		} forEach _buildings;

		if ((count _buildings) > _cnt) then
		{
			for "_i" from 1 to  ((count _buildings) - _cnt) do
			{
				_building = SelectRandom _buildings;
				_buildings = _buildings - [_building];
			};
		};

		{
			// Set Spawn Point
			_spnArr = _spnArr + [position _x];
		} forEach _buildings;

		if (!(_spnArr isEqualTo [])) then
		{
			_extraSpawns = 0;
			if !((count _spnArr) >= _cnt) then
			{
				_extraSpawns = _cnt - (count _spnArr);
			};

			// Spawn units in buildings
			{
				["Spawn", [_x, _pos, _rad, _cls, _ldt]] call RS_INS_fnc_Insurgent;
			} forEach _spnArr;

			// Spawns extra units in the middle of the location
			for "_i" from 0 to (_extraSpawns - 1) do
			{
				["Spawn", [[], _pos, _rad, _cls, _ldt]] call RS_INS_fnc_Insurgent;
			};
		}
		else
		{
			// Just dump them in the middle of the area and hope for the best
			for "_i" from 0 to (_cnt - 1) do
			{
				["Spawn", [[], _pos, _rad, _cls, _ldt]] call RS_INS_fnc_Insurgent;
			}
		};

		/*
			END
		*/
	};
};

/*
	-- SWITCH --
	Will switch the all the units to an insurgent if they meet the required conditions
	Was RS_INS_fnc_SwitchToInsurgent.
*/
if (toUpper _type == "SWITCH") exitWith
{
	_params call
	{
		{
			// Make sure the unit is local
			if (local _x) then
			{
				// Fetch the assigned weapon
				_weapon = _x getVariable ["RS_Insurgency_HasWeapon", ""];

				// Make sure there is a weapon
				_hasWeapon = (_weapon != "");

				// Make sure the unit has not been disarmed
				_notDisarmed = (_weapon in (backpackItems _x));

				if ((_x getVariable ["RS_Insurgency_IsInsurgent", false]) && _hasWeapon && _notDisarmed) then
				{
					["SwitchIndividual", [_x]] spawn RS_INS_fnc_Insurgent;
				};
			};
		} forEach allUnits;
	};
};

/*
	-- SWITCHINDIVIDUAL --
	Spawns Insurgents within a given area
	Was RS_INS_fnc_SwitchToInsurgent_Individual.
*/
if (toUpper _type == "SWITCHINDIVIDUAL") exitWith
{
	_params call
	{
		params
		[
			"_unit"
		];

		// Create a group for the unit and assign them to it
		_group = createGroup [(missionNamespace getVariable ["RS_EnemySide", EAST]), true];
		[_unit] joinSilent _group;

		// Set the insurgent to a HunterKiller
		[_group, 4000, false, (getPos _unit)] spawn RS_DS_fnc_HunterKiller;

		// Wait until they are relatively close to a player
		waitUntil {
			sleep 5;

			_closePlayer = ["GetClosest", [(getPos _unit), 5]] call RS_PLYR_fnc_Players;
			(!(_closePlayer isEqualTo [0,0,0]) || !(alive _unit))
		};

		// If the unit is alive, perform the switch to Insurgent
		if (alive _unit) then
		{
			// Fetch the assigned weapon
			_weapon = _unit getVariable ["RS_Insurgency_HasWeapon", ""];

			// Move the weapon to the unit's hands
			_unit removeItemFromBackpack _weapon;
			_unit addWeapon _weapon;
		};

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
