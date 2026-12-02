class CfgPatches
{
	class SAEF_TOOLBOX_STATTRACK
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

class CfgFunctions
{
	class RS_ST
	{
		class StatTrack
		{
			file = "saef_stattrack\Functions";
			class StatLog {};		// ["Method", _params] class, see MIGRATION.md
			class StatTracker {};		// ["Method", _params] class, see MIGRATION.md
			class Handler {};
			class Incrementer {};
			class InitStatTrack 
			{
				postInit = 1;
			};
		};
	};
};