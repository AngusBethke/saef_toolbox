/**
	@namespace RS_MQ
	@method RS_MQ_fnc_MessageEnqueue
	@file fn_MessageEnqueue.sqf
	@summary Deprecated: use ["Enqueue", [...]] call RS_MQ_fnc_Message. Adds a message to the given queue
**/

/*
	fn_MessageEnqueue.sqf

	Description:
		Deprecated alias for ["Enqueue", _params] call RS_MQ_fnc_Message; kept so missions that call it keep working.
*/

["Enqueue", _this] call RS_MQ_fnc_Message
