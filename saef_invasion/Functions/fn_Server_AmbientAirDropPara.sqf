/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_AmbientAirDropPara
	@file fn_Server_AmbientAirDropPara.sqf
	@summary Deprecated: use ["AmbientAirDropPara", [...]] call RS_INV_fnc_Server. Spawns the parachutes for the Ambient Air Drop Process
**/

/*
	fn_Server_AmbientAirDropPara.sqf

	Description:
		Deprecated alias for ["AmbientAirDropPara", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["AmbientAirDropPara", _this] call RS_INV_fnc_Server
