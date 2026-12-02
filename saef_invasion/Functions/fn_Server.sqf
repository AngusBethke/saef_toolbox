/**
	@namespace RS_INV
	@class Server
	@method RS_INV_fnc_Server
	@file fn_Server.sqf
	@summary Server methods: AAFire, AAGuns, AmbientAirDrop, AmbientAirDropPara, Invasion, ParaDelete, PlaneCleanup, PlaneLights, PlanePosDebug, PlayerAirDrop, SpawnExtraAI, SpawnPlane, WatchCargoNumber

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["AAFire", [...]] call RS_INV_fnc_Server;```
**/

/*
	fn_Server.sqf

	Description:
		Server methods. Each method keeps the code of the function it replaced (RS_INV_fnc_Server_AAFire, RS_INV_fnc_Server_AAGuns, RS_INV_fnc_Server_AmbientAirDrop, RS_INV_fnc_Server_AmbientAirDropPara, RS_INV_fnc_Server_Invasion, RS_INV_fnc_Server_ParaDelete, RS_INV_fnc_Server_PlaneCleanup, RS_INV_fnc_Server_PlaneLights, RS_INV_fnc_Server_PlanePosDebug, RS_INV_fnc_Server_PlayerAirDrop, RS_INV_fnc_Server_SpawnExtraAI, RS_INV_fnc_Server_SpawnPlane, RS_INV_fnc_Server_WatchCargoNumber); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: AAFire, AAGuns, AmbientAirDrop, AmbientAirDropPara, Invasion, ParaDelete, PlaneCleanup, PlaneLights, PlanePosDebug, PlayerAirDrop, SpawnExtraAI, SpawnPlane, WatchCargoNumber
			_params		// (Optional) The method's parameters
		] call RS_INV_fnc_Server;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_INV Server";

/*
	-- AAFIRE --
	Forces AA guns to fire/look into the Sky
	Was RS_INV_fnc_Server_AAFire.
*/
if (toUpper _type == "AAFIRE") exitWith
{
	_params call
	{
		params
		[
			"_unit",
			"_phaseVar",
			"_doFire"
		];

		while { (alive _unit) && ((missionNamespace getVariable [_phaseVar, 1]) == 1) } do
		{
			_target = [
				((((getPosASL _unit) select 0) + 50) - random(100)),	// x - (X position 50m right to 50m left)
				((((getPosASL _unit) select 1) + 50) - random(100)),	// y - (Y position 50m front to 50m behind)
				(((getPosASL _unit) select 2) + 300)					// z - (Height 300m above)
			];

			if (_doFire) then
			{
				(vehicle _unit) setVehicleAmmo 1;

				(vehicle _unit) doSuppressiveFire _target;
			}
			else
			{
				_unit doWatch _target;
			};

			sleep 5;
		};
	};
};

/*
	-- AAGUNS --
	Takes a list of given AA guns and sets them up to provide ambient fire
	Was RS_INV_fnc_Server_AAGuns.
*/
if (toUpper _type == "AAGUNS") exitWith
{
	_params call
	{
		params
		[
			"_gunArray",
			"_gunFireVariable"
		];

		{
			_gunPosition = _x select 0;
			_gunDirection = _x select 1;
			_gunClassName = _x select 2;
			_gunDoFire = _x select 3;

			if (isNil "_gunDoFire") then
			{
				_gunDoFire = true;
			};

			// Spawn the gun, and figure out some information about it
			_gun = [_gunPosition, _gunDirection, _gunClassName, (missionNamespace getVariable ["RS_INV_EnemySide", WEST])] call bis_fnc_spawnvehicle;
			_gunVehicle = _gun select 0;
			_gunCrew = crew _gunVehicle;
			_group = group (_gunCrew select 0);

			{
				_x setSkill 1;
				_x setVariable ["acex_headless_blacklist", true];
			} forEach units _group;

			_gunVehicle setVariable ["acex_headless_blacklist", true];
			["AAFire", [(_gunCrew select 0), _gunFireVariable, _gunDoFire]] spawn RS_INV_fnc_Server;

		} forEach _gunArray;

		/*
			END
		*/
	};
};

/*
	-- AMBIENTAIRDROP --
	Creates the supplied number of planes that fly over the drop zone to drop empty parachutes.
	Was RS_INV_fnc_Server_AmbientAirDrop.
*/
if (toUpper _type == "AMBIENTAIRDROP") exitWith
{
	_params call
	{
		params
		[
			"_planeCount",
			"_phaseVar"
		];

		private
		[
			"_strMarker",
			"_endMarker",
			"_drpMarker",
			"_plane"
		];

		_strMarker = missionNamespace getVariable ["RS_INV_AmbientAirDrop_Start", ""];
		_endMarker = missionNamespace getVariable ["RS_INV_AmbientAirDrop_End", ""];
		_drpMarker = missionNamespace getVariable ["RS_INV_AmbientAirDrop_Drop", ""];

		_zoneSize = 3000;

		while {(missionNamespace getVariable [_phaseVar, 1]) < 2} do
		{
			for "_i" from 1 to _planeCount do
			{
				_startPosition = [
					((((markerPos _strMarker) select 0) + (_zoneSize / 2)) - ((_zoneSize / _planeCount) * _i)),
					((((markerPos _strMarker) select 1) + 50) - random(100)),
					(250 + (random 50))
				];

				_dropPosition = [
					((((markerPos _drpMarker) select 0) + (_zoneSize / 2)) - ((_zoneSize / _planeCount) * _i)),
					((((markerPos _drpMarker) select 1) + 50) - random(100)),
					(250 + (random 50))
				];

				_endPosition = [
					((((markerPos _endMarker) select 0) + (_zoneSize / 2)) - ((_zoneSize / _planeCount) * _i)),
					((((markerPos _endMarker) select 1) + 50) - random(100)),
					(250 + (random 50))
				];

				_plane = ["SpawnPlane", [_startPosition, _endPosition, "", (markerDir _strMarker), false]] call RS_INV_fnc_Server;
				["AmbientAirDropPara", [_plane, _dropPosition]] spawn RS_INV_fnc_Server;
				["PlaneCleanup", [_plane, _endPosition]] spawn RS_INV_fnc_Server;
				["PlanePosDebug", [_plane, _startPosition, (markerDir _strMarker), _endPosition]] spawn RS_INV_fnc_Server;

				["RS_INV_fnc_Server (AmbientAirDrop)", 3, (format ["Invasion Function: Spawned Ambient Plane No.%1 (%2) and called [RS_INV_fnc_Server AmbientAirDropPara] / [RS_INV_fnc_Server PlaneCleanup]", _i, _plane])] call RS_fnc_LoggingHelper;

				if (_i == _planeCount) then
				{
					["RS_INV_fnc_Server (AmbientAirDrop)", 3, "All ambient planes spawned, waiting until they are deleted to re-initialise the script"] call RS_fnc_LoggingHelper;
				};

				sleep 2;
			};

			waitUntil {sleep 10; (isNull _plane)};
		};

		/* 
			END
		*/
	};
};

/*
	-- AMBIENTAIRDROPPARA --
	Spawns the parachutes for the Ambient Air Drop Process
	Was RS_INV_fnc_Server_AmbientAirDropPara.
*/
if (toUpper _type == "AMBIENTAIRDROPPARA") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_position"
		];

		private
		[
			"_ranDis",
			"_planePos",
			"_parachute"
		];

		_ranDis = (random 100) + 300;

		// Waits until the plane makes it to the drop zone
		waitUntil {
			sleep 3; 
			(((_plane distance2D _position) <= _ranDis) || (_plane == objNull))
		};

		if (_plane != objNull) then
		{
			["RS_INV_fnc_Server (AmbientAirDropPara)", 3, (format ["Ambient Para Drop Started for [%1] at Position %2", _plane, _position])] call RS_fnc_LoggingHelper;

			// Execute Dummy Parachute Spawn
			for "_i" from 0 to 11 do
			{
				_planePos = getPosATL _plane;
				_parachute = createVehicle ["LIB_US_Parachute", [(_planePos select 0), (_planePos select 1), (_planePos select 2) - 10], [], 0, "NONE"];
				sleep 2;
				["ParaDelete", [_parachute]] spawn RS_INV_fnc_Server;
			};
		}
		else
		{
			["RS_INV_fnc_Server (AmbientAirDropPara)", 2, "Ambient Para Drop Cancelled! Plane is NULL..."] call RS_fnc_LoggingHelper;
		};

		/* 
			END
		*/
	};
};

/*
	-- INVASION --
	Handles the spawning of the planes, and assigning units to those planes.
	Was RS_INV_fnc_Server_Invasion.
*/
if (toUpper _type == "INVASION") exitWith
{
	_params call
	{
		private
		[
			"_allPlayers",
			"_countSeats",
			"_countPlanes",
			"_positions"
		];

		// Cultivate player list
		_allPlayers = ["GetTrue", []] call RS_PLYR_fnc_Players;
		_countSeats = (missionNamespace getVariable ["RS_INV_PlaneSeatCount", 4]);
		_countPlanes = ceil ((count _allPlayers) / _countSeats);

		// Default Spawn Positions
		_positions = missionNamespace getVariable ["RS_INV_PlaneSpawnPositionArray", []];

		// Error out if we have no spawn positions
		if (_positions isEqualTo []) exitWith
		{
			["RS_INV_fnc_Server (Invasion)", 1, "No spawn positions found for plane in variable 'RS_INV_PlaneSpawnPositionArray'!"] call RS_fnc_LoggingHelper;
		};

		// Set the player's assigned plane and slot
		for "_i" from 0 to (_countPlanes - 1) do
		{
			// If we've emptied the array then we need to populate it again
			if (_positions isEqualTo []) then
			{
				_positions = missionNamespace getVariable ["RS_INV_PlaneSpawnPositionArray", []];
			};

			// Derive our spawn positions
			_position = selectRandom _positions;
			_positions = _positions - [_position];
			_position = _position + [true];

			_plane = ["SpawnPlane", _position] call RS_INV_fnc_Server;

			for "_j" from 0 to (_countSeats - 1) do
			{
				if (!(_allPlayers isEqualTo [])) then
				{
					// Get the player and remove them from the array
					_player = selectRandom _allPlayers;
					_allPlayers = _allPlayers - [_player];
					_index = (12 - _countSeats) + _j;

					// Assign the player a seat and a plane
					_player setVariable ["RS_INV_AssignedPlane", [_plane, _index], true];
				};
			};

			sleep 1;
		};

		// Mark the Invasion Started for the Client Script Portion to pick it up
		missionNamespace setVariable ["RS_INV_Invasion_Started", true, true];

		/*
			END
		*/
	};
};

/*
	-- PARADELETE --
	Deletes the given parachute when it gets close to the ground
	Was RS_INV_fnc_Server_ParaDelete.
*/
if (toUpper _type == "PARADELETE") exitWith
{
	_params call
	{
		params
		[
			"_para"
		];

		waitUntil {
			sleep 5; 
			(((getPos _para) select 2) < 20)
		};

		deleteVehicle _para;

		/*
			END
		*/
	};
};

/*
	-- PLANECLEANUP --
	Cleans up the plane when it gets to the end position
	Was RS_INV_fnc_Server_PlaneCleanup.
*/
if (toUpper _type == "PLANECLEANUP") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_position"
		];

		["RS_INV_fnc_Server (PlaneCleanup)", 3, (format ["Cleanup started for Vehicle %1", _plane])] call RS_fnc_LoggingHelper;

		// Waits until plane is near its destination
		waitUntil {
			sleep 3; 
			(_plane distance2D _position) <= 300
		};

		["RS_INV_fnc_Server (PlaneCleanup)", 3, (format ["Deleting Crew and Vehicle for %1", _plane])] call RS_fnc_LoggingHelper;

		/* 
			Double Check that there are no players in the plane. 
			If there are, then eject them, else deletes all the crew in the Plane	
		*/
		{
			if (isPlayer _x) then
			{
				_x action ["Eject", _plane];
			}
			else
			{
				if (local _x) then
				{
					deleteVehicle _x;
				}
				else
				{
					[_x] remoteExec ["deleteVehicle", (owner _x), false];
				};
			};
		} forEach crew _plane;

		// Deletes the Plane
		deleteVehicle _plane;

		/*
			END
		*/
	};
};

/*
	-- PLANELIGHTS --
	Sets the light of the plane based on given inputs
	Was RS_INV_fnc_Server_PlaneLights.
*/
if (toUpper _type == "PLANELIGHTS") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_type"
		];

		switch toUpper(_type) do
		{
			case "RED" : {
				["RS_INV_fnc_Server (PlaneLights)", 3, (format ["Switching light to [%1] for _plane [%2]", _type, _plane])] call RS_fnc_LoggingHelper;
				[_plane] spawn LIB_fnc_turnInteriorLightStatement;
			};

			case "GREEN" : {
				["RS_INV_fnc_Server (PlaneLights)", 3, (format ["Switching light to [%1] for _plane [%2]", _type, _plane])] call RS_fnc_LoggingHelper;
				[_plane, true] spawn LIB_fnc_changeLightStatement;
			};

			default {
				["RS_INV_fnc_Server (PlaneLights)", 1, (format ["Unrecognised _type variable [%1] for _plane [%2]", _type, _plane])] call RS_fnc_LoggingHelper;
			};
		};
	};
};

/*
	-- PLANEPOSDEBUG --
	If the plane does something strange, reset its position
	Was RS_INV_fnc_Server_PlanePosDebug.
*/
if (toUpper _type == "PLANEPOSDEBUG") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_position",
			"_direction",
			"_cleanupPosition"
		];

		private
		[
			"_control"
		];

		["RS_INV_fnc_Server (PlaneCleanup)", 3, (format ["Position Debug started for Vehicle %1", _plane])] call RS_fnc_LoggingHelper;

		// While this plane is not null do this check
		_control = 1;
		while {_plane != objNull} do
		{
			_height = 250 + (random 50);

			if (((getPosATL _plane) select 2) < 30) then
			{
				// Set the plane's position and direction
				_plane setPosATL [(_position select 0), (_position select 1), _height];
				_plane setDir _direction;
		
				// Give the plane some movement velocity
				_plane setVelocityModelSpace [0, 30, 0];
				_plane engineOn true;
		
				_control = _control + 1;
			};
	
			if (_control > 5) then
			{
				// Something's gone horribly wrong, we need to remove the players from this plane and send them back to base
				["Reset", [_plane]] remoteExecCall ["RS_INV_fnc_Client", 0, false];

				sleep 5;

				// Send the plane to the cleanup position 
				_plane setPosATL [(_cleanupPosition select 0), (_cleanupPosition select 1), _height];
			};

			sleep 1;
		};

		/*
			END
		*/
	};
};

/*
	-- PLAYERAIRDROP --
	Handles the player air drop component of the para drop
	Was RS_INV_fnc_Server_PlayerAirDrop.
*/
if (toUpper _type == "PLAYERAIRDROP") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_position"
		];

		private
		[
			"_activePlane",
			"_isActive",
			"_tPlane",
			"_playerArray",
			"_countPArray"
		];

		_plane = _this select 0;
		_position = _this select 1;
		_playerArray = [];

		// Waits until the plane makes it to the "No Spawn Zone"
		waitUntil {
			sleep 1; 
			(((_plane distance2D _position) <= 900) || (_plane == objNull))
		};

		if (_plane == objNull) exitWith
		{
			["RS_fnc_Server_PlayerAirDrop", 2, "Player Para Drop Cancelled! Plane is NULL..."] call RS_fnc_LoggingHelper;
		};

		// Quick check for whether or not this plane is active for spawns, if it is, disable it.
		_activePlane = missionNamespace getVariable ["RS_INV_ActivePlane", [false, objNull]];
		_isActive = _activePlane select 0;
		_tPlane = _activePlane select 1;

		if ((_isActive)&&(_plane == _tPlane)) then
		{
			missionNamespace setVariable ["RS_INV_ActivePlane", [false, objNull], true];
		};

		// Waits Until the Plane makes it to the Red Light Zone
		waitUntil {
			sleep 1; 
			(((_plane distance2D _position) <= 800) || (_plane == objNull))
		};

		if (_plane == objNull) exitWith
		{
			["RS_fnc_Server_PlayerAirDrop", 2, "Player Para Drop Cancelled! Plane is NULL..."] call RS_fnc_LoggingHelper;
		};

		// Generate the Player Array for the Plane, and count it
		{
			if (isPlayer _x) then
			{
				_playerArray = _playerArray + [_x];
			};
		} forEach crew _plane;
		_countPArray = (count _playerArray) - 1;

		["RS_INV_fnc_Server (PlayerAirDrop)", 4, (format ["Players in Array (%1), Array Size (%2)", _playerArray, (_countPArray + 1)])] call RS_fnc_LoggingHelper;

		["PlaneLights", [_plane, "Red"]] remoteExec ["RS_INV_fnc_Server", 2, false];

		if (_countPArray != -1) then
		{
			["RemoteParaPlane", [(_playerArray select 0), "toJStand"]] remoteExec ["RS_INV_fnc_Client", (_playerArray select 0), false];

			["RS_INV_fnc_Server (PlayerAirDrop)", 4, (format ["Players (%1), Executing toJStand", (_playerArray select 0)])] call RS_fnc_LoggingHelper;
		};

		for "_i" from 1 to _countPArray do
		{
			["RemoteParaPlane", [(_playerArray select _i), "toStand"]] remoteExec ["RS_INV_fnc_Client", (_playerArray select _i), false];

			["RS_INV_fnc_Server (PlayerAirDrop)", 4, (format ["Players (%1), Executing toStand", (_playerArray select _i)])] call RS_fnc_LoggingHelper;
		};

		// Waits until the plane makes it to the drop zone
		waitUntil {
			sleep 1; 
			(((_plane distance2D _position) <= 400) || (_plane == objNull))
		};

		if (_plane == objNull) exitWith
		{
			["RS_fnc_Server_PlayerAirDrop", 2, "Player Para Drop Cancelled! Plane is NULL..."] call RS_fnc_LoggingHelper;
		};

		["PlaneLights", [_plane, "Green"]] remoteExec ["RS_INV_fnc_Server", 2, false];

		sleep 2;

		// Execute Static Line Script
		while { _countPArray >= 0 } do
		{
			["RemoteParaPlane", [(_playerArray select _countPArray), "toDoor"]] remoteExec ["RS_INV_fnc_Client", (_playerArray select _countPArray), false];

			["RS_INV_fnc_Server (PlayerAirDrop)", 4, (format ["Players (%1), Executing toDoor", (_playerArray select _countPArray)])] call RS_fnc_LoggingHelper;

			_countPArray = _countPArray - 1;

			sleep 5;
		};

		/*
			END
		*/
	};
};

/*
	-- SPAWNEXTRAAI --
	Spawns some extra AI to populate the planes (makes them feel less empty)
	Was RS_INV_fnc_Server_SpawnExtraAI.
*/
if (toUpper _type == "SPAWNEXTRAAI") exitWith
{
	_params call
	{
		params
		[
			"_plane"
		];

		private
		[
			"_unitArr",
			"_units",
			"_friendlySpawn",
			"_group"
		];

		// Get the friendly ai units to spawn
		_unitArr = missionNamespace getVariable ["RS_INV_DefaultFriendlyAI", []];
		if (_unitArr isEqualTo []) exitWith
		{
			["RS_INV_fnc_SpawnExtraAI", 1, "No group returned from variable 'RS_INV_DefaultFriendlyAI'!"] call RS_fnc_LoggingHelper;
		};

		// Cull the extra AI to make space for the players in the aircraft
		_units = [];
		for "_i" from 0 to (12 - (missionNamespace getVariable ["RS_INV_PlaneSeatCount", 4])) do
		{
			_units = _units + [(selectRandom _unitArr)];
		};

		["RS_INV_fnc_SpawnExtraAI", 4, (format ["Units [%1] that will be spawned for the extra AI", _units])] call RS_fnc_LoggingHelper;

		// Get the spawn position for the friendly units
		_friendlySpawn = missionNamespace getVariable ["RS_INV_DefaultFriendlyAI_Spawn", ""];
		if (_friendlySpawn isEqualTo "") exitWith
		{
			["RS_INV_fnc_SpawnExtraAI", 1, "No spawn position defined from variable 'RS_INV_DefaultFriendlyAI_Spawn'!"] call RS_fnc_LoggingHelper;
		};

		// Spawn the group and move them into the plane
		_group = [(markerPos _friendlySpawn), (missionNamespace getVariable ["RS_FriendlySide", INDEPENDENT]), _units, [], [], [], [], [], 0] call BIS_fnc_spawnGroup;

		["RS_INV_fnc_SpawnExtraAI", 3, (format ["Group [%1] created moving them to plane [%2]", _group, _plane])] call RS_fnc_LoggingHelper;

		// Move all the units to the provided plane
		{
			["RS_INV_fnc_SpawnExtraAI", 4, (format ["Moving unit [%1] to plane [%2]", _x, _plane])] call RS_fnc_LoggingHelper;
			_x assignAsCargo _plane;
			_x moveInCargo _plane;
		} forEach (units _group);

		/*
			END
		*/
	};
};

/*
	-- SPAWNPLANE --
	Spawns the plane we need to conduct the air drops
	Was RS_INV_fnc_Server_SpawnPlane.
*/
if (toUpper _type == "SPAWNPLANE") exitWith
{
	_params call
	{
		params
		[
			"_strPos",
			"_endPos",
			"_drpPos",
			"_direction",
			"_newPlane"
		];

		private
		[
			"_height",
			"_planeClassName",
			"_veh",
			"_vehicle",
			"_vehCrew",
			"_groupInf",
			"_cWP"
		];

		// Derive some information about our starting position
		_height = 250 + (random 50);

		_planeClassName = missionNamespace getVariable ["RS_INV_JumpPlaneClassname", "LIB_C47_Skytrain"];

		// Spawn the Vehicle, and figure out some information about it
		_veh = [[(_strPos select 0), (_strPos select 1), _height], _direction, _planeClassName, (missionNamespace getVariable ["RS_INV_FriendlySide", INDEPENDENT])] call bis_fnc_spawnvehicle;
		_vehicle = _veh select 0;

		// Debug hot vehicle start
		_vehicle setPosATL [(_strPos select 0), (_strPos select 1), _height];

		// Height correction for spawning over water
		if (((getPosASL _vehicle) select 2) < _height) then
		{
			_vehicle setPosASL [(_strPos select 0), (_strPos select 1), _height];
		};

		_vehicle setVelocityModelSpace [0, 30, 0];
		_vehicle engineOn true;

		_vehCrew = crew _vehicle;
		_groupInf = group (_vehCrew select 0);

		{
			_x allowDamage false; 
			_x flyInHeight _height; 
			_x allowFleeing 0;
			_x setVariable ["acex_headless_blacklist", true];
		} forEach units _groupInf;

		_vehicle setVariable ["acex_headless_blacklist", true];
		_vehicle flyInHeight _height;
		_vehicle allowDamage false;
		_vehicle animate ["Hide_Door",1];

		// Creates Waypoint for Vehicle Movement
		_cWP = _groupInf addWaypoint [_endPos, 0];
		_cWP setWaypointSpeed "FULL";
		_cWP setWaypointType "MOVE";
		_cWP setWaypointBehaviour "CARELESS";

		if (_newPlane) then
		{
			["RS_INV_fnc_Server (SpawnPlane)", 3, (format ["Plane (%1) is a Player Specific Plane", _vehicle])] call RS_fnc_LoggingHelper;

			missionNamespace setVariable ["RS_INV_ActivePlane", [true, _vehicle], true];

			// Execute some stuff for the plane
			[["SpawnExtraAI", [_vehicle]], "RS_INV_fnc_Server", "call"] call RS_fnc_ExecScriptHandler;
			//["SpawnExtraAI", [_vehicle]] call RS_INV_fnc_Server;
			["WatchCargoNumber", [_vehicle]] spawn RS_INV_fnc_Server;
			["PlayerAirDrop", [_vehicle, _drpPos]] spawn RS_INV_fnc_Server;
			["PlaneCleanup", [_vehicle, _endPos]] spawn RS_INV_fnc_Server;
			["PlanePosDebug", [_vehicle, _strPos, _direction, _endPos]] spawn RS_INV_fnc_Server;
		};

		["RS_INV_fnc_Server (SpawnPlane)", 3, (format ["Plane (%1) Created and Returned, Flying at Height %2", _vehicle, _height])] call RS_fnc_LoggingHelper;

		// Return the Vehicle
		_vehicle

		/*
			END
		*/
	};
};

/*
	-- WATCHCARGONUMBER --
	Watches the Cargo Number of the planes, if it exceeds x players, the plane is no longer allowed to carry players
	Was RS_INV_fnc_Server_WatchCargoNumber.
*/
if (toUpper _type == "WATCHCARGONUMBER") exitWith
{
	_params call
	{
		params
		[
			"_plane"
		];

		private
		[
			"_activePlane",
			"_isActive",
			"_tPlane"
		];

		waitUntil {
			sleep 0.1;
			_count = 0;
			{
				if (isPlayer _x) then
				{
					_count = _count + 1;
				};
			} forEach crew _plane;
			(_count >= (missionNamespace getVariable ["RS_INV_PlaneSeatCount", 4]))
		};

		// Quick check for whether or not this plane is active for spawns, if it is, disable it
		_activePlane = missionNamespace getVariable ["RS_INV_ActivePlane", [false, objNull]];
		_isActive = _activePlane select 0;
		_tPlane = _activePlane select 1;

		if ((_isActive) && (_plane == _tPlane)) then
		{
			missionNamespace setVariable ["RS_INV_ActivePlane", [false, objNull], true];
		};

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
