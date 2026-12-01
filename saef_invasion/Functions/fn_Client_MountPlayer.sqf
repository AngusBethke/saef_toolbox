/**
	@namespace RS_INV
	@method RS_INV_fnc_Client_MountPlayer
	@file fn_Client_MountPlayer.sqf
	@summary Deprecated: use ["MountPlayer", [...]] call RS_INV_fnc_Client. Handles the spawning of the plane, and assigning units to the plane.
**/

/*
	fn_Client_MountPlayer.sqf

	Description:
		Deprecated alias for ["MountPlayer", _params] call RS_INV_fnc_Client; kept so missions that call it keep working.
*/

["MountPlayer", _this] call RS_INV_fnc_Client
