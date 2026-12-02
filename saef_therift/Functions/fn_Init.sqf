/**
	@namespace RS_Rift
	@class TheRift
	@method RS_Rift_fnc_Init
	@file fn_Init.sqf
	@summary Initialise

**/

/*
	fn_Init.sqf
	Description: Initialise. No longer runs on its own (post-init): a mission that uses the Rift calls
	[] call RS_Rift_fnc_Init; on every machine (init.sqf). It is being replaced by saef_rift (#87).
	Author: Angus Bethke a.k.a. Rabid Squirrel
*/

// SP Debug
if (hasInterface && isServer) then
{
	missionNamespace setVariable ["RS_Rift_RunRiftRadio", true, true];
	missionNamespace setVariable ["RS_Rift_RadioRunServerSync", true, true];
};

// Server
if (!hasInterface && isServer) then
{
	missionNamespace setVariable ["RS_Rift_RunRiftRadio", true, true];
	missionNamespace setVariable ["RS_Rift_RadioRunServerSync", true, true];
};

// Player
if (hasInterface) then
{
	player setVariable ["RS_Rift_RunRiftRadio", true, true];
	player setVariable ["RS_Rift_Snowfall_Run", true, true];
};	