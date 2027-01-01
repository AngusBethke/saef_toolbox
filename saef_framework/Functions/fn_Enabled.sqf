/*
	fn_Enabled.sqf

	Description:
		Whether a standard framework init step is enabled for this mission. Every standard step is on by
		default; a mission turns one off in its description.ext, e.g.
			SAEF_FMW_Server_Weather = 0;	// this mission sets its own weather
		Optional steps are off by default (call with a default of 0); a mission turns one on, e.g.
			SAEF_FMW_Player_HudToggle = 1;

		Steps:	Server_RespawnLogic, Server_BodyCleanup, Server_SupportActions, Server_Insertion, Server_RainTextures, Server_Weather, Server_Tasks
				Player_SetupWait, Player_Loadout, Player_Toolbox, Player_SupportActions, Player_RainTextures, Player_Briefing,
				Player_RespawnPoints, Player_ZeusGroup
				HeadlessClient_BodyCleanup, HeadlessClient_RainTextures
				Respawn_Loadout, Respawn_Logic, Respawn_Respawn
		Optional (default 0):
				Player_HudToggle		ACE self-action under Tools to hide and restore the HUD
				Rift					The Rift (SAEF_RIFT_fnc_Rift): started on the server and every player
				Server_AmbientVoices	WW2 ambient voice lines near players (SAEF_AB_fnc_Voices); also set
										SAEF_FMW_AmbientVoices_Faction = "us";	// "us", "uk", "ger", "rus" or "jap"
										SAEF_FMW_AmbientVoices_Interval = 120;	// seconds between lines, at least 30

	Parameters:
		_step		String: step name without the SAEF_FMW_ prefix, e.g. "Server_Weather"
		_default	Number: (optional) the value when the mission doesn't set it; 1 (on) for standard steps,
					0 (off) for optional ones

	Returns:
		Bool

	How to Call:
		if (["Server_Weather"] call SAEF_FMW_fnc_Enabled) then { ... };
		if (["Player_HudToggle", 0] call SAEF_FMW_fnc_Enabled) then { ... };
*/

params ["_step", ["_default", 1, [0]]];

(getMissionConfigValue [format ["SAEF_FMW_%1", _step], _default]) isNotEqualTo 0
