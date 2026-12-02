/**
	@namespace SAEF_RIFT
	@class Rift
	@method SAEF_RIFT_fnc_Rift
	@file fn_Rift.sqf
	@summary The Rift: Init, Switch, ForceExit, GetState, Close

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Init"] call SAEF_RIFT_fnc_Rift;``` on every machine, or SAEF_FMW_Rift = 1; in a framework mission's description.ext
**/

/*
	fn_Rift.sqf

	Description:
		"The Rift": a second dimension players move into and out of through portals at rift sites.

		- A player's dimension is SAEF_RIFT_State on the player: "OUTSIDE", "TRANSITION" or "INSIDE",
		  broadcast once per change.
		- Rift objects and beings (SAEF_RIFT_fnc_Dimension, Register) are hidden from players outside and shown
		  to players inside, and to Zeus. Players inside flicker out for everyone outside.
		- Rift beings belong to their own side, friendly to every side but the side players take while inside
		  the Rift, so beings only fight players who are in the Rift (SAEF_RIFT_fnc_Dimension, Sides).
		- Inside: "dimension" post-process filters, snowfall, radio jamming (TFAR) and damage without a gas mask.

		The Rift is opt-in: nothing runs until ["Init"] is called on every machine (the framework does this for
		missions with SAEF_FMW_Rift = 1 in description.ext).

		Mission settings (initMissionSetup.sqf, before Init):
			SAEF_RIFT_BeingSide		side of rift beings (default resistance)
			SAEF_RIFT_PlayerSide	side players take while inside the Rift (default civilian)
			SAEF_RIFT_LocatorAction	true to give players the "Rift Interaction" locator actions (default false)
			SAEF_RIFT_InteractionPointObjects	variable names of objects where players may open a rift point

	How to Call:
		["Init"] call SAEF_RIFT_fnc_Rift;						// every machine
		["Switch", ["INSIDE"]] spawn SAEF_RIFT_fnc_Rift;		// the local player (portal triggers do this)
		["ForceExit"] remoteExec ["SAEF_RIFT_fnc_Rift", _player];
		private _state = ["GetState", [_unit]] call SAEF_RIFT_fnc_Rift;
		["Close"] call SAEF_RIFT_fnc_Rift;					// server: portals stop working, zone markers go
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Rift";

/*
	-- INIT --
	Starts the Rift on this machine. Server: side relations and zone markers. Players: their state, visibility
	of rift objects and players, the reaction to other players' switches, and (optionally) the locator.
*/
if (toUpper _type == "INIT") exitWith
{
	if (missionNamespace getVariable ["SAEF_RIFT_Initialised", false]) exitWith {};
	missionNamespace setVariable ["SAEF_RIFT_Initialised", true];

	if (isServer) then
	{
		["Sides"] call SAEF_RIFT_fnc_Dimension;
		["Markers"] spawn SAEF_RIFT_fnc_Site;
	};

	if (hasInterface) then
	{
		[] spawn
		{
			waitUntil { sleep 0.1; !isNull player };

			[player, "SAEF_RIFT_State", "OUTSIDE"] call RS_fnc_SetVariableIfChanged;

			// Another player switched: flicker them in or out for this player
			["SAEF_RIFT_StateChanged", {
				params ["_unit", "_state"];
				if (_unit != player) then { ["Flicker", [_unit, _state]] spawn SAEF_RIFT_fnc_Dimension; };
			}] call CBA_fnc_addEventHandler;

			// A joining player: hide what is in the Rift, including players already inside
			["ApplyAll"] call SAEF_RIFT_fnc_Dimension;

			if (missionNamespace getVariable ["SAEF_RIFT_LocatorAction", false]) then
			{
				["Locator"] call SAEF_RIFT_fnc_Effects;
			};
		};
	};

	[_scriptTag, 0, "The Rift is running on this machine"] call RS_fnc_LoggingHelper;
};

/*
	-- GETSTATE --
	A unit's dimension: "OUTSIDE", "TRANSITION" or "INSIDE".
*/
if (toUpper _type == "GETSTATE") exitWith
{
	_params params [["_unit", player, [objNull]]];

	_unit getVariable ["SAEF_RIFT_State", "OUTSIDE"]
};

/*
	-- SWITCH --
	Moves the local player into ("INSIDE") or out of ("OUTSIDE") the Rift, with the white-out transition.
	Must be spawned.
*/
if (toUpper _type == "SWITCH") exitWith
{
	_params params [["_target", "INSIDE", [""]], ["_forced", false, [false]]];

	if (!hasInterface) exitWith {};

	private _state = ["GetState"] call SAEF_RIFT_fnc_Rift;
	if ((_state == _target) || (_state == "TRANSITION")) exitWith {};

	[player, "SAEF_RIFT_State", "TRANSITION"] call RS_fnc_SetVariableIfChanged;
	player allowDamage false;

	if (_forced) then
	{
		titleCut ["", "WHITE OUT", 1];
		sleep 1;
		playSound "emp_boom";
	}
	else
	{
		titleCut ["", "WHITE OUT", 2];
		playSound "emp_phase";
		sleep 2;
	};

	titleCut ["", "WHITE FADED", 999];

	["PostProcess", [_target]] spawn SAEF_RIFT_fnc_Effects;
	["SetSide", [_target]] call SAEF_RIFT_fnc_Dimension;

	sleep 3;

	// The new state, then what this player sees, then everyone else's view of this player
	[player, "SAEF_RIFT_State", _target] call RS_fnc_SetVariableIfChanged;
	["ApplyAll"] call SAEF_RIFT_fnc_Dimension;
	["SAEF_RIFT_StateChanged", [player, _target]] call CBA_fnc_globalEvent;

	private _inside = (_target == "INSIDE");
	["Radio", [_inside]] call SAEF_RIFT_fnc_Hazard;
	["Snowfall", [_inside]] call SAEF_RIFT_fnc_Effects;
	if (_inside) then
	{
		["Damage"] spawn SAEF_RIFT_fnc_Hazard;
	};

	if (_forced) then
	{
		// Thrown out: get up off the ground
		sleep 3;
		player switchMove "Acts_UnconsciousStandUp_part1";
		sleep 2;
		titleCut ["", "WHITE IN", 2];
		sleep 41.86;
		player switchMove "Acts_UnconsciousStandUp_part2";
		sleep 2.73;
		player switchMove "AmovPercMstpSlowWpstDnon";
		sleep 0.5;
	}
	else
	{
		sleep 2;
		titleCut ["", "WHITE IN", 2];
		sleep 2;
	};

	player allowDamage true;
};

/*
	-- FORCEEXIT --
	Throws the local player out of the Rift (an explosion, then getting up). Must be spawned, or remoteExec'd.
*/
if (toUpper _type == "FORCEEXIT") exitWith
{
	if (!canSuspend) exitWith { ["ForceExit"] spawn SAEF_RIFT_fnc_Rift; };

	["Switch", ["OUTSIDE", true]] call SAEF_RIFT_fnc_Rift;
};

/*
	-- CLOSE --
	Server: closes the Rift. Portals stop moving players and the zone markers are removed; players inside stay
	inside until they are forced out (ForceExit) or use a portal before it closes.
*/
if (toUpper _type == "CLOSE") exitWith
{
	if (!isServer) exitWith
	{
		[_scriptTag, 1, "Close must run on the server"] call RS_fnc_LoggingHelper;
	};

	[missionNamespace, "SAEF_RIFT_Closed", true] call RS_fnc_SetVariableIfChanged;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
