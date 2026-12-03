/**
	@namespace SAEF_SH
	@class TerritoryHex
	@method SAEF_SH_fnc_TerritoryHex
	@file fn_TerritoryHex.sqf
	@summary Hex style territory: Centre, Corners, TestPoints, Candidates, Find, Draw

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Find"] call SAEF_SH_fnc_TerritoryHex;``` (server; normally called by SAEF_SH_fnc_Territory)
**/

/*
	fn_TerritoryHex.sqf

	Description:
		The modern territory style. Hexes sit on one grid anchored at the map origin and addressed by axial
		coordinates [q, r], so every region and side lines up edge to edge. A hex is kept when all 13 of
		its test points (corners, edge midpoints, centre) are inside the side's region markers and none
		touch an AO marker. Each hex is drawn as an ELLIPSE marker with a negative size, which Arma
		renders as a hexagon (the same trick as SAEF_AI_fnc_MarkerTracking); at direction 0 its corners
		point north.

	How to Call:
		private _hexes = ["Find"] call SAEF_SH_fnc_TerritoryHex;					// server
		["Draw", [_hexes, ["GetConfig"] call SAEF_SH_fnc_Territory]] call SAEF_SH_fnc_TerritoryHex;	// clients
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF SH TerritoryHex";

/*
	------------
	-- CENTRE --
	------------

	Returns the [x, y] centre of axial hex [q, r].
*/
if (toUpper _type == "CENTRE") exitWith
{
	_params params ["_q", "_r", "_size", "_flatTop"];

	if (_flatTop) exitWith { [_size * 1.5 * _q, _size * sqrt 3 * (_r + (_q / 2))] };
	[_size * sqrt 3 * (_q + (_r / 2)), _size * 1.5 * _r]
};

/*
	-------------
	-- CORNERS --
	-------------

	Returns the six corner positions of axial hex [q, r].
*/
if (toUpper _type == "CORNERS") exitWith
{
	_params params ["_q", "_r", "_size", "_flatTop"];

	(["Centre", _params] call SAEF_SH_fnc_TerritoryHex) params ["_centreX", "_centreY"];
	private _firstCornerAngle = [30, 0] select _flatTop;
	private _corners = [];
	for "_i" from 0 to 5 do
	{
		private _angle = _firstCornerAngle + (60 * _i);
		_corners pushBack [_centreX + (_size * cos _angle), _centreY + (_size * sin _angle)];
	};
	_corners
};

/*
	----------------
	-- TESTPOINTS --
	----------------

	Returns the 13 points checked for a hex: 6 corners, 6 edge midpoints, then the centre (index 12).
*/
if (toUpper _type == "TESTPOINTS") exitWith
{
	private _corners = ["Corners", _params] call SAEF_SH_fnc_TerritoryHex;
	private _points = +_corners;
	{
		_x params ["_cornerX", "_cornerY"];
		(_corners select ((_forEachIndex + 1) % 6)) params ["_nextX", "_nextY"];
		_points pushBack [(_cornerX + _nextX) / 2, (_cornerY + _nextY) / 2];
	} forEach _corners;
	_points pushBack (["Centre", _params] call SAEF_SH_fnc_TerritoryHex);
	_points
};

/*
	----------------
	-- CANDIDATES --
	----------------

	Returns every axial [q, r] whose centre falls in the area's bounding box (_area from
	SAEF_SH_fnc_Territory's MarkerArea).
*/
if (toUpper _type == "CANDIDATES") exitWith
{
	_params params ["_area", "_size", "_flatTop"];

	_area params ["_centre", "_halfA", "_halfB", "", "_isRectangle"];
	_centre params ["_markerX", "_markerY"];
	private _reach = [_halfA max _halfB, sqrt ((_halfA ^ 2) + (_halfB ^ 2))] select _isRectangle;
	private _across = _size * sqrt 3;
	private _rowStep = _size * 1.5;
	private _candidates = [];

	if (_flatTop) then
	{
		for "_q" from (floor ((_markerX - _reach) / _rowStep)) to (ceil ((_markerX + _reach) / _rowStep)) do
		{
			private _firstRow = floor (((_markerY - _reach) / _across) - (_q / 2));
			private _lastRow = ceil (((_markerY + _reach) / _across) - (_q / 2));
			for "_r" from _firstRow to _lastRow do { _candidates pushBack [_q, _r] };
		};
	}
	else
	{
		for "_r" from (floor ((_markerY - _reach) / _rowStep)) to (ceil ((_markerY + _reach) / _rowStep)) do
		{
			private _firstColumn = floor (((_markerX - _reach) / _across) - (_r / 2));
			private _lastColumn = ceil (((_markerX + _reach) / _across) - (_r / 2));
			for "_q" from _firstColumn to _lastColumn do { _candidates pushBack [_q, _r] };
		};
	};
	_candidates
};

/*
	----------
	-- FIND --
	----------

	Returns [[[q, r], sideIndex], ...] for every hex that sits entirely inside one side's region markers
	and touches no AO marker. A hex that fits two sides is left out (contested). Uses the size and
	orientation from SAEF_SH_fnc_Territory's GetConfig.
*/
if (toUpper _type == "FIND") exitWith
{
	(["GetConfig"] call SAEF_SH_fnc_Territory) params ["", "_size", "_flatTop"];

	private _toAreas = { _this apply { ["MarkerArea", [_x]] call SAEF_SH_fnc_Territory } };
	private _aoAreas = (["MarkersNamed", ["mkr_ao_"]] call SAEF_SH_fnc_Territory) call _toAreas;
	private _innerRadius = _size * (sqrt 3) / 2;
	private _owners = createHashMap;	// [q, r] -> side index, -1 when contested

	{
		private _sideIndex = _forEachIndex;
		private _regions = (["MarkersNamed", [_x select 0]] call SAEF_SH_fnc_Territory) call _toAreas;
		private _tested = createHashMap;

		{
			{
				private _hex = _x;
				if !(_hex in _tested) then
				{
					_tested set [_hex, true];
					_hex params ["_q", "_r"];

					private _points = ["TestPoints", [_q, _r, _size, _flatTop]] call SAEF_SH_fnc_TerritoryHex;
					private _centre = _points select 12;
					private _inside = (_points findIf {
						private _point = _x;
						(_regions findIf { _point inArea _x }) < 0
					}) < 0;
					private _touchesAo = ((_points findIf {
						private _point = _x;
						(_aoAreas findIf { _point inArea _x }) >= 0
					}) >= 0) || { (_aoAreas findIf { ((_x select 0) distance2D _centre) < _innerRadius }) >= 0 };

					if (_inside && !_touchesAo) then
					{
						_owners set [_hex, [_sideIndex, -1] select (_hex in _owners)];
					};
				};
			} forEach (["Candidates", [_x, _size, _flatTop]] call SAEF_SH_fnc_TerritoryHex);
		} forEach _regions;
	} forEach (["Sides"] call SAEF_SH_fnc_Territory);

	private _hexes = [];
	{
		if (_y >= 0) then { _hexes pushBack [_x, _y] };
	} forEach _owners;
	_hexes
};

/*
	----------
	-- DRAW --
	----------

	Every client with a map. Hides the source markers and draws each hex as a local marker.
	_config is SAEF_SH_fnc_Territory's GetConfig array from the server.
*/
if (toUpper _type == "DRAW") exitWith
{
	if (!hasInterface) exitWith {};
	_params params ["_hexes", "_config"];
	_config params ["", "_size", "_flatTop", "_brush", "_varyAlpha"];

	["HideSourceMarkers"] call SAEF_SH_fnc_Territory;

	private _colours = (["Sides"] call SAEF_SH_fnc_Territory) apply { _x select 1 };
	{
		_x params ["_hex", "_sideIndex"];
		_hex params ["_q", "_r"];

		private _marker = createMarkerLocal [
			format ["saef_sh_territory_hex_%1_%2", _q, _r],
			["Centre", [_q, _r, _size, _flatTop]] call SAEF_SH_fnc_TerritoryHex
		];
		_marker setMarkerShapeLocal "ELLIPSE";
		_marker setMarkerSizeLocal [-_size, -_size];
		_marker setMarkerDirLocal (["Direction", [_flatTop]] call SAEF_SH_fnc_TerritoryHex);
		_marker setMarkerBrushLocal _brush;
		_marker setMarkerColorLocal (_colours select _sideIndex);
		_marker setMarkerAlphaLocal (["Alpha", [_q, _r, _varyAlpha]] call SAEF_SH_fnc_TerritoryHex);
	} forEach _hexes;
};

/*
	---------------
	-- DIRECTION --
	---------------

	Returns the marker direction for a hex: 30 for flat top, 0 for pointy top.
*/
if (toUpper _type == "DIRECTION") exitWith
{
	_params params ["_flatTop"];

	[0, 30] select _flatTop
};

/*
	-----------
	-- ALPHA --
	-----------

	Returns a hex's marker alpha. With _varyAlpha, one of three values picked by (q - r) mod 3, so no two
	touching hexes share an alpha; otherwise 0.6.
*/
if (toUpper _type == "ALPHA") exitWith
{
	_params params ["_q", "_r", "_varyAlpha"];

	if (!_varyAlpha) exitWith { 0.6 };
	[0.45, 0.6, 0.75] select ((((_q - _r) % 3) + 3) % 3)
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
