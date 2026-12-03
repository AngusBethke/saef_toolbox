/**
	@namespace SAEF_SH
	@class Territory
	@method SAEF_SH_fnc_Territory
	@file fn_Territory.sqf
	@summary Side territory on the map from Eden region markers: SetConfig, GetConfig, Sides, MarkersNamed, MarkerArea, Start, HideSourceMarkers

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["SetConfig", ["HEX", 250, true, "DiagGrid", true, 200]] call SAEF_SH_fnc_Territory; ["Start"] spawn SAEF_SH_fnc_Territory;``` (server)
**/

/*
	fn_Territory.sqf

	Description:
		Draws which side holds which ground on every player's map, from area markers placed in Eden:
			mkr_blufor_region_<n>, mkr_greenfor_region_<n>, mkr_redfor_region_<n>	a side's territory
			mkr_ao_<n>																kept clear (the players' AO)
		Markers of one side may overlap to build an irregular shape. Ground claimed by two sides is left empty.

		Two styles:
			HEX			hexes of a fixed size wherever a whole hex fits (SAEF_SH_fnc_TerritoryHex)
			FRONTLINE	rounded outlines with diagonal fill lines, for historic missions
						(SAEF_SH_fnc_TerritoryFrontLine)

		The overlay is either worked out on the server at mission start (Start), or baked into mission.sqm
		from Eden's Tools menu (SAEF_SH_fnc_TerritoryEden), which costs nothing at mission start.

	How to Call:
		// initMissionSetup.sqf (server): [style, size, flatTop, brush, varyAlpha, hatchSpacing]
		["SetConfig", ["FRONTLINE", 250, true, "DiagGrid", true, 200]] call SAEF_SH_fnc_Territory;
		["Start"] spawn SAEF_SH_fnc_Territory;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF SH Territory";

/*
	---------------
	-- SETCONFIG --
	---------------

	Stores the territory settings on the machine that builds the overlay (server, or Eden when baking).
	Clients get what they need with the draw call.
*/
if (toUpper _type == "SETCONFIG") exitWith
{
	_params params
	[
		["_style", "HEX", [""]],		// "HEX" (modern) or "FRONTLINE" (historic)
		["_size", 250, [0]],			// hex corner radius in metres; FRONTLINE samples every fifth of this
		["_flatTop", true, [true]],		// flat hex edges at top and bottom
		["_brush", "DiagGrid", [""]],	// hex marker brush
		["_varyAlpha", true, [true]],	// alternate hex opacity so neighbouring hexes stay distinct
		["_hatchSpacing", 200, [0]]		// FRONTLINE: metres between diagonal fill lines, 0 for none
	];

	missionNamespace setVariable [
		"SAEF_SH_Territory_Config",
		[toUpper _style, _size, _flatTop, _brush, _varyAlpha, _hatchSpacing]
	];
};

/*
	---------------
	-- GETCONFIG --
	---------------

	Returns [style, size, flatTop, brush, varyAlpha, hatchSpacing].
*/
if (toUpper _type == "GETCONFIG") exitWith
{
	missionNamespace getVariable ["SAEF_SH_Territory_Config", ["HEX", 250, true, "DiagGrid", true, 200]]
};

/*
	-----------
	-- SIDES --
	-----------

	Returns [[regionPrefix, markerColour], ...]. The index is the side index used by every territory method.
*/
if (toUpper _type == "SIDES") exitWith
{
	[
		["mkr_blufor_region_", "ColorWEST"],
		["mkr_greenfor_region_", "ColorGUER"],
		["mkr_redfor_region_", "ColorEAST"]
	]
};

/*
	------------------
	-- MARKERSNAMED --
	------------------

	Returns every marker whose name starts with the prefix (case-insensitive). In Eden this reads the
	editor's markers, so baking sees the same markers as the running mission.
*/
if (toUpper _type == "MARKERSNAMED") exitWith
{
	_params params [["_prefix", "", [""]]];

	private _markers = [allMapMarkers, all3DENEntities select 5] select is3DEN;
	_markers select { ((toLower _x) find (toLower _prefix)) == 0 }
};

/*
	----------------
	-- MARKERAREA --
	----------------

	Returns the marker as an inArea area: [[x, y, 0], a, b, direction, isRectangle]. Marker commands
	don't see Eden's markers, so in Eden this reads the marker's Eden attributes instead. Every territory
	geometry method works on these areas, so baking and the running mission share one path.
*/
if (toUpper _type == "MARKERAREA") exitWith
{
	_params params [["_marker", "", [""]]];

	if (is3DEN) exitWith
	{
		((_marker get3DENAttribute "position") param [0, [0, 0, 0]]) params ["_markerX", "_markerY"];
		((_marker get3DENAttribute "size2") param [0, [0, 0]]) params ["_halfA", "_halfB"];
		// Eden reports the shape as a number (0 rectangle, 1 ellipse); accept the class name too
		private _shape = (_marker get3DENAttribute "markerType") param [0, -1];
		private _isRectangle = (_shape isEqualTo 0)
			|| { (_shape isEqualType "") && { (toUpper _shape) == "RECTANGLE" } };
		[
			[_markerX, _markerY, 0],
			abs _halfA,
			abs _halfB,
			(_marker get3DENAttribute "rotation") param [0, 0],
			_isRectangle
		]
	};

	(getMarkerPos _marker) params ["_markerX", "_markerY"];
	(getMarkerSize _marker) params ["_halfA", "_halfB"];
	[[_markerX, _markerY, 0], abs _halfA, abs _halfB, markerDir _marker, (markerShape _marker) == "RECTANGLE"]
};

/*
	-----------
	-- START --
	-----------

	Server. Works out the overlay for the configured style and sends it to every client with one JIP-keyed
	remoteExec, so players who join later get it too. Each client hides the source markers as it draws.
	Spawn it: a large historic map can take a few seconds.
*/
if (toUpper _type == "START") exitWith
{
	if (!isServer) exitWith {};

	(["GetConfig"] call SAEF_SH_fnc_Territory) params ["_style", "_size", "", "", "", "_hatchSpacing"];

	if (_style == "FRONTLINE") exitWith
	{
		(["Find", [_size / 5, _hatchSpacing]] call SAEF_SH_fnc_TerritoryFrontLine) params ["_lines", "_hatches"];
		[_scriptTag, 3, ["[START] Sending %1 front lines and %2 fill lines", count _lines, count _hatches]]
			call RS_fnc_LoggingHelper;
		["Draw", [_lines, _hatches]] remoteExec ["SAEF_SH_fnc_TerritoryFrontLine", 0, "SAEF_SH_Territory_Draw"];
	};

	private _hexes = ["Find"] call SAEF_SH_fnc_TerritoryHex;
	[_scriptTag, 3, ["[START] Sending %1 hexes", count _hexes]] call RS_fnc_LoggingHelper;
	["Draw", [_hexes, ["GetConfig"] call SAEF_SH_fnc_Territory]]
		remoteExec ["SAEF_SH_fnc_TerritoryHex", 0, "SAEF_SH_Territory_Draw"];
};

/*
	-----------------------
	-- HIDESOURCEMARKERS --
	-----------------------

	Every client with a map. Hides the region and AO markers locally, so they stay visible in Eden.
	Called by the Draw methods and by the baked logic's init.
*/
if (toUpper _type == "HIDESOURCEMARKERS") exitWith
{
	if (!hasInterface) exitWith {};

	private _prefixes = ((["Sides"] call SAEF_SH_fnc_Territory) apply { _x select 0 }) + ["mkr_ao_"];
	{
		{ _x setMarkerAlphaLocal 0 } forEach (["MarkersNamed", [_x]] call SAEF_SH_fnc_Territory);
	} forEach _prefixes;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
