/**
	@namespace SAEF_VD
	@class ViewDistance
	@method SAEF_VD_fnc_Atmosphere
	@file fn_Atmosphere.sqf
	@summary Local haze and drifting dust that hide the edge of a reduced view distance, so towns and forest
		feel hazy rather than cut off. Fog can't do this: it is set by the server for everyone. Everything here
		is local to the player's machine.

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usages ```
	How to call:
		["Update", [_intensity]] call SAEF_VD_fnc_Atmosphere;	// 0 (none) to 1 (full)
		["Clear"] call SAEF_VD_fnc_Atmosphere;
	``` @endusages
**/

/*
	fn_Atmosphere.sqf

	Description:
		Local haze and drifting dust for a reduced view distance. See the header above.

	Methods:
		Update		Sets the haze and dust to an intensity from 0 to 1 (called every frame during a blend)
		Clear		Removes the haze and dust
*/

params
[
	"_type",
	["_params", []]
];

private _scriptTag = "SAEF_VD_fnc_Atmosphere";

// Haze: a light tint and a little desaturation at full intensity, scaled down at night
private _hazeColour = [0.72, 0.70, 0.64];
private _hazeBlendMax = 0.12;
private _hazeDesaturationMax = 0.2;
private _hazePriorityStart = 1587;
private _hazePriorityAttempts = 20;

// Dust: colour, peak opacity and particles per second at full intensity
private _dustColour = [0.58, 0.55, 0.49];
private _dustAlphaMax = 0.08;
private _dustRateMax = 12;

// Changes smaller than this aren't worth re-applying
private _intensityStep = 0.02;

/*
	------------
	-- UPDATE --
	------------

	Sets the haze and dust to the given intensity, from 0 (none) to 1 (full). Creates the effects the first
	time they are needed and moves the dust to the current camera subject after respawn or remote control.
*/
if (toUpper _type == "UPDATE") exitWith
{
	_params params [["_intensity", 0, [0]]];

	if (_intensity <= 0) exitWith { ["Clear"] call SAEF_VD_fnc_Atmosphere; };

	private _subject = cameraOn;
	if (isNull _subject) then { _subject = player; };

	private _lastIntensity = missionNamespace getVariable ["SAEF_VD_AtmosphereIntensity", 0];
	private _dust = missionNamespace getVariable ["SAEF_VD_AtmosphereDust", objNull];
	private _dustSubject = missionNamespace getVariable ["SAEF_VD_AtmosphereDustSubject", objNull];

	if ((abs (_intensity - _lastIntensity) < _intensityStep) && { !isNull _dust } && { _dustSubject == _subject })
		exitWith {};

	missionNamespace setVariable ["SAEF_VD_AtmosphereIntensity", _intensity];

	// Haze
	private _haze = missionNamespace getVariable ["SAEF_VD_AtmosphereHaze", -1];
	if (_haze == -1) then
	{
		// Each priority holds one effect; try the next few if another mod has ours
		for "_priority" from _hazePriorityStart to (_hazePriorityStart + _hazePriorityAttempts - 1) do
		{
			_haze = ppEffectCreate ["ColorCorrections", _priority];
			if (_haze >= 0) then { break; };
		};

		if (_haze < 0) then
		{
			[_scriptTag, 2, ["No free post-process priority from %1, haze is off", _hazePriorityStart]]
				call RS_fnc_LoggingHelper;
		};

		// -2 marks "tried and failed", so the search isn't repeated every frame
		missionNamespace setVariable ["SAEF_VD_AtmosphereHaze", [-2, _haze] select (_haze >= 0)];
	};

	if (_haze >= 0) then
	{
		// A bright tint at night looks like glow, so the haze follows daylight
		private _hazeIntensity = _intensity * sunOrMoon;
		_haze ppEffectEnable true;
		_haze ppEffectAdjust
		[
			1, 1, 0,
			_hazeColour + [_hazeBlendMax * _hazeIntensity],
			[1, 1, 1, 1 - (_hazeDesaturationMax * _hazeIntensity)],
			[0.299, 0.587, 0.114, 0]
		];
		_haze ppEffectCommit 0;
	};

	// Dust
	if (isNull _dust || { _dustSubject != _subject }) then
	{
		deleteVehicle _dust;
		_dust = "#particlesource" createVehicleLocal (getPosATL _subject);
		missionNamespace setVariable ["SAEF_VD_AtmosphereDust", _dust];
		missionNamespace setVariable ["SAEF_VD_AtmosphereDustSubject", _subject];

		_dust setParticleRandom [2, [30, 30, 1.5], [0.4, 0.4, 0.1], 0.05, 3, [0, 0, 0, 0.02], 0, 0];
		_dust setParticleCircle [0, [0, 0, 0]];
	};

	private _dustAlpha = _dustAlphaMax * _intensity;
	_dust setParticleParams
	[
		["\A3\data_f\ParticleEffects\Universal\Universal", 16, 12, 8, 0], "", "Billboard",
		1, 6,							// timer period, lifetime
		[0, 0, 1], [0, 0, 0], 0.05,		// position (relative to the subject), velocity, rotation
		1.275, 1, 0.05,					// weight, volume (drifts, neither sinks nor rises), wind effect
		[8, 14],
		[_dustColour + [0], _dustColour + [_dustAlpha], _dustColour + [0]],
		[0.08], 0.5, 0.2, "", "",
		_subject
	];
	_dust setDropInterval (1 / ((_dustRateMax * _intensity) max 1));
};

/*
	-----------
	-- CLEAR --
	-----------

	Removes the haze and the dust.
*/
if (toUpper _type == "CLEAR") exitWith
{
	if ((missionNamespace getVariable ["SAEF_VD_AtmosphereIntensity", 0]) <= 0) exitWith {};

	private _haze = missionNamespace getVariable ["SAEF_VD_AtmosphereHaze", -1];
	if (_haze >= 0) then { _haze ppEffectEnable false; };

	deleteVehicle (missionNamespace getVariable ["SAEF_VD_AtmosphereDust", objNull]);
	missionNamespace setVariable ["SAEF_VD_AtmosphereDust", objNull];
	missionNamespace setVariable ["SAEF_VD_AtmosphereIntensity", 0];
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
