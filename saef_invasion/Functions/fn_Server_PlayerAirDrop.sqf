/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_PlayerAirDrop
	@file fn_Server_PlayerAirDrop.sqf
	@summary Deprecated: use ["PlayerAirDrop", [...]] call RS_INV_fnc_Server. Handles the player air drop component of the para drop
**/

/*
	fn_Server_PlayerAirDrop.sqf

	Description:
		Deprecated alias for ["PlayerAirDrop", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["PlayerAirDrop", _this] call RS_INV_fnc_Server
