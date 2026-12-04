/**
	@namespace SAEF_Detection
	@class Detection
	@method SAEF_Detection_fnc_Burst
	@file fn_Burst.sqf
	@summary Handles burst detection - this occurs when a player fires their weapon
	
	@param ?unit _unit The player (default: this machine's player)
	
	@note Original Author: Fritz
	@note Modified by: Angus Bethke
**/
/*
	fn_Burst.sqf
	Description: Handles burst detection - this occurs when a player fires their weapon.
		The player stays detectable until 60 seconds after their last shot.
	Original Author: Fritz
	Modified by: Angus Bethke
	
	How to Call:
		[] spawn SAEF_Detection_fnc_Burst;
*/

params [["_unit", player, [objNull]]];

// Local: only this machine's fired handler and detection loop read these
_unit setVariable ["SAEF_Burst_Over", false];
_unit setVariable ["SAEF_Burst_LastShot", time max (_unit getVariable ["SAEF_Burst_LastShot", 0])];

// Make the player detectable
_unit setCaptive false;
_unit setVariable ["SAEF_Player_Detected", true, true];

if (_unit getVariable ["SAEF_Detection_Debug", false]) then
{
	hint "[SAEF] [Detection] You are detected";
};

// Stay detected until 60 seconds after the last shot (the fired handler updates SAEF_Burst_LastShot)
waitUntil
{
	sleep 1;
	time > ((_unit getVariable ["SAEF_Burst_LastShot", 0]) + 60)
};

// Make the player hidden
_unit setCaptive true;
_unit setVariable ["SAEF_Player_Detected", false, true];

if (_unit getVariable ["SAEF_Detection_Debug", false]) then
{
	hint "[SAEF] [Detection] You are hidden";
};

_unit setVariable ["SAEF_Burst_Over", true];

/*
	END
*/