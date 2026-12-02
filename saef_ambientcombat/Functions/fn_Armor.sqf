/*
	fn_Armor.sqf

	Description:
		Handles armor methods and functionality for the ambient combat toolset
*/

params
[
	"_type",
	["_params", []]
];

private
[
	"_scriptTag"
];

_scriptTag = "SAEF Ambient Combat - Armor";

/*
	------------
	-- CREATE --
	------------

	Creates the unit and runs the anti-air function
*/
if (toUpper(_type) == "CREATE") exitWith
{
	_params params
	[
		"_marker",
		"_secondaryMarker",
		"_areaTag",
		"_runVariable"
	];

	(["GetConfigByTagOrMarker", [_areaTag]] call SAEF_AC_fnc_Helpers) params
	[
		"_blockPatrol",
		"_blockGarrison",
		"_units",
		"_side",
		"_lightVehicles",
		"_heavyVehicles",
		"_paraVehicles",
		"_playerValidation",
		"_groupScripts",
		"_queueValidation",
		"_defaultDetector",
		"_useAiDirector",
		"_aiDirectorParams",
		"_paraStartPosVariable"
	];
	
	private
	[
		"_spawnParams"
	];

	_spawnParams = 
	[
		_marker, 
		"CA", 
		_heavyVehicles, 
		_side, 
		1, 
		_secondaryMarker, 
		50, 
		50, 
		{},
		false,
		"",
		{true},
		[],
		{true},
		true,
		[
			_runVariable,
			120
		]
	];

	["Enqueue", ["SAEF_SpawnerQueue", _spawnParams, "SAEF_AS_fnc_Spawner"]] call RS_MQ_fnc_Message;
};

// Log warning if type is not recognised
[_scriptTag, 2, (format ["Unrecognised type [%1], nothing is being executed!", _type])] call RS_fnc_LoggingHelper;