/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_RemoteParaPlane
	@file fn_Client_RemoteParaPlane.sqf
	@summary Deprecated: use ["RemoteParaPlane", [...]] call RS_INV_fnc_Client. Remote execution handler for player interactions within the plane
**/

/*
	fn_Client_RemoteParaPlane.sqf

	Description:
		Deprecated alias for ["RemoteParaPlane", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["RemoteParaPlane", _this] call RS_INV_fnc_Client
