/**
	@namespace RS_Radiation
	@method RS_Radiation_fnc_GasMaskHandler
	@file fn_GasMaskHandler.sqf
	@summary Deprecated: use ["Handler", [...]] call RS_Radiation_fnc_GasMask. Handles hiding and showing of the gasmask
**/

/*
	fn_GasMaskHandler.sqf

	Description:
		Deprecated alias for ["Handler", _params] call RS_Radiation_fnc_GasMask; kept so missions that call it keep working.
*/

["Handler", _this] call RS_Radiation_fnc_GasMask
