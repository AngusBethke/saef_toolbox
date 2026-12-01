/**
	@namespace RS
	@method RS_fnc_PFH_Init
	@file fn_PFH_Init.sqf
	@summary Deprecated: use ["Init", [...]] call RS_fnc_PreventFullHeal. Adds event handlers to players for Full Heal Prevention
**/

/*
	fn_PFH_Init.sqf

	Description:
		Deprecated alias for ["Init", _params] call RS_fnc_PreventFullHeal; kept so missions that call it keep working.
*/

["Init", _this] call RS_fnc_PreventFullHeal
