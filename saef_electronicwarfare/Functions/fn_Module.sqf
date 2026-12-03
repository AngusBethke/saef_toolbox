/**
	@namespace SAEF_EW
	@class Module
	@method SAEF_EW_fnc_Module
	@file fn_Module.sqf
	@summary Handles the EW Eden modules: reads the module's attributes and synced objects and sets the feature up

	@param object _logic The module
	@param array _units Units the module applies to
	@param bool _activated True when the module is activated (at start, or when a synced trigger fires)
**/

/*
	fn_Module.sqf

	Description:
		One handler for every EW module (config.cpp, CfgVehicles SAEF_ModuleEW*). Runs on the server and sets up the
		feature for the module's class:

			SAEF_ModuleEWDrones		a drone launch point (on a headless client if there is one)
			SAEF_ModuleEWJammer		each synced object becomes a jammer
			SAEF_ModuleEWAirDefence	synced radars and launchers (or objects named saef_ad_<name>_radar(_n) and
									saef_ad_<name>_launcher_<n>) become an air-defence site
			SAEF_ModuleEWStandOff	a stand-off strike support for a side
			SAEF_ModuleEWSignature	signature strikes, with the synced guns if any
			SAEF_ModuleEWArtillery	the synced guns fire on what their side's spotters find
			SAEF_ModuleEWResupply	a point players can call a resupply drone from
*/

params [["_logic", objNull, [objNull]], ["_units", [], [[]]], ["_activated", true, [true]]];

private _scriptTag = "SAEF_EW_fnc_Module";

if (!isServer || {is3DEN} || {!_activated}) exitWith {};

private _synced = (synchronizedObjects _logic) select { !(_x isKindOf "EmptyDetector") && {!(_x isKindOf "Logic")} };
private _side = ["Side", [_logic getVariable ["Side", "EAST"]]] call SAEF_EW_fnc_Core;
private _position = getPosASL _logic;

switch (typeOf _logic) do
{
	case "SAEF_ModuleEWDrones":
	{
		private _kind = _logic getVariable ["Kind", "FPV"];

		[["Start", [
			_kind,
			_side,
			_position,
			_logic getVariable ["Radius", 500],
			_logic getVariable ["Class", ""],
			_logic getVariable ["Fibre", false],
			_logic getVariable ["Tag", ""],
			_logic getVariable ["Stock", -1],
			_logic getVariable ["Interval", 120],
			_logic getVariable ["Activation", 2000]
		]], "SAEF_EW_fnc_Launcher", "call"] call RS_fnc_ExecScriptHandler;

		["Note", ["SKY", _kind]] call SAEF_EW_fnc_Briefing;
	};

	case "SAEF_ModuleEWJammer":
	{
		private _modes = [];
		if (_logic getVariable ["Drones", true]) then { _modes pushBack "DRONE"; };
		if (_logic getVariable ["Radio", false]) then { _modes pushBack "RADIO"; };
		if (_logic getVariable ["Gps", false]) then { _modes pushBack "GPS"; };

		if (_synced isEqualTo []) exitWith { [_scriptTag, 1, format ["Jammer module %1 has no synced object", _logic]] call RS_fnc_LoggingHelper; };

		{
			["Register", [
				_x, _side, _logic getVariable ["Radius", 0], _logic getVariable ["Active", true], _modes, _logic getVariable ["Toggle", true]
			]] call SAEF_EW_fnc_Jammer;
		} forEach _synced;

		if ("RADIO" in _modes) then
		{
			["Note", ["RADIO", "Enemy jammers cut radio range close to them. If your radio only gives static, you are near one."]] call SAEF_EW_fnc_Briefing;
		};
		if ("GPS" in _modes) then
		{
			["Note", ["GROUND", "Enemy jammers deny GPS nearby. Expect to lose your position on the map; bring a compass."]] call SAEF_EW_fnc_Briefing;
		};
	};

	case "SAEF_ModuleEWAirDefence":
	{
		private _name = _logic getVariable ["Name", "site"];
		private _radars = _synced select { (magazinesAllTurrets _x) isEqualTo [] };
		private _launchers = _synced select { (magazinesAllTurrets _x) isNotEqualTo [] };

		// Without synced objects, look the site up by name
		if (_synced isEqualTo []) then
		{
			private _single = missionNamespace getVariable [format ["saef_ad_%1_radar", _name], objNull];
			if (!isNull _single) then { _radars pushBack _single; };

			for "_i" from 1 to 9 do
			{
				private _radar = missionNamespace getVariable [format ["saef_ad_%1_radar_%2", _name, _i], objNull];
				if (!isNull _radar) then { _radars pushBack _radar; };

				private _launcher = missionNamespace getVariable [format ["saef_ad_%1_launcher_%2", _name, _i], objNull];
				if (!isNull _launcher) then { _launchers pushBack _launcher; };
			};
		};

		["Register", [
			_name, _radars, _launchers, _logic getVariable ["Radius", 0], _logic getVariable ["Height", 0], _side
		]] call SAEF_EW_fnc_AirDefence;
	};

	case "SAEF_ModuleEWStandOff":
	{
		["StandOffRegister", [
			_side,
			_logic getVariable ["Kind", "ROCKET"],
			_logic getVariable ["Uses", 2],
			_logic getVariable ["TimeOfFlight", 90],
			_logic getVariable ["Rounds", 4]
		]] call SAEF_EW_fnc_Strike;
	};

	case "SAEF_ModuleEWSignature":
	{
		["Register", [
			_side,
			_synced,
			_logic getVariable ["DirectionFinding", true],
			_logic getVariable ["Vehicles", true],
			_logic getVariable ["Kind", "ARTY"]
		]] call SAEF_EW_fnc_Signature;
	};

	case "SAEF_ModuleEWArtillery":
	{
		if (_synced isEqualTo []) exitWith { [_scriptTag, 1, format ["Artillery module %1 has no synced guns", _logic]] call RS_fnc_LoggingHelper; };

		["RegisterArtillery", [_synced, _logic getVariable ["Tag", ""], side group (_synced select 0)]] call SAEF_EW_fnc_Strike;
	};

	case "SAEF_ModuleEWResupply":
	{
		["ResupplyRegister", [
			_side,
			_logic getVariable ["Class", ""],
			_logic getVariable ["Crate", "Box_NATO_Ammo_F"],
			_logic getVariable ["Cooldown", 600],
			_position
		]] call SAEF_EW_fnc_PlayerDrone;
	};

	default
	{
		[_scriptTag, 2, format ["Unrecognised module [%1], nothing is being executed!", typeOf _logic]] call RS_fnc_LoggingHelper;
	};
};
