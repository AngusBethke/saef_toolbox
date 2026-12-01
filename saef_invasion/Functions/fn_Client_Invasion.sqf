/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_Invasion
	@file fn_Client_Invasion.sqf
	@summary Deprecated: use ["Invasion", [...]] call RS_INV_fnc_Client. Handles the clientside portion of the invasion process
**/

/*
	fn_Client_Invasion.sqf

	Description:
		Deprecated alias for ["Invasion", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["Invasion", _this] call RS_INV_fnc_Client
