/**
	@namespace RS
	@method RS_fnc_PFH_Prevent
	@file fn_PFH_Prevent.sqf
	@summary Deprecated: use ["Prevent", [...]] call RS_fnc_PreventFullHeal. Prevents non-Medic players from fully healing themselves
**/

/*
	fn_PFH_Prevent.sqf

	Description:
		Deprecated alias for ["Prevent", _params] call RS_fnc_PreventFullHeal; kept so missions that call it keep working.
*/

["Prevent", _this] call RS_fnc_PreventFullHeal
