class CfgPatches
{
	class SAEF_TOOLBOX_INVASION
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
	class RS_INV
	{
		class Invasion
		{
			file = "saef_invasion\Functions";
			class Client {};		// ["Method", _params] class, see MIGRATION.md
			class Server {};		// ["Method", _params] class, see MIGRATION.md
		};
	};
};