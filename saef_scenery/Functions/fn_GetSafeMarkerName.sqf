/*
	fn_GetSafeMarkerName.sqf

	Description:
		Gets a safe marker name
*/

params
[
	"_tag"
];

// Get our markers
private
[
	"_tagRelatedMarkers"
];

_tagRelatedMarkers = [];
{
	if ([_tag, _x] call BIS_fnc_InString) then
	{
		_tagRelatedMarkers pushBack _x;
	};
} forEach allMapMarkers;

// Variable setup
private
[
	"_markerName",
	"_markerCreated",
	"_counter"
];

_markerName = "";
_markerCreated = false;
_counter = 1;

while {!(_markerCreated)} do
{
	private
	[
		"_testMarker",
		"_testMarkerFound"
	];

	// Look for our marker
	_testMarker = toLower(format ["%1_%2", _tag, _counter]);

	_testMarkerFound = false;
	{
		if (_testMarker == toLower(_x)) exitWith
		{
			_testMarkerFound = true;
		};
	} forEach _tagRelatedMarkers;

	// If we don't find it then we can use this marker
	if (!_testMarkerFound) then
	{
		_markerName = _testMarker;
		_markerCreated = true;
	};

	_counter = _counter + 1;
};

// Return the safe marker name
_markerName