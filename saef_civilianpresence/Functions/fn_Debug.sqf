/**
	@namespace SAEF_CIVP
	@class Debug
	@method SAEF_CIVP_fnc_Debug
	@file fn_Debug.sqf
	@summary Civilian presence debugging: DrawTowns, LogStatus

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["LogStatus"] call SAEF_CIVP_fnc_Debug;```
**/

/*
	fn_Debug.sqf

	Description:
		Only does anything when the Civilian Presence module's Debug box is ticked.

			DrawTowns	server: a map marker for every town's area, with its name and threat level, coloured
						by threat (purple 0, yellow 1, orange 2, red 3, black 4); redrawn on every change
			LogStatus	owner: logs how many residents are alive, dead and gone, how many are agents,
						and which towns are active

	How to Call:
		["DrawTowns"] call SAEF_CIVP_fnc_Debug;
		["LogStatus"] call SAEF_CIVP_fnc_Debug;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF CIVP Debug";
private _debug = ["GetSetting", ["debug", false]] call SAEF_CIVP_fnc_Manager;

/*
	---------------
	-- DRAWTOWNS --
	---------------

	Server. Draws every town's area and a label with its name and threat level.
*/
if (toUpper _type == "DRAWTOWNS") exitWith
{
	if (!isServer || { !_debug }) exitWith {};

	private _threatColours = ["ColorCIV", "ColorYellow", "ColorOrange", "ColorRed", "ColorBlack"];
	{
		(_y get "area") params ["_centre", "_a", "_b", "_angle", "_isRectangle"];
		private _colour = _threatColours select ((_y get "threat") min 4);

		private _areaMarker = format ["SAEF_CIVP_Town_%1", _x];
		deleteMarker _areaMarker;
		createMarker [_areaMarker, _centre];
		_areaMarker setMarkerShape (["ELLIPSE", "RECTANGLE"] select _isRectangle);
		_areaMarker setMarkerSize [_a, _b];
		_areaMarker setMarkerDir _angle;
		_areaMarker setMarkerBrush "Border";
		_areaMarker setMarkerColor _colour;

		private _labelMarker = format ["SAEF_CIVP_TownLabel_%1", _x];
		deleteMarker _labelMarker;
		createMarker [_labelMarker, _centre];
		_labelMarker setMarkerType "mil_dot";
		_labelMarker setMarkerColor _colour;
		_labelMarker setMarkerText format ["%1 (threat %2, %3 homes)", _y get "name", _y get "threat", count (_y get "homes")];
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Town);
};

/*
	---------------
	-- LOGSTATUS --
	---------------

	Owner. Logs the residents by state, the agents and the active towns.
*/
if (toUpper _type == "LOGSTATUS") exitWith
{
	if (!_debug) exitWith {};

	private _states = createHashMap;
	{
		private _state = _y get "state";
		_states set [_state, (_states getOrDefault [_state, 0]) + 1];
	} forEach (["GetAll"] call SAEF_CIVP_fnc_Resident);

	[_scriptTag, 0, ["[LOGSTATUS] Residents %1, agents %2, active towns %3",
		_states, count (["GetAll"] call SAEF_CIVP_fnc_Agent), missionNamespace getVariable ["SAEF_CIVP_ActiveTowns", []]]]
		call RS_fnc_LoggingHelper;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
