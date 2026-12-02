/**
	@namespace SAEF_RIFT
	@class Dimension
	@method SAEF_RIFT_fnc_Dimension
	@file fn_Dimension.sqf
	@summary Which dimension things are in: Register, ApplyObject, ApplyAll, IsVisibleTo, Flicker, Sides, SetSide

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Register", [_riftBeing]] call SAEF_RIFT_fnc_Dimension;``` (server)
**/

/*
	fn_Dimension.sqf

	Description:
		Keeps rift objects in the Rift.

		Visibility: the server registers each rift object (or being) once; every client, late joiners included,
		gets one call per object (its JIP entry is keyed to the object, so it goes when the object is deleted)
		and hides the object unless its own player is inside the Rift or is Zeus. Objects registered after a
		player switched are hidden or shown straight away, without anyone switching again.

		Targeting: rift beings are on SAEF_RIFT_BeingSide (default resistance), friendly to every side except
		SAEF_RIFT_PlayerSide (default civilian), the side a player's group takes while inside the Rift. So
		beings only engage players who are in the Rift. Spawn rift beings in groups of the being side and
		register them.

	How to Call:
		["Register", [_object]] call SAEF_RIFT_fnc_Dimension;	// server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_RIFT_fnc_Dimension";

/*
	-- REGISTER --
	Server: puts an object or unit in the Rift, for every client now and every client that joins later.
*/
if (toUpper _type == "REGISTER") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (!isServer) exitWith
	{
		[_scriptTag, 1, "Register must run on the server"] call RS_fnc_LoggingHelper;
	};

	if (isNull _object) exitWith {};

	_object setVariable ["SAEF_RIFT_Object", true, true];
	["ApplyObject", [_object]] remoteExecCall ["SAEF_RIFT_fnc_Dimension", 0, _object];
};

/*
	-- ISVISIBLETO --
	Local: whether rift objects are visible to this machine's player (inside the Rift, or Zeus).
*/
if (toUpper _type == "ISVISIBLETO") exitWith
{
	(player getVariable ["SAEF_RIFT_State", "OUTSIDE"]) == "INSIDE" || {!isNull (getAssignedCuratorLogic player)}
};

/*
	-- APPLYOBJECT --
	Local: remembers a rift object and hides or shows it for this machine's player.
*/
if (toUpper _type == "APPLYOBJECT") exitWith
{
	_params params [["_object", objNull, [objNull]]];

	if (!hasInterface || {isNull _object}) exitWith {};

	private _objects = missionNamespace getVariable ["SAEF_RIFT_LocalObjects", []];
	_objects pushBackUnique _object;
	missionNamespace setVariable ["SAEF_RIFT_LocalObjects", _objects];

	if (_object != player) then
	{
		_object hideObject !(["IsVisibleTo"] call SAEF_RIFT_fnc_Dimension);
	};
};

/*
	-- APPLYALL --
	Local: hides or shows every rift object, and every other player inside the Rift, for this machine's player.
	Run after this player switches, and when the player joins.
*/
if (toUpper _type == "APPLYALL") exitWith
{
	if (!hasInterface) exitWith {};

	private _visible = ["IsVisibleTo"] call SAEF_RIFT_fnc_Dimension;

	private _objects = (missionNamespace getVariable ["SAEF_RIFT_LocalObjects", []]) select { !isNull _x };
	missionNamespace setVariable ["SAEF_RIFT_LocalObjects", _objects];

	{
		if (_x != player) then { _x hideObject !_visible; };
	} forEach _objects;

	// Players: those inside the Rift are seen only from inside it (and by Zeus)
	{
		if (_x != player) then
		{
			_x hideObject ((((_x getVariable ["SAEF_RIFT_State", "OUTSIDE"]) == "INSIDE")) && !_visible);
		};
	} forEach allPlayers;
};

/*
	-- FLICKER --
	Local (spawned): another player switched dimension; flicker them out of (or into) view for this player.
*/
if (toUpper _type == "FLICKER") exitWith
{
	_params params [["_unit", objNull, [objNull]], ["_state", "OUTSIDE", [""]]];

	if (!hasInterface || {isNull _unit} || {_unit == player}) exitWith {};

	private _hide = (_state == "INSIDE") && !(["IsVisibleTo"] call SAEF_RIFT_fnc_Dimension);
	if ((isObjectHidden _unit) isEqualTo _hide) exitWith {};

	for "_i" from 1 to 5 do
	{
		_unit hideObject !_hide;
		sleep (_i / 10);
		_unit hideObject _hide;
		sleep (_i / 10);
	};

	_unit hideObject _hide;
};

/*
	-- SIDES --
	Server: rift beings are friendly to every side except the side players take inside the Rift.
*/
if (toUpper _type == "SIDES") exitWith
{
	if (!isServer) exitWith {};

	private _beingSide = missionNamespace getVariable ["SAEF_RIFT_BeingSide", resistance];
	private _playerSide = missionNamespace getVariable ["SAEF_RIFT_PlayerSide", civilian];

	{
		if ((_x != _beingSide) && (_x != _playerSide)) then
		{
			_beingSide setFriend [_x, 1];
			_x setFriend [_beingSide, 1];
		};
	} forEach [west, east, resistance, civilian];

	_beingSide setFriend [_playerSide, 0];
	_playerSide setFriend [_beingSide, 0];

	[_scriptTag, 0, ["Rift beings are %1, players inside the Rift are %2", _beingSide, _playerSide]] call RS_fnc_LoggingHelper;
};

/*
	-- SETSIDE --
	Local: while inside the Rift the player is in a group of SAEF_RIFT_PlayerSide (the side rift beings fight);
	on the way out they rejoin the group they came from.
*/
if (toUpper _type == "SETSIDE") exitWith
{
	_params params [["_target", "INSIDE", [""]]];

	if (_target == "INSIDE") then
	{
		if ((side (group player)) == (missionNamespace getVariable ["SAEF_RIFT_PlayerSide", civilian])) exitWith {};

		player setVariable ["SAEF_RIFT_HomeGroup", group player];
		player setVariable ["SAEF_RIFT_HomeSide", side (group player)];

		[player] joinSilent (createGroup [(missionNamespace getVariable ["SAEF_RIFT_PlayerSide", civilian]), true]);
	}
	else
	{
		private _home = player getVariable ["SAEF_RIFT_HomeGroup", grpNull];
		if (isNull _home) then
		{
			_home = createGroup [(player getVariable ["SAEF_RIFT_HomeSide", west]), true];
		};

		[player] joinSilent _home;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
