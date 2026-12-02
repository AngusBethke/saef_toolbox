/*
	fn_JsonLogger.sqf

	Description:
		Builds JSON from SQF values (BuildItem, BuildItems, CreateJsonItem, Format) and logs it through
		RS_fnc_LoggingHelper (Log, LogItem, LogItems), so JSON output follows RS_Global_LogLevel like any
		other log line. The log methods default to INFO (3), which is off at the default log level (2).

	How to Call:
		["Log", [_title, _json, _level]] call SAEF_LOG_fnc_JsonLogger;		// _level optional, default 3
		["LogItem", [_name, _value]] call SAEF_LOG_fnc_JsonLogger;			// logged at INFO
		["LogItems", [[_name, _value], ...]] call SAEF_LOG_fnc_JsonLogger;	// logged at INFO
		private _json = ["BuildItems", [[_name, _value], ...]] call SAEF_LOG_fnc_JsonLogger;
*/

params
[
	"_type",
	["_params", []]
];

// Set the script tag
private
[
	"_scriptTag"
];

_scriptTag = "SAEF JSON Logger";

/*
	-------------
	-- LOG --
	-------------

	Logs a string with title, at the given level (default INFO)
*/
if (toUpper(_type) == "LOG") exitWith
{
	_params params
	[
		["_title", "", [""]],
		"_item",
		["_level", 3, [0]]
	];

	[_title, _level, ["%1", _item]] call RS_fnc_LoggingHelper;
};

/*
	-------------
	-- LOGITEM --
	-------------

	Logs a single item in Json Format
*/
if (toUpper(_type) == "LOGITEM") exitWith
{
	if ((missionNamespace getVariable ["RS_Global_LogLevel", 2]) < 3) exitWith {};

	["SAEF JSON", 3, (["BuildItem", _params] call SAEF_LOG_fnc_JsonLogger)] call RS_fnc_LoggingHelper;
};

/*
	--------------
	-- LOGITEMS --
	--------------

	Logs an array of items in Json Format
*/
if (toUpper(_type) == "LOGITEMS") exitWith
{
	if ((missionNamespace getVariable ["RS_Global_LogLevel", 2]) < 3) exitWith {};

	["SAEF JSON", 3, (["BuildItems", _params] call SAEF_LOG_fnc_JsonLogger)] call RS_fnc_LoggingHelper;
};

/*
	---------------
	-- BUILDITEM --
	---------------

	Builds a single item in Json Format
*/
if (toUpper(_type) == "BUILDITEM") exitWith
{
	// Return formatted item
	(format ["{%1}", (["CreateJsonItem", _params] call SAEF_LOG_fnc_JsonLogger)])
};

/*
	----------------
	-- BUILDITEMS --
	----------------

	Builds an array of items in Json Format
*/
if (toUpper(_type) == "BUILDITEMS") exitWith
{
	private
	[
		"_items",
		"_itemsToRemove"
	];

	_items = "";
	_itemsToRemove = [];

	{
		_x params
		[
			"_name",
			"_value"
		];

		if (isNil "_value") then
		{
			_itemsToRemove pushBack _x;
		};
	} forEach _params;

	_params = _params - _itemsToRemove;

	{
		_items = _items + (["CreateJsonItem", _x] call SAEF_LOG_fnc_JsonLogger);

		if (_forEachIndex < ((count _params) - 1)) then
		{
			_items = _items + ",";
		};
	} foreach _params;

	// Return the items
	(format ["{%1}", _items])
};

/*
	--------------------
	-- CREATEJSONITEM --
	--------------------

	Creates a single json item
*/
if (toUpper(_type) == "CREATEJSONITEM") exitWith
{
	_params params
	[
		"_name",
		"_value",
		["_valueIsPreFormatted", false]
	];

	private
	[
		"_item"
	];

	if (isNil "_value") exitWith {};

	if (_valueIsPreFormatted) then
	{
		_item = (format ["""%1"":%2", _name, (["Format", _value] call SAEF_LOG_fnc_JsonLogger)]);
	}
	else
	{
		_item = (format ["""%1"":""%2""", _name, (["Format", _value] call SAEF_LOG_fnc_JsonLogger)]);
	};

	// Return the json item
	_item
};

/*
	------------
	-- FORMAT --
	------------

	Formats string or array for JSON
*/
if (toUpper(_type) == "FORMAT") exitWith
{
	if !(_params isEqualType []) exitWith 
	{
		_params
	};

	private
	[
		"_items"
	];

	_items = [];
	
	{
		_items pushBack (text (format ["%1", _x]));
	} forEach _params;

	// Return the json array
	_items
};

// Log warning if type is not recognised
[_scriptTag, 2, (format ["Unrecognised type [%1], nothing is being executed!", _type])] call RS_fnc_LoggingHelper;