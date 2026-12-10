/**
	@namespace SAEF_AAR
	@class Entity
	@method SAEF_AAR_fnc_Entity
	@file fn_Entity.sqf
	@summary Entity methods: Id, Register, Tracked, Kind, Side, Name, At

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```private _id = ["Id", [_unit]] call SAEF_AAR_fnc_Entity;```
**/

/*
	fn_Entity.sqf

	Description:
		Gives every unit and vehicle the replay sees a small number, written once as an "ent" record, so position
		frames and events stay short. Players also carry their UID (kept on the server, never written to the replay)
		so the attendance can count their kills and deaths. Server only.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Entity";

/*
	-- ID --
	The entity's number, registering it first if it is new; -1 for nothing
*/
if (toUpper _type == "ID") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (isNull _object) exitWith { -1 };

	private _id = _object getVariable ["SAEF_AAR_Id", -1];
	if (_id >= 0) exitWith { _id };

	["Register", [_object]] call SAEF_AAR_fnc_Entity
};

/*
	-- REGISTER --
	Numbers a new entity, writes its "ent" record and adds it to the sampled list; returns its number
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	private _id = missionNamespace getVariable ["SAEF_AAR_NextId", 0];
	missionNamespace setVariable ["SAEF_AAR_NextId", _id + 1];
	_object setVariable ["SAEF_AAR_Id", _id];

	private _side = ["Side", [_object]] call SAEF_AAR_fnc_Entity;
	_object setVariable ["SAEF_AAR_Side", _side];

	private _isPlayer = isPlayer _object;
	private _record = createHashMapFromArray [
		["k", "ent"],
		["id", _id],
		["kind", ["Kind", [_object]] call SAEF_AAR_fnc_Entity],
		["side", _side],
		["class", typeOf _object],
		["name", ["Name", [_object]] call SAEF_AAR_fnc_Entity],
		["player", _isPlayer]
	];

	if (_object isKindOf "CAManBase") then
	{
		_record set ["group", groupId group _object];
	};

	if (_isPlayer) then
	{
		private _uid = getPlayerUID _object;
		_object setVariable ["SAEF_AAR_Uid", _uid];
		["LinkEntity", [_uid, _id, name _object]] call SAEF_AAR_fnc_Attendance;
	};

	["Write", [_record]] call SAEF_AAR_fnc_Recorder;

	if (["Tracked", [_object]] call SAEF_AAR_fnc_Entity) then
	{
		// [object, id, x, y, heading, flags, vehicle id]; the impossible x makes the first sample write
		(missionNamespace getVariable "SAEF_AAR_Sampled") pushBack [_object, _id, -1e6, 0, 0, -1, -1];
	};

	_id
};

/*
	-- TRACKED --
	Whether the sampler follows this entity: everything, or with Track AI off only players and their vehicles
*/
if (toUpper _type == "TRACKED") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (missionNamespace getVariable ["SAEF_AAR_TrackAI", true]) exitWith { true };

	isPlayer _object || {(crew _object) findIf { isPlayer _x } >= 0}
};

/*
	-- KIND --
	What the viewer draws: man, car, tank, heli, plane, ship, static or other
*/
if (toUpper _type == "KIND") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	private _kinds = [
		["CAManBase", "man"],
		["StaticWeapon", "static"],
		["Tank", "tank"],
		["Car", "car"],
		["Helicopter", "heli"],
		["Plane", "plane"],
		["Ship", "ship"]
	];

	private _match = _kinds findIf { _object isKindOf (_x # 0) };
	if (_match < 0) exitWith { "other" };

	(_kinds # _match) # 1
};

/*
	-- SIDE --
	west, east, guer, civ or empty, from the unit's group (a vehicle's from its config)
*/
if (toUpper _type == "SIDE") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	private _side = if (_object isKindOf "CAManBase") then { side group _object } else
	{
		[getNumber (configOf _object >> "side")] call BIS_fnc_sideType
	};

	switch (_side) do
	{
		case west: { "west" };
		case east: { "east" };
		case independent: { "guer" };
		case civilian: { "civ" };
		default { "empty" };
	}
};

/*
	-- NAME --
	A player's name; for anything else the class's display name (AI get no made-up names in the replay)
*/
if (toUpper _type == "NAME") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (isPlayer _object) exitWith { name _object };

	getText (configOf _object >> "displayName")
};

/*
	-- AT --
	Where something is, as [x, y] rounded to the metre
*/
if (toUpper _type == "AT") exitWith
{
	_params params [["_position", [0, 0, 0], [objNull, []]]];

	if (_position isEqualType objNull) then
	{
		_position = getPosASL _position;
	};

	[round (_position # 0), round (_position # 1)]
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
