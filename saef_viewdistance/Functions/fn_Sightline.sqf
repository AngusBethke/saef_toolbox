/**
	@namespace SAEF_VD
	@class ViewDistance
	@method SAEF_VD_fnc_Sightline
	@file fn_Sightline.sqf
	@summary Measures what a unit can see around it, for the adaptive view distance: height above the ground or
		sea, how far it can see along the ground before buildings or trees close it in, and how far it can see
		over open country from high ground. Local, read-only checks; nothing is broadcast.

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usages ```
	How to call:
		["GetHeightAboveSurface", [_unit]] call SAEF_VD_fnc_Sightline;
		["GetOpenDistance", [_unit, eyePos _unit]] call SAEF_VD_fnc_Sightline;
		["GetLookBearing"] call SAEF_VD_fnc_Sightline;
		["GetOverlookDistance", [eyePos _unit, _baseViewDistance, _maxViewDistance, _lookBearing]]
			call SAEF_VD_fnc_Sightline;
	``` @endusages
**/

/*
	fn_Sightline.sqf

	Description:
		Measures what a unit can see around it. See the header above for the full description.

	Methods:
		GetHeightAboveSurface	Height above the terrain, or above the sea surface over water
		GetEnclosureRange		The distance GetOpenDistance looks out to
		GetOpenDistance			Longest clear line at eye level, out to the enclosure range
		IsSheltered				Whether there is a roof or cover directly overhead
		GetLookBearing			Compass bearing the camera is looking along
		GetOverlookDistance		How far the unit overlooks open country ahead, from high ground
*/

params
[
	"_type",
	["_params", []]
];

private _scriptTag = "SAEF_VD_fnc_Sightline";

// Number of compass directions the eye-level probe checks
private _directionCount = 8;

// Eye-level probe: how far out (m) a place counts as enclosed
private _enclosureRange = 150;

// Overhead probe: how high (m) cover above the eye counts as shelter
private _shelterHeight = 15;

// High-ground probe: distances (m) tried, furthest first
private _overlookDistances = [4000, 2000, 1000];

// High-ground probe: three rays where the player is looking (straight ahead and this many degrees either side),
// and how many of them must be open at a distance
private _overlookSpread = 30;
private _overlookDirectionsNeeded = 2;

// High-ground probe: the eye must be at least this many metres above the far ground per metre of distance
// (1 m per 100 m), so flat plains and forest floors don't count as wide sightlines
private _overlookGradient = 0.01;

// High-ground probe: the point looked at sits this far (m) above the far ground
private _overlookTargetHeight = 2;

/*
	------------------------------
	-- GET HEIGHT ABOVE SURFACE --
	------------------------------

	Returns the height (m) of the object above the terrain, or above the sea surface when over water
	(getPosATL measures to the sea bed there).
*/
if (toUpper _type == "GETHEIGHTABOVESURFACE") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	private _position = getPosASL _object;
	(_position select 2) - ((getTerrainHeightASL _position) max 0)
};

/*
	-------------------------
	-- GET ENCLOSURE RANGE --
	-------------------------

	Returns the distance (m) that GetOpenDistance looks out to. A result below this means the unit is enclosed.
*/
if (toUpper _type == "GETENCLOSURERANGE") exitWith
{
	_enclosureRange
};

/*
	-----------------------
	-- GET OPEN DISTANCE --
	-----------------------

	Returns the longest clear line (m) at eye level in any compass direction, up to the enclosure range.
	The longest line is used, not the average, so a long street or a gap towards open ground keeps the view
	distance up: anything the player could see through that gap still renders.
*/
if (toUpper _type == "GETOPENDISTANCE") exitWith
{
	_params params [["_unit", objNull, [objNull]], ["_eye", [0, 0, 0], [[]], 3]];

	private _ignore = vehicle _unit;
	private _rays = [];
	for "_i" from 0 to (_directionCount - 1) do
	{
		private _bearing = _i * (360 / _directionCount);
		private _end = _eye vectorAdd [_enclosureRange * (sin _bearing), _enclosureRange * (cos _bearing), 0];
		_rays pushBack [_eye, _end, _unit, _ignore, true, 1, "VIEW", "GEOM"];
	};

	private _debug = ["GetEnabled"] call SAEF_VD_fnc_Debug;
	private _longest = 0;
	{
		private _distance = _enclosureRange;
		private _rayEnd = (_rays select _forEachIndex) select 1;
		if (_x isNotEqualTo []) then
		{
			(_x select 0) params ["_hitPosition"];
			_distance = _eye vectorDistance _hitPosition;
			_rayEnd = _hitPosition;
		};
		_longest = _longest max _distance;

		if (_debug) then
		{
			["AddRay", [_eye, _rayEnd, ["Hit", "Clear"] select (_x isEqualTo [])]] call SAEF_VD_fnc_Debug;
		};
	} forEach (lineIntersectsSurfaces [_rays]);

	if (_debug) then
	{
		["SetValue", ["OpenDistance", round _longest]] call SAEF_VD_fnc_Debug;
		["SetValue", ["EnclosureRange", _enclosureRange]] call SAEF_VD_fnc_Debug;
	};

	_longest
};

/*
	------------------
	-- IS SHELTERED --
	------------------

	Returns true when there is a roof or other cover directly above the eye: indoors, under a bridge.
*/
if (toUpper _type == "ISSHELTERED") exitWith
{
	_params params [["_unit", objNull, [objNull]], ["_eye", [0, 0, 0], [[]], 3]];

	private _top = _eye vectorAdd [0, 0, _shelterHeight];
	private _sheltered = (lineIntersectsSurfaces [_eye, _top, _unit, vehicle _unit, true, 1, "VIEW", "GEOM"])
		isNotEqualTo [];

	if (["GetEnabled"] call SAEF_VD_fnc_Debug) then
	{
		["AddRay", [_eye, _top, ["Sky", "Roof"] select _sheltered]] call SAEF_VD_fnc_Debug;
		["SetValue", ["Sheltered", _sheltered]] call SAEF_VD_fnc_Debug;
	};

	_sheltered
};

/*
	----------------------
	-- GET LOOK BEARING --
	----------------------

	Returns the compass bearing (degrees) the camera looks along: where the player is actually looking, with
	free look, third person and turrets included.
*/
if (toUpper _type == "GETLOOKBEARING") exitWith
{
	((positionCameraToWorld [0, 0, 1]) vectorDiff (positionCameraToWorld [0, 0, 0])) params ["_dx", "_dy"];

	((_dx atan2 _dy) + 360) mod 360
};

/*
	---------------------------
	-- GET OVERLOOK DISTANCE --
	---------------------------

	Returns how far (m) the eye overlooks open country where the player is looking: the furthest probe
	distance at which enough of the three look rays (ahead and either side) reach ground that is below the eye
	(by the overlook gradient) and not hidden by terrain. Only the view ahead counts, so running down a hill
	keeps the distance up even though the slope behind blocks the view. Returns the base view distance when
	none qualify. Never returns more than the maximum.
*/
if (toUpper _type == "GETOVERLOOKDISTANCE") exitWith
{
	_params params
	[
		["_eye", [0, 0, 0], [[]], 3],
		["_baseViewDistance", 1200, [0]],
		["_maxViewDistance", 5000, [0]],
		["_lookBearing", 0, [0]]
	];

	private _bearings = [_lookBearing - _overlookSpread, _lookBearing, _lookBearing + _overlookSpread];

	// terrainIntersectASL always reports a hit when either end is below sea level
	if ((_eye select 2) <= 0) exitWith { _baseViewDistance };

	private _debug = ["GetEnabled"] call SAEF_VD_fnc_Debug;
	private _result = _baseViewDistance;
	private _resultOpen = 0;
	private _resultRays = [];
	{
		private _distance = _x min _maxViewDistance;
		if (_distance <= _baseViewDistance) then { continue; };

		private _openDirections = 0;
		private _distanceRays = [];
		{
			private _end = _eye vectorAdd [_distance * (sin _x), _distance * (cos _x), 0];
			_end set [2, ((getTerrainHeightASL _end) max 0) + _overlookTargetHeight];

			// Cheap height check first; the terrain line check is the expensive one
			private _isBelowEye = ((_eye select 2) - (_end select 2)) >= (_distance * _overlookGradient);
			private _isOpen = _isBelowEye && { !(terrainIntersectASL [_eye, _end]) };
			if (_isOpen) then
			{
				_openDirections = _openDirections + 1;
			};

			_distanceRays pushBack [_eye, _end, ["Blocked", "Open"] select _isOpen];
		} forEach _bearings;

		// Debug shows the rays of the distance that decided, or of the shortest one tried when none did
		_resultRays = _distanceRays;
		_resultOpen = _openDirections;
		if (_openDirections >= _overlookDirectionsNeeded) exitWith { _result = _distance; };
	} forEach _overlookDistances;

	if (_debug) then
	{
		{ ["AddRay", _x] call SAEF_VD_fnc_Debug; } forEach _resultRays;
		["SetValue", ["Overlook", _result]] call SAEF_VD_fnc_Debug;
		["SetValue", ["OverlookOpen", _resultOpen]] call SAEF_VD_fnc_Debug;
	};

	_result
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
