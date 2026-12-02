/**
	@namespace SAEF_RIFT
	@class Effects
	@method SAEF_RIFT_fnc_Effects
	@file fn_Effects.sqf
	@summary Rift effects: PostProcess, Snowfall, Particles, Sounds, Locator

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["PostProcess", ["INSIDE"]] spawn SAEF_RIFT_fnc_Effects;```
**/

/*
	fn_Effects.sqf

	Description:
		What the Rift looks and sounds like. Everything but the site hum runs locally on each player's machine.

	How to Call:
		["PostProcess", ["INSIDE"]] spawn SAEF_RIFT_fnc_Effects;		// local, "INSIDE" or "OUTSIDE"
		["Snowfall", [true]] call SAEF_RIFT_fnc_Effects;			// local
		["Particles", [_object]] call SAEF_RIFT_fnc_Effects;		// local
		["Sounds", [_object, _variable]] spawn SAEF_RIFT_fnc_Effects;	// server, while _variable is true
		["Locator"] call SAEF_RIFT_fnc_Effects;					// local: the "Rift Interaction" self-actions
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Effects";

/*
	-- POSTPROCESS --
	Local (spawned): the "dimension" filters on while inside, off while outside. The effect handles are created
	once and reused.
*/
if (toUpper _type == "POSTPROCESS") exitWith
{
	_params params [["_state", "OUTSIDE", [""]]];

	if (!hasInterface) exitWith {};

	private _effects =
	[
		["ColorCorrections", 1500, [0.6, 1.2, 0, [0, 0, 0, 0], [0.1, 0.1, 0.9, 0.8], [0.299, 0.587, 0.114, 0]], 1],
		["ChromAberration", 200, [0.01, 0.01, true], 5],
		["WetDistortion", 300, [1, 0.05, 0.05, 4.10, 3.70, 2.50, 1.85, 0.0054, 0.0041, 0.05, 0.0070, 0.5, 0.3, 10, 6], 5]
	];

	{
		_x params ["_name", "_priority", "_settings", "_commitTime"];

		private _variable = format ["SAEF_RIFT_PP_%1", _name];
		private _handle = missionNamespace getVariable [_variable, -1];

		// Create the handle once; a taken priority moves to the next free one (a bounded search, no busy loop)
		if (_handle < 0) then
		{
			for "_try" from 0 to 20 do
			{
				_handle = ppEffectCreate [_name, _priority + _try];
				if (_handle >= 0) exitWith {};
			};
			missionNamespace setVariable [_variable, _handle];
		};

		if (_handle >= 0) then
		{
			if (_state == "INSIDE") then
			{
				_handle ppEffectEnable true;
				_handle ppEffectAdjust _settings;
				_handle ppEffectCommit _commitTime;
			}
			else
			{
				_handle ppEffectEnable false;
			};
		}
		else
		{
			[_scriptTag, 2, ["Could not create post-process effect [%1]", _name]] call RS_fnc_LoggingHelper;
		};
	} forEach _effects;
};

/*
	-- SNOWFALL --
	Local: snow falling around the player while inside the Rift.
*/
if (toUpper _type == "SNOWFALL") exitWith
{
	_params params [["_on", true, [true]]];

	if (!hasInterface) exitWith {};

	private _source = missionNamespace getVariable ["SAEF_RIFT_Snowfall", objNull];

	if (!_on) exitWith
	{
		if (!isNull _source) then { deleteVehicle _source; };
		missionNamespace setVariable ["SAEF_RIFT_Snowfall", objNull];
	};

	if (!isNull _source) exitWith {};

	_source = "#particlesource" createVehicleLocal (getPosATL player);
	_source setParticleParams
	[
		["\A3\data_f\ParticleEffects\Universal\Universal", 16, 12, 8, 1], "", "Billboard",
		1, 7,						// timer period, lifetime
		[0, 0, 8], [0, 0, -1],		// starts above the player, falls
		0, 1.7, 1, 0,				// rotation, weight, volume, rubbing
		[0.07], [[1, 1, 1, 1]], [0],
		0.2, 1.2,					// drift
		"", "", player
	];
	_source setParticleRandom [0, [15, 15, 0], [0.5, 0.5, 0], 0, 0.02, [0, 0, 0, 0.1], 0, 0];
	_source setParticleCircle [0, [0, 0, 0]];
	_source setDropInterval 0.003;

	missionNamespace setVariable ["SAEF_RIFT_Snowfall", _source];
};

/*
	-- PARTICLES --
	Local: the shimmering refraction over a portal or effect object.
*/
if (toUpper _type == "PARTICLES") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (!hasInterface || {isNull _object} || {!isNull (_object getVariable ["SAEF_RIFT_Particles", objNull])}) exitWith {};

	private _source = "#particlesource" createVehicleLocal (getPosATL _object);
	_source setParticleParams
	[
		["\A3\data_f\ParticleEffects\Universal\Refract.p3d", 1, 0, 1, 0], "", "Billboard",
		1, 1, [0, 0, -2], [0, 0, 1],
		0, 1, 1, 0,
		[0.25, 4, 4, 0], [[1, 1, 1, 1], [1, 1, 1, 1]], [1.5, 0.5],
		0, 0, "", "", _object
	];
	_source setDropInterval 0.1;

	_object setVariable ["SAEF_RIFT_Particles", _source];
	_object addEventHandler ["Deleted", { deleteVehicle ((_this select 0) getVariable ["SAEF_RIFT_Particles", objNull]); }];
};

/*
	-- SOUNDS --
	Server (spawned): the Rift's hum at an object, heard by everyone nearby, while the variable stays true.
*/
if (toUpper _type == "SOUNDS") exitWith
{
	_params params [["_object", objNull, [objNull]], ["_variable", "SAEF_RIFT_SiteSounds", [""]]];

	while { (missionNamespace getVariable [_variable, true]) && {!isNull _object} && {!(missionNamespace getVariable ["SAEF_RIFT_Closed", false])} } do
	{
		playSound3D ["saef_rift\Sounds\emp\emp_rift.ogg", _object, false, getPosASL _object, 4, 1, 100];
		sleep 8;
	};
};

/*
	-- LOCATOR --
	Local: "Rift Interaction" self-actions: a locator that hums louder the more directly the player faces a
	rift zone, and opening a rift point (CPOINT) at a nearby interaction point object.
*/
if (toUpper _type == "LOCATOR") exitWith
{
	if (!hasInterface) exitWith {};

	private _parent = "SAEF_RIFT_Locator";
	private _action = [_parent, "Rift Interaction", "saef_radiation\Images\rad_icon.paa", {}, {true}] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions"], _action, true] call ace_interact_menu_fnc_addActionToObject;

	_action = ["SAEF_RIFT_Locator_On", "Turn On Locator", "",
		{
			player setVariable ["SAEF_RIFT_LocatorOn", true];
			[] spawn
			{
				private _zones = allMapMarkers select { "rift_zone" in (toLower _x) };
				while { (player getVariable ["SAEF_RIFT_LocatorOn", false]) && (alive player) } do
				{
					private _near = _zones select { (player distance2D (markerPos _x)) <= 500 };
					if (_near isNotEqualTo []) then
					{
						private _relDir = player getRelDir (markerPos (_near select 0));
						private _facing = [90, 45, 15] select { (_relDir <= _x) || (_relDir >= (360 - _x)) };
						{ playSound "emp_rift_soft"; } forEach _facing;
					};
					sleep 10;
				};
			};
		},
		{ !(player getVariable ["SAEF_RIFT_LocatorOn", false]) }
	] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", _parent], _action, true] call ace_interact_menu_fnc_addActionToObject;

	_action = ["SAEF_RIFT_Locator_Off", "Turn Off Locator", "",
		{ player setVariable ["SAEF_RIFT_LocatorOn", false]; },
		{ player getVariable ["SAEF_RIFT_LocatorOn", false] }
	] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", _parent], _action, true] call ace_interact_menu_fnc_addActionToObject;

	_action = ["SAEF_RIFT_CreatePoint", "Create Rift Interaction Point", "",
		{
			private _object = ["GetNearest", [player]] call SAEF_RIFT_fnc_Site;
			if (!isNull _object) then
			{
				["Create", [_object, "CPOINT"]] remoteExec ["SAEF_RIFT_fnc_Site", 2];
			};
		},
		{
			private _object = ["GetNearest", [player]] call SAEF_RIFT_fnc_Site;
			!(isNull _object) && {(_object distance player) <= 10}
		}
	] call ace_interact_menu_fnc_createAction;
	[player, 1, ["ACE_SelfActions", _parent], _action, true] call ace_interact_menu_fnc_addActionToObject;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
