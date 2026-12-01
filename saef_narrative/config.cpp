class CfgPatches
{
	class SAEF_TOOLBOX_NARRATIVE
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
	Narrative helpers (hostage set-up, narrative vehicles). Moved from the framework's Toolbox\Narrative.
*/

class CfgFunctions
{
	class SAEF_NF
	{
		class NarrativeFunctions
		{
			file = "saef_narrative\Functions";
			class Hostage {};
			class Vehicles {};
		};
	};
};
