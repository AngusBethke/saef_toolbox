/**
	@namespace SAEF_EW
	@class Strike
	@method SAEF_EW_fnc_Strike
	@file fn_Strike.sqf
	@summary Strikes: Init, Salvo, Round, Warning, Fire, RegisterArtillery, Spotted, StandOffRegister, StandOffActions, StandOffAim, StandOffCancel, StandOffFire

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Salvo", [_targetASL, "ROCKET", 4, 40, west]] call SAEF_EW_fnc_Strike;``` (server)
**/

/*
	fn_Strike.sqf

	Description:
		Everything that lands on a position:

		- Salvo: virtual rounds of artillery, rockets, glide bombs or cruise missiles. Rockets (when
		  SAEF_EW_InterceptRockets is on), glide bombs and cruise missiles are watched by enemy counter-missile batteries
		  (SAEF_EW_fnc_AirDefence), so they can be shot down.
		- Drone-spotted artillery (D2): real guns that fire on whatever their side's spotters find.
		- Warning and Fire: what signature strikes (SAEF_EW_fnc_Signature) use. The first strikes land safely around the
		  players, the way ambient strikes do (SAEF_AC_fnc_Artillery), and the real ones follow.
		- Stand-off strike support (F3): players call a strike from the "Drones and fires" self-action by clicking the
		  map. It lands after its time of flight, and enemy air defence can intercept it.

		Strikes run on the server.

	How to Call:
		["Salvo", [_targetASL, _kind, _rounds, _spread, _side]] call SAEF_EW_fnc_Strike;		// server
		["RegisterArtillery", [_guns, _tag, _side]] call SAEF_EW_fnc_Strike;					// server
		["StandOffRegister", [_side, _kind, _uses, _timeOfFlight, _rounds]] call SAEF_EW_fnc_Strike;	// server
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Strike";

/*
	-- INIT --
	Server: listens for spotter reports.
*/
if (toUpper _type == "INIT") exitWith
{
	["SAEF_EW_DroneSpotted", {
		if (isServer) then { ["Spotted", _this] call SAEF_EW_fnc_Strike; };
	}] call CBA_fnc_addEventHandler;
};

/*
	-- SALVO --
	Server: fires the rounds of a kind at a position ("ARTY", "ROCKET", "GLIDE" or "CRUISE"), about 1.5 seconds apart,
	each landing within the spread.
*/
if (toUpper _type == "SALVO") exitWith
{
	_params params
	[
		["_target", [0, 0, 0], [[]]],
		["_kind", "ARTY", [""]],
		["_rounds", 4, [0]],
		["_spread", 40, [0]],
		["_side", west, [west]]
	];

	for "_i" from 0 to (_rounds - 1) do
	{
		private _aim = ["Offset", [_target, random _spread, random 360]] call SAEF_EW_fnc_Drone;

		[{
			["Round", _this] call SAEF_EW_fnc_Strike;
		}, [_aim, toUpper _kind, _side], _i * 1.5] call CBA_fnc_waitAndExecute;
	};

	[
		_scriptTag,
		3,
		["Salvo of %1 %2 at %3 for %4", _rounds, _kind, mapGridPosition (ASLToAGL _target), _side]
	] call RS_fnc_LoggingHelper;
};

/*
	-- ROUND --
	Server: one round of a salvo, from where that weapon would come from, guided onto the position.
*/
if (toUpper _type == "ROUND") exitWith
{
	_params params ["_aim", "_kind", "_side"];

	private _bearing = random 360;

	switch (_kind) do
	{
		case "ROCKET":
		{
			private _from = (["Offset", [_aim, 1500, _bearing]] call SAEF_EW_fnc_Drone) vectorAdd [0, 0, 1500];
			private _round = ["Missile", [
				SAEF_EW_RocketAmmo,
				_from,
				_from vectorFromTo _aim,
				300,
				_aim
			]] call SAEF_EW_fnc_Guidance;
			if (SAEF_EW_InterceptRockets) then { ["Watch", [_round, 1500, _side]] call SAEF_EW_fnc_AirDefence; };
		};

		case "GLIDE":
		{
			private _from = (["Offset", [_aim, 2000, _bearing]] call SAEF_EW_fnc_Drone) vectorAdd [0, 0, 1500];
			private _round = ["Missile", [
				SAEF_EW_BombAmmo,
				_from,
				_from vectorFromTo _aim,
				200,
				_aim,
				60
			]] call SAEF_EW_fnc_Guidance;
			["Watch", [_round, 2000, _side]] call SAEF_EW_fnc_AirDefence;
		};

		case "CRUISE":
		{
			// High enough to clear the hills on the way in if it has to be steered
			private _from = (["Offset", [_aim, 4000, _bearing]] call SAEF_EW_fnc_Drone) vectorAdd [0, 0, 600];
			private _round = ["Missile", [
				SAEF_EW_CruiseAmmo,
				_from,
				_from vectorFromTo _aim,
				250,
				_aim,
				60
			]] call SAEF_EW_fnc_Guidance;
			["Watch", [_round, 1000, _side]] call SAEF_EW_fnc_AirDefence;
		};

		default
		{
			// A shell falling from high above, the way the engine's virtual fire support does it
			private _from = _aim vectorAdd [0, 0, 600 + random 200];
			private _shell = createVehicle [SAEF_EW_ArtilleryAmmo, ASLToAGL _from, [], 0, "CAN_COLLIDE"];
			_shell setPosASL _from;
			_shell setVectorDirAndUp [[0, 0, -1], [0, 1, 0]];
			_shell setVelocity [0, 0, -150];
		};
	};
};

/*
	-- WARNING --
	Server: a strike that lands safely around the players near the position, so they learn what drew it. Uses the
	guns when they can fire, virtual artillery otherwise.
*/
if (toUpper _type == "WARNING") exitWith
{
	_params params ["_position", "_side", ["_guns", []]];

	private _players = (["Players"] call SAEF_EW_fnc_Core) select {
		((_x distance2D _position) < 300) && {["Hostile", [_side, side group _x]] call SAEF_EW_fnc_Core}
	};
	if (_players isEqualTo []) exitWith {};

	// Rings of points around each player, kept only where no player is close (as ambient strikes do)
	private _distance = 100 + random 50;
	private _ring = [];
	{
		private _player = _x;
		for "_heading" from 0 to 315 step 45 do
		{
			_ring pushBack (ASLToAGL (["Offset", [getPosASL _player, _distance, _heading]] call SAEF_EW_fnc_Drone));
		};
	} forEach _players;

	private _safe = ["GetSafePositionsFromUnsafe", [_distance, _ring, _players]] call SAEF_AC_fnc_Helpers;
	if (_safe isEqualTo []) exitWith {};

	private _positions = [];
	for "_i" from 1 to (2 min (count _safe)) do
	{
		private _pick = selectRandom _safe;
		_safe = _safe - [_pick];
		_positions pushBack _pick;
	};

	if (_guns isNotEqualTo [] && {["GunsCanFire", [_guns]] call SAEF_AC_fnc_Artillery}) exitWith
	{
		[_guns, _positions, 1, "explosive", 0, true] spawn SAEF_AI_fnc_PhysicalArtillery;
	};

	{
		["Salvo", [AGLToASL _x, "ARTY", 1, 0, _side]] call SAEF_EW_fnc_Strike;
	} forEach _positions;
};

/*
	-- FIRE --
	Server: a real strike on the position, from the guns when they can fire, or a salvo of the kind otherwise.
*/
if (toUpper _type == "FIRE") exitWith
{
	_params params ["_position", "_side", ["_guns", []], ["_kind", "ARTY"]];

	if (_guns isNotEqualTo [] && {["GunsCanFire", [_guns]] call SAEF_AC_fnc_Artillery}) exitWith
	{
		[_guns, [ASLToAGL _position], 3, "explosive", 30, true] spawn SAEF_AI_fnc_PhysicalArtillery;
	};

	["Salvo", [_position, _kind, 4, 40, _side]] call SAEF_EW_fnc_Strike;
};

/*
	-- REGISTERARTILLERY --
	Server: guns that fire on what their side's spotters find. A tag limits them to spotters with the same tag.
*/
if (toUpper _type == "REGISTERARTILLERY") exitWith
{
	_params params [["_guns", [], [[]]], ["_tag", "", [""]], ["_side", sideUnknown, [west]]];

	_guns = _guns select { !isNull _x };
	if (_guns isEqualTo []) exitWith { [_scriptTag, 1, "RegisterArtillery: no guns given"] call RS_fnc_LoggingHelper; };
	if (_side == sideUnknown) then { _side = side group (_guns select 0); };

	private _batteries = missionNamespace getVariable ["SAEF_EW_SpottedArtillery", []];
	_batteries pushBack [_guns, _tag, _side, 0];
	missionNamespace setVariable ["SAEF_EW_SpottedArtillery", _batteries];

	["Track", [
		_guns,
		"Enemy artillery",
		"Enemy guns are firing on whatever their drones spot. Silence them.",
		_side
	]] call SAEF_EW_fnc_Tasks;

	[
		_scriptTag,
		3,
		["Registered %1 drone-spotted guns for %2 (tag [%3])", count _guns, _side, _tag]
	] call RS_fnc_LoggingHelper;
};

/*
	-- SPOTTED --
	Server: a spotter found a player. Guns of the spotter's side (and tag) that are ready fire on the position, and
	the position counts as detected for signature strikes.
*/
if (toUpper _type == "SPOTTED") exitWith
{
	_params params ["_position", "_side", "_target", ["_tag", ""]];

	["MarkDetected", [_position]] call SAEF_EW_fnc_Signature;

	{
		_x params ["_guns", "_gunTag", "_gunSide", "_readyAt"];

		if (
			(_gunSide == _side)
			&& {(_gunTag == "") || {_gunTag == _tag}}
			&& {time > _readyAt}
			&& {(_guns findIf { alive _x }) > -1}
			&& {["GunsCanFire", [_guns select { alive _x }]] call SAEF_AC_fnc_Artillery}
		) then
		{
			_x set [3, time + 60];
			[_guns select { alive _x }, [ASLToAGL _position], 2, "explosive", 50, true] spawn SAEF_AI_fnc_PhysicalArtillery;
			[
				_scriptTag,
				3,
				["Spotted artillery firing at %1", mapGridPosition (ASLToAGL _position)]
			] call RS_fnc_LoggingHelper;
		};
	} forEach (missionNamespace getVariable ["SAEF_EW_SpottedArtillery", []]);
};

/*
	-- STANDOFFREGISTER --
	Server: gives a side a stand-off strike support with a number of uses.
*/
if (toUpper _type == "STANDOFFREGISTER") exitWith
{
	_params params
	[
		["_side", west, [west]],
		["_kind", "ROCKET", [""]],
		["_uses", 2, [0]],
		["_timeOfFlight", 90, [0]],
		["_rounds", 4, [0]]
	];

	if (!isServer) exitWith { ["StandOffRegister", _params] remoteExecCall ["SAEF_EW_fnc_Strike", 2]; };

	private _supports = missionNamespace getVariable ["SAEF_EW_StandOff", []];
	_supports pushBack [count _supports, _side, toUpper _kind, _uses, _timeOfFlight, _rounds];
	missionNamespace setVariable ["SAEF_EW_StandOff", _supports, true];
};

/*
	-- STANDOFFACTIONS --
	Player: "Stand-off strike" under the "Drones and fires" self-action, with one entry per support of the player's
	side that has uses left.
*/
if (toUpper _type == "STANDOFFACTIONS") exitWith
{
	private _action = ["SAEF_EW_StandOff", "Stand-off strike", "", {}, {
		((missionNamespace getVariable ["SAEF_EW_StandOff", []]) findIf {
			((_x select 1) == side group player) && {(_x select 3) > 0}
		}) > -1
	}, {
		private _names = createHashMapFromArray [["ROCKET", "Rockets"], ["GLIDE", "Glide bomb"], ["CRUISE", "Cruise missile"]];
		private _children = [];
		{
			_x params ["_id", "_side", "_kind", "_uses"];
			if (_side == side group player && {_uses > 0}) then
			{
				private _child = [format ["SAEF_EW_StandOff_%1", _id], format [
					"%1 (%2 left)",
					_names getOrDefault [_kind, _kind],
					_uses
				], "",
					{ params ["", "", "_actionParams"]; _actionParams params ["_id"]; ["StandOffAim", [_id]] call SAEF_EW_fnc_Strike; },
					{ true }, {}, [_id]
				] call ace_interact_menu_fnc_createAction;
				_children pushBack [_child, [], player];
			};
		} forEach (missionNamespace getVariable ["SAEF_EW_StandOff", []]);
		_children
	}] call ace_interact_menu_fnc_createAction;

	[player, 1, ["ACE_SelfActions", "SAEF_EW_Actions"], _action, true] call ace_interact_menu_fnc_addActionToObject;
};

/*
	-- STANDOFFAIM --
	Player: opens the map; the next click aims the strike. Closing the map without a click cancels it, and aiming
	again replaces an aim that is still open.
*/
if (toUpper _type == "STANDOFFAIM") exitWith
{
	_params params ["_id"];

	["StandOffCancel"] call SAEF_EW_fnc_Strike;

	openMap true;
	["Click the map to aim the strike"] call CBA_fnc_notify;

	private _click = addMissionEventHandler ["MapSingleClick", {
		params ["", "_position"];
		_thisArgs params ["_id"];

		["StandOffCancel"] call SAEF_EW_fnc_Strike;
		openMap false;

		["StandOffFire", [
			_id,
			AGLToASL [_position select 0, _position select 1, 0],
			player
		]] remoteExecCall ["SAEF_EW_fnc_Strike", 2];
	}, [_id]];

	private _close = addMissionEventHandler ["Map", {
		params ["_mapIsOpened"];
		if (!_mapIsOpened) then { ["StandOffCancel"] call SAEF_EW_fnc_Strike; };
	}];

	missionNamespace setVariable ["SAEF_EW_StandOffAim", [_click, _close]];
};

/*
	-- STANDOFFCANCEL --
	Player: removes the handlers of an open aim, if there is one.
*/
if (toUpper _type == "STANDOFFCANCEL") exitWith
{
	(missionNamespace getVariable ["SAEF_EW_StandOffAim", []]) params [["_click", -1], ["_close", -1]];
	missionNamespace setVariable ["SAEF_EW_StandOffAim", nil];

	if (_click >= 0) then { removeMissionEventHandler ["MapSingleClick", _click]; };
	if (_close >= 0) then { removeMissionEventHandler ["Map", _close]; };
};

/*
	-- STANDOFFFIRE --
	Server: uses one of the support's strikes on the position. The caller's group hears the time of flight.
*/
if (toUpper _type == "STANDOFFFIRE") exitWith
{
	_params params ["_id", "_position", "_caller"];

	private _supports = missionNamespace getVariable ["SAEF_EW_StandOff", []];
	private _index = _supports findIf { (_x select 0) == _id };
	if (_index < 0) exitWith {};

	(_supports select _index) params ["", "_side", "_kind", "_uses", "_timeOfFlight", "_rounds"];
	if ((side group _caller) != _side) exitWith {};
	if (_uses <= 0) exitWith { ["Notify", ["No strikes left", _caller]] call SAEF_EW_fnc_Core; };

	(_supports select _index) set [3, _uses - 1];
	missionNamespace setVariable ["SAEF_EW_StandOff", _supports, true];

	["Notify", [format ["Rounds away, time of flight %1 seconds", round _timeOfFlight], group _caller]] call SAEF_EW_fnc_Core;

	[{
		["Salvo", _this] call SAEF_EW_fnc_Strike;
	}, [_position, _kind, _rounds, 40, _side], _timeOfFlight] call CBA_fnc_waitAndExecute;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
