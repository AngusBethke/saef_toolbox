/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_AddDropAction
	@file fn_Client_AddDropAction.sqf
	@summary Deprecated: use ["AddDropAction", [...]] call RS_INV_fnc_Client. Adds the action to kick off the aircraft boarding process
**/

/*
	fn_Client_AddDropAction.sqf

	Description:
		Deprecated alias for ["AddDropAction", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["AddDropAction", _this] call RS_INV_fnc_Client
