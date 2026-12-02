/**
	@namespace RS_INV
	@class Client
	@method RS_INV_fnc_Client
	@file fn_Client.sqf
	@summary Client methods: AddDropAction, Flak, Invasion, JumpMoveToDoor, JumpMoveToJumpMaster, JumpMoveToStand, MisDropItems, MountPlayer, MoveIn, PlayerParaTouchDown, RemoteParaPlane, Reset, Screen

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["AddDropAction", [...]] call RS_INV_fnc_Client;```
**/

/*
	fn_Client.sqf

	Description:
		Client methods. Each method keeps the code of the function it replaced (RS_INV_fnc_Client_AddDropAction, RS_INV_fnc_Client_Flak, RS_INV_fnc_Client_Invasion, RS_INV_fnc_Client_JumpMoveToDoor, RS_INV_fnc_Client_JumpMoveToJumpMaster, RS_INV_fnc_Client_JumpMoveToStand, RS_INV_fnc_Client_MisDropItems, RS_INV_fnc_Client_MountPlayer, RS_INV_fnc_Client_MoveIn, RS_INV_fnc_Client_PlayerParaTouchDown, RS_INV_fnc_Client_RemoteParaPlane, RS_INV_fnc_Client_Reset, RS_INV_fnc_Client_Screen); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: AddDropAction, Flak, Invasion, JumpMoveToDoor, JumpMoveToJumpMaster, JumpMoveToStand, MisDropItems, MountPlayer, MoveIn, PlayerParaTouchDown, RemoteParaPlane, Reset, Screen
			_params		// (Optional) The method's parameters
		] call RS_INV_fnc_Client;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_INV Client";

/*
	-- ADDDROPACTION --
	Adds the action to kick off the aircraft boarding process
	Was RS_INV_fnc_Client_AddDropAction.
*/
if (toUpper _type == "ADDDROPACTION") exitWith
{
	_params call
	{
		params
		[
			"_object"
		];

		private
		[
			"_position"
		];

		_position = [0,0,0];
		if (_object isKindOf "Vysilacka") then
		{
			_position = [0,0,-1];
		};

		// Creates the action to board the aircraft
		_action = ["RS_INV_BoardAircraft", "Board Aircraft", "",
		{
			params ["_target", "_player", "_params"];

			_functionLockVariable = "RS_INV_MountPlayers_Function_Locked";
			if (missionNamespace getVariable [_functionLockVariable, false]) then 
			{
				hint "[RS] [INVASION] [INFO] Aircraft boarding process locked by another player!";
			}
			else
			{
				["MountPlayer", [_functionLockVariable]] spawn RS_INV_fnc_Client;
			};
		},
		{
			params ["_target", "_player", "_params"];

			// Condition
			!(missionNamespace getVariable ["RS_INV_MountPlayers_Function_Locked", false])
		},
		{}, [], _position, 5] call ace_interact_menu_fnc_createAction;

		// Map the Action to an Object
		[_object, 0, [], _action] call ace_interact_menu_fnc_addActionToObject;

		/*
			END
		*/
	};
};

/*
	-- FLAK --
	Handles the creation of clientside flak for the Jump
	Was RS_INV_fnc_Client_Flak.
*/
if (toUpper _type == "FLAK") exitWith
{
	_params call
	{
		params
		[
			"_unit"
		];

		// Wait before starting the flak
		waitUntil {
			sleep 5;
			(((getPosATL _unit) select 2) > 100)
		};

		// Run the creation of flak while the unit is higher than 100 meters
		while { (((getPosATL _unit) select 2) > 100) } do
		{
			_posX = selectRandom [((((getPosATL _unit) select 0) + 15) + random (35)), ((((getPosATL _unit) select 0) - 15) - random (35))];
			_posY = selectRandom [((((getPosATL _unit) select 1) + 15) + random (35)), ((((getPosATL _unit) select 1) - 15) - random (35))];
			_posZ = ((((getPosATL _unit) select 2) + 15) - random (30));

			//_flak = createVehicle ["SmallSecondary", [_posX, _posY, _posZ], [], 0, "CAN_COLLIDE"];
			_flak = "SmallSecondary" createVehicleLocal [_posX, _posY, _posZ];

			sleep (0.5 + (random (5)));
		};

		/*
			END
		*/
	};
};

/*
	-- INVASION --
	Handles the clientside portion of the invasion process
	Was RS_INV_fnc_Client_Invasion.
*/
if (toUpper _type == "INVASION") exitWith
{
	_params call
	{
		// Kick any non-players out of this
		if !(hasInterface) exitWith {};

		// Wait until the invasion process has started
		waitUntil {
			sleep 1;
			(missionNamespace getVariable ["RS_INV_Invasion_Started", false])
		};

		// Gracefully cover up the movement
		["Screen", []] spawn RS_INV_fnc_Client;
		sleep 2.5;

		// Move the player into the plane
		["MoveIn", ["plane", player]] spawn RS_INV_fnc_Client;

		/*
			END
		*/
	};
};

/*
	-- JUMPMOVETODOOR --
	Handles the clientside portion of the invasion process
	Was RS_INV_fnc_Client_JumpMoveToDoor.
*/
if (toUpper _type == "JUMPMOVETODOOR") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_unit"
		];

		_unitTurretPlane = _unit getVariable ["LIB_UnitTurretPlane",[]];
		_unitCargoIndexPlane = _plane getCargoIndex _unit;

		_doorTurret = [_plane getVariable "LIB_DoorTurretIndex"];

		_unit setVariable ["LIB_UnitTurretPlane",_doorTurret];
		[_plane,[_doorTurret,false]] remoteExec ["lockTurret",_plane];

		["RS_INV_fnc_Client (JumpMoveToDoor)", 3, (format ["Moving _unit [%1] to turret index (door) [%2] in _plane [%3]", _unit, _doorTurret, _plane])] call RS_fnc_LoggingHelper;
		//_unit moveInTurret [_plane,_doorTurret];
		_unit action ["moveToTurret",_plane,_doorTurret];

		if (_unitTurretPlane isEqualTo []) then
		{
			_unit setVariable ["LIB_UnitCargoIndexPlane",_unitCargoIndexPlane];

			[_plane,[_unitCargoIndexPlane,true]] remoteExec ["lockCargo",_plane];
			_unit setVariable ["LIB_IsUnitStanding",true];
		}
		else
		{
			[_plane,[_unitTurretPlane,true]] remoteExec ["lockTurret",_plane];
		};

		/* 
			END
		*/
	};
};

/*
	-- JUMPMOVETOJUMPMASTER --
	Moves the unit to the jump master position in the plane
	Was RS_INV_fnc_Client_JumpMoveToJumpMaster.
*/
if (toUpper _type == "JUMPMOVETOJUMPMASTER") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_unit"
		];

		_unitTurretPlane = _unit getVariable ["LIB_UnitTurretPlane",[]];
		_unitCargoIndexPlane = _plane getCargoIndex _unit;

		_jumpMasterTurret = [_plane getVariable "LIB_JumpMasterTurretIndex"];

		_unit setVariable ["LIB_UnitTurretPlane",_jumpMasterTurret];
		[_plane,[_jumpMasterTurret,false]] remoteExec ["lockTurret",_plane];

		["RS_INV_fnc_Client (JumpMoveToJumpMaster)", 3, (format ["Moving _unit [%1] to turret index (jump master) [%2] in _plane [%3]", _unit, _jumpMasterTurret, _plane])] call RS_fnc_LoggingHelper;
		//_unit moveInTurret [_plane,_jumpMasterTurret];
		_unit action ["moveToTurret",_plane,_jumpMasterTurret];

		if (_unitTurretPlane isEqualTo []) then
		{
			_unit setVariable ["LIB_UnitCargoIndexPlane",_unitCargoIndexPlane];

			[_plane,[_unitCargoIndexPlane,true]] remoteExec ["lockCargo",_plane];
			_unit setVariable ["LIB_IsUnitStanding",true];
		}
		else
		{
			[_plane,[_unitTurretPlane,true]] remoteExec ["lockTurret",_plane];
		};

		/* 
			END
		*/
	};
};

/*
	-- JUMPMOVETOSTAND --
	Stands the unit up in the plane
	Was RS_INV_fnc_Client_JumpMoveToStand.
*/
if (toUpper _type == "JUMPMOVETOSTAND") exitWith
{
	_params call
	{
		params
		[
			"_plane",
			"_unit"
		];

		_unitCargoIndexPlane = _plane getCargoIndex _unit;
		_unit setVariable ["LIB_UnitCargoIndexPlane",_unitCargoIndexPlane];

		_maxGunnerProxy = (_plane getVariable "LIB_JumpMasterTurretIndex") - 2;//minus jump master and door proxy
		_unitTurretPlane = [_maxGunnerProxy - _unitCargoIndexPlane];

		_unit setVariable ["LIB_UnitTurretPlane",_unitTurretPlane];
		[_plane,[_unitTurretPlane,false]] remoteExec ["lockTurret",_plane];

		["RS_INV_fnc_Client (JumpMoveToStand)", 3, (format ["Moving _unit [%1] to turret index (standing) [%2] in _plane [%3]", _unit, _unitTurretPlane, _plane])] call RS_fnc_LoggingHelper;
		//_unit moveInTurret [_plane,_unitTurretPlane];
		_unit action ["moveToTurret",_plane,_unitTurretPlane];

		[_plane,[_unitCargoIndexPlane,true]] remoteExec ["lockCargo",_plane];

		_unit setVariable ["LIB_IsUnitStanding",true];

		/* 
			END
		*/
	};
};

/*
	-- MISDROPITEMS --
	Removes a random important item from the player's inventory
	Was RS_INV_fnc_Client_MisDropItems.
*/
if (toUpper _type == "MISDROPITEMS") exitWith
{
	_params call
	{
		params
		[
			"_unit"
		];

		private
		[
			"_unit",
			"_type",
			"_pWeap"
		];

		_type = (selectRandom ["map", "map", "map", "map", "none", "compass", "compass", "compass", "compass", "primaryWeapon"]);
		_pWeap = primaryWeapon _unit;

		sleep 3;

		switch toUpper(_type) do
		{
			case "MAP" : {
				_unit unlinkItem "ItemMap";
				_unit removeItem "ItemMap";
			};

			case "COMPASS" : {
				_unit unlinkItem "ItemCompass";
				_unit removeItem "ItemCompass";
			};

			case "PRIMARYWEAPON" : {
				_unit removeWeapon _pWeap;
			};

			default {
				// You got lucky bud
			};
		};

		waitUntil {
			sleep 1; 
			(((getPos _unit) select 2) < 1.5)
		};

		/* 
			END
		*/
	};
};

/*
	-- MOUNTPLAYER --
	Handles the spawning of the plane, and assigning units to the plane.
	Was RS_INV_fnc_Client_MountPlayer.
*/
if (toUpper _type == "MOUNTPLAYER") exitWith
{
	_params call
	{
		params
		[
			"_functionLockVariable"
		];

		private
		[
			"_activePlane",
			"_isActive",
			"_plane",
			"_positions"
		];

		// Function Lock Mechanism Section
		missionNamespace setVariable [_functionLockVariable, true, true];

		// Determine whether or not a drop plane already exists
		_activePlane = missionNamespace getVariable ["RS_INV_ActivePlane", [false, objNull]];
		_isActive = _activePlane select 0;
		_plane = _activePlane select 1;

		// Default Spawn Positions
		_positions = missionNamespace getVariable ["RS_INV_PlaneSpawnPositionArray", []];

		if (_positions isEqualTo []) exitWith
		{
			["RS_INV_fnc_Client (MountPlayer)", 1, "No spawn positions found for plane in variable 'RS_INV_PlaneSpawnPositionArray'!"] call RS_fnc_LoggingHelper;

			// Function Unlock Mechanism Section
			missionNamespace setVariable [_functionLockVariable, false, true];
		};

		// This will create a plane if one did not exist initially	
		if !(_isActive) then
		{
			// Spawn the plane if there are none
			_position = (selectRandom _positions);
			_position = _position + [true];
			["SpawnPlane", _position] remoteExecCall ["RS_INV_fnc_Server", 2, false];

			// Wait for the plane spawn process
			sleep 3;

			// Get our new active plane
			_activePlane = missionNamespace getVariable "RS_INV_ActivePlane"; 
			_isActive = _activePlane select 0;
			_plane = _activePlane select 1;
		};	

		if (isNull _plane) exitWith
		{
			// This should never happen, but it's a safety check
			["RS_INV_fnc_Client (MountPlayer)", 1, (format ["Player [%1] Plane NULL", player])] call RS_fnc_LoggingHelper;
			hint "[RS] [INVASION] [ERROR] Aircraft doesn't exist! Please attempt the drop again...";
	
			// Make the active plane null
			missionNamespace setVariable ["RS_INV_ActivePlane", [false, objNull], true];

			// Function Unlock Mechanism Section
			missionNamespace setVariable [_functionLockVariable, false, true];
		};

		["Invasion", 3, (format ["%1 Assigned Plane %2", player, _plane])] call RS_fnc_LoggingHelper;

		if (_isActive) then
		{
			// Gracefully cover up the movement
			["Screen", []] spawn RS_INV_fnc_Client;
			sleep 2.5;
	
			// Assign the player to this plane then move them into it
			_freeCargoPositions = _plane emptyPositions "cargo";
			_index = (15 - _freeCargoPositions);
			player setVariable ["RS_INV_AssignedPlane", [_plane, _index], true];
			["MoveIn", ["plane", player]] spawn RS_INV_fnc_Client;
		}
		else
		{
			// Safety catch for if the returned plane is not active
			["RS_INV_fnc_Client (MountPlayer)", 1, (format ["Player [%1] Unable to Execute Script", player])] call RS_fnc_LoggingHelper;
			hint "[RS] [INVASION] [ERROR] No aircraft is active! Please attempt the drop again...";
		};

		// Function Unlock Mechanism Section
		missionNamespace setVariable [_functionLockVariable, false, true];

		/*
			END
		*/
	};
};

/*
	-- MOVEIN --
	Moves the unit into the plane
	Was RS_INV_fnc_Client_MoveIn.
*/
if (toUpper _type == "MOVEIN") exitWith
{
	_params call
	{
		params
		[
			"_type",
			"_unit",
			["_scripts", []]
		];

		["RS_INV_fnc_Client (MoveIn)", 4, (format ["<IN> Parameters: %1", _this])] call RS_fnc_LoggingHelper;

		// Run any additional scripts
		{
			_script = _x;
			["Spawn", [_script, [_type, _unit]]] call RS_fnc_MissionScript;
		} forEach _scripts;

		// We do some stuff based on the type given
		switch toUpper(_type) do
		{
			case "PLANE" : {
				_plane = _unit getVariable "RS_INV_AssignedPlane";
				["RS_INV_fnc_Client (MoveIn)", 3, (format ["Moving _unit [%1] into _plane [%2]", _unit, _plane])] call RS_fnc_LoggingHelper;

				_control = 0;
				while {((vehicle _unit) != (_plane select 0)) || (_control < 10)} do
				{
					_unit assignAsCargoIndex _plane;
					_unit moveInCargo (_plane select 0);
					_control = _control + 1;
					sleep 1;
				};

				if ((vehicle _unit) == (_plane select 0)) then
				{
					_unit setVariable ["RS_INV_Hud", shownHUD, true];

					_allOff = shownHUD;
					{
						_allOff set [_forEachIndex, false];
					} forEach _allOff;

					showHUD _allOff;

					if (missionNamespace getVariable ["RS_INV_Flak_Run", true]) then
					{
						["Flak", [_unit]] spawn RS_INV_fnc_Client;
					};
				}
				else
				{
					["RS_INV_fnc_Client (MoveIn)", 1, (format ["Failed to move _unit [%1] into _plane [%2]", _unit, _plane])] call RS_fnc_LoggingHelper;
				};
			};

			case "PARA" : {
				// The second argument, as before: no caller uses "PARA" today, and moving _unit into itself
				// looks wrong; check the intended parachute before using this branch
				private _para = _unit;
				_unit moveInDriver _para;
				["PlayerParaTouchDown", [_unit, _para]] spawn RS_INV_fnc_Client;

				if (missionNamespace getVariable ["RS_INV_Flak_Run", true]) then
				{
					["Flak", [_unit]] spawn RS_INV_fnc_Client;
				};
			};

			default {
				["RS_INV_fnc_Client (MoveIn)", 1, (format ["Unrecognised _type variable [%1] for _unit [%2]", _type, _unit])] call RS_fnc_LoggingHelper;
			};
		};

		["RS_INV_fnc_Client (MoveIn)", 4, (format ["<OUT> Parameters: %1", _this])] call RS_fnc_LoggingHelper;

		/* 
			END 
		*/
	};
};

/*
	-- PLAYERPARATOUCHDOWN --
	Handles the parachute landing
	Was RS_INV_fnc_Client_PlayerParaTouchDown.
*/
if (toUpper _type == "PLAYERPARATOUCHDOWN") exitWith
{
	_params call
	{
		params
		[
			"_unit",
			"_para"
		];

		private
		[
			"_landedChuteClass",
			"_parachuteObject"
		];

		waitUntil {
			sleep 0.5; 
			(_unit in _para)
		};

		_unit allowDamage false;
		_para allowDamage false;

		waitUntil {
			sleep 0.1; 
			((getPos _unit select 2) < 1.5)
		};

		if (_unit == player) then
		{
			showHUD (_unit getVariable ["RS_INV_Hud", shownHUD]);
		};

		deleteVehicle _para;

		_unit switchMove "AmovPercMevaSrasWrflDf_AmovPknlMstpSrasWrflDnon";

		if (_unit == player) then
		{
			_landedChuteClass = switch (playerSide) do
			{
				case WEST : {
					"LIB_GER_ParachuteLanded"
				};

				case EAST : {
					"LIB_SOV_ParachuteLanded"
				};

				case RESISTANCE : {
					"LIB_US_ParachuteLanded"
				};

				default {
					"LIB_SOV_ParachuteLanded"
				};
			};

			_parachuteObject = _landedChuteClass createVehicle (getPos _unit);
			_parachuteObject addAction ["<t color='#FF0000'>Pack Parachute</t>","_this call LIB_fnc_packParachute"];
		};

		sleep 1;

		_unit allowDamage true;

		/* 
			END
		*/
	};
};

/*
	-- REMOTEPARAPLANE --
	Remote execution handler for player interactions within the plane
	Was RS_INV_fnc_Client_RemoteParaPlane.
*/
if (toUpper _type == "REMOTEPARAPLANE") exitWith
{
	_params call
	{
		params
		[
			"_unit",
			"_type"
		];


		switch toUpper(_type) do
		{
			case "TOJSTAND": 
			{
				_plane = vehicle _unit;
				["RS_INV_fnc_Client (RemoteParaPlane)", 3, (format ["Moving _unit [%1] to Jump Master Position in _plane [%2]", _unit, _plane])] call RS_fnc_LoggingHelper;
				["JumpMoveToJumpMaster", [_plane, _unit]] call RS_INV_fnc_Client;
			};

			case "TOSTAND": 
			{
				_plane = vehicle _unit;
				["RS_INV_fnc_Client (RemoteParaPlane)", 3, (format ["Moving _unit [%1] to Standing Position in _plane [%2]", _unit, _plane])] call RS_fnc_LoggingHelper;
				["JumpMoveToStand", [_plane, _unit]] call RS_INV_fnc_Client;
			};

			case "TODOOR": 
			{
				_plane = vehicle _unit;
				["RS_INV_fnc_Client (RemoteParaPlane)", 3, (format ["Moving _unit [%1] to the Door in _plane [%2]", _unit, _plane])] call RS_fnc_LoggingHelper;
				["JumpMoveToDoor", [_plane, _unit]] call RS_INV_fnc_Client;

				sleep 4;

				[_plane, _unit] spawn LIB_fnc_deployStaticLine;

				if (missionNamespace getVariable ["RS_INV_MisDropItems_Run", true]) then
				{
					["MisDropItems", [_unit]] spawn RS_INV_fnc_Client;
				};

				waitUntil {
					sleep 0.1; 
					((getPos _unit select 2) < 1.5)
				};

				if (_unit == player) then
				{
					showHUD (_unit getVariable ["RS_INV_Hud", shownHUD]);
				};
			};

			default {
				["RS_INV_fnc_Client (RemoteParaPlane)", 1, (format ["Unrecognised _type variable [%1] for _unit [%2]", _type, _unit])] call RS_fnc_LoggingHelper;
			};
		};

		/* 
			END
		*/
	};
};

/*
	-- RESET --
	Handles the clientside portion of the invasion process
	Was RS_INV_fnc_Client_Reset.
*/
if (toUpper _type == "RESET") exitWith
{
	_params call
	{
		params
		[
			"_plane"
		];

		private
		[
			"_respawnMarkers",
			"_respawnMarker"
		];

		// Kick any non-players out of this
		if !(hasInterface) exitWith {};

		// Kick any players not in the plane out of this
		if !((vehicle player) == _plane) exitWith {};

		// Find all the respawn markers
		_respawnMarkers = [];
		{
			if (["respawn", _x] call BIS_fnc_inString) then
			{
				_respawnMarkers pushBack _x;
			};
		} forEach allMapMarkers;

		// Find the respawn marker
		_respawnMarker = "";
		{
			_marker = (toLower _x);
			// If we have a default respawn marker - use it
			if (_marker == "respawn") then
			{
				_respawnMarker = _marker;
			};

			if ((toLower (format["respawn_%1", (side player)])) == _marker) then
			{
				_respawnMarker = _marker;
			};

		} forEach _respawnMarkers;

		// Move the player to their respawn marker
		player setPos (markerPos [_respawnMarker, true]);
		hint "[RS Invasion] Something has gone wrong! Please attempt the drop again...";

		/*
			END
		*/
	};
};

/*
	-- SCREEN --
	Screen used to cover up player movement to aircraft
	Was RS_INV_fnc_Client_Screen.
*/
if (toUpper _type == "SCREEN") exitWith
{
	_params call
	{
		titleCut ["","BLACK OUT", 2];
		sleep 2;
		titleCut ["", "BLACK FADED", 999];
		["<t font='PuristaBold' size='1.5' align='center'>" + (missionNamespace getVariable ["RS_INV_Client_Screen_Text", "June 6th, 1944"]) + "<br/>" + "</t>",0,0.35,5,-1,0,3011] spawn bis_fnc_dynamicText;
		sleep 7;
		titleCut ["", "BLACK IN", 2];

		/*

		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
