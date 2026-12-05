/**
	@namespace SAEF_VD
	@class ViewDistance
	@method SAEF_VD_fnc_Debug
	@file fn_Debug.sqf
	@summary Debug view for the adaptive view distance: draws the rays of the last sample in the world and shows
		the measured values and targets in a hint. Local to the machine that turns it on.

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usages ```
	How to call (debug console, Local Exec; Global Exec turns it on for every player):
		["SetEnabled", [true]] call SAEF_VD_fnc_Debug;
		["SetEnabled", [false]] call SAEF_VD_fnc_Debug;
	``` @endusages
**/

/*
	fn_Debug.sqf

	Description:
		Debug view for the adaptive view distance. See the header above.

	Ray colours:
		Green		Eye-level enclosure ray that reached its full range (150 m) without a hit
		Red			Eye-level enclosure ray, drawn up to what it hit
		Yellow		Overhead ray that found a roof (grey: open sky)
		Cyan		Look ray to the farthest point the player can see over open country
		Orange		Look ray along which no point beyond the base view distance can be seen

	Methods:
		SetEnabled	Turns the debug view on or off
		GetEnabled	Whether the debug view is on
		Clear		Forgets the rays and values of the last sample (called at the start of every sample)
		AddRay		Records a ray: start and end (PositionASL) and a colour name
		SetValue	Records a measured value for the hint
		Show		Shows the recorded values in a hint (called at the end of every sample)
		Draw		Draws the recorded rays (Draw3D, every frame while on)
*/

params
[
	"_type",
	["_params", []]
];

private _scriptTag = "SAEF_VD_fnc_Debug";

private _colours = createHashMapFromArray
[
	["Clear", [0.2, 1, 0.2, 1]],
	["Hit", [1, 0.2, 0.2, 1]],
	["Roof", [1, 1, 0.2, 1]],
	["Sky", [0.6, 0.6, 0.6, 1]],
	["Open", [0.2, 1, 1, 1]],
	["Blocked", [1, 0.6, 0.1, 1]]
];
// Look rays (high ground) are drawn thick so they stand out from the eye-level rays all around
private _lineWidths = createHashMapFromArray [["Open", 8], ["Blocked", 8]];
private _lineWidthDefault = 2;

/*
	-----------------
	-- SET ENABLED --
	-----------------

	Turns the debug view on or off on this machine. Rays appear from the next sample (within 2 seconds).
*/
if (toUpper _type == "SETENABLED") exitWith
{
	_params params [["_enabled", true, [true]]];

	if (!hasInterface) exitWith {};

	missionNamespace setVariable ["SAEF_VD_Debug", _enabled];
	["Clear"] call SAEF_VD_fnc_Debug;

	private _handler = missionNamespace getVariable ["SAEF_VD_DebugHandler", -1];
	if (_enabled && { _handler < 0 }) then
	{
		_handler = addMissionEventHandler ["Draw3D", { ["Draw"] call SAEF_VD_fnc_Debug; }];
		missionNamespace setVariable ["SAEF_VD_DebugHandler", _handler];
	};

	if (!_enabled && { _handler >= 0 }) then
	{
		removeMissionEventHandler ["Draw3D", _handler];
		missionNamespace setVariable ["SAEF_VD_DebugHandler", -1];
		hintSilent "";
	};

	[_scriptTag, 0, ["View distance debug %1", ["off", "on"] select _enabled]] call RS_fnc_LoggingHelper;
};

/*
	-----------------
	-- GET ENABLED --
	-----------------

	Whether the debug view is on on this machine.
*/
if (toUpper _type == "GETENABLED") exitWith
{
	missionNamespace getVariable ["SAEF_VD_Debug", false]
};

/*
	-----------
	-- CLEAR --
	-----------

	Forgets the rays and values of the last sample.
*/
if (toUpper _type == "CLEAR") exitWith
{
	missionNamespace setVariable ["SAEF_VD_DebugRays", []];
	missionNamespace setVariable ["SAEF_VD_DebugValues", createHashMap];
};

/*
	-------------
	-- ADD RAY --
	-------------

	Records a ray to draw: start and end as PositionASL, and a colour name from the list above.
*/
if (toUpper _type == "ADDRAY") exitWith
{
	_params params [["_start", [0, 0, 0], [[]], 3], ["_end", [0, 0, 0], [[]], 3], ["_colourName", "Clear", [""]]];

	(missionNamespace getVariable ["SAEF_VD_DebugRays", []]) pushBack
	[
		_start,
		_end,
		_colours getOrDefault [_colourName, [1, 1, 1, 1]],
		_lineWidths getOrDefault [_colourName, _lineWidthDefault]
	];
};

/*
	---------------
	-- SET VALUE --
	---------------

	Records a measured value to show in the hint.
*/
if (toUpper _type == "SETVALUE") exitWith
{
	_params params [["_name", "", [""]], ["_value", ""]];

	(missionNamespace getVariable ["SAEF_VD_DebugValues", createHashMap]) set [_name, _value];
};

/*
	----------
	-- SHOW --
	----------

	Shows the recorded values of the last sample in a hint, with the view distance the player has right now.
*/
if (toUpper _type == "SHOW") exitWith
{
	private _values = missionNamespace getVariable ["SAEF_VD_DebugValues", createHashMap];
	private _value = { _values getOrDefault [_this, "-"] };

	private _lines =
	[
		"<t size='1.2'>View distance debug</t>",
		format ["Height above surface: %1 m (%2)", "Height" call _value, ["on the ground", "airborne"] select (("Airborne" call _value) isEqualTo true)],
		format ["Longest clear line: %1 m of %2 m", "OpenDistance" call _value, "EnclosureRange" call _value],
		format ["Roof overhead: %1", "Sheltered" call _value],
		format ["High ground: %1 m (look rays left / ahead / right: %2)", "Overlook" call _value, "OverlookRays" call _value],
		format ["High ground check took %1 ms", "OverlookTime" call _value],
		"",
		format ["Target terrain / objects: %1 / %2 m", "TargetTerrain" call _value, "TargetObject" call _value],
		format ["Target haze and dust: %1", "TargetAtmosphere" call _value],
		format ["Now terrain / objects: %1 / %2 m", round viewDistance, round (getObjectViewDistance select 0)],
		"",
		"<t color='#33ff33'>green</t> clear  <t color='#ff3333'>red</t> hit  <t color='#ffff33'>yellow</t> roof",
		"<t color='#33ffff'>cyan</t> high ground open  <t color='#ff9919'>orange</t> blocked"
	];

	hintSilent parseText (_lines joinString "<br/>");
};

/*
	----------
	-- DRAW --
	----------

	Draw3D handler: draws the recorded rays every frame.
*/
if (toUpper _type == "DRAW") exitWith
{
	{
		_x params ["_start", "_end", "_colour", "_width"];
		drawLine3D [ASLToAGL _start, ASLToAGL _end, _colour, _width];
	} forEach (missionNamespace getVariable ["SAEF_VD_DebugRays", []]);
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
