/*
	fn_AddObjectsToRoad.sqf

	Description:
		Adds given object types to roads

	Example:
		[
			(getPos player),
			2000,
			[
				"Land_Wreck_Skodovka_F", "Land_Wreck_Truck_F", "Land_Wreck_Offroad_F", "Land_Wreck_Offroad2_F",
				"Land_Wreck_UAZ_F", "Land_Wreck_Truck_dropside_F", "hiluxWreck", "datsun01Wreck", "datsun02Wreck"
			]
		] call SAEF_SH_fnc_AddObjectsToRoad;
*/

// This should only execute server side
if (!isServer) exitWith {};

params
[
	"_position",
	"_radius",
	"_objectTypes",
	["_includeClutter", true]
];

// Fetch all the positions for object placement
private
[
	"_roadSegments"
];

_roadSegments = [_position, _radius] call SAEF_SH_fnc_GetRoadPlacementPositions;

private
[
	"_parentLayer",
	"_objectLayer",
	"_clutterLayer"
];

if (!(_roadSegments isEqualTo []) && is3DEN) then
{
	_parentLayer = -1 add3DENLayer "Road Population #1";
	_objectLayer = _parentLayer add3DENLayer "Objects";
	_clutterLayer = _parentLayer add3DENLayer "Clutter";
};

// Create all the objects
private
[
	"_createdObjects"
];

_createdObjects = [];

{
	private
	[
		"_roadSegmentPositions"
	];

	_roadSegmentPositions = _x;

	{
		_x params
		[
			"_position",
			"_direction"
		];
		
		private
		[
			"_objectClassname"
		];

		_objectClassname = (selectRandom _objectTypes);

		if (!((_position findEmptyPosition [0, 0, _objectClassname]) isEqualTo [])) then
		{
			private
			[
				"_object"
			];

			if (is3DEN) then
			{
				_object = create3DENEntity ["Object", _objectClassname, _position, true];
			}
			else
			{
				_object = createVehicle [_objectClassname, _position, [], 0, "NONE"];
			};

			private
			[
				"_objectDir",
				"_newVehiclePos"
			];

			_objectDir = ((_direction - 10) + (random 10));

			if (selectRandom [true, false]) then
			{
				_newVehiclePos = (_object getRelPos [1.5, (random 5)]);
			}
			else
			{
				_newVehiclePos = (_object getRelPos [1.5, (180 + (random 5))]);
			};

			// Initial Position Adjustment
			_object setDir _objectDir;
			_object setPos _newVehiclePos;
			_object setVectorUp (surfaceNormal (position _object));

			// Ensure object is placed on the ground
			_object setPosATL [((getPosATL _object) select 0), ((getPosATL _object) select 1), 0];

			if (is3DEN) then
			{
				((_object get3DENAttribute "rotation") select 0) params
				[
					"_pitch",
					"_roll",
					"_yaw"
				];

				set3DENAttributes 
				[
					[[_object], "rotation", [_pitch, _roll, (getDir _object)]],
					[[_object], "position", (getPosATL _object)]
				];
			};
			
			_createdObjects pushBack _object;

			if (is3DEN) then
			{
				_object set3DENLayer _objectLayer;
			};

			// Create garbage object
			if (_includeClutter) then
			{
				private
				[
					"_clutter"
				];

				if (is3DEN) then
				{
					_clutter = create3DENEntity ["Object", "Land_garbage_square5_F", _newVehiclePos, true];
				}
				else
				{
					_clutter = createVehicle ["Land_garbage_square5_F", _newVehiclePos, [], 0, "NONE"];
				};

				private
				[
					"_clutterDir",
					"_clutterPos"
				];

				_clutterDir = (random 360);
				_clutterPos = (_clutter getRelPos [0.33, (random 360)]);

				// Initial Position Adjustment
				_clutter setPos _clutterPos;
				_clutter setDir _clutterDir;
				_clutter setVectorUp (surfaceNormal (position _clutter));

				// Ensure object is placed on the ground
				_clutter setPosATL [((getPosATL _clutter) select 0), ((getPosATL _clutter) select 1), 0];

				if (is3DEN) then
				{
					((_clutter get3DENAttribute "rotation") select 0) params
					[
						"_pitch",
						"_roll",
						"_yaw"
					];

					set3DENAttributes 
					[
						[[_clutter], "rotation", [_pitch, _roll, (getDir _clutter)]],
						[[_clutter], "position", (getPosATL _clutter)]
					];
				};
				
				_createdObjects pushBack _clutter;

				if (is3DEN) then
				{
					_clutter set3DENLayer _clutterLayer;
				};
			};
		};

	} forEach _roadSegmentPositions;

} forEach _roadSegments;

if (!(_createdObjects isEqualTo [])) then
{
	if (!is3DEN) then
	{
		// Add all created objects to zeus
		{
			_x addCuratorEditableObjects [_createdObjects, true];
		} count allCurators;
	};
};