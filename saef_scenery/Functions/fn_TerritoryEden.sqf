/**
	@namespace SAEF_SH
	@class TerritoryEden
	@method SAEF_SH_fnc_TerritoryEden
	@file fn_TerritoryEden.sqf
	@summary Bakes territory into the mission in the Eden Editor: Bake, Clear, GetMissionConfig

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Bake"] call SAEF_SH_fnc_TerritoryEden;``` (Eden: Tools > Bake SAEF territory)
**/

/*
	fn_TerritoryEden.sqf

	Description:
		Works out the territory overlay inside the Eden Editor and saves it in mission.sqm, so nothing is
		computed when the mission starts. Everything goes in a layer called "SAEF Territory", locked by
		turning off its Transformation attribute. Baking again replaces the layer, and one Ctrl+Z undoes
		a bake.

			HEX			one Eden area marker per hex (ELLIPSE with a negative size)
			FRONTLINE	the pre-computed lines in a game logic's init field, which draws them on every
						machine (Eden can't place POLYLINE markers)

		Both styles add the logic: its init hides the source markers when the mission starts, so they stay
		visible while editing.

		Settings come from description.ext, in SAEF_SH_fnc_Territory's SetConfig order (booleans as 0/1):
			SAEF_SH_Territory[] = {"FRONTLINE", 250, 1, "DiagGrid", 1, 200};

	How to Call:
		["Bake"] call SAEF_SH_fnc_TerritoryEden;		// Eden; also on the Tools menu
		["Clear"] call SAEF_SH_fnc_TerritoryEden;		// Eden
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF SH TerritoryEden";
private _layerName = "SAEF Territory";

/*
	----------------------
	-- GETMISSIONCONFIG --
	----------------------

	Returns description.ext's SAEF_SH_Territory as a SetConfig array, booleans converted from 0/1.
*/
if (toUpper _type == "GETMISSIONCONFIG") exitWith
{
	private _asBoolean = { (_this isEqualTo 1) || { _this isEqualTo true } };

	(getMissionConfigValue ["SAEF_SH_Territory", []]) params
	[
		["_style", "HEX"],
		["_size", 250],
		["_flatTop", 1],
		["_brush", "DiagGrid"],
		["_varyAlpha", 1],
		["_hatchSpacing", 200]
	];

	[_style, _size, _flatTop call _asBoolean, _brush, _varyAlpha call _asBoolean, _hatchSpacing]
};

/*
	-----------
	-- CLEAR --
	-----------

	Deletes every "SAEF Territory" layer and what it holds, plus any saef_sh_territory_ marker left
	outside it (an earlier build renamed markers before setting their other attributes, which left
	blank copies outside the layer).
*/
if (toUpper _type == "CLEAR") exitWith
{
	if (!is3DEN) exitWith {};

	private _bakedLayers = (all3DENEntities select 6) select {
		((_x get3DENAttribute "Name") param [0, ""]) == _layerName
	};
	{
		_x set3DENAttribute ["Transformation", true];
		delete3DENEntities (get3DENLayerEntities _x);
		remove3DENLayer _x;
	} forEach _bakedLayers;

	delete3DENEntities (["MarkersNamed", ["saef_sh_territory_"]] call SAEF_SH_fnc_Territory);
};

/*
	----------
	-- BAKE --
	----------

	Builds the overlay for the current markers and saves it in a new locked "SAEF Territory" layer.
*/
if (toUpper _type == "BAKE") exitWith
{
	if (!is3DEN) exitWith
	{
		[_scriptTag, 1, "[BAKE] Baking only works in the Eden Editor"] call RS_fnc_LoggingHelper;
	};

	["SetConfig", ["GetMissionConfig"] call SAEF_SH_fnc_TerritoryEden] call SAEF_SH_fnc_Territory;
	(["GetConfig"] call SAEF_SH_fnc_Territory) params
	[
		"_style",
		"_size",
		"_flatTop",
		"_brush",
		"_varyAlpha",
		"_hatchSpacing"
	];

	collect3DENHistory
	{
		["Clear"] call SAEF_SH_fnc_TerritoryEden;
		private _layer = -1 add3DENLayer _layerName;
		private _initLines = ['["HideSourceMarkers"] call SAEF_SH_fnc_Territory;'];
		private _logicPosition = [0, 0, 0];

		if (_style == "FRONTLINE") then
		{
			private _frontLines = ["Find", [_size, _hatchSpacing]] call SAEF_SH_fnc_TerritoryFrontLine;
			// Concatenation rather than format, which caps its output length
			_initLines pushBack ('["Draw", ' + (str _frontLines) + '] call SAEF_SH_fnc_TerritoryFrontLine;');

			(_frontLines select 0) params [["_firstLine", []]];
			if (_firstLine isNotEqualTo []) then { _logicPosition = ((_firstLine select 1) select 0) + [0] };
		}
		else
		{
			private _colours = (["Sides"] call SAEF_SH_fnc_Territory) apply { _x select 1 };
			{
				_x params ["_hex", "_sideIndex"];
				_hex params ["_q", "_r"];
				private _position = (["Centre", [_q, _r, _size, _flatTop]] call SAEF_SH_fnc_TerritoryHex) + [0];

				private _marker = create3DENEntity ["Marker", "", _position];
				_marker set3DENAttribute ["markerType", 1];	// Eden reads this back as a number: 0 rectangle, 1 ellipse
				_marker set3DENAttribute ["size2", [-_size, -_size]];
				_marker set3DENAttribute ["rotation", ["Direction", [_flatTop]] call SAEF_SH_fnc_TerritoryHex];
				_marker set3DENAttribute ["brush", _brush];
				_marker set3DENAttribute ["baseColor", _colours select _sideIndex];
				_marker set3DENAttribute ["alpha", ["Alpha", [_q, _r, _varyAlpha]] call SAEF_SH_fnc_TerritoryHex];
				_marker set3DENLayer _layer;
				// Last: the marker is addressed by its name, so the old one stops working after this
				_marker set3DENAttribute ["markerName", format ["saef_sh_territory_hex_%1_%2", _q, _r]];
				_logicPosition = _position;
			} forEach (["Find"] call SAEF_SH_fnc_TerritoryHex);
		};

		private _logic = create3DENEntity ["Logic", "Logic", _logicPosition];
		_logic set3DENAttribute ["Name", "SAEF_SH_Territory_Logic"];
		_logic set3DENAttribute ["Init", _initLines joinString endl];
		_logic set3DENLayer _layer;

		_layer set3DENAttribute ["Transformation", false];
	};

	[_scriptTag, 0, ["[BAKE] Baked %1 territory into the %2 layer", _style, _layerName]] call RS_fnc_LoggingHelper;
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
