/**
	@namespace SAEF_AAR
	@class Core
	@method SAEF_AAR_fnc_Core
	@file fn_Core.sqf
	@summary Starts the after action report: the recorder on the server, the ACE treatment forwarder everywhere

	@param string _type The method to run
	@param ?array _params The method's parameters

	@usage ```["PostInit"] call SAEF_AAR_fnc_Core;```
**/

/*
	fn_Core.sqf

	Description:
		Entry point of the after action report (post-init on every machine).
		The server records; every machine that can run ACE treatment (players, the server and headless clients for
		AI medics) forwards it, because ACE raises ace_treatmentSucceded only on the medic's machine.
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF AAR Core";

/*
	-- POSTINIT --
	Starts the forwarder on every machine and the recorder on the server, when the recorder is enabled
*/
if (toUpper _type == "POSTINIT") exitWith
{
	if (is3DEN) exitWith {};
	if !(missionNamespace getVariable ["SAEF_AAR_Enabled", true]) exitWith
	{
		[_scriptTag, 3, ["After action report recording is off (SAEF_AAR_Enabled)"]] call RS_fnc_LoggingHelper;
	};

	["ForwardTreatment"] call SAEF_AAR_fnc_Core;

	if (isServer) then
	{
		["Init"] call SAEF_AAR_fnc_Recorder;
	};
};

/*
	-- FORWARDTREATMENT --
	Sends every successful ACE treatment done on this machine to the server
*/
if (toUpper _type == "FORWARDTREATMENT") exitWith
{
	if !(isClass (configFile >> "CfgPatches" >> "ace_medical_treatment")) exitWith {};

	["ace_treatmentSucceded",
	{
		params ["_medic", "_patient", "_bodyPart", "_className"];

		["SAEF_AAR_Treatment", [_medic, _patient, _bodyPart, _className]] call CBA_fnc_serverEvent;
	}] call CBA_fnc_addEventHandler;
};

[_scriptTag, 2, ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
