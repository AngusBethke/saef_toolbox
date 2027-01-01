/**
	@namespace RS
	@class RespawnLogic
	@method RS_fnc_RespawnLogic
	@file fn_RespawnLogic.sqf
	@summary RespawnLogic methods: MoveMarkers, PlaceUnit

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["MoveMarkers"] call RS_fnc_RespawnLogic;```
	@usage ```["PlaceUnit", [player]] call RS_fnc_RespawnLogic;```
**/

/*
	fn_RespawnLogic.sqf

	Description:
		Lets a mission maker place a respawn point exactly, height included, for example on a ship's deck or a roof.
		In Eden, put a game logic where players should respawn and name it after the respawn marker with "_logic"
		behind it: "respawn_logic" for the marker "respawn", "respawn_west_logic" for "respawn_west".
		Markers without a logic stay as they are. Framework missions run both methods by themselves.

	How to Call:
		[
			_type,		// The method: MoveMarkers, PlaceUnit
			_params		// (Optional) The method's parameters
		] call RS_fnc_RespawnLogic;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS RespawnLogic";

// Every respawn marker that has a logic: [[marker, logic], ...]
private _fnc_markersWithLogic =
{
	private _pairs = [];
	{
		private _logic = missionNamespace getVariable [format ["%1_logic", _x], objNull];
		if ((_logic isEqualType objNull) && {!isNull _logic}) then
		{
			_pairs pushBack [_x, _logic];
		};
	} forEach (allMapMarkers select { (toLower _x) find "respawn" == 0 });
	_pairs
};

/*
	-- MOVEMARKERS --
	Moves every respawn marker that has a logic to that logic.
*/
if (toUpper _type == "MOVEMARKERS") exitWith
{
	// Only the server should manage this, the markers are global
	if (!isServer) exitWith {};

	{
		_x params ["_marker", "_logic"];

		_marker setMarkerPos (ASLToAGL (getPosASL _logic));
		[_scriptTag, 3, ["Moved marker [%1] to its logic, %2 above sea level", _marker, (getPosASL _logic) select 2]] call RS_fnc_LoggingHelper;
	} forEach ([] call _fnc_markersWithLogic);
};

/*
	-- PLACEUNIT --
	Puts a unit that just respawned exactly on the logic, as the game may leave it on the ground or the sea below.
	A unit that respawned anywhere else (the mission moved the marker, or has other respawn points) stays there.
*/
if (toUpper _type == "PLACEUNIT") exitWith
{
	_params params ["_unit"];

	private _maxDistance = 20;
	private _closestLogic = objNull;
	{
		private _logic = _x select 1;
		private _distance = _unit distance2D _logic;
		if (_distance < _maxDistance) then
		{
			_closestLogic = _logic;
			_maxDistance = _distance;
		};
	} forEach ([] call _fnc_markersWithLogic);

	if (isNull _closestLogic) exitWith {};

	// Height above sea level: over water, setPosATL would count from the seabed
	_unit setPosASL (getPosASL _closestLogic);
};

[_scriptTag, 2, ["Unrecognised method [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
