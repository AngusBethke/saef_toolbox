/**
	@namespace SAEF_SH
	@class TerritoryFrontLine
	@method SAEF_SH_fnc_TerritoryFrontLine
	@file fn_TerritoryFrontLine.sqf
	@summary Front line style territory: SampleField, ContourLoops, Smooth, HatchLines, Find, Draw

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Find", [50, 200]] call SAEF_SH_fnc_TerritoryFrontLine;``` (server; normally called by SAEF_SH_fnc_Territory)
**/

/*
	fn_TerritoryFrontLine.sqf

	Description:
		The historic territory style: rounded outlines like a grease-pencil line on a period map, filled
		with evenly spaced diagonal lines. The region markers are sampled on a grid, each side's edge is
		traced with marching squares, thinned to every fourth point and rounded with Chaikin smoothing.
		Each patch of territory becomes one closed POLYLINE marker; each fill line is a two-point
		POLYLINE drawn fainter. Polyline width is fixed by the engine.

		Clearances are fixed in metres, whatever the size: 150 m from AO markers, 100 m from other
		sides' regions (so neighbouring lines never touch), and fill lines stop 50 m inside the edge.

	How to Call:
		(["Find", [50, 200]] call SAEF_SH_fnc_TerritoryFrontLine) params ["_lines", "_hatches"];	// server
		["Draw", [_lines, _hatches]] call SAEF_SH_fnc_TerritoryFrontLine;							// clients
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF SH TerritoryFrontLine";

/*
	-----------------
	-- SAMPLEFIELD --
	-----------------

	Samples a grid over every region marker. Each node holds the side index that owns it, or -1 for
	no side, contested ground, ground within _aoClearance of an AO, or ground within _sideGap of another
	side's region. Returns [originX, originY, step, columns, rows, nodes].
*/
if (toUpper _type == "SAMPLEFIELD") exitWith
{
	_params params ["_step", "_aoClearance", "_sideGap"];

	// Areas from SAEF_SH_fnc_Territory's MarkerArea, so this works on Eden's markers when baking
	private _toAreas = { _this apply { ["MarkerArea", [_x]] call SAEF_SH_fnc_Territory } };
	private _grownArea = {
		params ["_area", "_growth"];
		_area params ["_centre", "_halfA", "_halfB", "_direction", "_isRectangle"];
		[_centre, _halfA + _growth, _halfB + _growth, _direction, _isRectangle]
	};

	private _regionsBySide = (["Sides"] call SAEF_SH_fnc_Territory) apply {
		(["MarkersNamed", [_x select 0]] call SAEF_SH_fnc_Territory) call _toAreas
	};
	private _bufferedBySide = _regionsBySide apply { _x apply { [_x, _sideGap] call _grownArea } };
	private _aoAreas = ((["MarkersNamed", ["mkr_ao_"]] call SAEF_SH_fnc_Territory) call _toAreas) apply {
		[_x, _aoClearance] call _grownArea
	};

	// Bounding box of every region, padded by a step so every contour closes
	private _minX = 1e9;
	private _minY = 1e9;
	private _maxX = -1e9;
	private _maxY = -1e9;
	{
		{
			_x params ["_centre", "_halfA", "_halfB"];
			_centre params ["_markerX", "_markerY"];
			private _reach = sqrt ((_halfA ^ 2) + (_halfB ^ 2));
			_minX = _minX min (_markerX - _reach);
			_maxX = _maxX max (_markerX + _reach);
			_minY = _minY min (_markerY - _reach);
			_maxY = _maxY max (_markerY + _reach);
		} forEach _x;
	} forEach _regionsBySide;

	private _originX = _minX - _step;
	private _originY = _minY - _step;
	private _columns = (ceil ((_maxX - _originX) / _step)) + 2;
	private _rows = (ceil ((_maxY - _originY) / _step)) + 2;
	private _nodes = [];

	for "_row" from 0 to (_rows - 1) do
	{
		for "_column" from 0 to (_columns - 1) do
		{
			private _point = [_originX + (_column * _step), _originY + (_row * _step)];
			private _owner = -1;
			if ((_aoAreas findIf { _point inArea _x }) < 0) then
			{
				private _owningSides = [];
				{
					if ((_x findIf { _point inArea _x }) >= 0) then { _owningSides pushBack _forEachIndex };
				} forEach _regionsBySide;

				if ((count _owningSides) == 1) then
				{
					private _candidate = _owningSides select 0;
					private _nearOtherSide = false;
					{
						if ((_forEachIndex != _candidate) && { (_x findIf { _point inArea _x }) >= 0 }) exitWith
						{
							_nearOtherSide = true;
						};
					} forEach _bufferedBySide;
					if (!_nearOtherSide) then { _owner = _candidate };
				};
			};
			_nodes pushBack _owner;
		};
	};

	[_originX, _originY, _step, _columns, _rows, _nodes]
};

/*
	------------------
	-- CONTOURLOOPS --
	------------------

	Marching squares over a sampled field for one side. Returns closed loops of [x, y] points tracing the
	edge of that side's territory.
*/
if (toUpper _type == "CONTOURLOOPS") exitWith
{
	_params params ["_field", "_sideIndex"];
	_field params ["_originX", "_originY", "_step", "_columns", "_rows", "_nodes"];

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
			private _bottomLeft = (_nodes select ((_row * _columns) + _column)) == _sideIndex;
			private _bottomRight = (_nodes select ((_row * _columns) + _column + 1)) == _sideIndex;
			private _topRight = (_nodes select (((_row + 1) * _columns) + _column + 1)) == _sideIndex;
			private _topLeft = (_nodes select (((_row + 1) * _columns) + _column)) == _sideIndex;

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
				// Saddle: pair the edges around whichever diagonal is inside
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
		[
			_originX + ((_column + ([0.5, 0] select _isVertical)) * _step),
			_originY + ((_row + ([0, 0.5] select _isVertical)) * _step)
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
			if ((count _loop) >= 4) then { _loops pushBack _loop };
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
	_params params ["_points", ["_passes", 4, [0]]];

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
	----------------
	-- HATCHLINES --
	----------------

	Diagonal fill lines for one side, rising to the north-east, about _spacing metres apart and kept
	_padding metres inside the side's edge. Lines follow grid diagonals, so each one is a run of sampled
	nodes and needs no geometry tests. Returns [[[x1, y1], [x2, y2]], ...].
*/
if (toUpper _type == "HATCHLINES") exitWith
{
	_params params ["_field", "_sideIndex", "_spacing", "_padding"];
	_field params ["_originX", "_originY", "_step", "_columns", "_rows", "_nodes"];

	// Distance in grid steps from each node to the nearest node this side doesn't own (two-pass chamfer)
	private _distance = _nodes apply { [0, 1e6] select (_x == _sideIndex) };
	private _diagonal = sqrt 2;
	private _relax = {
		params ["_index", "_neighbourIndex", "_cost"];
		private _viaNeighbour = (_distance select _neighbourIndex) + _cost;
		if (_viaNeighbour < (_distance select _index)) then { _distance set [_index, _viaNeighbour] };
	};

	for "_row" from 0 to (_rows - 1) do
	{
		for "_column" from 0 to (_columns - 1) do
		{
			private _index = (_row * _columns) + _column;
			if ((_distance select _index) > 0) then
			{
				if (_column > 0) then { [_index, _index - 1, 1] call _relax };
				if (_row > 0) then
				{
					[_index, _index - _columns, 1] call _relax;
					if (_column > 0) then { [_index, _index - _columns - 1, _diagonal] call _relax };
					if (_column < (_columns - 1)) then { [_index, _index - _columns + 1, _diagonal] call _relax };
				};
			};
		};
	};
	for "_row" from (_rows - 1) to 0 step -1 do
	{
		for "_column" from (_columns - 1) to 0 step -1 do
		{
			private _index = (_row * _columns) + _column;
			if ((_distance select _index) > 0) then
			{
				if (_column < (_columns - 1)) then { [_index, _index + 1, 1] call _relax };
				if (_row < (_rows - 1)) then
				{
					[_index, _index + _columns, 1] call _relax;
					if (_column < (_columns - 1)) then { [_index, _index + _columns + 1, _diagonal] call _relax };
					if (_column > 0) then { [_index, _index + _columns - 1, _diagonal] call _relax };
				};
			};
		};
	};

	// Walk every Nth diagonal (column - row = offset) and keep each run of nodes far enough inside
	private _paddingSteps = _padding / _step;
	private _everyNthDiagonal = 1 max (round ((_spacing * _diagonal) / _step));
	private _segments = [];
	for "_offset" from (-(_rows - 1)) to (_columns - 1) do
	{
		if (((_offset % _everyNthDiagonal) + _everyNthDiagonal) % _everyNthDiagonal == 0) then
		{
			private _runStart = [];
			private _runEnd = [];
			for "_row" from (0 max (-_offset)) to ((_rows - 1) min (_columns - 1 - _offset)) do
			{
				private _column = _offset + _row;
				if ((_distance select ((_row * _columns) + _column)) > _paddingSteps) then
				{
					private _point = [_originX + (_column * _step), _originY + (_row * _step)];
					if (_runStart isEqualTo []) then { _runStart = _point };
					_runEnd = _point;
				}
				else
				{
					if (_runStart isNotEqualTo _runEnd) then { _segments pushBack [_runStart, _runEnd] };
					_runStart = [];
					_runEnd = [];
				};
			};
			if (_runStart isNotEqualTo _runEnd) then { _segments pushBack [_runStart, _runEnd] };
		};
	};
	_segments
};

/*
	----------
	-- FIND --
	----------

	Returns [lines, hatches]:
		lines	[[sideIndex, [[x, y], ...]], ...]	one smoothed closed loop per patch of territory
		hatches	[[sideIndex, [[x1, y1], [x2, y2]]], ...]	fill lines (none when _hatchSpacing is 0)
	Points are rounded to whole metres to keep the draw call (and a baked init field) small.
*/
if (toUpper _type == "FIND") exitWith
{
	_params params [["_step", 50, [0]], ["_hatchSpacing", 200, [0]]];

	// Fixed in metres so a coarser sample step doesn't widen the gaps
	private _aoClearance = 150;
	private _sideGap = 100;
	private _hatchPadding = 50;

	private _field = ["SampleField", [_step, _aoClearance, _sideGap]] call SAEF_SH_fnc_TerritoryFrontLine;
	private _roundPoints = { _this apply { [round (_x select 0), round (_x select 1)] } };
	private _lines = [];
	private _hatches = [];
	{
		private _sideIndex = _forEachIndex;
		{
			// Keep every fourth point so smoothing rounds the shape, not just the grid's stair steps
			private _loop = _x;
			private _sparse = [];
			for "_i" from 0 to ((count _loop) - 1) step 4 do { _sparse pushBack (_loop select _i) };
			private _smoothed = ["Smooth", [_sparse, 4]] call SAEF_SH_fnc_TerritoryFrontLine;
			_lines pushBack [_sideIndex, _smoothed call _roundPoints];
		} forEach (["ContourLoops", [_field, _sideIndex]] call SAEF_SH_fnc_TerritoryFrontLine);

		if (_hatchSpacing > 0) then
		{
			private _segments = ["HatchLines", [_field, _sideIndex, _hatchSpacing, _hatchPadding]]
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
