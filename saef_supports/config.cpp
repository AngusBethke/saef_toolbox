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
	ACE support actions (air, transport and mobile support objects) and helicopter/paradrop insertion.
	Moved from the mission-side Toolbox (Toolbox\AceSupportActions, Toolbox\ASA_Insertion) in the SAEF Mission
	Framework. Function names are unchanged (SAEF_ASA_fnc_*, SAEF_ASA_INS_fnc_*), so missions that still register
	their own copies keep working: the mod's versions are final and take precedence.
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

	class SAEF_ASA_INS
	{
		class AceSupportActions
		{
			file = "saef_supports\Insertion\Functions";
			class Helicopter {};		// ["Method", _params] class, see MIGRATION.md
			class Paradrop {};		// ["Method", _params] class, see MIGRATION.md
			class HandleInsertion {};
			class Init {};
			class SpawnVehicle {};
		};
	};
};