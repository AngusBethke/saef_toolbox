/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_JumpMoveToJumpMaster
	@file fn_Client_JumpMoveToJumpMaster.sqf
	@summary Deprecated: use ["JumpMoveToJumpMaster", [...]] call RS_INV_fnc_Client. Moves the unit to the jump master position in the plane
**/

/*
	fn_Client_JumpMoveToJumpMaster.sqf

	Description:
		Deprecated alias for ["JumpMoveToJumpMaster", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["JumpMoveToJumpMaster", _this] call RS_INV_fnc_Client
