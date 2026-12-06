/**
	@namespace SAEF_VD
	@class ViewDistance
	@method SAEF_VD_fnc_ViewDistance
	@file fn_ViewDistance.sqf
	@summary Runs the adaptive view distance. The server sets its own view distance and sends the settings to
		every client (JIP included). Each client works out a target view distance every few seconds from its
		height in the air, its sightlines on high ground and how enclosed it is in towns or forest, then
		blends towards that target frame by frame. Nothing is broadcast after start-up.

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usages ```
	How to call:
		// Server, normally from the View Distance module
		["Init", [_serverVD, _playerVD, _aircraftVD, _shadowVD, _fixedCeiling, _sightlines, _enclosure, _atmosphere]]
			call SAEF_VD_fnc_ViewDistance;

		// Client: turn the adaptive view distance off or back on (local to that client)
		["SetEnabled", [false]] call SAEF_VD_fnc_ViewDistance;
	``` @endusages
**/

/*
	fn_ViewDistance.sqf

	Description:
		Runs the adaptive view distance. See the header above for the full description.

	Methods:
		Init			Server: sets the server view distance and starts every client
		Start			Client: stores the settings and starts the sample loop
		Sample			Client: the sample loop (spawned by Start)
		GetTarget		Client: works out the [terrain, object] view distance target for this moment
		GetAirTarget	Client: the object view distance in the air, from height
		GetGroundTarget	Client: the object view distance on the ground, from enclosure and sightlines
		Blend			Client: adds the per-frame blend towards the target, if it isn't running
		BlendFrame		Client: one frame of the blend, removes itself once the target is reached
		Apply			Client: sets the view distance and atmosphere to the given values
		GetSettings		Client: the settings hashmap
		SetEnabled		Client: turns the adaptive view distance off or on
		GetEnabled		Client: whether the adaptive view distance is on
*/

params
[
	"_type",
	["_params", []]
];

private _scriptTag = "SAEF_VD_fnc_ViewDistance";

// Limits that hold in every case (aircraft, high ground, towns, overrides): object view distance stays between
// 500 and 3000 m, terrain view distance between 800 m (keeps ridgelines whole) and 5000 m
private _objectFloor = 500;
private _objectCeiling = 3000;
private _terrainFloor = 800;
private _terrainCeiling = 5000;

// Seconds between samples on the ground and in the air
private _groundInterval = 2;
private _airInterval = 0.5;

// Turning further than this (degrees) since the last sample starts a new sample early, so the high-ground
// check follows where the player is looking
private _lookResampleAngle = 25;

// Height (m) above the surface before a unit off the ground counts as airborne
private _airborneHeight = 5;

// Blend speed: share of the remaining gap closed per second, and the gap (m) at which the blend snaps and stops
private _blendRate = 1.5;
private _blendSnap = 5;

// Object view distance targets are rounded to this step (m)
private _targetStep = 50;

/*
	----------
	-- INIT --
	----------

	Server only. Sets the server's own view distance and starts the adaptive view distance on every client,
	including clients that join later.
*/
if (toUpper _type == "INIT") exitWith
{
	_params params
	[
		["_serverViewDistance", 1200, [0]],
		["_playerViewDistance", 1200, [0]],
		["_aircraftViewDistance", 5000, [0]],
		["_shadowViewDistance", 50, [0]],
		["_fixedCeiling", 150, [0]],
		["_sightlines", true, [true]],
		["_enclosure", true, [true]],
		["_atmosphere", true, [true]]
	];

	if (!isServer) exitWith
	{
		[_scriptTag, 2, "Init must run on the server, nothing is being executed"] call RS_fnc_LoggingHelper;
	};

	private _terrainOverride = missionNamespace getVariable ["SAEF_ViewDistance_TerrainDistanceOverride", -1];

	setViewDistance ([_serverViewDistance, _terrainOverride] select (_terrainOverride > 0));
	setObjectViewDistance [_serverViewDistance, _shadowViewDistance];

	private _settings =
	[
		_playerViewDistance,
		_aircraftViewDistance,
		_shadowViewDistance,
		_fixedCeiling,
		_sightlines,
		_enclosure,
		_atmosphere,
		_terrainOverride
	];

	// Target 0 includes the server, so a hosted host starts too; Start exits on machines without a player
	["Start", _settings] remoteExecCall ["SAEF_VD_fnc_ViewDistance", 0, "SAEF_VD_Start"];

	[_scriptTag, 0, ["Server view distance [%1], client settings %2", _serverViewDistance, _settings]]
		call RS_fnc_LoggingHelper;
};

/*
	-----------
	-- START --
	-----------

	Client only. Stores the settings and starts the sample loop. Running it again (a second module, or a
	mission changing the settings) only replaces the settings.
*/
if (toUpper _type == "START") exitWith
{
	_params params
	[
		["_playerViewDistance", 1200, [0]],
		["_aircraftViewDistance", 5000, [0]],
		["_shadowViewDistance", 50, [0]],
		["_fixedCeiling", 150, [0]],
		["_sightlines", true, [true]],
		["_enclosure", true, [true]],
		["_atmosphere", true, [true]],
		["_terrainOverride", -1, [0]]
	];

	if (!hasInterface) exitWith {};

	private _settings = createHashMapFromArray
	[
		["BaseObject", (_playerViewDistance max _objectFloor) min _objectCeiling],
		["BaseTerrain", (_playerViewDistance max _terrainFloor) min _terrainCeiling],
		// How far the player can see at most (aircraft at the ceiling, high ground); terrain follows it, objects stop
		// at their ceiling
		["MaxSight", ((_aircraftViewDistance max _playerViewDistance) max _objectFloor) min _terrainCeiling],
		["ObjectFloor", _objectFloor],
		["Shadow", _shadowViewDistance],
		["FixedCeiling", _fixedCeiling max 1],
		["Sightlines", _sightlines],
		["Enclosure", _enclosure],
		["Atmosphere", _atmosphere],
		["TerrainOverride", _terrainOverride]
	];

	missionNamespace setVariable ["SAEF_VD_Settings", _settings];

	if (missionNamespace getVariable ["SAEF_VD_Running", false]) exitWith
	{
		[_scriptTag, 0, ["Settings updated: %1", _settings]] call RS_fnc_LoggingHelper;
	};

	missionNamespace setVariable ["SAEF_VD_Running", true];

	// The engine still has the player's own video setting; the first target replaces it at once, not by a blend
	missionNamespace setVariable ["SAEF_VD_SnapNext", true];
	["Sample"] spawn SAEF_VD_fnc_ViewDistance;

	[_scriptTag, 0, ["Started with settings: %1", _settings]] call RS_fnc_LoggingHelper;
};

/*
	------------
	-- SAMPLE --
	------------

	Client only, must be spawned. Works out a new target every few seconds (faster in the air) and starts the
	blend when the target moves. Reads cameraOn on every pass, so respawn, UAVs and remote control just work.
*/
if (toUpper _type == "SAMPLE") exitWith
{
	waitUntil { sleep 1; !isNull player };

	while { missionNamespace getVariable ["SAEF_VD_Running", false] } do
	{
		private _airborne = false;

		if (["GetEnabled"] call SAEF_VD_fnc_ViewDistance) then
		{
			// A script error in GetTarget returns nothing: keep the ground interval so the loop can't spin
			private _result = ["GetTarget"] call SAEF_VD_fnc_ViewDistance;
			if (isNil "_result") then { _result = []; };
			_result params [["_target", [], [[]]], ["_isAirborne", false, [false]]];
			_airborne = _isAirborne;

			if ((_target isNotEqualTo []) && { _target isNotEqualTo (missionNamespace getVariable ["SAEF_VD_Target", []]) }) then
			{
				missionNamespace setVariable ["SAEF_VD_Target", _target];
				["Blend"] call SAEF_VD_fnc_ViewDistance;
			};
		};

		// Wait for the next sample, checking every air interval whether the player has turned far enough
		private _sampleBearing = ["GetLookBearing"] call SAEF_VD_fnc_Sightline;
		private _nextSampleAt = diag_tickTime + ([_groundInterval, _airInterval] select _airborne);
		waitUntil
		{
			sleep _airInterval;
			private _turn = abs (((["GetLookBearing"] call SAEF_VD_fnc_Sightline) - _sampleBearing + 540) mod 360 - 180);
			(diag_tickTime >= _nextSampleAt) || { _turn > _lookResampleAngle }
		};
	};
};

/*
	----------------
	-- GET TARGET --
	----------------

	Client only. Returns [[_terrainViewDistance, _objectViewDistance, _atmosphereIntensity], _isAirborne] for
	the camera subject: the object target comes from GetAirTarget or GetGroundTarget, the terrain target and
	atmosphere follow from it.
*/
if (toUpper _type == "GETTARGET") exitWith
{
	private _settings = ["GetSettings"] call SAEF_VD_fnc_ViewDistance;
	private _baseObject = _settings get "BaseObject";
	private _objectFloorValue = _settings get "ObjectFloor";

	private _subject = cameraOn;
	if (isNull _subject) then { _subject = player; };

	private _height = ["GetHeightAboveSurface", [_subject]] call SAEF_VD_fnc_Sightline;
	private _isAirborne = (_height > _airborneHeight)
		&& { (_subject isKindOf "Air") || { !(isTouchingGround (vehicle _subject)) } };

	private _debug = ["GetEnabled"] call SAEF_VD_fnc_Debug;
	if (_debug) then
	{
		["Clear"] call SAEF_VD_fnc_Debug;
		["SetValue", ["Height", round _height]] call SAEF_VD_fnc_Debug;
		["SetValue", ["Airborne", _isAirborne]] call SAEF_VD_fnc_Debug;
	};

	private _objectTarget = 0;
	private _sheltered = false;
	if (_isAirborne) then
	{
		_objectTarget = ["GetAirTarget", [_settings, _height]] call SAEF_VD_fnc_ViewDistance;
	}
	else
	{
		(["GetGroundTarget", [_settings, _subject]] call SAEF_VD_fnc_ViewDistance)
			params ["_groundTarget", "_isSheltered"];
		_objectTarget = _groundTarget;
		_sheltered = _isSheltered;
	};

	// Whole steps, so walking along a street doesn't start a new blend every sample
	_objectTarget = (round (_objectTarget / _targetStep)) * _targetStep;

	// Read on every sample, so a mission can change it mid-game (publicVariable it to reach every client)
	private _terrainOverride = missionNamespace getVariable
		["SAEF_ViewDistance_TerrainDistanceOverride", _settings get "TerrainOverride"];
	private _terrainTarget = _objectTarget max (_settings get "BaseTerrain");
	if (_objectTarget < _baseObject) then
	{
		// Below the base the terrain only drops to its floor, so hills keep their shape
		_terrainTarget = _objectTarget max _terrainFloor;
	};
	if (_terrainOverride > 0) then { _terrainTarget = _terrainOverride; };

	// The fixed limits apply in every case, the override included
	_objectTarget = (_objectTarget max _objectFloor) min _objectCeiling;
	_terrainTarget = (_terrainTarget max _terrainFloor) min _terrainCeiling;

	private _atmosphereIntensity = 0;
	if ((_settings get "Atmosphere") && { !_sheltered } && { _baseObject > _objectFloorValue }) then
	{
		_atmosphereIntensity = (((_baseObject - _objectTarget) / (_baseObject - _objectFloorValue)) max 0) min 1;
	};

	if (_debug) then
	{
		["SetValue", ["TargetTerrain", round _terrainTarget]] call SAEF_VD_fnc_Debug;
		["SetValue", ["TargetObject", _objectTarget]] call SAEF_VD_fnc_Debug;
		["SetValue", ["TargetAtmosphere", (round (_atmosphereIntensity * 100)) / 100]] call SAEF_VD_fnc_Debug;
		["Show"] call SAEF_VD_fnc_Debug;
	};

	[[_terrainTarget, _objectTarget, _atmosphereIntensity], _isAirborne]
};

/*
	--------------------
	-- GET AIR TARGET --
	--------------------

	Client only. Returns the object view distance for a subject in the air: from the base at the surface to
	the maximum at the fixed ceiling.
*/
if (toUpper _type == "GETAIRTARGET") exitWith
{
	_params params [["_settings", createHashMap, [createHashMap]], ["_height", 0, [0]]];

	private _baseObject = _settings get "BaseObject";
	private _heightFactor = (_height / (_settings get "FixedCeiling")) min 1;

	_baseObject + (((_settings get "MaxSight") - _baseObject) * _heightFactor)
};

/*
	-----------------------
	-- GET GROUND TARGET --
	-----------------------

	Client only. Returns [_objectViewDistance, _isSheltered] for a subject on the ground: lower when buildings
	or trees close it in, higher when it overlooks open country, otherwise the base.
*/
if (toUpper _type == "GETGROUNDTARGET") exitWith
{
	_params params [["_settings", createHashMap, [createHashMap]], ["_subject", objNull, [objNull]]];

	private _baseObject = _settings get "BaseObject";
	private _eye = eyePos _subject;

	private _enclosureRange = ["GetEnclosureRange"] call SAEF_VD_fnc_Sightline;
	private _openDistance = _enclosureRange;
	if (_settings get "Enclosure") then
	{
		_openDistance = ["GetOpenDistance", [_subject, _eye]] call SAEF_VD_fnc_Sightline;
	};

	if (_openDistance < _enclosureRange) exitWith
	{
		private _objectFloorValue = _settings get "ObjectFloor";
		private _openFactor = _openDistance / _enclosureRange;
		private _sheltered = ["IsSheltered", [_subject, _eye]] call SAEF_VD_fnc_Sightline;

		[_objectFloorValue + ((_baseObject - _objectFloorValue) * _openFactor), _sheltered]
	};

	private _objectTarget = _baseObject;
	if (_settings get "Sightlines") then
	{
		private _startedAt = diag_tickTime;
		private _lookBearing = ["GetLookBearing"] call SAEF_VD_fnc_Sightline;
		private _overlook = ["GetOverlookDistance", [_eye, _baseObject, _settings get "MaxSight", _lookBearing]]
			call SAEF_VD_fnc_Sightline;
		_objectTarget = _objectTarget max _overlook;

		if (["GetEnabled"] call SAEF_VD_fnc_Debug) then
		{
			["SetValue", ["OverlookTime", (round ((diag_tickTime - _startedAt) * 10000)) / 10]] call SAEF_VD_fnc_Debug;
		};
	};

	[_objectTarget, false]
};

/*
	-----------
	-- BLEND --
	-----------

	Client only. Adds the per-frame blend towards SAEF_VD_Target if it isn't already running. The first target
	after start-up is applied at once instead.
*/
if (toUpper _type == "BLEND") exitWith
{
	if (missionNamespace getVariable ["SAEF_VD_SnapNext", false]) exitWith
	{
		missionNamespace setVariable ["SAEF_VD_SnapNext", false];

		private _target = missionNamespace getVariable ["SAEF_VD_Target", []];
		missionNamespace setVariable ["SAEF_VD_Current", _target];
		["Apply", _target] call SAEF_VD_fnc_ViewDistance;
	};

	if ((missionNamespace getVariable ["SAEF_VD_BlendHandler", -1]) >= 0) exitWith {};

	if ((missionNamespace getVariable ["SAEF_VD_Current", []]) isEqualTo []) then
	{
		missionNamespace setVariable ["SAEF_VD_Current", [viewDistance, getObjectViewDistance select 0, 0]];
	};

	private _handler = addMissionEventHandler ["EachFrame", { ["BlendFrame"] call SAEF_VD_fnc_ViewDistance; }];
	missionNamespace setVariable ["SAEF_VD_BlendHandler", _handler];
};

/*
	-----------------
	-- BLEND FRAME --
	-----------------

	Client only, runs every frame while a blend is under way. Closes a share of the gap to the target each
	frame (an ease-out, so changes never jump) and removes its handler once the target is reached.
*/
if (toUpper _type == "BLENDFRAME") exitWith
{
	private _target = missionNamespace getVariable ["SAEF_VD_Target", []];

	// Turned off mid-blend: stop where we are
	if (_target isEqualTo []) exitWith
	{
		removeMissionEventHandler ["EachFrame", missionNamespace getVariable ["SAEF_VD_BlendHandler", -1]];
		missionNamespace setVariable ["SAEF_VD_BlendHandler", -1];
	};

	private _current = missionNamespace getVariable ["SAEF_VD_Current", _target];
	private _step = (diag_deltaTime * _blendRate) min 1;

	private _next = [];
	private _arrived = true;
	{
		private _goal = _target select _forEachIndex;
		private _value = _x + ((_goal - _x) * _step);
		private _snap = [_blendSnap, 0.01] select (_forEachIndex == 2);

		if (abs (_goal - _value) <= _snap) then
		{
			_value = _goal;
		}
		else
		{
			_arrived = false;
		};

		_next pushBack _value;
	} forEach _current;

	missionNamespace setVariable ["SAEF_VD_Current", _next];
	["Apply", _next] call SAEF_VD_fnc_ViewDistance;

	if (_arrived) then
	{
		removeMissionEventHandler ["EachFrame", missionNamespace getVariable ["SAEF_VD_BlendHandler", -1]];
		missionNamespace setVariable ["SAEF_VD_BlendHandler", -1];
	};
};

/*
	-----------
	-- APPLY --
	-----------

	Client only. Sets the terrain and object view distance and the atmosphere intensity.
*/
if (toUpper _type == "APPLY") exitWith
{
	_params params ["_terrainViewDistance", "_objectViewDistance", "_atmosphereIntensity"];

	private _settings = ["GetSettings"] call SAEF_VD_fnc_ViewDistance;
	setViewDistance _terrainViewDistance;
	setObjectViewDistance [_objectViewDistance, _settings get "Shadow"];
	["Update", [_atmosphereIntensity]] call SAEF_VD_fnc_Atmosphere;
};

/*
	------------------
	-- GET SETTINGS --
	------------------

	Client only. Returns the settings hashmap that Start stored.
*/
if (toUpper _type == "GETSETTINGS") exitWith
{
	missionNamespace getVariable ["SAEF_VD_Settings", createHashMap]
};

/*
	-----------------
	-- SET ENABLED --
	-----------------

	Client only. Turns the adaptive view distance off (it stops changing the view distance and clears the
	atmosphere) or back on. Local to this client.
*/
if (toUpper _type == "SETENABLED") exitWith
{
	_params params [["_enabled", true, [true]]];

	missionNamespace setVariable ["SAEF_VD_Enabled", _enabled];

	if (!_enabled) then
	{
		["Clear"] call SAEF_VD_fnc_Atmosphere;
		missionNamespace setVariable ["SAEF_VD_Target", []];

		// The mission may change the view distance while this is off: blend from the real values when it's back
		missionNamespace setVariable ["SAEF_VD_Current", []];
	};
};

/*
	-----------------
	-- GET ENABLED --
	-----------------

	Client only. Whether the adaptive view distance is on.
*/
if (toUpper _type == "GETENABLED") exitWith
{
	missionNamespace getVariable ["SAEF_VD_Enabled", true]
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
