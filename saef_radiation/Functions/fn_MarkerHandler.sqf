/**
	@namespace RS_Radiation
	@method RS_Radiation_fnc_MarkerHandler
	@file fn_MarkerHandler.sqf
	@summary Deprecated: use ["Handler", [...]] call RS_Radiation_fnc_Marker. Handles the showing/hiding of radiation zone markers
**/

/*
	fn_MarkerHandler.sqf

	Description:
		Deprecated alias for ["Handler", _params] call RS_Radiation_fnc_Marker; kept so missions that call it keep working.
*/

["Handler", _this] call RS_Radiation_fnc_Marker
