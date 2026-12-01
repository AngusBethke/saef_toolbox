/**
	@namespace RS_MQ
	@method RS_MQ_fnc_MessageHandler
	@file fn_MessageHandler.sqf
	@summary Deprecated: use ["Handler", [...]] call RS_MQ_fnc_Message. Handles message execution
**/

/*
	fn_MessageHandler.sqf

	Description:
		Deprecated alias for ["Handler", _params] call RS_MQ_fnc_Message; kept so missions that call it keep working.
*/

["Handler", _this] call RS_MQ_fnc_Message
