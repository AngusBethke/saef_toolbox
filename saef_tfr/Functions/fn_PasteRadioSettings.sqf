/**
	@namespace zade_boc
	@class Utility
	@method zade_boc_fnc_pasteRadioSettings
	@file fn_PasteRadioSettings.sqf
	@summary Gives a unit's backpack radio its settings back after Backpack On Chest moved it from chest to back

	@param object _player The unit wearing the radio backpack
	@param array _settings The radio's settings, as TFAR_fnc_getLrSettings returned them

	@note Replaces the function of the same name in Backpack On Chest (zade_boc), which calls it
**/

/*
	fn_PasteRadioSettings.sqf

	Description:
		Backpack On Chest's own version passes [radio, id, settings] to TFAR_fnc_setLrSettings. TFAR 1.0 takes
		[[radio, id], settings].

	How to Call:
		[_player, _settings] call zade_boc_fnc_pasteRadioSettings;
*/

params ["_player", "_settings"];

if (isNil "TFAR_fnc_setLrSettings") exitWith {};

private _radio = _player call TFAR_fnc_backpackLr;	// nil when the backpack isn't a radio
if (isNil "_radio") exitWith {};

[_radio, _settings] call TFAR_fnc_setLrSettings;
