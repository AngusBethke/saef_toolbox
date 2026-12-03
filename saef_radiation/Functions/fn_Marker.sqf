/**
	@namespace RS_Radiation
	@class Marker
	@method RS_Radiation_fnc_Marker
	@file fn_Marker.sqf
	@summary Marker methods: Handler, AceAction

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["Handler", [...]] call RS_Radiation_fnc_Marker;```
**/

/*
	fn_Marker.sqf

	Description:
		Marker methods. Each method keeps the code of the function it replaced (RS_Radiation_fnc_MarkerHandler, RS_Radiation_fnc_MarkerAceAction); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: Handler, AceAction
			_params		// (Optional) The method's parameters
		] call RS_Radiation_fnc_Marker;
*/

params ["_type", ["_params", []]];

private _scriptTag = "RS_Radiation Marker";

/*
	-- HANDLER --
	Handles the showing/hiding of radiation zone markers
	Was RS_Radiation_fnc_MarkerHandler.
*/
if (toUpper _type == "HANDLER") exitWith
{
	_params call
	{
		params
		[
			"_unit"
			,"_radMarkerList"
			,"_size"
		];

		private
		[
			 "_markerList"
		];

		_markerList = [];

		{
			_pos = markerPos _x;
			_mArr = _x splitString "_";

			_useSize = _size;
			if ((count _mArr) == 4) then
			{
				_useSize = parseNumber (_mArr select 2);
			};

			// Get the Position and Marker Name
			_sanMarkName = ((_x splitString "_") joinString "-");
			for "_i" from 1 to 3 do
			{
				_markerName = format ["%1-RadiationMarker_%2_%3", _sanMarkName, _forEachIndex, _i];

				// Spawn the Marker with Parameters
				_marker = createMarkerLocal [_markerName, _pos];
				_markerName setMarkerAlphaLocal 0;
				_markerName setMarkerShapeLocal "ELLIPSE";
				_markerName setMarkerSizeLocal [ceil(_useSize * (_i / 3)), ceil(_useSize * (_i / 3))];

				switch _i do
				{
					case 1:
					{
						_markerName setMarkerColorLocal "colorOPFOR";
					};
					case 2:
					{
						_markerName setMarkerColorLocal "ColorOrange";
					};
					default 
					{
						_markerName setMarkerColorLocal "ColorYellow";
					};
				};

				_markerName setMarkerDirLocal random(360);
				_markerName setMarkerBrushLocal "Cubism";

				// Add Marker to List of Markers to Clean Up
				_markerList pushBack _markerName;
			};
		} forEach _radMarkerList;

		// Add the controller for the markers
		["AceAction", []] call RS_Radiation_fnc_Marker;

		// Log load to server
		["MarkerHandler", 3, (format ["Handler started with parameters: %1", [_unit, "RS_RadiationZone_Run_RadiationMarkerHandler"]]), true] call RS_fnc_LoggingHelper;

		// Loop Controller for the Markers
		_control = !(_unit getVariable ["RS_RadiationZone_ShowMarkers", false]);
		while {_unit getVariable ["RS_RadiationZone_Run_RadiationMarkerHandler", false]} do
		{
			// Make sure we don't do the marker check every time
			if !(_control isEqualTo (_unit getVariable ["RS_RadiationZone_ShowMarkers", false])) then
			{
				_control = (_unit getVariable ["RS_RadiationZone_ShowMarkers", false]);
		
				if (_unit getVariable ["RS_RadiationZone_ShowMarkers", false]) then
				{
					{
						_marker = _x;
				
						if ((markerAlpha _marker) == 0) then
						{
							// Derive some information about the marker
							_mArr = _marker splitString "-";
							_mArr = _mArr - [(_mArr select ((count _mArr) - 1))];
							_mMarker = _mArr joinString "_";
					
							_useSize = _size;
							if ((count _mArr) == 4) then
							{
								_useSize = parseNumber (_mArr select 2);
							};
					
							// Show the marker
							_marker setMarkerAlphaLocal 0.25;
						};
					} forEach _markerList;
				}
				else
				{
					{
						_marker = _x;
				
						if ((markerAlpha _marker) != 0) then
						{
							// Hide the marker
							_marker setMarkerAlphaLocal 0;
						};
					} forEach _markerList;
				};
			};
	
			sleep 5;
		};
	};
};

/*
	-- ACEACTION --
	Adds an ace interaction to show and hide the radiation markers
	Was RS_Radiation_fnc_MarkerAceAction.
*/
if (toUpper _type == "ACEACTION") exitWith
{
	_params call
	{
		_action = ["toggle_rad_markers","Toggle Radiation Markers","saef_radiation\Images\rad_icon.paa",
			{
				if (!(player getVariable ["RS_RadiationZone_ShowMarkers", false])) then
				{
					player setVariable ["RS_RadiationZone_ShowMarkers", true, true];
				}
				else
				{
					player setVariable ["RS_RadiationZone_ShowMarkers", false, true];
				};
			}, 
			{visibleMap}
		] call ace_interact_menu_fnc_createAction;

		// Add the action to the Player
		[player, 1, ["ACE_SelfActions"], _action, true] call ace_interact_menu_fnc_addActionToObject;

		hint "Radiation Map Available";
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
