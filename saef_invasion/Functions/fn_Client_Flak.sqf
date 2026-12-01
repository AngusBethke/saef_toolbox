/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_Flak
	@file fn_Client_Flak.sqf
	@summary Deprecated: use ["Flak", [...]] call RS_INV_fnc_Client. Handles the creation of clientside flak for the Jump
**/

/*
	fn_Client_Flak.sqf

	Description:
		Deprecated alias for ["Flak", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["Flak", _this] call RS_INV_fnc_Client
