/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_AAGuns
	@file fn_Server_AAGuns.sqf
	@summary Deprecated: use ["AAGuns", [...]] call RS_INV_fnc_Server. Takes a list of given AA guns and sets them up to provide ambient fire
**/

/*
	fn_Server_AAGuns.sqf

	Description:
		Deprecated alias for ["AAGuns", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["AAGuns", _this] call RS_INV_fnc_Server
