/**
	@namespace SAEF_AS
	@class AutomatedSpawning
	@method SAEF_AS_fnc_CuratorHint
	@file fn_CuratorHint.sqf
	@summary Allows a message to be hinted only to the curator (Zeus)
	@param string _message
	@param ?bool _send Send the hint to every assigned Zeus instead of showing it here (default false)
	@usage ```[_infoString, true] call SAEF_AS_fnc_CuratorHint;``` (from the server: only the Zeus machines get it)
**/
/*
	fn_CuratorHint.sqf

	Description:
		Allows a message to be hinted only to the curator (Zeus)
*/

params
[
	"_message",
	["_send", false, [false]]
];

if (_send) exitWith
{
	private _curators = (allCurators apply { getAssignedCuratorUnit _x }) select { !isNull _x };
	if (_curators isNotEqualTo []) then
	{
		[_message] remoteExecCall ["SAEF_AS_fnc_CuratorHint", _curators, false];
	};
};

// If this player is a curator
if (!isNull (getAssignedCuratorLogic player)) then
{
	hint _message;
};