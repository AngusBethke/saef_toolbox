/**
	@namespace SAEF_SH
	@class TerritoryFrontLine
	@method SAEF_SH_fnc_TerritoryFrontLine
	@file fn_TerritoryFrontLine.sqf
	@summary Front line style territory: Context, AreaDistance, FieldValues, SampleField, ContourLoops, Smooth, Project, Simplify, HatchLines, Find, Draw

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Find", [1000, 200]] call SAEF_SH_fnc_TerritoryFrontLine;``` (server or Eden; normally called by SAEF_SH_fnc_Territory)
**/

/*
	fn_TerritoryFrontLine.sqf

	Description:
		The historic territory style: rounded outlines like a grease-pencil line on a period map, filled
		with evenly spaced diagonal lines.

		Each side's territory is a signed distance field (negative inside) built from its region markers:
		rectangles with rounded corners and ellipses, joined with a smooth minimum so the joins are
		rounded too, then pushed back from AO markers and other sides' regions. The size setting is the
		corner rounding radius in metres. The field is sampled on a coarse grid (at most about 150 cells
		across), each side's edge is traced with marching squares, smoothed, projected back onto the exact
		edge and simplified, so the result is accurate and light at any map size.

		Each patch of territory becomes one closed POLYLINE marker; each fill line is a two-point
		POLYLINE drawn fainter. Polyline width is fixed by the engine.

		Clearances are fixed in metres: 150 m from AO markers, 100 m from other sides' regions (so
		neighbouring lines never touch), and fill lines stop 50 m inside the edge.

	How to Call:
		(["Find", [1000, 200]] call SAEF_SH_fnc_TerritoryFrontLine) params ["_lines", "_hatches"];	// server
		["Draw", [_lines, _hatches]] call SAEF_SH_fnc_TerritoryFrontLine;								// clients
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF SH TerritoryFrontLine";

/*
	-------------
	-- CONTEXT --
	-------------

	Returns what the field needs: [regionAreasBySide, aoAreas, aoClearance, sideGap, roundness].
	Areas come from SAEF_SH_fnc_Territory's MarkerArea, so this works on Eden's markers when baking.
*/
if (toUpper _type == "CONTEXT") exitWith
{
	_params params ["_aoClearance", "_sideGap", "_roundness"];

	private _toAreas = { _this apply { ["MarkerArea", [_x]] call SAEF_SH_fnc_Territory } };
	private _regionsBySide = (["Sides"] call SAEF_SH_fnc_Territory) apply {
		(["MarkersNamed", [_x select 0]] call SAEF_SH_fnc_Territory) call _toAreas
	};
	private _aoAreas = (["MarkersNamed", ["mkr_ao_"]] call SAEF_SH_fnc_Territory) call _toAreas;

	[_regionsBySide, _aoAreas, _aoClearance, _sideGap, _roundness]
};

/*
	------------------
	-- AREADISTANCE --
	------------------

	Signed distance in metres from a point to an area (negative inside). Rectangle corners are rounded
	by _cornerRadius (capped at the rectangle's half sizes); ellipses use a close approximation that
	stays accurate for long, thin ellipses.
*/
if (toUpper _type == "AREADISTANCE") exitWith
{
	_params params ["_point", "_area", ["_cornerRadius", 0, [0]]];
	_area params ["_centre", "_halfA", "_halfB", "_direction", "_isRectangle"];

	if ((_halfA <= 0) || (_halfB <= 0)) exitWith { 1e9 };

	_point params ["_pointX", "_pointY"];
	_centre params ["_centreX", "_centreY"];
	private _offsetX = _pointX - _centreX;
	private _offsetY = _pointY - _centreY;
	private _localX = (_offsetX * cos _direction) - (_offsetY * sin _direction);
	private _localY = (_offsetX * sin _direction) + (_offsetY * cos _direction);

	if (_isRectangle) exitWith
	{
		private _radius = (_cornerRadius min _halfA) min _halfB;
		private _overX = (abs _localX) - (_halfA - _radius);
		private _overY = (abs _localY) - (_halfB - _radius);
		(sqrt (((_overX max 0) ^ 2) + ((_overY max 0) ^ 2))) + ((_overX max _overY) min 0) - _radius
	};

	// Ellipse: the radial overshoot divided by the gradient's length
	private _radial = sqrt (((_localX / _halfA) ^ 2) + ((_localY / _halfB) ^ 2));
	private _gradient = sqrt (((_localX / (_halfA ^ 2)) ^ 2) + ((_localY / (_halfB ^ 2)) ^ 2));
	if (_gradient < 1e-9) exitWith { -(_halfA min _halfB) };
	_radial * (_radial - 1) / _gradient
};

/*
	-----------------
	-- FIELDVALUES --
	-----------------

	Returns one field value per side at a point: negative where that side holds the ground.
	A side's value is the smooth union of its regions, pushed out by AO markers (aoClearance) and by
	every other side's regions (sideGap), so contested ground belongs to nobody.
*/
if (toUpper _type == "FIELDVALUES") exitWith
{
	_params params ["_point", "_context"];
	_context params ["_regionsBySide", "_aoAreas", "_aoClearance", "_sideGap", "_roundness"];

	private _unions = _regionsBySide apply {
		private _union = 1e9;
		{
			private _distance = ["AreaDistance", [_point, _x, _roundness]] call SAEF_SH_fnc_TerritoryFrontLine;
			// Smooth minimum: rounds the joins between overlapping markers by about _roundness
			private _blend = ((_roundness - (abs (_union - _distance))) max 0) / (_roundness max 1);
			_union = (_union min _distance) - (_blend * _blend * _roundness / 4);
		} forEach _x;
		_union
	};

	private _aoDistance = 1e9;
	{
		_aoDistance = _aoDistance min (["AreaDistance", [_point, _x]] call SAEF_SH_fnc_TerritoryFrontLine);
	} forEach _aoAreas;

	private _values = [];
	{
		private _sideIndex = _forEachIndex;
		private _value = _x max (_aoClearance - _aoDistance);
		{
			if (_forEachIndex != _sideIndex) then { _value = _value max (_sideGap - _x) };
		} forEach _unions;
		_values pushBack _value;
	} forEach _unions;
	_values
};

/*
	-----------------
	-- SAMPLEFIELD --
	-----------------

	Samples every side's field on a grid over the region markers. The grid step is a fifth of the
	roundness, but never finer than about 150 cells across the regions, so a whole-map region stays fast.
	Returns [originX, originY, step, columns, rows, valuesBySide].
*/
if (toUpper _type == "SAMPLEFIELD") exitWith
{
	_params params ["_context", ["_maxCells", 150, [0]]];
	_context params ["_regionsBySide", "", "", "", "_roundness"];

	// Bounding box of every region (rotated extents)
	private _minX = 1e9;
	private _minY = 1e9;
	private _maxX = -1e9;
	private _maxY = -1e9;
	{
		{
			_x params ["_centre", "_halfA", "_halfB", "_direction", "_isRectangle"];
			_centre params ["_centreX", "_centreY"];
			private _cos = abs (cos _direction);
			private _sin = abs (sin _direction);
			private _extentX = [
				sqrt (((_halfA * _cos) ^ 2) + ((_halfB * _sin) ^ 2)),
				(_halfA * _cos) + (_halfB * _sin)
			] select _isRectangle;
			private _extentY = [
				sqrt (((_halfA * _sin) ^ 2) + ((_halfB * _cos) ^ 2)),
				(_halfA * _sin) + (_halfB * _cos)
			] select _isRectangle;
			_minX = _minX min (_centreX - _extentX);
			_maxX = _maxX max (_centreX + _extentX);
			_minY = _minY min (_centreY - _extentY);
			_maxY = _maxY max (_centreY + _extentY);
		} forEach _x;
	} forEach _regionsBySide;

	if (_minX > _maxX) exitWith { [0, 0, 1, 0, 0, _regionsBySide apply { [] }] };

	private _step = (_roundness / 5) max (((_maxX - _minX) max (_maxY - _minY)) / _maxCells);
	private _originX = _minX - _step;
	private _originY = _minY - _step;
	private _columns = (ceil ((_maxX - _originX) / _step)) + 2;
	private _rows = (ceil ((_maxY - _originY) / _step)) + 2;
	private _valuesBySide = _regionsBySide apply { [] };

	for "_row" from 0 to (_rows - 1) do
	{
		for "_column" from 0 to (_columns - 1) do
		{
			private _point = [_originX + (_column * _step), _originY + (_row * _step)];
			{
				(_valuesBySide select _forEachIndex) pushBack _x;
			} forEach (["FieldValues", [_point, _context]] call SAEF_SH_fnc_TerritoryFrontLine);
		};
	};

	[_originX, _originY, _step, _columns, _rows, _valuesBySide]
};

/*
	------------------
	-- CONTOURLOOPS --
	------------------

	Marching squares over one side's sampled values. Edge crossings are interpolated between the two
	samples, so the loops sit on the true edge. Returns closed loops of [x, y] points.
*/
if (toUpper _type == "CONTOURLOOPS") exitWith
{
	_params params ["_field", "_sideIndex"];
	_field params ["_originX", "_originY", "_step", "_columns", "_rows", "_valuesBySide"];
	private _values = _valuesBySide select _sideIndex;

	// Edge keys: [0, column, row] is the edge right of a node, [1, column, row] the edge above it
	private _links = createHashMap;
	private _link = {
		params ["_from", "_to"];
		(_links getOrDefault [_from, [], true]) pushBack _to;
		(_links getOrDefault [_to, [], true]) pushBack _from;
	};

	for "_row" from 0 to (_rows - 2) do
	{
		for "_column" from 0 to (_columns - 2) do
		{
			private _bottomLeft = (_values select ((_row * _columns) + _column)) < 0;
			private _bottomRight = (_values select ((_row * _columns) + _column + 1)) < 0;
			private _topRight = (_values select (((_row + 1) * _columns) + _column + 1)) < 0;
			private _topLeft = (_values select (((_row + 1) * _columns) + _column)) < 0;

			private _bottom = [0, _column, _row];
			private _right = [1, _column + 1, _row];
			private _top = [0, _column, _row + 1];
			private _left = [1, _column, _row];

			private _crossed = [];
			if (_bottomLeft isNotEqualTo _bottomRight) then { _crossed pushBack _bottom };
			if (_bottomRight isNotEqualTo _topRight) then { _crossed pushBack _right };
			if (_topLeft isNotEqualTo _topRight) then { _crossed pushBack _top };
			if (_bottomLeft isNotEqualTo _topLeft) then { _crossed pushBack _left };

			if ((count _crossed) == 2) then { _crossed call _link };
			if ((count _crossed) == 4) then
			{
				// Saddle: keep the two inside corners apart, pairing the edges around each one
				if (_bottomLeft) then
				{
					[_left, _bottom] call _link;
					[_top, _right] call _link;
				}
				else
				{
					[_bottom, _right] call _link;
					[_left, _top] call _link;
				};
			};
		};
	};

	private _edgePoint = {
		params ["_axis", "_column", "_row"];
		private _isVertical = _axis == 1;
		private _fromIndex = (_row * _columns) + _column;
		private _toIndex = _fromIndex + ([1, _columns] select _isVertical);
		private _fromValue = _values select _fromIndex;
		private _fraction = _fromValue / (_fromValue - (_values select _toIndex));
		[
			_originX + ((_column + ([_fraction, 0] select _isVertical)) * _step),
			_originY + ((_row + ([0, _fraction] select _isVertical)) * _step)
		]
	};

	private _visited = createHashMap;
	private _loops = [];
	{
		if !(_x in _visited) then
		{
			private _loop = [];
			private _current = _x;
			while { !(_current in _visited) } do
			{
				_visited set [_current, true];
				_loop pushBack (_current call _edgePoint);
				private _unvisited = (_links get _current) select { !(_x in _visited) };
				if (_unvisited isEqualTo []) exitWith {};
				_current = _unvisited select 0;
			};
			if ((count _loop) >= 3) then { _loops pushBack _loop };
		};
	} forEach (keys _links);

	_loops
};

/*
	------------
	-- SMOOTH --
	------------

	Rounds a closed loop with Chaikin corner cutting. Each pass doubles the point count.
*/
if (toUpper _type == "SMOOTH") exitWith
{
	_params params ["_points", ["_passes", 2, [0]]];

	for "_pass" from 1 to _passes do
	{
		private _count = count _points;
		private _smoothed = [];
		{
			_x params ["_fromX", "_fromY"];
			(_points select ((_forEachIndex + 1) % _count)) params ["_toX", "_toY"];
			_smoothed pushBack [(0.75 * _fromX) + (0.25 * _toX), (0.75 * _fromY) + (0.25 * _toY)];
			_smoothed pushBack [(0.25 * _fromX) + (0.75 * _toX), (0.25 * _fromY) + (0.75 * _toY)];
		} forEach _points;
		_points = _smoothed;
	};
	_points
};

/*
	-------------
	-- PROJECT --
	-------------

	Moves each point onto the side's exact edge (field value 0) with a few Newton steps, so smoothing
	never eats into the clearances.
*/
if (toUpper _type == "PROJECT") exitWith
{
	_params params ["_points", "_sideIndex", "_context", ["_iterations", 3, [0]]];

	private _valueAt = {
		(["FieldValues", [_this, _context]] call SAEF_SH_fnc_TerritoryFrontLine) select _sideIndex
	};

	_points apply {
		_x params ["_pointX", "_pointY"];
		for "_i" from 1 to _iterations do
		{
			private _value = [_pointX, _pointY] call _valueAt;
			private _gradientX = (([_pointX + 1, _pointY] call _valueAt) - ([_pointX - 1, _pointY] call _valueAt)) / 2;
			private _gradientY = (([_pointX, _pointY + 1] call _valueAt) - ([_pointX, _pointY - 1] call _valueAt)) / 2;
			private _gradientSquared = (_gradientX ^ 2) + (_gradientY ^ 2);
			if (_gradientSquared < 1e-6) exitWith {};
			_pointX = _pointX - (_value * _gradientX / _gradientSquared);
			_pointY = _pointY - (_value * _gradientY / _gradientSquared);
		};
		[_pointX, _pointY]
	}
};

/*
	--------------
	-- SIMPLIFY --
	--------------

	Drops points that sit within _tolerance metres of the line between their neighbours, so straight
	stretches collapse to their ends.
*/
if (toUpper _type == "SIMPLIFY") exitWith
{
	_params params ["_points", ["_tolerance", 2, [0]]];

	if ((count _points) < 4) exitWith { _points };

	private _kept = [_points select 0];
	for "_i" from 1 to ((count _points) - 2) do
	{
		(_kept select ((count _kept) - 1)) params ["_fromX", "_fromY"];
		(_points select (_i + 1)) params ["_toX", "_toY"];
		(_points select _i) params ["_pointX", "_pointY"];
		private _length = sqrt (((_toX - _fromX) ^ 2) + ((_toY - _fromY) ^ 2));
		private _offLine = if (_length > 0) then
		{
			abs (((_toX - _fromX) * (_fromY - _pointY)) - ((_fromX - _pointX) * (_toY - _fromY))) / _length
		}
		else
		{
			sqrt (((_pointX - _fromX) ^ 2) + ((_pointY - _fromY) ^ 2))
		};
		if (_offLine > _tolerance) then { _kept pushBack (_points select _i) };
	};
	_kept pushBack (_points select ((count _points) - 1));
	_kept
};

/*
	----------------
	-- HATCHLINES --
	----------------

	Diagonal fill lines for one side, rising to the north-east, exactly _spacing metres apart and
	anchored at the map origin so every side shares one pattern. Runs are found by reading the sampled
	field along each line (bilinear interpolation), then each end is moved along its line onto the exact
	level _padding metres inside the edge. Returns [[[x1, y1], [x2, y2]], ...].
*/
if (toUpper _type == "HATCHLINES") exitWith
{
	_params params ["_field", "_sideIndex", "_spacing", "_padding", "_context"];
	_field params ["_originX", "_originY", "_step", "_columns", "_rows", "_valuesBySide"];
	private _values = _valuesBySide select _sideIndex;

	if ((_columns < 2) || (_rows < 2)) exitWith { [] };

	private _lastX = _originX + ((_columns - 1) * _step);
	private _lastY = _originY + ((_rows - 1) * _step);

	// Negative where the point is at least _padding inside the edge
	private _levelAt = {
		params ["_pointX", "_pointY"];
		private _gridX = (_pointX - _originX) / _step;
		private _gridY = (_pointY - _originY) / _step;
		private _column = 0 max ((floor _gridX) min (_columns - 2));
		private _row = 0 max ((floor _gridY) min (_rows - 2));
		private _fractionX = _gridX - _column;
		private _fractionY = _gridY - _row;
		private _index = (_row * _columns) + _column;
		private _bottom = ((_values select _index) * (1 - _fractionX))
			+ ((_values select (_index + 1)) * _fractionX);
		private _top = ((_values select (_index + _columns)) * (1 - _fractionX))
			+ ((_values select (_index + _columns + 1)) * _fractionX);
		(_bottom * (1 - _fractionY)) + (_top * _fractionY) + _padding
	};

	// Where the level crosses zero between two consecutive samples
	private _crossing = {
		params ["_fromPoint", "_fromLevel", "_toPoint", "_toLevel"];
		private _fraction = _fromLevel / (_fromLevel - _toLevel);
		[
			(_fromPoint select 0) + (_fraction * ((_toPoint select 0) - (_fromPoint select 0))),
			(_fromPoint select 1) + (_fraction * ((_toPoint select 1) - (_fromPoint select 1)))
		]
	};

	// Lines y = x - offset; neighbouring offsets _spacing * sqrt 2 apart put the lines _spacing apart
	private _offsetStep = _spacing * sqrt 2;
	private _segments = [];
	for "_offsetIndex" from (ceil ((_originX - _lastY) / _offsetStep)) to (floor ((_lastX - _originY) / _offsetStep)) do
	{
		private _offset = _offsetIndex * _offsetStep;
		private _startX = _originX max (_originY + _offset);
		private _endX = _lastX min (_lastY + _offset);
		private _samples = ceil ((_endX - _startX) / _step);

		if (_samples >= 1) then
		{
			private _sampleStep = (_endX - _startX) / _samples;
			private _runStart = [];
			private _previousPoint = [];
			private _previousLevel = 1;
			for "_i" from 0 to _samples do
			{
				private _pointX = _startX + (_i * _sampleStep);
				private _point = [_pointX, _pointX - _offset];
				private _level = _point call _levelAt;

				if (_level < 0) then
				{
					if (_runStart isEqualTo []) then
					{
						_runStart = [_point, [_previousPoint, _previousLevel, _point, _level] call _crossing]
							select (_previousPoint isNotEqualTo []);
					};
				}
				else
				{
					if (_runStart isNotEqualTo []) then
					{
						_segments pushBack [_runStart, [_previousPoint, _previousLevel, _point, _level] call _crossing];
						_runStart = [];
					};
				};
				_previousPoint = _point;
				_previousLevel = _level;
			};
			if (_runStart isNotEqualTo []) then { _segments pushBack [_runStart, _previousPoint] };
		};
	};

	// Newton steps along the line (direction [1, 1]) onto the exact padding level, each capped at one
	// grid step so an end near a tight curve can't run away
	private _alongLine = 1 / sqrt 2;
	private _exactLevelAt = {
		((["FieldValues", [_this, _context]] call SAEF_SH_fnc_TerritoryFrontLine) select _sideIndex) + _padding
	};
	private _refine = {
		params ["_pointX", "_pointY"];
		for "_i" from 1 to 3 do
		{
			private _level = [_pointX, _pointY] call _exactLevelAt;
			private _slope = (([_pointX + _alongLine, _pointY + _alongLine] call _exactLevelAt)
				- ([_pointX - _alongLine, _pointY - _alongLine] call _exactLevelAt)) / 2;
			if ((abs _slope) < 1e-3) exitWith {};
			private _move = (-_step) max ((-_level / _slope) min _step);
			_pointX = _pointX + (_move * _alongLine);
			_pointY = _pointY + (_move * _alongLine);
		};
		[_pointX, _pointY]
	};

	// Drop lines whose ends crossed over, or too short to read on the map
	(_segments apply { _x apply { _x call _refine } }) select {
		_x params ["_start", "_end"];
		((((_end select 0) - (_start select 0)) + ((_end select 1) - (_start select 1))) > 0)
			&& { (_start distance2D _end) >= (_spacing / 4) }
	}
};

/*
	----------
	-- FIND --
	----------

	Returns [lines, hatches]:
		lines	[[sideIndex, [[x, y], ...]], ...]	one closed loop per patch of territory
		hatches	[[sideIndex, [[x1, y1], [x2, y2]]], ...]	fill lines (none when _hatchSpacing is 0)
	_roundness is the size setting: the corner rounding radius in metres.
	Points are rounded to whole metres to keep the draw call (and a baked init field) small.
*/
if (toUpper _type == "FIND") exitWith
{
	_params params [["_roundness", 1000, [0]], ["_hatchSpacing", 200, [0]]];

	// Fixed in metres, whatever the size
	private _aoClearance = 150;
	private _sideGap = 100;
	private _hatchPadding = 50;

	private _context = ["Context", [_aoClearance, _sideGap, _roundness]] call SAEF_SH_fnc_TerritoryFrontLine;
	private _field = ["SampleField", [_context]] call SAEF_SH_fnc_TerritoryFrontLine;
	private _roundPoints = { _this apply { [round (_x select 0), round (_x select 1)] } };
	private _lines = [];
	private _hatches = [];
	{
		private _sideIndex = _forEachIndex;
		{
			// Simplify before projecting too, so straight stretches don't pay for the projection
			private _points = ["Smooth", [_x]] call SAEF_SH_fnc_TerritoryFrontLine;
			_points = ["Simplify", [_points]] call SAEF_SH_fnc_TerritoryFrontLine;
			_points = ["Project", [_points, _sideIndex, _context]] call SAEF_SH_fnc_TerritoryFrontLine;
			_points = ["Simplify", [_points]] call SAEF_SH_fnc_TerritoryFrontLine;
			_lines pushBack [_sideIndex, _points call _roundPoints];
		} forEach (["ContourLoops", [_field, _sideIndex]] call SAEF_SH_fnc_TerritoryFrontLine);

		if (_hatchSpacing > 0) then
		{
			private _segments = ["HatchLines", [_field, _sideIndex, _hatchSpacing, _hatchPadding, _context]]
				call SAEF_SH_fnc_TerritoryFrontLine;
			{ _hatches pushBack [_sideIndex, _x call _roundPoints] } forEach _segments;
		};
	} forEach (["Sides"] call SAEF_SH_fnc_Territory);

	[_lines, _hatches]
};

/*
	----------
	-- DRAW --
	----------

	Every client with a map. Hides the source markers, then draws each loop and each fill line as a local
	POLYLINE marker in the side colour. Fill lines are fainter so the outline stays the strongest mark.
*/
if (toUpper _type == "DRAW") exitWith
{
	if (!hasInterface) exitWith {};
	_params params ["_lines", ["_hatches", []]];

	["HideSourceMarkers"] call SAEF_SH_fnc_Territory;

	private _colours = (["Sides"] call SAEF_SH_fnc_Territory) apply { _x select 1 };
	{
		_x params ["_sideIndex", "_points"];
		private _flatPoints = [];
		{ _flatPoints append _x } forEach (_points + [_points select 0]);

		private _marker = createMarkerLocal [format ["saef_sh_territory_line_%1", _forEachIndex], _points select 0];
		_marker setMarkerShapeLocal "POLYLINE";
		_marker setMarkerPolylineLocal _flatPoints;
		_marker setMarkerColorLocal (_colours select _sideIndex);
	} forEach _lines;

	{
		_x params ["_sideIndex", "_segment"];
		_segment params ["_start", "_end"];

		private _marker = createMarkerLocal [format ["saef_sh_territory_hatch_%1", _forEachIndex], _start];
		_marker setMarkerShapeLocal "POLYLINE";
		_marker setMarkerPolylineLocal (_start + _end);
		_marker setMarkerColorLocal (_colours select _sideIndex);
		_marker setMarkerAlphaLocal 0.5;
	} forEach _hatches;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
