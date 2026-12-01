/**
	@namespace RS_Radiation
	@class GasMask
	@method RS_Radiation_fnc_GasMask
	@file fn_GasMask.sqf
	@summary GasMask methods: Handler, Sound

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Handler", [...]] call RS_Radiation_fnc_GasMask;```
**/

/*
	fn_GasMask.sqf

	Description:
		GasMask methods. Each method keeps the code of the function it replaces; those functions
		(RS_Radiation_fnc_GasMaskHandler, RS_Radiation_fnc_GasMaskSound) still exist as deprecated aliases.

	How to Call:
		[
			_type,		// The method: Handler, Sound
			_params		// (Optional) The method's parameters
		] call RS_Radiation_fnc_GasMask;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_Radiation GasMask";

/*
	-- HANDLER --
	Handles hiding and showing of the gasmask
	Was RS_Radiation_fnc_GasMaskHandler.
*/
if (toUpper _type == "HANDLER") exitWith
{
	_params call
	{
		params
		[
			"_unit"
		];

		private
		[
			 "_maskBase"
			,"_maskLayer"
			,"_maskFound"
		];

		_maskBase = missionNamespace getVariable ["RS_Radiation_CompatibleGasMasks", []];
		_maskLayer = "";
		_maskFound = false;

		{
			if ((goggles player) == (_x select 0)) then
			{
				_maskLayer = (_x select 1);
				_maskFound = true
			};
		} forEach _maskBase;

		// If the player is dead then we need to force end the mask
		if (!alive _unit) then
		{
			_maskFound = false;
		};

		if (_maskFound && !(_unit getVariable ["RS_Radiation_Wearing_Gasmask", false])) then
		{
			_unit setVariable ["RS_Radiation_Wearing_Gasmask", true, true];
			_unit setVariable ["RS_Radiation_Current_Gasmask", _maskLayer, true];

			// Play Sound
			playsound "gm_alter_1";
			sleep 0.7;

			// Display screen overlay
			("RS_Radiation_Gasmask" call BIS_fnc_rscLayer) cutRsc [_maskLayer, "PLAIN", -1, false];

			// Play the Gasmask Sound
			[_unit] spawn RS_Radiation_fnc_GasMaskSound;
		}
		else
		{
			if (!(_maskFound) || (_maskLayer != _unit getVariable ["RS_Radiation_Current_Gasmask", ""])) then
			{
				_runCheckAgain = false;
				if (_maskLayer != _unit getVariable ["RS_Radiation_Current_Gasmask", ""]) then
				{
					_runCheckAgain = true;
				};

				_hadGasMask = _unit getVariable ["RS_Radiation_Wearing_Gasmask", false];
				_unit setVariable ["RS_Radiation_Wearing_Gasmask", false, true];
				_unit setVariable ["RS_Radiation_Current_Gasmask", "", true];

				// Raise Volume
				if (_hadGasMask) then
				{
					playsound "gm_alter_1";
					sleep 0.7;
				};

				// Remove screen overlay
				("RS_Radiation_Gasmask" call BIS_fnc_rscLayer) cutText ["", "PLAIN"];

				// Recursive call to switch to different gasmask if changed
				if (_runCheckAgain) then
				{
					sleep 4;
					[_unit] spawn RS_Radiation_fnc_GasMaskHandler;
				};
			};
		};
	};
};

/*
	-- SOUND --
	Handles gasmask sounds
	Was RS_Radiation_fnc_GasMaskSound.
*/
if (toUpper _type == "SOUND") exitWith
{
	_params call
	{
		params
		[
			"_unit"
		];

		private
		[
			 "_sounds"
			,"_multiplier"
		];

		/* 
			Ace script component was required for the macro, but as it turns out the macro simply creates a fully qualified name,
			so what I have done now is remove the macro reference and simply reference the fully qualified name: 
				ace_advanced_fatigue_anFatigue
		*/

		_sounds = 
		[
			"gm_breath_1"
			,"gm_breath_2"
			,"gm_breath_3"
			,"gm_breath_4"
			,"gm_breath_5"
		];
		_multiplier = 5;

		if ((isNil "ace_advanced_fatigue_anFatigue")) then
		{
			["RS_Radiation_fnc_GasMaskSound", 2, (format ["Variable 'ace_advanced_fatigue_anFatigue' not found, breathing will be regulated at %1 second intervals", _multiplier])] call RS_fnc_LoggingHelper;
		};

		while {_unit getVariable ["RS_Radiation_Wearing_Gasmask", false]} do 
		{
			_time = _multiplier;

			if (!(isNil "ace_advanced_fatigue_anFatigue")) then
			{
				if (ace_advanced_fatigue_anFatigue != 0) then
				{
					_var = ((log (ace_advanced_fatigue_anFatigue) * -1) / 2) + 0.25;

					if (_var < 0.35) then
					{
						_var = 0.35;
					};

					if (_var > 1) then
					{
						_var = 1;
					};

					_time = _multiplier * _var;

				};
			};

			playsound (selectRandom _sounds);
			sleep _time;
		};
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
