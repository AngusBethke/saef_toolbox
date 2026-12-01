/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_Screen
	@file fn_Client_Screen.sqf
	@summary Deprecated: use ["Screen", [...]] call RS_INV_fnc_Client. Screen used to cover up player movement to aircraft
**/

/*
	fn_Client_Screen.sqf

	Description:
		Deprecated alias for ["Screen", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["Screen", _this] call RS_INV_fnc_Client
