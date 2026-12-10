/**
	@namespace SAEF_CIVP
	@class Insurgency
	@method SAEF_CIVP_fnc_Insurgency
	@file fn_Insurgency.sqf
	@summary The loose link to saef_insurgency: IsEnabled, IsSympathiser, Arm, Activate

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Activate", [_townId]] call SAEF_CIVP_fnc_Insurgency;```
**/

/*
	fn_Insurgency.sqf

	Description:
		Only runs when the Civilian Presence module's Integrate Insurgency box is ticked and saef_insurgency
		is loaded (RS_INS_fnc_Insurgent); otherwise every method does nothing.

		About one resident in twenty is a sympathiser. A sympathiser materialises as an AI unit rather than
		an agent, behaves like any civilian, and carries a weapon in a backpack (RS_INS_fnc_AddWeapons).
		When the town's threat reaches 2 (shelter in place) or higher, every sympathiser out in the town
		takes up the weapon and joins the enemy (RS_INS_fnc_Insurgent SwitchIndividual). From then on they
		belong to the insurgency, not to civilian presence.

		The two components only meet here, so either can change without the other.

		Events (CBA, raised on the server):
			SAEF_CIVP_InsurgentActivated	[unit, town id]

	How to Call:
		["Activate", [_townId]] call SAEF_CIVP_fnc_Insurgency;	// owner, from SAEF_CIVP_fnc_Threat
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Insurgency";
private _sympathiserChance = 0.05;

/*
	---------------
	-- ISENABLED --
	---------------

	True when the master module integrates insurgency and saef_insurgency is loaded.
*/
if (toUpper _type == "ISENABLED") exitWith
{
	(["GetSetting", ["integrateInsurgency", false]] call SAEF_CIVP_fnc_Manager) && { !isNil "RS_INS_fnc_Insurgent" }
};

/*
	-------------------
	-- ISSYMPATHISER --
	-------------------

	Returns whether a resident with this roll is a sympathiser (false when the link is off).
*/
if (toUpper _type == "ISSYMPATHISER") exitWith
{
	_params params [["_roll", 1, [0]]];

	_roll < _sympathiserChance && { ["IsEnabled"] call SAEF_CIVP_fnc_Insurgency }
};

/*
	---------
	-- ARM --
	---------

	Gives a sympathiser's unit its hidden weapon, the way saef_insurgency expects it.
*/
if (toUpper _type == "ARM") exitWith
{
	_params params [["_unit", objNull, [objNull]]];

	if (backpack _unit == "") then { _unit addBackpack "B_Messenger_Gray_F" };
	[_unit] call RS_INS_fnc_AddWeapons;
	_unit setVariable ["RS_Insurgency_IsInsurgent", true, true];
};

/*
	--------------
	-- ACTIVATE --
	--------------

	Owner. Every sympathiser out in the town takes up arms and leaves civilian presence.
*/
if (toUpper _type == "ACTIVATE") exitWith
{
	_params params [["_townId", "", [""]]];

	if !(["IsEnabled"] call SAEF_CIVP_fnc_Insurgency) exitWith {};

	private _agents = ["GetAll"] call SAEF_CIVP_fnc_Agent;
	private _activated = [];
	{
		private _resident = ["Get", [_x]] call SAEF_CIVP_fnc_Resident;
		private _unit = _y;
		if ((_resident get "town") == _townId && { _resident getOrDefault ["insurgent", false] } && { alive _unit }) then
		{
			_agents deleteAt _x;
			_activated pushBack _x;
			_unit forceWalk false;
			_unit setUnitPos "AUTO";

			["SwitchIndividual", [_unit]] spawn RS_INS_fnc_Insurgent;
			["SAEF_CIVP_InsurgentActivated", [_unit, _townId]] call CBA_fnc_serverEvent;
			[_scriptTag, 3, ["[ACTIVATE] %1 in %2 takes up arms", _x, _townId]] call RS_fnc_LoggingHelper;
		};
	} forEach +_agents;

	["LoseMany", [_activated, "insurgent"]] call SAEF_CIVP_fnc_Resident;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
