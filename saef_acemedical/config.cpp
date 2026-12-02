class CfgPatches
{
	class SAEF_TOOLBOX_ACEMEDICAL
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
	class RS
	{
		class PreventFullHeal
		{
			file = "saef_acemedical\Functions";
			class PreventFullHeal {};		// ["Method", _params] class, see MIGRATION.md
			class PFH_Init 
			{
				//postInit = 1;
			};
			class PFH_ServerInit 
			{
				//postInit = 1;
			};
		};
	};
};
