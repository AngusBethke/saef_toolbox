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
			"A3_Data_F"
		};
	};
};

/*
	Scenery helpers (burning city, lamps off, road objects). Moved from the framework's Toolbox\SceneryHelpers.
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
	};
};
