/**
	@namespace RS_ST
	@class StatTracker
	@method RS_ST_fnc_StatTracker
	@file fn_StatTracker.sqf
	@summary StatTracker methods: Deaths, Players

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Deaths", [...]] call RS_ST_fnc_StatTracker;```
**/

/*
	fn_StatTracker.sqf

	Description:
		StatTracker methods. Each method keeps the code of the function it replaced (RS_ST_fnc_TrackDeaths, RS_ST_fnc_TrackPlayers); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Deaths, Players
			_params		// (Optional) The method's parameters
		] call RS_ST_fnc_StatTracker;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_ST StatTracker";

/*
	-- DEATHS --
	If a player is killed, increase the casualty counter
	Was RS_ST_fnc_TrackDeaths.
*/
if (toUpper _type == "DEATHS") exitWith
{
	_params call
	{
		_deathHandlerId = addMissionEventHandler ["EntityKilled", 
		{
			// Get Basic Parameters
			params ["_killed", "_killer", "_instigator"];

			// Log the stat if "_killed" is a player
			if (isPlayer _killed) then
			{
				_casCount = missionNamespace getVariable "ST_Casualties";
				_casCount = _casCount + 1;
				missionNamespace setVariable ["ST_Casualties", _casCount, true];

				// For now to make sure it does indeed get logged
				["Info", ["OnDeath"]] call RS_ST_fnc_StatLog;
			};

			// Check if this unit is a civilian
			_civilian = (([getNumber (configfile >> "CfgVehicles" >> typeOf _killed >> "side")] call BIS_fnc_sideType) == CIVILIAN);

			// Fix for ACE - Still buggy, counter arbitrarily stops at 7
			_killer = if (isNull _killer) then 
					{
						_killed getVariable ["ace_medical_lastDamageSource", _killer];
					} 
					else 
					{ 
						_killer
					};

			// If the AI isn't friendly, and was killed by a player track the kill
			if (!(_civilian) && ((isPlayer _killer) && (!isPlayer _killed))) then
			{
				_killCount = missionNamespace getVariable "ST_KillCount";
				_killCount = _killCount + 1;
				missionNamespace setVariable ["ST_KillCount", _killCount, true];
			};
	
			// If the AI is civilian, and was killed by a player track the kill
			if (_civilian && ((isPlayer _killer) && (!isPlayer _killed))) then
			{
				_civKillCount = missionNamespace getVariable "ST_CivKillCount";
				_civKillCount = _civKillCount + 1;
				missionNamespace setVariable ["ST_CivKillCount", _civKillCount, true];
			};
	
			// If a player was killed by another player, track the kill
			if ((isPlayer _killer) && (isPlayer _killed)) then
			{
				_ffCount = missionNamespace getVariable "ST_FriendlyFire";
				_ffCount = _ffCount + 1;
				missionNamespace setVariable ["ST_FriendlyFire", _ffCount, true];
			};
		}];

		/*
			END
		*/
	};
};

/*
	-- PLAYERS --
	Log players who have joined the server, with their names and UID
	Was RS_ST_fnc_TrackPlayers.
*/
if (toUpper _type == "PLAYERS") exitWith
{
	_params call
	{
		_playerHandlerId = addMissionEventHandler ["PlayerConnected",
		{
			// Get Basic Parameters
			params ["_id", "_uid", "_name", "_jip", "_owner"];

			// Get UIDs
			_uidArray = missionNamespace getVariable "ST_TrackUIDs";
			_playerNew = true;

			// Make sure the player doesn't already exist
			{
				if (_uid == _x) then
				{
					_playerNew = false;
				};
			} forEach _uidArray;
	
			// Make sure the connected client isn't the server
			if (_id == 2) then
			{
				_playerNew = false;
			};

			// Make sure the connected client isn't the headless client or the virtual spectator
			if ((["headlessclient", _name] call BIS_fnc_InString) || (["waypoint machine", _name] call BIS_fnc_InString)) then
			{
				_playerNew = false;
			};
	
			if (_playerNew) then
			{
				// Add the UID to the UID Array
				["ST_TrackUIDs", _uid] call RS_ST_fnc_Incrementer;
		
				// Increase the Total Player Count
				["ST_TotalPlayerCount", 1, true] call RS_ST_fnc_Incrementer;
		
				// Add Player Name to the Array of Joined Players
				_jsonAttendee = ["BuildItems", [["ArmaName", _name], ["ArmaUID", _uid]]] call SAEF_LOG_fnc_JsonLogger;
				["ST_MissionAttendees", _jsonAttendee] call RS_ST_fnc_Incrementer;
			};
		}];

		while {missionNamespace getVariable ["ST_TrackPlayers", false]} do
		{
			sleep 120;

			{
				private
				[
					"_player",
					"_uid",
					"_name",
					"_jsonAttendee",
					"_uidArray",
					"_playerArray"
				];

				_player = _x;
				_uid = getPlayerUID _player;
				_name = name _player;
				_jsonAttendee = ["BuildItems", [["ArmaName", _name], ["ArmaUID", _uid]]] call SAEF_LOG_fnc_JsonLogger;

				_uidArray = missionNamespace getVariable ["ST_TrackUIDs", []];
				_playerArray = missionNamespace getVariable ["ST_MissionAttendees", []];

				if (!(_uid in _uidArray)) then
				{
					// Add the UID to the UID Array
					["ST_TrackUIDs", _uid] call RS_ST_fnc_Incrementer;
				};

				if (!(_jsonAttendee in _playerArray)) then
				{
					// Add Player Name to the Array of Joined Players
					["ST_MissionAttendees", _jsonAttendee] call RS_ST_fnc_Incrementer;
				};
		
				if (!(_uid in _uidArray) && !(_jsonAttendee in _playerArray)) then
				{
					// Increase the Total Player Count
					["ST_TotalPlayerCount", 1, true] call RS_ST_fnc_Incrementer;
				};
		
			} forEach (["GetTrue", [true, true]] call RS_PLYR_fnc_Players);

			private
			[
				"_uidFullArray"
			];

			_uidFullArray = missionNamespace getVariable "ST_TrackUIDs";
			_totalPlayerCount = missionNamespace getVariable "ST_TotalPlayerCount";

			if (_totalPlayerCount != (count _uidFullArray)) then
			{
				missionNamespace setVariable ["ST_TotalPlayerCount", (count _uidFullArray), true];
			};
		};

		/*
			END
		*/
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
