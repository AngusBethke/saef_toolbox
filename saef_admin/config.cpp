class CfgPatches
{
	class SAEF_TOOLBOX_ADMIN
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
		class Admin
		{
			file = "saef_admin\Functions";
			class Admin {};		// ["Method", _params] class, see MIGRATION.md
			class Admin_AddActions 
			{
				postInit = 1;
			};
			class Admin_Init
			{
				postInit = 1;
			};
		};
	};
};

class Cfg3DEN
{
	class EventHandlers
	{
		class RS_3DEN_EventHandlers
		{
			OnMissionSave = "[""3denHelper"", []] call RS_fnc_Admin;";
		};
	};
};