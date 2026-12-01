/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_Player_VehicleInteraction
	@file fn_Player_VehicleInteraction.sqf
	@summary Deprecated: use ["VehicleInteraction", [...]] call SAEF_ASA_fnc_PlayerActions. 
**/

/*
	fn_Player_VehicleInteraction.sqf

	Description:
		Deprecated alias for ["VehicleInteraction", _params] call SAEF_ASA_fnc_PlayerActions; kept so missions that call it keep working.
*/

["VehicleInteraction", _this] call SAEF_ASA_fnc_PlayerActions
