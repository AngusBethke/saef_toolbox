/**
	@namespace RS_Radiation
	@method RS_Radiation_fnc_MarkerAceAction
	@file fn_MarkerAceAction.sqf
	@summary Deprecated: use ["AceAction", [...]] call RS_Radiation_fnc_Marker. Adds an ace interaction to show and hide the radiation markers
**/

/*
	fn_MarkerAceAction.sqf

	Description:
		Deprecated alias for ["AceAction", _params] call RS_Radiation_fnc_Marker; kept so missions that call it keep working.
*/

["AceAction", _this] call RS_Radiation_fnc_Marker
