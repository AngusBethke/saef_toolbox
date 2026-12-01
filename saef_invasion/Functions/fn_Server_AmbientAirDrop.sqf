/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_AmbientAirDrop
	@file fn_Server_AmbientAirDrop.sqf
	@summary Deprecated: use ["AmbientAirDrop", [...]] call RS_INV_fnc_Server. Creates the supplied number of planes that fly over the drop zone to drop empty parachutes.
**/

/*
	fn_Server_AmbientAirDrop.sqf

	Description:
		Deprecated alias for ["AmbientAirDrop", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["AmbientAirDrop", _this] call RS_INV_fnc_Server
