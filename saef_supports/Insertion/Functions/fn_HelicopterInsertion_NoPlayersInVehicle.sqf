/**
	@namespace SAEF_ASA_INS
	@method SAEF_ASA_INS_fnc_HelicopterInsertion_NoPlayersInVehicle
	@file fn_HelicopterInsertion_NoPlayersInVehicle.sqf
	@summary Deprecated: use ["NoPlayersInVehicle", [...]] call SAEF_ASA_INS_fnc_Helicopter. 
**/

/*
	fn_HelicopterInsertion_NoPlayersInVehicle.sqf

	Description:
		Deprecated alias for ["NoPlayersInVehicle", _params] call SAEF_ASA_INS_fnc_Helicopter; kept so missions that call it keep working.
*/

["NoPlayersInVehicle", _this] call SAEF_ASA_INS_fnc_Helicopter
