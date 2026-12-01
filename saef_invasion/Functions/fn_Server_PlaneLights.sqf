/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_PlaneLights
	@file fn_Server_PlaneLights.sqf
	@summary Deprecated: use ["PlaneLights", [...]] call RS_INV_fnc_Server. Sets the light of the plane based on given inputs
**/

/*
	fn_Server_PlaneLights.sqf

	Description:
		Deprecated alias for ["PlaneLights", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["PlaneLights", _this] call RS_INV_fnc_Server
