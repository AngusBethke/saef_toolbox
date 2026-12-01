/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_Reset
	@file fn_Client_Reset.sqf
	@summary Deprecated: use ["Reset", [...]] call RS_INV_fnc_Client. Handles the clientside portion of the invasion process
**/

/*
	fn_Client_Reset.sqf

	Description:
		Deprecated alias for ["Reset", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["Reset", _this] call RS_INV_fnc_Client
