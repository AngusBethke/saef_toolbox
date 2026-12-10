/**
	@namespace SAEF_AAR
	@class Sampler
	@method SAEF_AAR_fnc_Sampler
	@file fn_Sampler.sqf
	@summary Sampler methods: Start, Tick, Candidates

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Start"] call SAEF_AAR_fnc_Sampler;```
**/

/*
	fn_Sampler.sqf

	Description:
		Samples positions for the replay every SAEF_AAR_SampleSeconds (default 1 s). A frame ("pos" record) holds only
		the entities that moved at least 2 m, turned at least 15 degrees or changed state since they were last written,
		as [id, x, y, heading, flags] (flags: 1 = unconscious). Men inside a vehicle are not sampled: "in" and "out"
		records say which vehicle they ride, and the viewer draws them with it. Server only.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Sampler";

/*
	-- START --
	Samples now (time 0, which also registers everything) and then on a timer
*/
if (toUpper _type == "START") exitWith
{
	["Tick"] call SAEF_AAR_fnc_Sampler;

	[{
		params ["", "_handle"];

		if (["Ended"] call SAEF_AAR_fnc_Recorder) exitWith
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
		};

		["Tick"] call SAEF_AAR_fnc_Sampler;
	}, missionNamespace getVariable ["SAEF_AAR_SampleSeconds", 1]] call CBA_fnc_addPerFrameHandler;
};

/*
	-- TICK --
	Registers new entities, then writes one frame of everything that moved
*/
if (toUpper _type == "TICK") exitWith
{
	{
		["Id", [_x]] call SAEF_AAR_fnc_Entity;
	} forEach (["Candidates"] call SAEF_AAR_fnc_Sampler);

	private _sampled = missionNamespace getVariable ["SAEF_AAR_Sampled", []];
	private _frame = [];
	private _gone = [];

	{
		_x params ["_object", "_id", "_lastX", "_lastY", "_lastHeading", "_lastFlags", "_lastVehicle"];

		if (isNull _object) then
		{
			_gone pushBack _forEachIndex;
			["Write", [createHashMapFromArray [["k", "gone"], ["id", _id]]]] call SAEF_AAR_fnc_Recorder;
			continue;
		};

		private _vehicle = objectParent _object;
		private _vehicleId = if (isNull _vehicle) then { -1 } else { ["Id", [_vehicle]] call SAEF_AAR_fnc_Entity };
		if (_vehicleId != _lastVehicle) then
		{
			if (_lastVehicle >= 0) then
			{
				["Write", [createHashMapFromArray [["k", "out"], ["id", _id], ["veh", _lastVehicle]]]] call SAEF_AAR_fnc_Recorder;
			};

			if (_vehicleId >= 0) then
			{
				["Write", [createHashMapFromArray [
					["k", "in"],
					["id", _id],
					["veh", _vehicleId],
					["seat", toLower ((assignedVehicleRole _object) param [0, "cargo"])]
				]]] call SAEF_AAR_fnc_Recorder;
			};

			_x set [6, _vehicleId];
			_x set [2, -1e6];		// write the position again on the way out
		};

		if (_vehicleId >= 0) then { continue };

		private _position = getPosASL _object;
		private _heading = getDir _object;
		private _flags = [0, 1] select (lifeState _object == "INCAPACITATED");

		if !([_position, _heading, _flags, _lastX, _lastY, _lastHeading, _lastFlags] call
		{
			params ["_position", "_heading", "_flags", "_lastX", "_lastY", "_lastHeading", "_lastFlags"];
			private _dx = (_position # 0) - _lastX;
			private _dy = (_position # 1) - _lastY;
			(_dx * _dx + _dy * _dy) >= 4 || {abs (((_heading - _lastHeading + 540) mod 360) - 180) >= 15} || {_flags != _lastFlags}
		}) then { continue };

		_frame pushBack [_id, round (_position # 0), round (_position # 1), round _heading, _flags];
		_x set [2, _position # 0];
		_x set [3, _position # 1];
		_x set [4, _heading];
		_x set [5, _flags];
	} forEach _sampled;

	reverse _gone;
	{
		_sampled deleteAt _x;
	} forEach _gone;

	if (_frame isNotEqualTo []) then
	{
		["Write", [createHashMapFromArray [["k", "pos"], ["p", _frame]]]] call SAEF_AAR_fnc_Recorder;
	};
};

/*
	-- CANDIDATES --
	Everything the replay should show: all units and vehicles, or with Track AI off players and their vehicles
*/
if (toUpper _type == "CANDIDATES") exitWith
{
	private _vehicles = vehicles select { _x isKindOf "AllVehicles" && !(_x isKindOf "ParachuteBase") };

	if (missionNamespace getVariable ["SAEF_AAR_TrackAI", true]) exitWith
	{
		allUnits + _vehicles
	};

	private _players = allPlayers select { !(_x isKindOf "HeadlessClient_F") };
	_players + (_vehicles select { (crew _x) findIf { isPlayer _x } >= 0 })
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
