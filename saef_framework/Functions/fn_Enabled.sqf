/*
	fn_Enabled.sqf

	Description:
		Whether a standard framework init step is enabled for this mission. Every step is on by default;
		a mission turns one off in its description.ext, e.g.
			SAEF_FMW_Server_Weather = 0;	// this mission sets its own weather

		Steps:	Server_BodyCleanup, Server_SupportActions, Server_Insertion, Server_RainTextures, Server_Weather, Server_Tasks
				Player_SetupWait, Player_Loadout, Player_Toolbox, Player_SupportActions, Player_RainTextures, Player_Briefing,
				Player_RespawnPoints, Player_ZeusGroup
				HeadlessClient_BodyCleanup, HeadlessClient_RainTextures
				Respawn_Loadout, Respawn_Respawn

	Parameters:
		_step	String: step name without the SAEF_FMW_ prefix, e.g. "Server_Weather"

	Returns:
		Bool

	How to Call:
		if (["Server_Weather"] call SAEF_FMW_fnc_Enabled) then { ... };
*/

params ["_step"];

(getMissionConfigValue [format ["SAEF_FMW_%1", _step], 1]) isNotEqualTo 0
