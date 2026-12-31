class CfgPatches
{
	class SAEF_TOOLBOX_TFR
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
	class RS_TFR
	{
		class TFR
		{
			file = "saef_tfr\Functions";
			class Catch_OnRadiosReceived 
			{
				postInit = 1;
			};
			class JamTfrRadios {};
		};
	};

	/*
		Backpack On Chest (zade_boc 1.2) hands a radio backpack's settings to TFAR in the form TFAR 0.9 took, which is a
		script error in TFAR 1.0 and loses the settings. This replaces that one function; the mod isn't needed for it.
	*/
	class zade_boc
	{
		tag = "zade_boc";
		class utility
		{
			class pasteRadioSettings
			{
				file = "saef_tfr\Functions\fn_PasteRadioSettings.sqf";
			};
		};
	};
};