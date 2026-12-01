/**
	@namespace RS
	@method RS_fnc_PFH_ApplyDamage
	@file fn_PFH_ApplyDamage.sqf
	@summary Deprecated: use ["ApplyDamage", [...]] call RS_fnc_PreventFullHeal. Re-applies damage... Barring some things: we stop bleeding if necessary and we don't re-apply pain
**/

/*
	fn_PFH_ApplyDamage.sqf

	Description:
		Deprecated alias for ["ApplyDamage", _params] call RS_fnc_PreventFullHeal; kept so missions that call it keep working.
*/

["ApplyDamage", _this] call RS_fnc_PreventFullHeal
