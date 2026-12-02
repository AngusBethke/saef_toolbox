/**
	@namespace SAEF_HC
	@class Headless
	@method SAEF_HC_fnc_Headless
	@file fn_Headless.sqf
	@summary Headless client selection: Connected, GetTarget

	@param string _type The method: Connected or GetTarget
	@param ?array _params The method's parameters
	@usage ```private _target = ["GetTarget", ["HC1"]] call SAEF_HC_fnc_Headless;```
**/

/*
	fn_Headless.sqf

	Description:
		Headless client selection, shared by RS_fnc_ExecScriptHandler and the distributed message queues, so
		there is one way to pick where AI work runs.

	How to Call:
		private _clients = ["Connected"] call SAEF_HC_fnc_Headless;			// connected headless client objects
		private _target = ["GetTarget", [_preferred]] call SAEF_HC_fnc_Headless;	// an object, or 2 (the server)
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_HC_fnc_Headless";

/*
	-- CONNECTED --
	Returns the headless client objects that are connected right now.
*/
if (toUpper _type == "CONNECTED") exitWith
{
	(entities "HeadlessClient_F") select { isPlayer _x }
};

/*
	-- GETTARGET --
	Returns where to run AI work: the preferred headless client (by its variable name, e.g. "HC1") if it is
	connected; otherwise the connected headless client with the fewest AI (server only, as it counts AI on
	every machine); otherwise 2, the server. "" or "<any>" asks for the least-loaded client, "<no-target>" for
	the server.
*/
if (toUpper _type == "GETTARGET") exitWith
{
	_params params [["_preferred", "", [""]]];

	if (_preferred == "<no-target>") exitWith { 2 };

	private _connected = ["Connected"] call SAEF_HC_fnc_Headless;

	if !(_preferred in ["", "<any>"]) then
	{
		private _named = missionNamespace getVariable [_preferred, objNull];
		if ((_named isEqualType objNull) && {_named in _connected}) exitWith { _connected = [_named]; };

		[_scriptTag, 3, ["Headless client [%1] is not connected, using the least-loaded one", _preferred]] call RS_fnc_LoggingHelper;
	};

	if (_connected isEqualTo []) exitWith { 2 };
	if ((count _connected) == 1) exitWith { _connected select 0 };

	private _best = _connected select 0;
	if (isServer) then
	{
		private _bestCount = 1000000000;
		{
			private _count = ["Evaluate", [_x]] call SAEF_AS_fnc_AiCount;
			if (_count < _bestCount) then
			{
				_bestCount = _count;
				_best = _x;
			};
		} forEach _connected;
	};

	_best
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
