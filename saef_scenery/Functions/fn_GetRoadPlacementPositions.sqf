/*
	fn_GetRoadPlacementPositions.sqf

	Description:
		Gets placement positions for placement on roads

	Example:
		[
			(getPos player),
			300
		] call SAEF_SH_fnc_GetRoadPlacementPositions;
*/

params
[
	"_position",
	"_radius"
];

private
[
	"_roads",
	"_roadSegments"
];

_roads = _position nearRoads _radius;
_roadSegments = [];

{
	// Get the road's information
	_x params ["_road"];

	(getRoadInfo _road) params
	[
		"_mapType", 
		"_width", 
		"_isPedestrian", 
		"_texture", 
		"_textureEnd", 
		"_material", 
		"_begPos", 
		"_endPos", 
		"_isBridge"
	];

	// Basic Calculations
	private
	[
		"_direction",
		"_length",
		"_countToEnd",
		"_countToStart",
		"_halfWidth"
	];

	_direction = _road getRelDir _endPos;
	_length = _begPos distance _endPos;
	_countToEnd = 0;
	_countToStart = 0;
	_halfWidth = 0.5 + (_width / 8);

	// Determine how many extra sections can be added
	private
	[
		"_tCTE",
		"_tCTS"
	];

	_tCTS = (_road distance _begPos) - 10;
	_tCTE = (_road distance _endPos) - 10;

	if (_tCTE > 0) then
	{
		_countToEnd = floor (_tCTE / 10);
	};

	if (_tCTS > 0) then
	{
		_countToStart = floor (_tCTS / 10);
	};

	// Get positions for vehicles
	private
	[
		"_rightOfCenter",
		"_leftOfCenter"
	];

	_rightOfCenter = _road getRelPos [_halfWidth, (_direction + 90)];
	_leftOfCenter = _road getRelPos [_halfWidth, (_direction + 270)];

	// Hand our road segment positions back
	private
	[
		"_tempSegments"
	];

	_tempSegments = [];
	_tempSegments pushBack [_rightOfCenter, _direction];
	_tempSegments pushBack [_leftOfCenter, (_direction + 180)];

	for "_i" from 1 to _countToEnd do
	{
		private
		[
			"_tLngt",
			"_tWdth",
			"_tDist",
			"_tAngl"
		];

		_tLngt = (10 * _i);
		_tWdth = _halfWidth;
		_tDist = sqrt ((_tLngt * _tLngt) + (_tWdth * _tWdth));
		_tAngl = asin (_halfWidth / _tDist);

		private
		[
			"_tRightPos",
			"_tLeftPos"
		];

		_tRightPos = _road getRelPos [_tDist, (_direction + _tAngl)];
		_tLeftPos = _road getRelPos [_tDist, (_direction - _tAngl)];

		// Pushback into our road segments
		if (isOnRoad _tRightPos) then
		{
			_tempSegments pushBack [_tRightPos, _direction];
		};

		if (isOnRoad _tLeftPos) then
		{ 
			_tempSegments pushBack [_tLeftPos, (_direction + 180)];
		};
	};

	for "_i" from 1 to _countToStart do
	{
		private
		[
			"_tLngt",
			"_tWdth",
			"_tDist",
			"_tAngl"
		];

		_tLngt = (10 * _i);
		_tWdth = _halfWidth;
		_tDist = sqrt ((_tLngt * _tLngt) + (_tWdth * _tWdth));
		_tAngl = asin (_halfWidth / _tDist);

		private
		[
			"_tRightPos",
			"_tLeftPos"
		];

		_tRightPos = _road getRelPos [_tDist, ((_direction + 180) - _tAngl)];
		_tLeftPos = _road getRelPos [_tDist, ((_direction + 180) + _tAngl)];

		// Pushback into our road segments
		if (isOnRoad _tRightPos) then
		{
			_tempSegments pushBack [_tRightPos, _direction];
		};

		if (isOnRoad _tLeftPos) then
		{ 
			_tempSegments pushBack [_tLeftPos, (_direction + 180)];
		};
	};

	_roadSegments pushBack _tempSegments;

} forEach _roads;

// Return the Road Segments
_roadSegments