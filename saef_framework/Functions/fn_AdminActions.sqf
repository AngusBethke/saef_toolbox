/**
	@namespace SAEF_FMW
	@class Init
	@method SAEF_FMW_fnc_AdminActions
	@file fn_AdminActions.sqf
	@summary Adds the standard admin mission actions (invincible/vulnerable, end mission, log StatTrack) for the player

	@usage ```[] spawn SAEF_FMW_fnc_AdminActions;```
**/

/*
	fn_AdminActions.sqf

	Description:
		Adds the standard admin mission actions for the player.
		Was the SAEF Mission Framework's Scripts\Player\InitToolbox.sqf.

	How to Call:
		[] spawn SAEF_FMW_fnc_AdminActions;
*/

["AddMissionAction", [[true], "\saef_admin\Scripts\Invincible.sqf", "Become Invincible", false]] call RS_fnc_Admin;
["AddMissionAction", [[false], "\saef_admin\Scripts\Invincible.sqf", "Become Vulnerable", false]] call RS_fnc_Admin;
["AddMissionAction", [[], "\saef_admin\Scripts\EndMission.sqf", "End Mission", true]] call RS_fnc_Admin;
["AddMissionAction", [[], "\saef_admin\Scripts\LogStatTrack.sqf", "Log StatTrack", true]] call RS_fnc_Admin;

// Missions with an airborne invasion start it from here once everyone is ready. It runs once, so the action goes then.
if !((missionNamespace getVariable ["SAEF_ABN_Invasion", []]) isEqualTo []) then
{
	private _notStarted =
	{
		!(missionNamespace getVariable ["SAEF_ABN_Invasion_Started", false])
			&& {!(missionNamespace getVariable ["SAEF_ABN_Invasion_Stop", false])}
	};
	["AddMissionAction", [[], "\saef_airborne\Scripts\StartInvasion.sqf", "Start Invasion", true, _notStarted]] call RS_fnc_Admin;
};
