/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_JumpMoveToStand
	@file fn_Client_JumpMoveToStand.sqf
	@summary Deprecated: use ["JumpMoveToStand", [...]] call RS_INV_fnc_Client. Stands the unit up in the plane
**/

/*
	fn_Client_JumpMoveToStand.sqf

	Description:
		Deprecated alias for ["JumpMoveToStand", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["JumpMoveToStand", _this] call RS_INV_fnc_Client
