/**
	@namespace SAEF_ASA
	@method SAEF_ASA_fnc_MSO_AddSubFolders
	@file fn_MSO_AddSubFolders.sqf
	@summary Deprecated: use ["AddSubFolders", [...]] call SAEF_ASA_fnc_MSO. 
**/

/*
	fn_MSO_AddSubFolders.sqf

	Description:
		Deprecated alias for ["AddSubFolders", _params] call SAEF_ASA_fnc_MSO; kept so missions that call it keep working.
*/

["AddSubFolders", _this] call SAEF_ASA_fnc_MSO
