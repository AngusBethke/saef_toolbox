/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_PlayerParaTouchDown
	@file fn_Client_PlayerParaTouchDown.sqf
	@summary Deprecated: use ["PlayerParaTouchDown", [...]] call RS_INV_fnc_Client. Handles the parachute landing
**/

/*
	fn_Client_PlayerParaTouchDown.sqf

	Description:
		Deprecated alias for ["PlayerParaTouchDown", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["PlayerParaTouchDown", _this] call RS_INV_fnc_Client
