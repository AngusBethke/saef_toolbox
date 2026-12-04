/*
	StartInvasion.sqf

	Description:
		Admin action "Start Invasion" (added by SAEF_FMW_fnc_AdminActions when the mission sets SAEF_ABN_Invasion).
		Run on the server by RS_fnc_Admin's RunScriptOnServer, which takes a script path.
*/

["Start"] spawn SAEF_ABN_fnc_Invasion;
