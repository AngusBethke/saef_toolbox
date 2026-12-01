/**
	@namespace SAEF_ASA_INS
	@class Paradrop
	@method SAEF_ASA_INS_fnc_Paradrop
	@file fn_Paradrop.sqf
	@summary Paradrop methods: Cargo, Player

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Cargo", [...]] call SAEF_ASA_INS_fnc_Paradrop;```
**/

/*
	fn_Paradrop.sqf

	Description:
		Paradrop methods. Each method keeps the code of the function it replaces; those functions
		(SAEF_ASA_INS_fnc_HandleParadrop_Cargo, SAEF_ASA_INS_fnc_HandleParadrop_Player) still exist as deprecated aliases.

	How to Call:
		[
			_type,		// The method: Cargo, Player
			_params		// (Optional) The method's parameters
		] call SAEF_ASA_INS_fnc_Paradrop;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_ASA_INS Paradrop";

/*
	-- CARGO --
	(no summary)
	Was SAEF_ASA_INS_fnc_HandleParadrop_Cargo.
*/
if (toUpper _type == "CARGO") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_type",
			"_additionalParams"
		];

		_additionalParams params
		[
			["_cargoItemClassName", ""],
			["_additionalScripts", []]
		];

		if (_cargoItemClassName == "") exitWith
		{
			// TODO: Log some error
		};

		private
		[
			"_cargoItem"
		];

		// Create cargo item
		_cargoItem = createVehicle [_cargoItemClassName, [0,0,10], [], 0, ""];

		// Attach cargo the vehicle
		_cargoItem attachTo [_vehicle, [0,0,-10]];

		// Run additional scripts against item
		{
			_x params
			[
				"_scriptParams",
				"_script"
			];

			([_cargoItem] + _scriptParams) execVM _script;

		} forEach _additionalScripts;

		private
		[
			"_paraVar"
		];

		_paraVar = format ["SAEF_ASA_INS_%1_StartDeployment", toUpper(_type)];

		waitUntil {
			sleep 0.1;
			(missionNamespace getVariable [_paraVar, false])
		};

		// Drop item from plane
		detach _cargoItem;

		sleep 3;

		// Deploy parachute and attach item
		_para = createVehicle ["B_Parachute_02_F", (getPos _cargoItem), [], 0, ""];
		_cargoItem attachTo [_para, [0,0,0]];

		private
		[
			"_control"
		];

		_control = 0;
		waitUntil {
			sleep 0.1;
			((((position _cargoItem) select 2) < 0.6) || (isNil "_para") || (_control >= 2400))
		};

		detach _cargoItem;
	};
};

/*
	-- PLAYER --
	(no summary)
	Was SAEF_ASA_INS_fnc_HandleParadrop_Player.
*/
if (toUpper _type == "PLAYER") exitWith
{
	_params call
	{
		params
		[
			"_vehicle",
			"_type",
			"_additionalParams"
		];

		_additionalParams params
		[
			["_parachute", "ACE_NonSteerableParachute"]
		];

		// Blackout for smooth Plane transition
		cutText ["", "BLACK OUT", 2];

		sleep 2;

		cutText ["", "BLACK FADED", 999];

		// Give the player a parachute
		if (!(isNil "zade_boc_fnc_actionOnChest")) then
		{
			[player] call zade_boc_fnc_actionOnChest;
		};

		player addBackpack _parachute;

		sleep 1;

		// Move player into the vehicle
		private
		[
			"_control"
		];

		_control = 0;
		waitUntil {
			sleep 0.1;
			_control = _control + 1;
			(((_vehicle emptyPositions "CARGO") > 0) || (_control >= 100))
		};

		if ((_vehicle emptyPositions "CARGO") <= 0) exitWith
		{
			hint "Vehicle is full, please try again later.";

			// Fade back in
			sleep 1;
			cutText ["", "BLACK IN", 2];
		};

		player assignAsCargo _vehicle;
		player moveInCargo _vehicle;

		// Fade back in
		sleep 1;

		cutText ["", "BLACK IN", 2];

		sleep 5;

		if ((vehicle player) != _vehicle) exitWith
		{
			hint "Unable to move into the vehicle, please try again.";
		};

		// Ensure player is not damage-able until they have exited the vehicle
		player allowDamage false;

		private
		[
			"_paraVar",
			"_ejectTime"
		];

		_paraVar = format ["SAEF_ASA_INS_%1_StartDeployment", toUpper(_type)];

		waitUntil {
			sleep 0.1;
			(missionNamespace getVariable [_paraVar, false])
		};

		// Determine eject time
		_ejectTime = (_vehicle getCargoIndex player);

		if (_ejectTime < 1) then
		{
			_ejectTime = 1;
		}; 

		// Eject player from the vehicle
		sleep _ejectTime;

		unassignVehicle player;
		player action ["EJECT", _vehicle];

		waitUntil {
			sleep 0.1;
			((vehicle player) != _vehicle)
		};

		sleep 2;

		player action ["OpenParachute", player];
		player allowDamage true;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
