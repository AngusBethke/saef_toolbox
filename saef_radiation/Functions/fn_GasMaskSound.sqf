/**
	@namespace RS_Radiation
	@method RS_Radiation_fnc_GasMaskSound
	@file fn_GasMaskSound.sqf
	@summary Deprecated: use ["Sound", [...]] call RS_Radiation_fnc_GasMask. Handles gasmask sounds
**/

/*
	fn_GasMaskSound.sqf

	Description:
		Deprecated alias for ["Sound", _params] call RS_Radiation_fnc_GasMask; kept so missions that call it keep working.
*/

["Sound", _this] call RS_Radiation_fnc_GasMask
