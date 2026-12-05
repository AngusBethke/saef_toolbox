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

// High-ground probe: three rays where the player is looking (straight ahead and this many degrees either side)
private _overlookSpread = 30;

// High-ground probe: each ray is checked at points this far apart (m), from the maximum view distance inwards
private _overlookStep = 250;

// High-ground probe: somewhere along it, the sight line to a point must pass at least this many metres above the ground
// per metre of distance (1 m per 100 m: 20 m at 2 km). Looking down a valley or across it at the far hills
// passes high over the ground; looking across a flat plain skims it, so plains don't count as wide sightlines
private _overlookGradient = 0.01;

// High-ground probe: where along the sight line (share of its length) the clearance is measured
private _overlookClearancePoints = [0.25, 0.5, 0.75];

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

	Returns how far (m) the player can see over open country where they are looking. Three rays go out along
	the look bearing (ahead and either side). Each is checked at points every overlook step, from the maximum
	view distance inwards, and its sight distance is the farthest point that is visible: nothing in the way,
	and the sight line passes high over the ground somewhere (by the overlook gradient), so a far hillside counts
	even when the valley before it is hidden, and a flat plain doesn't. The result is the middle of the three
	sight distances, so one ray through a gap doesn't decide it alone. Never below the base or above the maximum.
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

	// terrainIntersectASL always reports a hit when either end is below sea level
	if ((_eye select 2) <= 0) exitWith { _baseViewDistance };

	// Points beyond the base only: anything nearer can't raise the view distance
	private _distances = [];
	for "_distance" from _maxViewDistance to (_baseViewDistance + 1) step -_overlookStep do
	{
		_distances pushBack _distance;
	};

	private _debug = ["GetEnabled"] call SAEF_VD_fnc_Debug;
	private _sightDistances = [];
	{
		private _bearing = _x;
		private _sightDistance = _baseViewDistance;
		private _sightPoint = [];

		// Farthest first, so the first visible point is the answer
		{
			private _distance = _x;
			private _point = _eye vectorAdd [_distance * (sin _bearing), _distance * (cos _bearing), 0];
			_point set [2, ((getTerrainHeightASL _point) max 0) + _overlookTargetHeight];

			// Cheap clearance check first; the terrain line check is the expensive one
			private _sightLine = _point vectorDiff _eye;
			private _clearance = 0;
			{
				private _between = _eye vectorAdd (_sightLine vectorMultiply _x);
				_clearance = _clearance max ((_between select 2) - ((getTerrainHeightASL _between) max 0));
			} forEach _overlookClearancePoints;

			if ((_clearance >= (_distance * _overlookGradient)) && { !(terrainIntersectASL [_eye, _point]) }) exitWith
			{
				_sightDistance = _distance;
				_sightPoint = _point;
			};
		} forEach _distances;

		_sightDistances pushBack _sightDistance;

		if (_debug) then
		{
			if (_sightPoint isEqualTo []) then
			{
				private _end = _eye vectorAdd [_baseViewDistance * (sin _bearing), _baseViewDistance * (cos _bearing), 0];
				_end set [2, ((getTerrainHeightASL _end) max 0) + _overlookTargetHeight];
				["AddRay", [_eye, _end, "Blocked"]] call SAEF_VD_fnc_Debug;
			}
			else
			{
				["AddRay", [_eye, _sightPoint, "Open"]] call SAEF_VD_fnc_Debug;
			};
		};
	} forEach [_lookBearing - _overlookSpread, _lookBearing, _lookBearing + _overlookSpread];

	private _sorted = +_sightDistances;
	_sorted sort true;
	private _result = (_sorted select 1) min _maxViewDistance;

	if (_debug) then
	{
		["SetValue", ["Overlook", _result]] call SAEF_VD_fnc_Debug;
		["SetValue", ["OverlookRays", _sightDistances]] call SAEF_VD_fnc_Debug;
	};

	_result
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
