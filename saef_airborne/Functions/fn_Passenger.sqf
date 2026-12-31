/**
	@namespace SAEF_ABN
	@class Passenger
	@method SAEF_ABN_fnc_Passenger
	@file fn_Passenger.sqf
	@summary Passenger methods (on the player's machine): Board, Stand, Jump, Land, Flak, Misdrop, Reset, Notify

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["Board", [_aircraft, ["June 6th, 1944", true, true, true]]] remoteExec ["SAEF_ABN_fnc_Passenger", _unit];```
**/

/*
	fn_Passenger.sqf

	Description:
		What a player does on a flight, run on their own machine. The server's flight sends each step:
		Board when a seat is booked, Stand at the red light, Jump at the green. How they jump follows the
		aircraft's SAEF_ABN_JumpStyle: EJECT (parachute backpack) or STATICLINE (IFA3 static line).

	How to Call:
		[
			_type,		// The method: Board, Stand, Jump, Land, Flak, Misdrop, Reset, Notify
			_params		// (Optional) The method's parameters
		] remoteExec ["SAEF_ABN_fnc_Passenger", _unit];
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF ABN Passenger";

/*
	-- BOARD --
	Fades to black, moves the player aboard and fades back in. Gives EJECT jumpers their parachute. Frees the
	seat on the server if the player can't be moved aboard. Must be spawned (remoteExec does).
*/
if (toUpper _type == "BOARD") exitWith
{
	_params params
	[
		["_aircraft", objNull, [objNull]],
		["_options", [], [[]]]
	];
	_options params
	[
		["_screenText", "", [""]],
		["_hideHud", false, [false]],
		["_flak", false, [false]],
		["_misdrop", false, [false]]
	];

	if (!hasInterface) exitWith {};

	titleCut ["", "BLACK OUT", 2];
	sleep 2;
	titleCut ["", "BLACK FADED", 999];

	if (_screenText != "") then
	{
		private _text = format ["<t font='PuristaBold' size='1.5' align='center'>%1</t>", _screenText];
		[_text, 0, 0.35, 5, -1, 0, 3011] spawn BIS_fnc_dynamicText;
	};

	if ((_aircraft getVariable ["SAEF_ABN_JumpStyle", "EJECT"]) == "EJECT") then
	{
		// Keep the player's backpack on their chest (Backpack On Chest) and give them the parachute
		if (!isNil "zade_boc_fnc_actionOnChest") then
		{
			[player] call zade_boc_fnc_actionOnChest;
		};
		player addBackpack (["Profile", [typeOf _aircraft, "parachute"]] call SAEF_ABN_fnc_Aircraft);
	};

	// A player in a vehicle can't be moved into another
	moveOut player;

	private _tries = 0;
	while { ((vehicle player) != _aircraft) && {_tries < 10} && {alive _aircraft} } do
	{
		player moveInCargo _aircraft;
		_tries = _tries + 1;
		sleep 1;
	};

	if ((vehicle player) != _aircraft) exitWith
	{
		[_scriptTag, 1, ["Could not move [%1] into [%2]", player, _aircraft]] call RS_fnc_LoggingHelper;
		["Leave", [_aircraft getVariable ["SAEF_ABN_FlightId", ""], player]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2];

		// Take the parachute back, and put their own backpack back on
		if ((_aircraft getVariable ["SAEF_ABN_JumpStyle", "EJECT"]) == "EJECT") then
		{
			removeBackpack player;
			if (!isNil "zade_boc_fnc_actionOnBack") then
			{
				[player] call zade_boc_fnc_actionOnBack;
			};
		};

		titleCut ["", "BLACK IN", 2];
		hint "Unable to board the aircraft, please try again.";
	};

	player allowDamage false;
	player setVariable ["SAEF_ABN_Flight", [_hideHud, _misdrop]];

	if (_hideHud) then
	{
		player setVariable ["SAEF_ABN_Hud", shownHUD];
		showHUD (shownHUD apply { false });
	};

	if (_flak) then
	{
		["Flak", [player]] spawn SAEF_ABN_fnc_Passenger;
	};

	// However the player leaves (the jump, an early exit after the red light, a reset), they land
	[_aircraft, _hideHud] spawn
	{
		params ["_aircraft", "_hideHud"];
		waitUntil {
			sleep 0.5;
			(!alive player) || {(vehicle player) != _aircraft}
		};
		["Land", [_hideHud]] call SAEF_ABN_fnc_Passenger;
	};

	sleep ([1, 5] select (_screenText != ""));
	titleCut ["", "BLACK IN", 2];
};

/*
	-- STAND --
	Red light. Static-line jumpers stand up in the aircraft, the first of them at the jump master's place.
*/
if (toUpper _type == "STAND") exitWith
{
	_params params [["_aircraft", objNull, [objNull]], ["_isJumpMaster", false, [false]]];

	if ((_aircraft getVariable ["SAEF_ABN_JumpStyle", "EJECT"]) != "STATICLINE") exitWith {};

	private _cargoIndex = _aircraft getCargoIndex player;
	player setVariable ["LIB_UnitCargoIndexPlane", _cargoIndex];

	private _turret = if (_isJumpMaster) then
	{
		[_aircraft getVariable "LIB_JumpMasterTurretIndex"]
	}
	else
	{
		// The standing places count down from the jump master, less the jump master's and the door's
		[(_aircraft getVariable "LIB_JumpMasterTurretIndex") - 2 - _cargoIndex]
	};

	player setVariable ["LIB_UnitTurretPlane", _turret];
	[_aircraft, [_turret, false]] remoteExec ["lockTurret", _aircraft];
	player action ["moveToTurret", _aircraft, _turret];
	[_aircraft, [_cargoIndex, true]] remoteExec ["lockCargo", _aircraft];
	player setVariable ["LIB_IsUnitStanding", true];

	[_scriptTag, 3, ["[%1] standing at turret %2 in [%3]", player, _turret, _aircraft]] call RS_fnc_LoggingHelper;
};

/*
	-- JUMP --
	Green light. The player leaves the aircraft by its jump style (Board's watcher then runs Land). Must be
	spawned (remoteExec does).
*/
if (toUpper _type == "JUMP") exitWith
{
	_params params [["_aircraft", objNull, [objNull]]];

	if ((vehicle player) != _aircraft) exitWith {};

	(player getVariable ["SAEF_ABN_Flight", [false, false]]) params ["", "_misdrop"];

	if ((_aircraft getVariable ["SAEF_ABN_JumpStyle", "EJECT"]) == "STATICLINE") then
	{
		// To the door, then IFA3's static line
		private _standingTurret = player getVariable ["LIB_UnitTurretPlane", []];
		private _doorTurret = [_aircraft getVariable "LIB_DoorTurretIndex"];

		player setVariable ["LIB_UnitTurretPlane", _doorTurret];
		[_aircraft, [_doorTurret, false]] remoteExec ["lockTurret", _aircraft];
		player action ["moveToTurret", _aircraft, _doorTurret];

		if !(_standingTurret isEqualTo []) then
		{
			[_aircraft, [_standingTurret, true]] remoteExec ["lockTurret", _aircraft];
		};

		sleep 4;
		[_aircraft, player] spawn LIB_fnc_deployStaticLine;
	}
	else
	{
		player action ["EJECT", _aircraft];

		private _timeout = time + 5;
		waitUntil {
			sleep 0.1;
			((vehicle player) != _aircraft) || {time > _timeout}
		};

		// Eject can fail (a locked seat, a busy animation): get the player out regardless
		if ((vehicle player) == _aircraft) then
		{
			moveOut player;
		};

		// Only once out: with the player still aboard this orders them to get out, and the pilot goes to land for it
		unassignVehicle player;

		sleep 2;
		player action ["OpenParachute", player];
	};

	if (_misdrop) then
	{
		["Misdrop", [player]] spawn SAEF_ABN_fnc_Passenger;
	};
};

/*
	-- LAND --
	Runs once the player is out of the aircraft: gives back damage, then waits until they are on their feet
	(on the ground, a roof or in the water) to give back the HUD. Must be spawned.
*/
if (toUpper _type == "LAND") exitWith
{
	_params params [["_hideHud", false, [false]]];

	if (isNil {player getVariable "SAEF_ABN_Flight"}) exitWith {};

	sleep 3;
	player allowDamage true;

	waitUntil {
		sleep 0.5;
		(!alive player)
			|| {((vehicle player) == player) && {(isTouchingGround player) || {surfaceIsWater (getPosASL player)}}}
	};

	if (_hideHud) then
	{
		showHUD (player getVariable ["SAEF_ABN_Hud", shownHUD]);
	};

	player setVariable ["SAEF_ABN_Flight", nil];
};

/*
	-- FLAK --
	Local flak bursts around the unit while it is more than 100 m up. Must be spawned.
*/
if (toUpper _type == "FLAK") exitWith
{
	_params params [["_unit", objNull, [objNull]]];

	private _minimumHeight = 100;

	waitUntil {
		sleep 5;
		(!alive _unit) || {((getPosATL _unit) select 2) > _minimumHeight}
	};

	while { (alive _unit) && {((getPosATL _unit) select 2) > _minimumHeight} } do
	{
		(getPosATL _unit) params ["_posX", "_posY", "_posZ"];
		private _burst =
		[
			_posX + (selectRandom [1, -1]) * (15 + random 35),
			_posY + (selectRandom [1, -1]) * (15 + random 35),
			_posZ + 15 - random 30
		];

		"SmallSecondary" createVehicleLocal _burst;
		sleep (0.5 + random 5);
	};
};

/*
	-- MISDROP --
	The jump costs the unit its map, its compass or its rifle, or nothing if they're lucky.
*/
if (toUpper _type == "MISDROP") exitWith
{
	_params params [["_unit", objNull, [objNull]]];

	sleep 3;

	private _loss = selectRandom
	[
		"map", "map", "map", "map", "none", "compass", "compass", "compass", "compass", "primaryWeapon"
	];

	switch (_loss) do
	{
		case "map":
		{
			_unit unlinkItem "ItemMap";
			_unit removeItem "ItemMap";
		};
		case "compass":
		{
			_unit unlinkItem "ItemCompass";
			_unit removeItem "ItemCompass";
		};
		case "primaryWeapon":
		{
			_unit removeWeapon (primaryWeapon _unit);
		};
	};
};

/*
	-- RESET --
	Something went wrong with the aircraft: back to the respawn to try again.
*/
if (toUpper _type == "RESET") exitWith
{
	if (!hasInterface) exitWith {};

	private _sideMarker = format ["respawn_%1", side group player];
	private _marker = (allMapMarkers select { toLower _x == toLower _sideMarker }) param [0, "respawn"];

	moveOut player;
	// Height above sea level: over water, setPosATL would count from the seabed and drown a player sent back to a ship
	player setPosASL (AGLToASL (markerPos [_marker, true]));
	player allowDamage true;

	if (((player getVariable ["SAEF_ABN_Flight", [false]]) param [0, false]) isEqualTo true) then
	{
		showHUD (player getVariable ["SAEF_ABN_Hud", shownHUD]);
	};
	player setVariable ["SAEF_ABN_Flight", nil];

	hint "Something went wrong with the aircraft! Please try again.";
};

/*
	-- NOTIFY --
	Tells the player why their request didn't go ahead.
*/
if (toUpper _type == "NOTIFY") exitWith
{
	_params params [["_text", "", [""]]];

	if (hasInterface) then
	{
		hint _text;
	};
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
