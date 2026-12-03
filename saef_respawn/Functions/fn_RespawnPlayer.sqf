/**
	@namespace RS
	@class RespawnPlayer
	@method RS_fnc_RespawnPlayer
	@file fn_RespawnPlayer.sqf
	@summary RespawnPlayer methods: Handler, Init

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Handler", [...]] call RS_fnc_RespawnPlayer;```
**/

/*
	fn_RespawnPlayer.sqf

	Description:
		RespawnPlayer methods. Each method keeps the code of the function it replaced (RS_fnc_RespawnPlayerHandler, RS_fnc_RespawnPlayerInit); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Handler, Init
			_params		// (Optional) The method's parameters
		] call RS_fnc_RespawnPlayer;
*/

#include "\a3\ui_f\hpp\defineDIKCodes.inc"

params ["_type", ["_params", []]];

private _scriptTag = "RS RespawnPlayer";

/*
	-- HANDLER --
	Allows an admin user to forcefully respawn players
	Was RS_fnc_RespawnPlayerHandler.
*/
if (toUpper _type == "HANDLER") exitWith
{
	_params call
	{
		params
		[
			"_adminUtilsParent"
		];

		private
		[
			"_action",
			"_actionParent"
		];

		// Parent Action
		_action = ["SAEF_RespawnPlayersForce","Force Respawn Players","saef_admin\Images\rs_logo.paa", {}, {true}] call ace_interact_menu_fnc_createAction;
		[player, 1, _adminUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;
		_actionParent = _adminUtilsParent + ["SAEF_RespawnPlayersForce"];

		while {(missionNamespace getVariable ["SAEF_Respawn_RunPlayerHandler", false])} do
		{
			private
			[
				"_variable"
			];

			_variable = (player getVariable ["SAEF_ForceRespawn_Player_ActionAdded", []]);

			{
				private
				[
					"_name",
					"_actionName",
					"_action"
				];

				_name = (name _x);
				_uid = (getPlayerUID _x);

				// Don't add this more than once for each player
				if (!(_uid in _variable)) then
				{
					_variable pushBack _uid;
					_actionName = (format ["SAEF_ForceRespawn_%1", _uid]);

					// Enable Respawn Hints
					_action = [_actionName, _name, "",
						{
							params ["_target", "_player", "_params"];
							_params params ["_uid"];

							private
							[
								"_unit"
							];
					
							_unit = objNull;
							{
								if (_uid == (getPlayerUID _x)) then
								{
									_unit = _x;
								};
							} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

							if (_unit == objNull) exitWith 
							{
								[
									"RS_fnc_RespawnPlayer (Handler)", 
									2, 
									(format ["Unit with uid [%1] not returned by allPlayers!", _uid])
								] call RS_fnc_LoggingHelper;
							};

							// Execution Code Block
							_unit setVariable ["SAEF_Player_ForceRespawnEnabled", true, true];
						}, 
						{
							params ["_target", "_player", "_params"];
							_params params ["_uid"];

							private
							[
								"_unit"
							];
					
							_unit = objNull;
							{
								if (_uid == (getPlayerUID _x)) then
								{
									_unit = _x;
								};
							} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

							if (_unit == objNull) exitWith 
							{
								[
									"RS_fnc_RespawnPlayer (Handler)", 
									2, 
									(format ["Unit with uid [%1] not returned by allPlayers!", _uid])
								] call RS_fnc_LoggingHelper;

								// Return false
								false
							};

							// Condition Code Block
							(_unit getVariable ["SAEF_Respawn_AwaitingRespawn", false])
						},
						{},
						[_uid]
					] call ace_interact_menu_fnc_createAction;
			
					// Add the action to the Player
					[player, 1, _actionParent, _action, true] call ace_interact_menu_fnc_addActionToObject;
				};
			} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

			player setVariable ["SAEF_ForceRespawn_Player_ActionAdded", _variable, true];

			sleep 10;
		};
	};
};

/*
	-- INIT --
	Adds player event handlers for respawn
	Was RS_fnc_RespawnPlayerInit.
*/
if (toUpper _type == "INIT") exitWith
{
	_params call
	{
		/*
			fn_RespawnPlayerInit.sqf
			Description: Adds player event handlers for respawn
		*/

		// Killed event handler
		player addEventHandler ["killed", 
		{
			[] spawn RS_fnc_PlayerOnKilled;
		}];

		// ---- Removed as key binds cannot be used in spectator mode ---- //
		/*
		// Key press for respawn information
		if (!isNil "CBA_fnc_addKeybind") then
		{
			[
				"SAEF - Respawn", "SAEF_RespawnInfoKeyBind", ["Respawn Information", "Displays respawn information in the spectator screen when pressed"], 
				{
					// On key down we will display the information (if they are in the spectator screen)
					if (player getVariable ["SAEF_Respawn_AwaitingRespawn", false]) then
					{
						[] call RS_fnc_RespawnInformation;
					};
				},
				{
					// On key up we will display the information (if they are in the spectator screen)
					if (player getVariable ["SAEF_Respawn_AwaitingRespawn", false]) then
					{
						[] call RS_fnc_RespawnInformation;
					};
				},
				[DIK_R, [false, false, false]]
			] call CBA_fnc_addKeybind;
		};
		*/

		// Parent Action
		_action = ["SAEF_RespawnHint","Respawn Hints","saef_admin\Images\rs_logo.paa", {}, {true}] call ace_interact_menu_fnc_createAction;
		[player, 1, ["ACE_SelfActions", "SAEF_Tools"], _action, true] call ace_interact_menu_fnc_addActionToObject;
		_respawnUtilsParent = ["ACE_SelfActions", "SAEF_Tools", "SAEF_RespawnHint"];

		// Enable Respawn Hints
		_action = ["SAEF_RespawnHint_Enable", "Enable", "",
			{
				// Execution Code Block
				player setVariable ["RespawnHandlerHint", true, true];
			}, 
			{
				// Condition Code Block
				!(player getVariable ["RespawnHandlerHint", false]);
			}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _respawnUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		// Disable Respawn Hints
		_action = ["SAEF_RespawnHint_Disable", "Disable", "",
			{
				// Execution Code Block
				player setVariable ["RespawnHandlerHint", false, true];
			}, 
			{
				// Condition Code Block
				(player getVariable ["RespawnHandlerHint", false]);
			}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _respawnUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		// Disable Respawn Hints
		_action = ["SAEF_RespawnInformation", "Information", "",
			{
				// Execution Code Block
				[] call RS_fnc_RespawnInformation;
			}, 
			{true}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _respawnUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		/* -------------- */
		/* ENABLE RESPAWN */
		/* -------------- */
		_adminUtilsParent = ["ACE_SelfActions", "SAEF_Tools", "SAEF_AdminUtils"];
		_action = ["enable_respawn", "Enable Respawn", "",
			{
				// Execution Code Block
				_respawnEnabled = (missionNamespace getVariable ["RespawnEnabled", true]);

				if !(_respawnEnabled) then
				{
					missionNamespace setVariable ["RespawnEnabled", true, true];
				}
				else
				{
					hint "Respawn is already enabled!";
				};
			}, 
			{
				// Condition Code Block
				_respawnDisabled = !(missionNamespace getVariable ["RespawnEnabled", true]);

				// Condition
				_respawnDisabled
			}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _adminUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		/* --------------- */
		/* Disable RESPAWN */
		/* --------------- */
		_action = ["disable_respawn", "Disable Respawn", "",
			{
				// Execution Code Block
				_respawnDisabled = !(missionNamespace getVariable ["RespawnEnabled", true]);

				if !(_respawnDisabled) then
				{
					missionNamespace setVariable ["RespawnEnabled", false, true];
				}
				else
				{
					hint "Respawn is already disabled!";
				};
			}, 
			{
				// Condition Code Block
				_respawnEnabled = (missionNamespace getVariable ["RespawnEnabled", true]);

				// Condition
				_respawnEnabled
			}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, _adminUtilsParent, _action, true] call ace_interact_menu_fnc_addActionToObject;

		["Handler", [_adminUtilsParent]] call RS_fnc_RespawnPlayer;

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
