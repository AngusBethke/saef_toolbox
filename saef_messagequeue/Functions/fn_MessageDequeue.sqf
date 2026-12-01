/**
	@namespace RS_MQ
	@method RS_MQ_fnc_MessageDequeue
	@file fn_MessageDequeue.sqf
	@summary Deprecated: use ["Dequeue", [...]] call RS_MQ_fnc_Message. Removes a message from the given queue
**/

/*
	fn_MessageDequeue.sqf

	Description:
		Deprecated alias for ["Dequeue", _params] call RS_MQ_fnc_Message; kept so missions that call it keep working.
*/

["Dequeue", _this] call RS_MQ_fnc_Message
