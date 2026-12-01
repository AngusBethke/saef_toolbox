/**
	@namespace RS
	@method RS_fnc_PFH_ServerDamageDistribution
	@file fn_PFH_ServerDamageDistribution.sqf
	@summary Deprecated: use ["ServerDamageDistribution", [...]] call RS_fnc_PreventFullHeal. Tells the server to call a client and prevent healing from occuring. The reason I am doing this is because client to client communication appears to be unreliable.
**/

/*
	fn_PFH_ServerDamageDistribution.sqf

	Description:
		Deprecated alias for ["ServerDamageDistribution", _params] call RS_fnc_PreventFullHeal; kept so missions that call it keep working.
*/

["ServerDamageDistribution", _this] call RS_fnc_PreventFullHeal
