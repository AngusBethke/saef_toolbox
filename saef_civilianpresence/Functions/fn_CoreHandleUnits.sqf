/**
	@namespace RS_CP
	@method RS_CP_fnc_CoreHandleUnits
	@file fn_CoreHandleUnits.sqf
	@summary Deprecated: use ["HandleUnits", [...]] call RS_CP_fnc_Core. Monitor number of units and spawn / delete some as needed
**/

/*
	fn_CoreHandleUnits.sqf

	Description:
		Deprecated alias for ["HandleUnits", _params] call RS_CP_fnc_Core; kept so missions that call it keep working.
*/

["HandleUnits", _this] call RS_CP_fnc_Core
