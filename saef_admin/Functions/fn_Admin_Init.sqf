/**
	@namespace RS
	@class Admin
	@method RS_fnc_Admin_Init
	@file fn_Admin_Init.sqf
	@summary Initialises required variables for Admin Utitlies.
**/

/*
	fn_Admin_Init.sqf
	Description: Initialises required variables for Admin Utitlies.
*/

["CheckAdmin", []] spawn RS_fnc_Admin;

if !(isServer) exitWith {};

// Can be overriden
missionNamespace setVariable ["AdminUtil_Enabled", true, true];