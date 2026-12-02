/**
	@namespace RS_CP
	@class CivilianPresence
	@method RS_CP_fnc_Handler
	@file fn_Handler.sqf
	@summary Handles creation of Civilian Presence Modules
    
	@param bool _debug 			(possibly int enum)
	@param string _createdCode 	 
	@param string _deletedCode 	 
	@param bool _useAgents 		(possibly int enum)
	@param bool _usePanicMode 	(possibly int enum)

**/
/*
	fn_Handler.sqf
	Description: Handles creation of Civilian Presence Modules
	Parameters:	
		_debug 			- bool (possibly int enum)
		_createdCode 	- string
		_deletedCode 	- string
		_useAgents 		- bool (possibly int enum)
		_usePanicMode 	- bool (possibly int enum)
*/

params
[
	"_debug",
	"_createdCode",
	"_deletedCode",
	"_useAgents",
	"_usePanicMode",
	"_whiteList",
	"_unitTypes"
];

private
[
	"_locations"
	,"_isWhitelisted"
];

// Get All Locations on Map
_locations = [] call RS_LC_fnc_ListLocations;

// Whitelisted Locations
_isWhitelisted = false;
if (_whiteList != "") then
{
	_locations = [_whiteList] call RS_CP_fnc_GetWhiteListedLocations;
	_isWhitelisted = true;
};

{
	["RS Civilian Presence", 4, (format ["Creating Civilian Presence Module at Location: %1", text _x])] call RS_fnc_LoggingHelper;
	
	if (_isWhitelisted) then
	{
		[_x, _debug, _createdCode, _deletedCode, _useAgents, _usePanicMode, _whiteList, _unitTypes, _locations] call RS_CP_fnc_SpawnPresenceModule;
	}
	else
	{
		["Enqueue", ["RS_CP_ModuleCreationQueue", [(getPos _x), _debug, _createdCode, _deletedCode, _useAgents, _usePanicMode, _whiteList, _unitTypes], "RS_CP_fnc_DelegateHandler"]] call RS_MQ_fnc_Message;
	};
} forEach _locations;