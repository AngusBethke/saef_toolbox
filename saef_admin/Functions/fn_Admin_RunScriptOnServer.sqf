/**
	@namespace RS
	@method RS_fnc_Admin_RunScriptOnServer
	@file fn_Admin_RunScriptOnServer.sqf
	@summary Deprecated: use ["RunScriptOnServer", [...]] call RS_fnc_Admin. Takes script and parameters and executes it on the server
**/

/*
	fn_Admin_RunScriptOnServer.sqf

	Description:
		Deprecated alias for ["RunScriptOnServer", _params] call RS_fnc_Admin; kept so missions that call it keep working.
*/

["RunScriptOnServer", _this] call RS_fnc_Admin
