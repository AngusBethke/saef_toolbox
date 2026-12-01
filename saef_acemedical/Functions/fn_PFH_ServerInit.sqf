/**
	@namespace RS
	@method RS_fnc_PFH_ServerInit
	@file fn_PFH_ServerInit.sqf
	@summary Deprecated: use ["ServerInit", [...]] call RS_fnc_PreventFullHeal. Declares global handler variables
**/

/*
	fn_PFH_ServerInit.sqf

	Description:
		Deprecated alias for ["ServerInit", _params] call RS_fnc_PreventFullHeal; kept so missions that call it keep working.
*/

["ServerInit", _this] call RS_fnc_PreventFullHeal
