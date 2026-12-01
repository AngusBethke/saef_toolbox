/**
	@namespace RS_INS
	@method RS_INS_fnc_SwitchToInsurgent
	@file fn_SwitchToInsurgent.sqf
	@summary Deprecated: use ["Switch", [...]] call RS_INS_fnc_Insurgent. Will switch the all the units to an insurgent if they meet the required conditions
**/

/*
	fn_SwitchToInsurgent.sqf

	Description:
		Deprecated alias for ["Switch", _params] call RS_INS_fnc_Insurgent; kept so missions that call it keep working.
*/

["Switch", _this] call RS_INS_fnc_Insurgent
