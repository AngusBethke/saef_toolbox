/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_Player_PersonalSupportActions
	@file fn_Player_PersonalSupportActions.sqf
	@summary Deprecated: use ["PersonalSupport", [...]] call SAEF_ASA_fnc_PlayerActions. 
**/

/*
	fn_Player_PersonalSupportActions.sqf

	Description:
		Deprecated alias for ["PersonalSupport", _params] call SAEF_ASA_fnc_PlayerActions; kept so missions that call it keep working.
*/

["PersonalSupport", _this] call SAEF_ASA_fnc_PlayerActions
