/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_MisDropItems
	@file fn_Client_MisDropItems.sqf
	@summary Deprecated: use ["MisDropItems", [...]] call RS_INV_fnc_Client. Removes a random important item from the player's inventory
**/

/*
	fn_Client_MisDropItems.sqf

	Description:
		Deprecated alias for ["MisDropItems", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["MisDropItems", _this] call RS_INV_fnc_Client
