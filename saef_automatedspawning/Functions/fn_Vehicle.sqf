/*
	fn_Vehicle.sqf

	Description:
		Handles functionality related to vehicles
*/

params
[
	"_type",
	["_params", []]
];

/*
	---------------------------
	-- GETSAFESPAWNPOSITIONS --
	---------------------------

	Gets a safe spawn positions for a vehicle
*/
if (toUpper(_type) == "GETSAFESPAWNPOSITIONS") exitWith
{
	_params params
	[
		"_position",
		"_radius",
		["_target", []]
	];

	// Default the target
	if (_target isEqualTo []) then
	{
		_target = _position;
	};

	private _roads = ["GetRoadPositions", [_position, _radius, _target]] call SAEF_AS_fnc_Vehicle;

	// TODO - Perhaps think about evaluating these road segments as safe places to spawn objects

	// Return all the viable road segments
	_roads
};

/*
	----------------------
	-- GETROADPOSITIONS --
	----------------------

	Gets road positions
*/
if (toUpper(_type) == "GETROADPOSITIONS") exitWith
{
	_params params
	[
		"_position",
		"_radius",
		"_target"
	];

	private _roads = _position nearRoads _radius;
	private _roadSegments = [];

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

		// Bearings (getDir), not getRelDir, which is relative to the road object's own facing. The road's bearing
		// comes from its own ends, so it doesn't depend on where the road object sits on the segment.
		private _direction = ["GetRoadDirection", [(_begPos getDir _endPos), (_road getDir _target)]] call SAEF_AS_fnc_Vehicle;
		private _roadPosition = getPosATL _road;

		// Pushback the road segment
		_roadSegments pushBack (_roadPosition + [_direction]);
	} forEach _roads;

	// Return the Road Segments
	_roadSegments
};

/*
	----------------------
	-- GETROADDIRECTION --
	----------------------

	Gets road direction
*/
if (toUpper(_type) == "GETROADDIRECTION") exitWith
{
	_params params
	[
		"_directionRoadFront",
		"_directionTarget"
	];

	private _directionRoadBack = (_directionRoadFront + 180) mod 360;

	private _differenceToFrontDirection = ["GetDirectionDifference", [_directionTarget, _directionRoadFront]] call SAEF_AS_fnc_Vehicle;
	private _differenceToBackDirection = ["GetDirectionDifference", [_directionTarget, _directionRoadBack]] call SAEF_AS_fnc_Vehicle;

	// Return the direction of travel along the road that points closer to the target
	[_directionRoadFront, _directionRoadBack] select (_differenceToBackDirection < _differenceToFrontDirection)
};

/*
	----------------------------
	-- GETDIRECTIONDIFFERENCE --
	----------------------------

	The smallest angle between two bearings, 0 to 180 (350 and 10 are 20 apart)
*/
if (toUpper(_type) == "GETDIRECTIONDIFFERENCE") exitWith
{
	_params params
	[
		"_directionTarget",
		"_directionRoad"
	];

	abs ((((_directionTarget - _directionRoad) + 540) mod 360) - 180)
};

// Log warning if type is not recognised
["SAEF_AS_fnc_Vehicle", 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;