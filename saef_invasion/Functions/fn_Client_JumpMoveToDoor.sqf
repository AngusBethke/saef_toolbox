/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_JumpMoveToDoor
	@file fn_Client_JumpMoveToDoor.sqf
	@summary Deprecated: use ["JumpMoveToDoor", [...]] call RS_INV_fnc_Client. Handles the clientside portion of the invasion process
**/

/*
	fn_Client_JumpMoveToDoor.sqf

	Description:
		Deprecated alias for ["JumpMoveToDoor", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["JumpMoveToDoor", _this] call RS_INV_fnc_Client
