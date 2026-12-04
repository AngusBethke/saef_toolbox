class CfgPatches
{
	class SAEF_TOOLBOX_SUPPORTS
	{
		version=2;
		units[]={};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		requiredAddons[]=
		{
			"A3_Data_F",
			"SAEF_TOOLBOX_MESSAGEQUEUE",
			"SAEF_TOOLBOX_VEHICLE"
		};
	};
};

/*
	ACE support actions (air, transport and mobile support objects, deployment beacons). Moved from the
	mission-side Toolbox (Toolbox\AceSupportActions) in the SAEF Mission Framework. What happens after a beacon
	asks for a paradrop or cargo drop, and helicopter insertion, live in saef_airborne (SAEF_ABN).
*/
class CfgFunctions
{
	class SAEF_ASA
	{
		class AceSupportActions
		{
			file = "saef_supports\AceSupportActions\Functions";
			class SupportHandler {};		// ["Method", _params] class, see MIGRATION.md
			class PlayerActions {};		// ["Method", _params] class, see MIGRATION.md
			class MSO {};		// ["Method", _params] class, see MIGRATION.md
			class CustomCallsigns {};
			class DeploymentBeacon {};
			class HandleDeploymentBeaconPlacement {};
			class InitPlayer {};
			class InitServer {};
			class MobileSupportObject {};
			class TimeUntilGivenTime {};
		};
	};
};