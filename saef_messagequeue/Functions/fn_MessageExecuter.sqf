/**
	@namespace RS_MQ
	@method RS_MQ_fnc_MessageExecuter
	@file fn_MessageExecuter.sqf
	@summary Deprecated: use ["Executer", [...]] call RS_MQ_fnc_Message. Executes all given messages
**/

/*
	fn_MessageExecuter.sqf

	Description:
		Deprecated alias for ["Executer", _params] call RS_MQ_fnc_Message; kept so missions that call it keep working.
*/

["Executer", _this] call RS_MQ_fnc_Message
