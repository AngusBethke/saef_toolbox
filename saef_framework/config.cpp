class CfgPatches
{
	class SAEF_TOOLBOX_FRAMEWORK
	{
		version=2;
		units[]={};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		requiredAddons[]=
		{
			"A3_Data_F",
			"SAEF_TOOLBOX_ADMIN"
		};
	};
};

/*
	SAEF Mission Framework: the standard mission event handlers (initServer, initPlayerLocal, initHeadlessClient,
	onPlayerRespawn call these) and the in-game test runner used by 'saef test'.
	Moved from the framework's FMW\Functions; missions no longer register them in description.ext.
*/

class CfgFunctions
{
	class SAEF_FMW
	{
		class Init
		{
			file = "saef_framework\Functions";
			class AdminActions {};
			class Enabled {};
			class InitHeadlessClient {};
			class InitPlayerLocal {};
			class InitServer {};
			class OnPlayerRespawn {};
		};

		class Test
		{
			file = "saef_framework\Functions";
			class Assert {};
			class RunTests {};
		};
	};
};
