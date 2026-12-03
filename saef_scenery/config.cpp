class CfgPatches
{
	class SAEF_TOOLBOX_SCENERY
	{
		version=2;
		units[]={};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		requiredAddons[]=
		{
			"A3_Data_F",
			"3DEN",
			"SAEF_TOOLBOX_DIAGNOSTICS"
		};
	};
};

/*
	Scenery helpers (burning city, lamps off, road objects). Moved from the framework's Toolbox\SceneryHelpers.
	Territory: side territory drawn on the map from Eden region markers, as hexes or historic front lines.
*/

class CfgFunctions
{
	class SAEF_SH
	{
		class SceneryHelpers
		{
			file = "saef_scenery\Functions";
			class AddObjectsToRoad {};
			class BurningCity {};
			class BurningCity_PostProcess {};
			class GetRoadPlacementPositions {};
			class GetSafeMarkerName {};
			class TurnOffAllLamps {};
			class TurnOffCUPLights {};
		};

		class Territory
		{
			file = "saef_scenery\Functions";
			class Territory {};				// SetConfig, GetConfig, Sides, MarkersNamed, MarkerArea, Start, HideSourceMarkers
			class TerritoryHex {};			// Centre, Corners, TestPoints, Candidates, Find, Draw, Direction, Alpha
			class TerritoryFrontLine {};	// Context, AreaDistance, FieldValues, SampleField, ContourLoops, Smooth, Project, Simplify, HatchLines, Find, Draw
			class TerritoryEden {};			// GetMissionConfig, Clear, Bake
		};
	};
};

// Eden: Tools > Bake SAEF territory
class ctrlMenuStrip;
class display3DEN
{
	class Controls
	{
		class MenuStrip: ctrlMenuStrip
		{
			class Items
			{
				class Tools
				{
					items[] += {"SAEF_SH_BakeTerritory"};
				};
				class SAEF_SH_BakeTerritory
				{
					text = "Bake SAEF territory";
					action = "['Bake'] call SAEF_SH_fnc_TerritoryEden;";
				};
			};
		};
	};
};
