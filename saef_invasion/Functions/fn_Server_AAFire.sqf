/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_AAFire
	@file fn_Server_AAFire.sqf
	@summary Deprecated: use ["AAFire", [...]] call RS_INV_fnc_Server. Forces AA guns to fire/look into the Sky
**/

/*
	fn_Server_AAFire.sqf

	Description:
		Deprecated alias for ["AAFire", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["AAFire", _this] call RS_INV_fnc_Server
