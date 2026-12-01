/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_MoveIn
	@file fn_Client_MoveIn.sqf
	@summary Deprecated: use ["MoveIn", [...]] call RS_INV_fnc_Client. Moves the unit into the plane
**/

/*
	fn_Client_MoveIn.sqf

	Description:
		Deprecated alias for ["MoveIn", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["MoveIn", _this] call RS_INV_fnc_Client
