/**
	@namespace SAEF_EW
	@class ElectronicWarfare
	@file XEH_preInit.sqf
	@summary Adds the CBA settings for electronic warfare
**/
/*
	XEH_preInit.sqf

	Description:
		CBA settings for drones, jammers, air defence and strikes. SAEF's values are forced by the server through
		the modset's cba_settings.sqf; a mission can override them in cba_settings.mission.sqf.
*/

private _category = "SAEF Electronic Warfare";

// General
["SAEF_EW_Difficulty", "SLIDER", ["Difficulty", "Multiplies the drone caps and divides the time a spotter needs to spot a player"], [_category, "General"], [0.5, 2, 1, 1], 1] call CBA_fnc_addSetting;
["SAEF_EW_LoadGuardFps", "SLIDER", ["Load guard (FPS)", "No new drones launch while the launching machine runs below this frame rate"], [_category, "General"], [0, 60, 20, 0], 1] call CBA_fnc_addSetting;

// Drones
["SAEF_EW_MaxFpv", "SLIDER", ["Max FPVs per side", "Active FPV drones per side"], [_category, "Drones"], [0, 20, 4, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_MaxSpotter", "SLIDER", ["Max spotters per side", "Active spotter drones per side"], [_category, "Drones"], [0, 10, 2, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_MaxGrenade", "SLIDER", ["Max grenade drones per side", "Active grenade-drop drones per side"], [_category, "Drones"], [0, 10, 2, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_MaxLoiter", "SLIDER", ["Max loitering munitions per side", "Active loitering munitions per side"], [_category, "Drones"], [0, 10, 1, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_SpotSeconds", "SLIDER", ["Seconds to spot", "Time a player in the open must stay in a spotter's view to be spotted"], [_category, "Drones"], [5, 120, 20, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_SpotRange", "SLIDER", ["Spotter range (m)", "How far a spotter drone can see a player"], [_category, "Drones"], [100, 2000, 600, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_RevealRadius", "SLIDER", ["Reveal radius (m)", "Enemy groups this close to a spotted player learn where they are"], [_category, "Drones"], [100, 3000, 1000, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_DiveMode", "LIST", ["Dive", "GUIDED hands the last seconds to an engine-guided munition; STEER flies the drone into the target by velocity"], [_category, "Drones"], [["GUIDED", "STEER"], ["Guided munition", "Steered drone"], 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_DiveDistance", "SLIDER", ["Dive distance (m)", "FPVs start their dive this close to the target"], [_category, "Drones"], [50, 400, 150, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_WarheadAT", "EDITBOX", ["Anti-vehicle warhead", "Ammo class an FPV uses on vehicles"], [_category, "Drones"], "M_Titan_AT", 1] call CBA_fnc_addSetting;
["SAEF_EW_WarheadAP", "EDITBOX", ["Anti-personnel warhead", "Ammo class an FPV uses on infantry"], [_category, "Drones"], "M_Titan_AP", 1] call CBA_fnc_addSetting;
["SAEF_EW_WarheadLoiter", "EDITBOX", ["Loitering munition warhead", "Ammo class a loitering munition dives with"], [_category, "Drones"], "M_Scalpel_AT", 1] call CBA_fnc_addSetting;
["SAEF_EW_GrenadeAmmo", "EDITBOX", ["Dropped grenade", "Impact-fused ammo class a grenade drone drops"], [_category, "Drones"], "G_40mm_HE", 1] call CBA_fnc_addSetting;
["SAEF_EW_FpvChargeMagazine", "EDITBOX", ["Player FPV charge", "Magazine a player spends to arm a Darter as an FPV"], [_category, "Drones"], "DemoCharge_Remote_Mag", 1] call CBA_fnc_addSetting;

// Jamming and detection
["SAEF_EW_JammerRadius", "SLIDER", ["Jammer radius (m)", "Default radius of a jammer"], [_category, "Jamming"], [50, 2000, 300, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_RadioJamFactor", "SLIDER", ["Jammed radio range", "TFAR send and receive range multiplier inside an enemy radio jammer"], [_category, "Jamming"], [0, 1, 0.1, 2], 1] call CBA_fnc_addSetting;
["SAEF_EW_RadioScramble", "CHECKBOX", ["Scramble jammed radios", "Also scrambles channels and frequencies inside an enemy radio jammer"], [_category, "Jamming"], false, 1] call CBA_fnc_addSetting;
["SAEF_EW_DetectorClass", "EDITBOX", ["Detector weapon", "Part of the class name of the weapon that works as a drone detector (Contact's spectrum device)"], [_category, "Jamming"], "hgun_esd_01", 1] call CBA_fnc_addSetting;
["SAEF_EW_DetectorRange", "SLIDER", ["Detector range (m)", "How far the detector picks up drones, operators and jammers"], [_category, "Jamming"], [100, 3000, 800, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_DetectorSound", "EDITBOX", ["Detector beep", "CfgSounds class the detector beeps with"], [_category, "Jamming"], "FD_Timer_F", 1] call CBA_fnc_addSetting;

// Air defence
["SAEF_EW_ADRadius", "SLIDER", ["Cover radius (m)", "Default radius of an air-defence site around its radar"], [_category, "Air defence"], [500, 15000, 4000, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ADHeight", "SLIDER", ["Detection height (m)", "Aircraft and shots below this height above the ground are not seen"], [_category, "Air defence"], [10, 2000, 100, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ADWarning", "SLIDER", ["Lock warning (s)", "Seconds between the lock warning and the missile"], [_category, "Air defence"], [0, 30, 5, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ADOffMap", "CHECKBOX", ["Off-map missiles", "A site with no live launcher still fires, from off-map"], [_category, "Air defence"], true, 1] call CBA_fnc_addSetting;
["SAEF_EW_SamAmmo", "EDITBOX", ["SAM", "Ammo class fired at aircraft"], [_category, "Air defence"], "ammo_Missile_mim145", 1] call CBA_fnc_addSetting;
["SAEF_EW_InterceptorAmmo", "EDITBOX", ["Interceptor", "Ammo class fired at incoming missiles and bombs"], [_category, "Air defence"], "ammo_Missile_rim116", 1] call CBA_fnc_addSetting;
["SAEF_EW_Interceptors", "SLIDER", ["Interceptors per battery", "Interceptors a battery holds before it must reload"], [_category, "Air defence"], [1, 50, 8, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_InterceptorReload", "SLIDER", ["Battery reload (s)", "Time an empty battery takes to reload"], [_category, "Air defence"], [10, 600, 120, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_InterceptChance", "SLIDER", ["Intercept chance", "Chance an interceptor destroys its target"], [_category, "Air defence"], [0, 1, 0.9, 2], 1] call CBA_fnc_addSetting;
["SAEF_EW_InterceptMargin", "SLIDER", ["Engagement margin (m)", "Batteries engage shots this far outside the cover radius"], [_category, "Air defence"], [0, 5000, 2000, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_InterceptRockets", "CHECKBOX", ["Intercept rockets", "Batteries also engage stand-off rockets (HIMARS)"], [_category, "Air defence"], false, 1] call CBA_fnc_addSetting;

// Strikes
["SAEF_EW_RadioSeconds", "SLIDER", ["Radio seconds", "Long-range transmission time from one spot (in 10 minutes) that draws a strike"], [_category, "Strikes"], [10, 600, 120, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ClusterSize", "SLIDER", ["Cluster size", "Parked vehicles together that count as a target"], [_category, "Strikes"], [2, 10, 3, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ClusterMinutes", "SLIDER", ["Cluster minutes", "Minutes a detected cluster must stay parked to draw a strike"], [_category, "Strikes"], [1, 30, 5, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_WarningStrikes", "SLIDER", ["Warning strikes", "Strikes on an area that land safely around players before a real one"], [_category, "Strikes"], [0, 5, 2, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_StrikeCooldown", "SLIDER", ["Strike cooldown (s)", "Minimum time between strikes on one area"], [_category, "Strikes"], [30, 900, 180, 0], 1] call CBA_fnc_addSetting;
["SAEF_EW_ArtilleryAmmo", "EDITBOX", ["Artillery shell", "Ammo class of scripted artillery"], [_category, "Strikes"], "Sh_155mm_AMOS", 1] call CBA_fnc_addSetting;
["SAEF_EW_RocketAmmo", "EDITBOX", ["Rocket", "Ammo class of stand-off rockets"], [_category, "Strikes"], "R_230mm_HE", 1] call CBA_fnc_addSetting;
["SAEF_EW_BombAmmo", "EDITBOX", ["Glide bomb", "Ammo class of glide bombs"], [_category, "Strikes"], "Bomb_04_F", 1] call CBA_fnc_addSetting;
["SAEF_EW_CruiseAmmo", "EDITBOX", ["Cruise missile", "Ammo class of cruise missiles"], [_category, "Strikes"], "ammo_Missile_Cruise_01", 1] call CBA_fnc_addSetting;

// Tasks
["SAEF_EW_TaskDistance", "SLIDER", ["Optional task distance (m)", "Players this close to an enemy radar, battery, jammer, drone team or spotted battery get an optional task to destroy it (0 turns it off)"], [_category, "Tasks"], [0, 5000, 1000, 0], 1] call CBA_fnc_addSetting;
