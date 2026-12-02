/*
	fn_InitHeadlessClient.sqf

	Description:
		Standard headless client initialisation for SAEF framework missions.
		Returns false on the server (which should not run headless client code).
		Steps can be switched off per mission (SAEF_FMW_fnc_Enabled).

	How to Call:
		First line of the mission's initHeadlessClient.sqf:
			if !([] call SAEF_FMW_fnc_InitHeadlessClient) exitWith {};
*/

if (isServer) exitWith { false };

// Run the dead body cleanup
if (["HeadlessClient_BodyCleanup"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn RS_BC_fnc_DeadBodyCleanUpPersitent;
};

// Rain Textures
if (["HeadlessClient_RainTextures"] call SAEF_FMW_fnc_Enabled) then
{
	[] spawn SAEF_ENV_fnc_DisableRainTextures;
};

true
