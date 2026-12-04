/**
	@namespace RS_PLYR
	@class Players
	@method RS_PLYR_fnc_Players
	@file fn_Players.sqf
	@summary Players methods: GetClosest, GetClosestObject, GetTrue, GetMarkerNear

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["GetClosest", [...]] call RS_PLYR_fnc_Players;```
**/

/*
	fn_Players.sqf

	Description:
		Players methods. Each method keeps the code of the function it replaced (RS_PLYR_fnc_GetClosestPlayer, RS_PLYR_fnc_GetClosestPlayerObject, RS_PLYR_fnc_GetTruePlayers, RS_PLYR_fnc_GetMarkerNearPlayer); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: GetClosest, GetClosestObject, GetTrue, GetMarkerNear
			_params		// (Optional) The method's parameters
		] call RS_PLYR_fnc_Players;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_PLYR Players";

/*
	-- GETCLOSEST --
	Returns the closest player position within a given radius
	Was RS_PLYR_fnc_GetClosestPlayer.
*/
if (toUpper _type == "GETCLOSEST") exitWith
{
	_params call
	{
		private
		[
			"_closestPlayerPos",
			"_closestPlayer"
		];

		_closestPlayerPos = [0,0,0];

		// Get the closest player
		_closestPlayer = ["GetClosestObject", _this] call RS_PLYR_fnc_Players;

		if (!(isNull _closestPlayer)) then
		{
			_closestPlayerPos = getPos _closestPlayer;
		};

		// Returns closest player position within given radius
		_closestPlayerPos

		/*
			END
		*/
	};
};

/*
	-- GETCLOSESTOBJECT --
	Returns the closest player object
	Was RS_PLYR_fnc_GetClosestPlayerObject.
*/
if (toUpper _type == "GETCLOSESTOBJECT") exitWith
{
	_params call
	{
		params
		[
			"_pos",
			["_radius", 250],
			["_playerValidation", {true}]
		];

		private
		[
			"_closestPlayer",
			"_distance"
		];

		_closestPlayer = objNull;
		_distance = _radius;

		// Looks for Nearby Players
		{
			_x params ["_player"];

			// Confirm if we need to check this player
			private
			[
				"_check"
			];

			_check = [_player] call _playerValidation;

			if (_check) then
			{
				private
				[
					"_newDistance"
				];

				_newDistance = (_player distance _pos);
				if (_newDistance < _distance) then
				{
					_closestPlayer = _player;
					_distance = _newDistance;
				};
			};
		} forEach (["GetTrue", []] call RS_PLYR_fnc_Players);

		// Returns Closest Player Position Within Given Radius
		_closestPlayer

		/*
			END
		*/
	};
};

/*
	-- GETTRUE --
	Returns an array of "true" players
	Was RS_PLYR_fnc_GetTruePlayers.
*/
if (toUpper _type == "GETTRUE") exitWith
{
	_params call
	{
		params
		[
			["_includeDead", false],
			["_includeUnconcious", false]
		];

		private
		[
			"_params",
			"_players",
			"_truePlayers",
			"_validationCode"
		];

		_params = _this;
		_players = (allPlayers - (entities "HeadlessClient_F"));
		_truePlayers = [];

		_validationCode = {
			params
			[
				"_unit",
				["_includeDead", false],
				["_includeUnconcious", false]
			];

			private
			[
				"_success"
			];

			_success = true;

			if (!_includeDead) then
			{
				if (!(alive _unit)) then
				{
					_success = false;
				};
			};

			if (!_includeUnconcious) then
			{
				if (_unit getVariable ["ACE_isUnconscious", false]) then
				{
					_success = false;
				};
			};

			// Return Success
			_success
		};

		{
			if ((toLower (typeOf _x)) != "virtualspectator_f") then
			{
				private
				[
					"_tParams"
				];

				_tParams = [_x] + _params;

				// If unit passes validation, return them
				if (_tParams call _validationCode) then
				{
					_truePlayers pushBack _x;
				};
			};
		} forEach _players;

		// Return the array of true players
		_truePlayers
	};
};

/*
	-- GETMARKERNEAR --
	Locates a marker within certain thresholds based on a given tag
	Was RS_PLYR_fnc_GetMarkerNearPlayer.
*/
if (toUpper _type == "GETMARKERNEAR") exitWith
{
	_params call
	{
		params
		[
			"_markerTag"
			,["_maxSearchDistance", 1000]
			,["_playerDistanceThreshold", 250]
			,["_useMarkerFilter", false]
		];

		private
		[
			"_markers"
			,"_hkMarkers"
			,"_possibleSpawnMarkers"
			,"_spawnMarkers"
			,"_marker"
		];

		// Check if any markers with the tag exist on the map
		_markers = allMapMarkers;
		_hkMarkers = [];

		{
			if ([_markerTag, _x] call BIS_fnc_inString) then
			{
				_hkMarkers = _hkMarkers + [_x];
			};
		} forEach _markers;

		if (_hkMarkers isEqualTo []) exitWith
		{
			["RS_PLYR_fnc_Players (GetMarkerNear)", 2, (format ["No Markers on Map with tag [%1]!", _markerTag])] call RS_fnc_LoggingHelper;

			// Return an empty string
			""
		};

		// Check for markers within the max search distance
		_possibleSpawnMarkers = [];

		{
			private _closePlayer = ["GetClosest", [(markerPos [_x, true]), _maxSearchDistance]] call RS_PLYR_fnc_Players;
			if !(_closePlayer isEqualTo [0,0,0]) then
			{
				_possibleSpawnMarkers = _possibleSpawnMarkers + [_x];
			};
		} forEach _hkMarkers;

		if (_possibleSpawnMarkers isEqualTo []) exitWith
		{
			["RS_PLYR_fnc_Players (GetMarkerNear)", 2, (format ["No Nearby Markers on Map with tag [%1]!", _markerTag])] call RS_fnc_LoggingHelper;

			// Return an empty string
			""
		};

		// If we have any of those markers make sure they are further away than the player threshold
		_spawnMarkers = [];

		{
			_closePlayer = ["GetClosest", [(markerPos [_x, true]), _playerDistanceThreshold]] call RS_PLYR_fnc_Players;
			if (_closePlayer isEqualTo [0,0,0]) then
			{
				_spawnMarkers = _spawnMarkers + [_x];
			};
		} forEach _possibleSpawnMarkers;

		if (_spawnMarkers isEqualTo []) exitWith
		{
			["RS_PLYR_fnc_Players (GetMarkerNear)", 2, (format ["Players are too close to the Markers on Map with tag [%1]!", _markerTag])] call RS_fnc_LoggingHelper;

			// Return an empty string
			""
		};

		// If we use the marker filter
		if (_useMarkerFilter) then
		{
			private
			[
				"_filteredMarkers"
			];

			_filteredMarkers = [];

			// Check all the markers to see if any are currently locked
			{
				private
				[
					"_markerVariable"
				];

				_markerVariable = (format ["SAEF_PLYR_MarkerLocked_%1", _x]);

				if (!(missionNamespace getVariable [_markerVariable, false])) then
				{
					_filteredMarkers pushBack _x;
				};
			} forEach _spawnMarkers;

			// If any aren't locked, use them
			if (!(_filteredMarkers isEqualTo [])) then
			{
				_spawnMarkers = _filteredMarkers;
			};
		};

		// If we have some markers after all the tests, then grab a random one
		_marker = selectRandom _spawnMarkers;

		// Ensure that we lock the markers, then release the lock after 30 seconds
		if (_useMarkerFilter) then
		{
			private
			[
				"_markerVariable"
			];

			_markerVariable = (format ["SAEF_PLYR_MarkerLocked_%1", _marker]);

			missionNamespace setVariable [_markerVariable, true, true];

			[_markerVariable] spawn {
				params
				[
					"_markerVariable"
				];

				sleep 30;

				missionNamespace setVariable [_markerVariable, nil, true];
			};
		};

		// Return the Marker
		_marker
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
