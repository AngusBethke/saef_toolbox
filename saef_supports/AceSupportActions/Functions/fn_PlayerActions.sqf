/**
	@namespace SAEF_ASA
	@class PlayerActions
	@method SAEF_ASA_fnc_PlayerActions
	@file fn_PlayerActions.sqf
	@summary PlayerActions methods: PersonalSupport, VehicleInteraction

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["PersonalSupport", [...]] call SAEF_ASA_fnc_PlayerActions;```
**/

/*
	fn_PlayerActions.sqf

	Description:
		PlayerActions methods. Each method keeps the code of the function it replaced (SAEF_ASA_fnc_Player_PersonalSupportActions, SAEF_ASA_fnc_Player_VehicleInteraction); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: PersonalSupport, VehicleInteraction
			_params		// (Optional) The method's parameters
		] call SAEF_ASA_fnc_PlayerActions;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_ASA PlayerActions";

/*
	-- PERSONALSUPPORT --
	(no summary)
	Was SAEF_ASA_fnc_Player_PersonalSupportActions.
*/
if (toUpper _type == "PERSONALSUPPORT") exitWith
{
	_params call
	{
		private
		[
			"_action"
		];

		// Create base action
		_action = ["SAEF_ASA_Personal_Actions", "SAEF Supports", "", {}, {true}] call ace_interact_menu_fnc_createAction;
		[player, 1, ["ACE_SelfActions"], _action, true] call ace_interact_menu_fnc_addActionToObject;

		// Actions for the supports
		private
		[
			"_supportTypes"
		];

		_supportTypes = ["SAEF_ASA_AirSupport", "SAEF_ASA_TransportSupport"];

		{
			_x params
			[
				"_supportType"
			];

			private
			[
				"_action"
			];

			// Create the end support action
			_action = [(format ["%1_EndSupport", _supportType]), "End Current Support", "", 
				{
					params ["_target", "_player", "_params"];
					_params params ["_supportType"];

					// Set relevant variables
					player setVariable [(format ["%1_CurrentlyInSupportVehicle", _supportType]), false, true];
					player setVariable [(format ["%1_EndSupport", _supportType]), true, true];
				}, 
				{
					params ["_target", "_player", "_params"];
					_params params ["_supportType"];

					// Condition
					(player getVariable [(format ["%1_CurrentlyInSupportVehicle", _supportType]), false])
				}, 
				{}, [_supportType]
			] call ace_interact_menu_fnc_createAction;

			[player, 1, ["ACE_SelfActions", "SAEF_ASA_Personal_Actions"], _action, true] call ace_interact_menu_fnc_addActionToObject;
		} forEach _supportTypes;
	};
};

/*
	-- VEHICLEINTERACTION --
	(no summary)
	Was SAEF_ASA_fnc_Player_VehicleInteraction.
*/
if (toUpper _type == "VEHICLEINTERACTION") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_variableTag",
			"_callsign",
			["_pilotLoadout", ""]
		];

		private
		[
			"_vehicleType",
			"_initialPlayerGroup"
		];

		_vehicleType = (typeOf _vehicle);
		_initialPlayerGroup = [(group player), (groupId (group player))];

		// Blackout for smooth Plane transition
		cutText ["", "BLACK OUT", 2];

		sleep 2;

		cutText ["","BLACK FADED",999];

		// Create player group and assign them the custom callsign
		private
		[
			"_group"
		];

		_group = createGroup (side player);
		_group deleteGroupWhenEmpty true;
		[player] joinSilent _group;

		_group setGroupIdGlobal [_callsign];

		// Allow no damage to the player
		player allowDamage false;

		// Get player loadout and position
		private
		[
			"_loadout",
			"_face",
			"_playerPos"
		];

		_loadout = getUnitLoadout player;
		_face = face player;
		_playerPos = getPosASL player;

		// Pilot loadout
		if (_pilotLoadout != "") then
		{
			["Spawn", [_pilotLoadout, [player]]] call RS_fnc_MissionScript;
		};

		// Put the player in the vehicle
		player moveinDriver _vehicle;

		// Mark player variable so that they can exit the vehicle with the ace action
		player setVariable [(format ["%1_CurrentlyInSupportVehicle", _variableTag]), true, true];

		// Black in the screen
		sleep 2;

		cutText ["","BLACK IN",2];

		private
		[
			"_time"
		];

		// Handler for if the vehicle is destroyed, time runs out or the support is ended
		_time = (missionNamespace getVariable [(format ["%1_Timer", _variableTag]), 0]);

		// If time is 0, that means this should last infinitely... 10 hours should do the trick
		if (_time == 0) then
		{
			_time = 36000;
		};

		waitUntil {
			sleep 1;

			_time = _time - 1;

			// Exit if vehicle dies or player ends the support
			(!(alive _vehicle) || (player getVariable [(format ["%1_EndSupport", _variableTag]), false]) || (_time < 0))
		};

		// Reset "end support" variable
		player setVariable [(format ["%1_EndSupport", _variableTag]), false, true];
		player setVariable [(format ["%1_CurrentlyInSupportVehicle", _variableTag]), false, true];

		// Add a time penalty for losing the plane
		if !(alive _vehicle) then
		{
			[(format ["%1 Shot Down", _callsign])] remoteExecCall ["hint", 0, false];
		}
		else
		{
			[(format ["%1 RTB", _callsign])] remoteExecCall ["hint", 0, false];
		};

		// Black out the screen
		cutText ["","BLACK OUT",1];

		sleep 1;

		cutText ["","BLACK FADED",999];

		// Remove player from vehicle
		while { ((typeOf (vehicle player)) == _vehicleType) } do
		{
			moveOut player;
			sleep 0.5;
		};

		// Reset their velocity
		player setVelocity [0, 0, 0];

		// Re-join player to group
		_initialPlayerGroup params
		[
			"_oldGroup",
			"_oldCallsign"
		];

		// If the vehicle is moving or it's not alive then we need to send them back to their initial boarding position
		if (((speed _vehicle) > 1) || !(alive _vehicle)) then
		{
			player setPosASL _playerPos;
		};

		// If the "old group" still exists re-join the player
		if (!(isNull _oldGroup)) then
		{
			[player] joinSilent _oldGroup;
		}
		else
		{
			// Else re-create the old group
			_oldGroup = createGroup (side player);
			_oldGroup deleteGroupWhenEmpty true;
			[player] joinSilent _oldGroup;

			_oldGroup setGroupIdGlobal [_oldCallsign];
		};

		// Set support to finished, as player is now done
		missionNamespace setVariable [(format ["%1_Finished", _variableTag]), true, true];

		// Sort out player loadout
		player setUnitLoadout _loadout;
		[player, _face, "ace_novoice"] remoteExecCall ["BIS_fnc_setIdentity", 0, player];

		// Black in the screen
		sleep 2;

		cutText ["","BLACK IN",2];

		// Re-enable player damage
		sleep 5;
		player allowDamage true;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
