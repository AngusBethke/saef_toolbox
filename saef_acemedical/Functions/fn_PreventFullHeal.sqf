/**
	@namespace RS
	@class PreventFullHeal
	@method RS_fnc_PreventFullHeal
	@file fn_PreventFullHeal.sqf
	@summary PreventFullHeal methods: ApplyDamage, Init, Prevent, ServerDamageDistribution, ServerInit

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["ApplyDamage", [...]] call RS_fnc_PreventFullHeal;```
**/

/*
	fn_PreventFullHeal.sqf

	Description:
		PreventFullHeal methods. Each method keeps the code of the function it replaced (RS_fnc_PFH_ApplyDamage, RS_fnc_PFH_Init, RS_fnc_PFH_Prevent, RS_fnc_PFH_ServerDamageDistribution, RS_fnc_PFH_ServerInit); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: ApplyDamage, Init, Prevent, ServerDamageDistribution, ServerInit
			_params		// (Optional) The method's parameters
		] call RS_fnc_PreventFullHeal;
*/

#include "\z\ace\addons\medical\script_component.hpp"

params ["_type", ["_params", []]];

private _scriptTag = "RS PreventFullHeal";

/*
	-- APPLYDAMAGE --
	Re-applies damage... Barring some things: we stop bleeding if necessary and we don't re-apply pain
	Was RS_fnc_PFH_ApplyDamage.
*/
if (toUpper _type == "APPLYDAMAGE") exitWith
{
	_params call
	{
		// Gain access to variables

		/*
			fn_PFH_ApplyDamage.sqf
			Description: Re-applies damage... Barring some things: we stop bleeding if necessary and we don't re-apply pain
			Author: Angus Bethke (a.k.a. Rabid Squirrel)
		*/

		private
		[
			"_debug",
			"_target",
			"_selectionName",
			"_hasPain",
			"_isBleeding",
			"_openWounds",
			"_bandagedWounds",
			"_internalWounds"
		];

		// Set Variables
		_debug = (missionNamespace getVariable "PFH_Debug");
		_target = _this select 0;
		_selectionName = _this select 1;

		// Check if the target is in pain and bleeding (this is so that we don't accidentally fix stuff that's still broken)
		_hasPain = _target getVariable QGVAR(hasPain);
		_isBleeding = _target getVariable QGVAR(isBleeding);

		// Pain
		_pain = _target getVariable QGVAR(pain);

		// Wounds and Injuries
		_openWounds = _target getVariable QGVAR(openWounds);

		if (_debug) then
		{
			private
			[
				"_debugText"
			];

			_debugText = format [("Re-apply damage for %1" 
								+ " | Is the target in pain? %2" 
								+ " | Is the target bleeding? %3"
								+ " | What is the Pain Level? %4"
								+ " | Are there open wounds? %5"), 
								_target, _hasPain, _isBleeding, _pain, _openWounds];

			["Prevent Full Heal", 3, _debugText] call RS_fnc_LoggingHelper;
		};

		// Re-apply the Damage
		[_target, 1, _selectionName, "bullet"] call ace_medical_fnc_addDamageToUnit;

		// Apply status effects for basic medical status
		_target setVariable [QGVAR(isBleeding), _isBleeding, true];
		_target setVariable [QGVAR(hasPain), _hasPain, true];

		// Pain
		_target setVariable [QGVAR(pain), _pain, true];

		// Wounds and Injuries
		if !(_isBleeding) then
		{
			_target setVariable [QGVAR(openWounds), [], true];
		};

		/*
		_bandagedWounds = _target setVariable [QGVAR(bandagedWounds), [], true];
		_internalWounds = _target setVariable [QGVAR(internalWounds), [], true];
		*/

		/*
			END
		*/
	};
};

/*
	-- INIT --
	Adds event handlers to players for Full Heal Prevention
	Was RS_fnc_PFH_Init.
*/
if (toUpper _type == "INIT") exitWith
{
	_params call
	{
		if !(hasInterface) exitWith {};

		["Prevent Full Heal", 0, "Attaching Event Handler to Player ..."] call RS_fnc_LoggingHelper;

		["ace_treatmentSucceded", { ["Prevent", _this] call RS_fnc_PreventFullHeal; }] call CBA_fnc_addEventHandler;
	};
};

/*
	-- PREVENT --
	Prevents non-Medic players from fully healing themselves
	Was RS_fnc_PFH_Prevent.
*/
if (toUpper _type == "PREVENT") exitWith
{
	_params call
	{
		private
		[
			"_debug",
			"_caller",
			"_target",
			"_selectionName",
			"_className",
			"_isMedic"
		];

		_debug = (missionNamespace getVariable "PFH_Debug");

		// Control Variable in case we want to turn this off
		if (missionNamespace getVariable "PFH_RunFullHealPrevention") then
		{
			// Parameters
			_caller = _this select 0;
			_target = _this select 1;
			_selectionName = _this select 2;
			_className = _this select 3;

			// Figure out if you're a medic or not
			_isMedic = [_caller] call ace_medical_fnc_isMedic;

			// If you're not a medic, we want to inflict the damage again
			if (!_isMedic) then
			{
				// Get the current hitpoint damage
				_damageVar = _target getvariable ["ace_medical_bodyPartStatus", [0,0,0,0,0,0]]; 
				_damageVal = _damageVar select ([_selectionName] call ace_medical_fnc_selectionNameToNumber);

				// If the current damage is 0 and we've bandaged then re-apply damage to the hitpoint
				if ((_damageVal == 0) && (_className == "Bandage")) then
				{
					["ServerDamageDistribution", [_target, _selectionName]] remoteExecCall ["RS_fnc_PreventFullHeal", 2, false];
			
					if (_debug) then
					{
						["Prevent Full Heal", 3, (format ["Preventing full heal for %1", _target])] call RS_fnc_LoggingHelper;
					};
				};
			};
		};
	};
};

/*
	-- SERVERDAMAGEDISTRIBUTION --
	Tells the server to call a client and prevent healing from occuring. The reason I am doing this is because client to client communication appears to be unreliable.
	Was RS_fnc_PFH_ServerDamageDistribution.
*/
if (toUpper _type == "SERVERDAMAGEDISTRIBUTION") exitWith
{
	_params call
	{
		private
		[
			"_debug",
			"_target",
			"_selectionName"
		];

		_debug = (missionNamespace getVariable "PFH_Debug");
		_target = _this select 0;
		_selectionName = _this select 1;

		["ApplyDamage", [_target, _selectionName]] remoteExecCall ["RS_fnc_PreventFullHeal", _target, false];

		if (_debug) then
		{
			["Prevent Full Heal", 3, (format ["Preventing full heal for %1", _target])] call RS_fnc_LoggingHelper;
		};
	};
};

/*
	-- SERVERINIT --
	Declares global handler variables
	Was RS_fnc_PFH_ServerInit.
*/
if (toUpper _type == "SERVERINIT") exitWith
{
	_params call
	{
		missionNamespace setVariable ["PFH_RunFullHealPrevention", true, true];
		missionNamespace setVariable ["PFH_Debug", true, true];
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
