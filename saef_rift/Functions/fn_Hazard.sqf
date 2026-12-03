/**
	@namespace SAEF_RIFT
	@class Hazard
	@method SAEF_RIFT_fnc_Hazard
	@file fn_Hazard.sqf
	@summary Rift hazards for the local player: Damage, Radio

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Damage"] spawn SAEF_RIFT_fnc_Hazard;```
**/

/*
	fn_Hazard.sqf

	Description:
		What the Rift does to a player inside it: damage every few seconds without a gas mask (the radiation
		toolset's RS_Radiation_Wearing_Gasmask), and scrambled TFAR radios.

	How to Call:
		["Damage"] spawn SAEF_RIFT_fnc_Hazard;		// local, runs while the player is inside
		["Radio", [true]] call SAEF_RIFT_fnc_Hazard;	// local, jam (true) or release (false) the radios
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Hazard";

/*
	-- DAMAGE --
	Local (spawned): while the player is inside the Rift and alive, damage without a gas mask every 6 seconds.
*/
if (toUpper _type == "DAMAGE") exitWith
{
	if (!hasInterface) exitWith {};

	private _selections = ["head", "body", "leg_r", "leg_l"];
	private _sounds = ["Breath_Struggle_1", "Breath_Struggle_2", "Breath_Struggle_3", "Breath_Struggle_4", "Breath_Struggle_5"];
	private _damage = 0;

	while { ((player getVariable ["SAEF_RIFT_State", "OUTSIDE"]) == "INSIDE") && (alive player) } do
	{
		if !(player getVariable ["RS_Radiation_Wearing_Gasmask", false]) then
		{
			_damage = _damage + 0.1;
			{
				[player, _damage, _x, "backblast"] call ace_medical_fnc_addDamageToUnit;
			} forEach _selections;

			playSound (selectRandom _sounds);
		};

		sleep 6;
	};
};

/*
	-- RADIO --
	Local: scramble the player's TFAR radios while inside (does nothing without TFAR).
*/
if (toUpper _type == "RADIO") exitWith
{
	_params params [["_on", true, [true]]];

	if (!hasInterface || {isNil "TFAR_fnc_activeSwRadio"}) exitWith {};

	if (_on) then
	{
		[player, "SAEF_RIFT_JamRadios"] spawn RS_TFR_fnc_JamTfrRadios;
	}
	else
	{
		player setVariable ["SAEF_RIFT_JamRadios", false, true];
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
