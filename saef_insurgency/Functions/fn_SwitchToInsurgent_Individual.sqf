/**
	@namespace RS_INS
	@method RS_INS_fnc_SwitchToInsurgent_Individual
	@file fn_SwitchToInsurgent_Individual.sqf
	@summary Deprecated: use ["SwitchIndividual", [...]] call RS_INS_fnc_Insurgent. Spawns Insurgents within a given area
**/

/*
	fn_SwitchToInsurgent_Individual.sqf

	Description:
		Deprecated alias for ["SwitchIndividual", _params] call RS_INS_fnc_Insurgent; kept so missions that call it keep working.
*/

["SwitchIndividual", _this] call RS_INS_fnc_Insurgent
