/**
	@namespace RS_INV
	@method RS_INV_fnc_Server_PlanePosDebug
	@file fn_Server_PlanePosDebug.sqf
	@summary Deprecated: use ["PlanePosDebug", [...]] call RS_INV_fnc_Server. If the plane does something strange, reset its position
**/

/*
	fn_Server_PlanePosDebug.sqf

	Description:
		Deprecated alias for ["PlanePosDebug", _params] call RS_INV_fnc_Server; kept so missions that call it keep working.
*/

["PlanePosDebug", _this] call RS_INV_fnc_Server
