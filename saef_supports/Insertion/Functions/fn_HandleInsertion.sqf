/*
	fn_HandleInsertion.sqf

	Description:
		Handles the process of the paradrop. Called from the deployment beacon's action, so it runs on the
		requesting player's machine and its hints reach that player.

	[_location, _type] spawn SAEF_ASA_INS_fnc_HandleInsertion;
*/

params
[
	"_location",
	"_type",
	["_additionalParams", []],
	["_vehicleStart", [0,0,0]]
];

private
[
	"_vehicle",
	"_activeVar",
	"_activeVar_Vehicle",
	"_vehicleVar_Location"
];

_activeVar = format ["SAEF_ASA_INS_%1_CurrentlyActive", toUpper(_type)];
_activeVar_Vehicle = format ["SAEF_ASA_INS_%1_CurrentlyActive_Plane", toUpper(_type)];
_vehicleVar_Location = "SAEF_ASA_INS_Vehicle_Location";

// We're only going to create a vehicle if there isn't one currently active
if (!(missionNamespace getVariable [_activeVar, false])) then
{
	// Publish vehicle creation message to queue
	["Enqueue", ["SAEF_ASA_INS_Queue", [_location, _type, _vehicleStart], "SAEF_ASA_INS_fnc_SpawnVehicle"]] call RS_MQ_fnc_Message;

	private
	[
		"_control"
	];

	_control = 0;
	waitUntil {
		sleep 0.1;

		_vehicle = missionNamespace getVariable [_activeVar_Vehicle, objNull];
		_control = _control + 1;

		((!isNull _vehicle) || (_control >= 100))
	};
};

sleep 5;

_vehicle = missionNamespace getVariable [_activeVar_Vehicle, objNull];

if (isNull _vehicle) exitWith
{
	["SAEF Handle Insertion", 1, format ["Vehicle is NULL! Params: %1", _this]] call RS_fnc_LoggingHelper;

	if (hasInterface) then
	{
		hint "No aircraft is available for the drop right now. Please try again later.";
	};
};

// The aircraft is already flying a paradrop to another beacon (released when that drop is done)
private _busyFor = _vehicle getVariable [_vehicleVar_Location, objNull];
if ((toUpper _type == "PARA") && {!isNull _busyFor} && {_busyFor != _location}) exitWith
{
	["SAEF Handle Insertion", 2, format ["Paradrop already in progress for [%1], rejected request for [%2]", _busyFor, _location]] call RS_fnc_LoggingHelper;

	if (hasInterface) then
	{
		hint "Paradrop is already taking place for another location. Please try again later.";
	};
};

switch toUpper(_type) do
{
	case "PARA": 
	{
		["Player", [_vehicle, _type, _additionalParams]] spawn SAEF_ASA_INS_fnc_Paradrop;
	};

	case "CARGO": 
	{
		["Cargo", [_vehicle, _type, _additionalParams]] spawn SAEF_ASA_INS_fnc_Paradrop;
	};

	default 
	{
		["SAEF Handle Insertion", 1, format ["Unrecognised type: %1", _type]] call RS_fnc_LoggingHelper;
	};
};