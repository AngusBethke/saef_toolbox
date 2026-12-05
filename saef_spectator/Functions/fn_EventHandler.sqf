/*
	fn_EventHandler.sqf

	Description:
		Monitors units and attaches local event handlers
*/

// Spectators on other machines read the time of the last shot near a unit to pick targets. Fired near
// handlers fire for every bullet, so it is broadcast at most every 10 seconds, as CBA_missionTime (synced).
private _eventHandlerCode = {
	params ["_unit"];

	private _now = CBA_missionTime;
	if (_now >= ((_unit getVariable ["SAEF_SPTR_EH_FiredNear_Time", -1000]) + 10)) then
	{
		_unit setVariable ["SAEF_SPTR_EH_FiredNear_Time", _now, true];
	};
};

// If this is a player, then add a personalised event handler
if (hasInterface) then
{
	if (!(player getVariable ["SAEF_SPTR_EH_FiredNear_Added", false])) then
	{
		player setVariable ["SAEF_SPTR_EH_FiredNear_Added", true, true];

		player addEventHandler ["FiredNear", _eventHandlerCode];
	};

	if (!(player getVariable ["SAEF_SPTR_EH_Action_Added", false])) then
	{
		player setVariable ["SAEF_SPTR_EH_Action_Added", true, true];
		["INIT"] call SAEF_SPTR_fnc_Action;
	};
};

// If this is the server and a player (i.e. Singleplayer), then we're going to attach the event handler to all units for debug purposes
if (isServer && hasInterface) then
{
	missionNamespace setVariable ["SAEF_SPTR_Run_EH_Handler", true];

	while {(missionNamespace getVariable ["SAEF_SPTR_Run_EH_Handler", false])} do
	{
		{
			// We're immediately going to remove them from this list if they're not local
			if (local _x) then
			{
				if (!(_x getVariable ["SAEF_SPTR_EH_FiredNear_Added", false])) then
				{
					_x setVariable ["SAEF_SPTR_EH_FiredNear_Added", true, true];

					_x addEventHandler ["FiredNear", _eventHandlerCode];
				};
			};
		} forEach allUnits;

		sleep 10;
	};
};