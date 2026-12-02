/**
	@namespace SAEF_ASA
	@class MSO
	@method SAEF_ASA_fnc_MSO
	@file fn_MSO.sqf
	@summary MSO methods: AddActions, AddSubFolders

	@param string _type The method to run
	@param ?array _params The method's parameters (the same as the function it replaces took)

	@usage ```["AddActions", [...]] call SAEF_ASA_fnc_MSO;```
**/

/*
	fn_MSO.sqf

	Description:
		MSO methods. Each method keeps the code of the function it replaced (SAEF_ASA_fnc_MSO_AddActions, SAEF_ASA_fnc_MSO_AddSubFolders); see MIGRATION.md.

	How to Call:
		[
			_type,		// The method: AddActions, AddSubFolders
			_params		// (Optional) The method's parameters
		] call SAEF_ASA_fnc_MSO;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_ASA MSO";

/*
	-- ADDACTIONS --
	(no summary)
	Was SAEF_ASA_fnc_MSO_AddActions.
*/
if (toUpper _type == "ADDACTIONS") exitWith
{
	_params call
	{
		params
		[
			["_object", objNull]
		];

		// Exits script if the object requested doesn't exist
		if (isNull _object) exitWith 
		{
			["SAEF_ASA_fnc_MSO (AddActions)", 1, (format ["Cannot add ACE Actions to an object that does not exist!"])] call RS_fnc_LoggingHelper;
		};

		/* Supports Region */
		if (missionNamespace getVariable ["SAEF_ASA_Supports_Enabled", false]) then
		{
			private
			[
				"_action",
				"_airSupportsParent"
			];

			// Support Actions Parent
			_action = ["SAEF_ASA_Supports","Player Supports","",{},
				{(missionNamespace getVariable ["SAEF_ASA_Supports_Enabled", false])},{},[], [0,0,0], 100] call ace_interact_menu_fnc_createAction;

			[_object, 0, ["ACE_MainActions"], _action] call ace_interact_menu_fnc_addActionToObject;
			_airSupportsParent = ["ACE_MainActions", "SAEF_ASA_Supports"];

			/* Air Supports Region */
			if (missionNamespace getVariable ["SAEF_ASA_AirSupport_Enabled", false]) then
			{
				// Air Support Info
				_action = ["SAEF_ASA_AirSupport_Status", "Air Support Status", "", {
					if (missionNamespace getVariable ["SAEF_ASA_AirSupport_Available", false]) then
					{
						hint "Air Support Available";
					}
					else
					{
						private
						[
							"_availableTime"
						];

						// Derive the Time Remaining for the supports
						_availableTime = [false, 0, "SAEF_ASA_AirSupport_Available_Time"] call SAEF_ASA_fnc_TimeUntilGivenTime;
						_availableTime params ["_min", "_sec"];
				
						if (_min > 0) then
						{
							hint format ["Air Support on Cool Down, Available in %1m %2s", _min, _sec];
						}
						else
						{
							hint format ["Air Support on Cool Down, Available in %1s", _sec];
						};
					};
				}, {!(missionNamespace getVariable ["SAEF_ASA_AirSupport_Finished", false])}, {}, [], [0,0,0], 100] call ace_interact_menu_fnc_createAction;

				[_object, 0, _airSupportsParent, _action] call ace_interact_menu_fnc_addActionToObject;

				_subfolderValidationCodeBlock = {
					(missionNamespace getVariable ["SAEF_ASA_AirSupport_Unlimited", false]) || (missionNamespace getVariable ["SAEF_ASA_AirSupport_Available", false])
				};

				_airSupportCodeBlock = {
					params ["_target", "_player", "_params"];
					_params = ["SAEF_ASA_AirSupport"] + _params;
			
					if (missionNamespace getVariable ["SAEF_ASA_AirSupport_Unlimited", false]) then
					{
						["Player", _params] call SAEF_ASA_fnc_SupportHandler;
					}
					else
					{
						if (missionNamespace getVariable ["SAEF_ASA_AirSupport_Available", false]) then
						{
							missionNamespace setVariable ["SAEF_ASA_AirSupport_Available", false, true];
							["Player", _params] call SAEF_ASA_fnc_SupportHandler;
						};
					};
				};

				_airSupportValidationCodeBlock = {
					(missionNamespace getVariable ["SAEF_ASA_AirSupport_Unlimited", false]) || (missionNamespace getVariable ["SAEF_ASA_AirSupport_Available", false])
				};
		
				// Code block to generate the sub folders
				["AddSubFolders", [_object, "SAEF_ASA_Supports_AirSupport_List", "SAEF_ASA_AirSupport", _airSupportsParent, _subfolderValidationCodeBlock, _airSupportCodeBlock, _airSupportValidationCodeBlock]] call SAEF_ASA_fnc_MSO;
			};
			/* End of Air Supports Region */
	
			/* Transport Supports Region */
			if (missionNamespace getVariable ["SAEF_ASA_TransportSupport_Enabled", false]) then
			{
				private
				[
					"_subfolderValidationCodeBlock",
					"_airSupportCodeBlock",
					"_airSupportValidationCodeBlock"
				];

				_subfolderValidationCodeBlock = {
					(missionNamespace getVariable ["SAEF_ASA_TransportSupport_Available", false])
				};

				_airSupportCodeBlock = {
					params ["_target", "_player", "_params"];
					_params = ["SAEF_ASA_TransportSupport"] + _params;
			
					if (missionNamespace getVariable ["SAEF_ASA_TransportSupport_Available", false]) then
					{
						missionNamespace setVariable ["SAEF_ASA_TransportSupport_Available", false, true];
						["Player", _params] call SAEF_ASA_fnc_SupportHandler;
					};
				};

				_airSupportValidationCodeBlock = {
					(missionNamespace getVariable ["SAEF_ASA_TransportSupport_Available", false])
				};
		
				// Code block to generate the sub folders
				["AddSubFolders", [_object, "SAEF_ASA_Supports_TransportSupport_List", "SAEF_ASA_TransportSupport", _airSupportsParent, _subfolderValidationCodeBlock, _airSupportCodeBlock, _airSupportValidationCodeBlock]] call SAEF_ASA_fnc_MSO;
			};
			/* End of Transport Supports Region */
		};
	};
};

/*
	-- ADDSUBFOLDERS --
	(no summary)
	Was SAEF_ASA_fnc_MSO_AddSubFolders.
*/
if (toUpper _type == "ADDSUBFOLDERS") exitWith
{
	_params call
	{
		params
		[
			"_object",
			"_supportVariable",
			"_givenSubfolderName",
			"_airSupportsParent",
			"_subfolderValidationCodeBlock",
			"_airSupportCodeBlock",
			"_airSupportValidationCodeBlock"
		];

		private
		[
			"_airSupportsList"
		];

		// Air Supports ACE Actions for all listed supports
		_airSupportsList = missionNamespace getVariable [_supportVariable, []]; 

		// Outer Array for Supports Sub Folder
		{
			private
			[
				"_j",
				"_currentAirSupportsParent"
			];

			_j = _forEachIndex;
			_x params
			[
				"_subFolder",
				"_airSupports",
				["_image", ""]
			];

			_subfolderName = _givenSubfolderName;
			_currentAirSupportsParent = _airSupportsParent;

			// If we dont want it in the root folder
			if (toUpper(_subFolder) != "ROOT") then
			{
				private
				[
					"_action"
				];

				// Set the name of the subfolder
				_subfolderName = format["%1_%2", _subfolderName, _j];

				if (missionNamespace getVariable ["SAEF_ASA_ExtendedLogging", false]) then
				{
					["SAEF_ASA_fnc_MSO (AddActions)", 4, (format ["Sub Folder Name [%1] Description [%2]", _subfolderName, _subFolder])] call RS_fnc_LoggingHelper;
				};

				// Add the Subfolder to Air Supports
				_action = [_subfolderName, _subFolder, _image, {}, _subfolderValidationCodeBlock, {}, [], [0,0,0], 100] call ace_interact_menu_fnc_createAction;

				[_object, 0, _airSupportsParent, _action] call ace_interact_menu_fnc_addActionToObject;

				// Set the new action parent for each support
				_currentAirSupportsParent = _airSupportsParent + [_subfolderName];

				if (missionNamespace getVariable ["SAEF_ASA_ExtendedLogging", false]) then
				{
					["SAEF_ASA_fnc_MSO (AddActions)", 4, (format ["Adding action to object [%1] with air support parent [%2]", _object, _airSupportsParent])] call RS_fnc_LoggingHelper;
				};
			};

			// Inner Array for Each Air Support
			{
				private
				[
					"_i",
					"_name",
					"_action"
				];

				_i = _forEachIndex;
				_name = format["%1_%2", _subfolderName, _i];
				_x params
				[
					"_description",
					"_plane",
					["_scripts", []],
					["_loadout", ""],
					["_image", ""],
					["_customCallsigns", ""]
				];

				if (missionNamespace getVariable ["SAEF_ASA_ExtendedLogging", false]) then
				{
					["SAEF_ASA_fnc_MSO (AddActions)", 4, (format ["Name [%1] Description [%2]", _name, _description])] call RS_fnc_LoggingHelper;
				};

				_action = [_name, _description, _image, _airSupportCodeBlock, _airSupportValidationCodeBlock, {}, [_plane, _scripts, _loadout, _customCallsigns], [0,0,0], 100] call ace_interact_menu_fnc_createAction;

				[_object, 0, _currentAirSupportsParent, _action] call ace_interact_menu_fnc_addActionToObject;

				if (missionNamespace getVariable ["SAEF_ASA_ExtendedLogging", false]) then
				{
					["SAEF_ASA_fnc_MSO (AddActions)", 4, (format ["Adding action to object [%1] with current air support parent [%2]", _object, _currentAirSupportsParent])] call RS_fnc_LoggingHelper;
				};

			} forEach _airSupports;

		} forEach _airSupportsList;
	};
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
