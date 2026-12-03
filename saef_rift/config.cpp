class CfgPatches
{
	class SAEF_TOOLBOX_RIFT
	{
		version=2;
		units[]={};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		requiredAddons[]=
		{
			"A3_Data_F",
			"cba_main",
			"SAEF_TOOLBOX_DIAGNOSTICS"
		};
	};
};

class CfgFunctions
{
	class SAEF_RIFT
	{
		class Rift
		{
			file = "saef_rift\Functions";
			class Rift {};			// Init, Enter, Exit, ForceExit, GetState, Stop
			class Dimension {};		// Register, ApplyObject, ApplyAll, IsVisibleTo, Flicker, Sides
			class Site {};			// Create, SetupLocal, Markers, GetNearest
			class Control {};		// Register, Disable, Timeout, Camera
			class Effects {};		// PostProcess, Snowfall, Particles, Sounds, Locator
			class Hazard {};		// Damage, Radio
		};
	};
};

// Rift site compositions: objects placed relative to the site's start object.
// objects[] = { {class, distance, bearing, rotation, height, role}, ... }
// Roles: "" (scenery), "enter" / "exit" (a portal: particles, sound and a trigger that moves a player into /
// out of the Rift), "portal" (enter or exit, picked by the site's direction parameter), "effect" (particles
// and sound only), "screen" (shows the site's camera feed). A site with an "exit" portal films the "enter"
// portal on its screens.
class CfgSAEFRiftSites
{
	class CTRL
	{
		displayName = "Controlled site";
		simulation = 1;
		startObjectRole = "";
		objects[] =
		{
			{"Land_Cargo20_military_green_F", 9.13346, 48.7063, 90, 0, ""},
			{"Tarp_01_Large_Black_F", 5.59661, 1.02981, 0, 0, ""},
			{"DeconShower_02_F", 9.77582, 0.538026, 0, 0, "enter"},
			{"Land_PortableLight_02_double_olive_F", 2.41632, 267.035, -213, 0, ""},
			{"Land_PortableLight_02_double_olive_F", 2.49026, 86.4026, -151, 0, ""},
			{"Land_PortableGenerator_01_F", 3.83065, 94.5914, -328, 0, ""},
			{"Land_PortableWeatherStation_01_olive_F", 5.27852, 230.254, -213, 0, ""},
			{"DeconShower_02_F", 1.85625, 1.6581, -360, 0, "exit"},
			{"RoadCone_F", 5.72612, 284.136, 0, 0, ""},
			{"RoadCone_F", 7.84888, 306.653, 0, 0, ""},
			{"RoadCone_F", 9.42387, 318.041, 0, 0, ""},
			{"RoadCone_F", 11.7499, 330.674, 0, 0, ""},
			{"Land_TripodScreen_01_dual_v1_F", 2.82084, 257.402, -143, 0, "screen"},
			{"Land_TripodScreen_01_large_F", 2.79214, 95.902, -201, 0, "screen"},
			{"RoadBarrier_F", 9.97546, 327.363, -103, 0, ""},
			{"RoadBarrier_F", 6.23903, 298.679, -79, 0, ""},
			{"RoadBarrier_small_F", 8.15459, 315.247, -88, 0, ""}
		};
	};
	class UCTRL
	{
		displayName = "Uncontrolled site";
		simulation = 1;
		startObjectRole = "";
		objects[] =
		{
			{"Land_ShellCrater_02_debris_F", 0.384062, 282.907, 357, 0, "portal"},
			{"Land_ShellCrater_02_large_F", 0.477171, 325.104, 357, 0, ""},
			{"Land_W_sharpStone_02", 6.59579, 97.4186, 357, 0, ""},
			{"CUP_kmen_1_buk", 5.57254, 311.747, 41, 0, ""},
			{"CUP_kmen_1_buk", 5.70331, 54.9927, 122, 0, ""},
			{"CUP_kmen_1_buk", 5.0102, 197.987, 330, 0, ""},
			{"CUP_kmen_1_buk", 4.46199, 157.183, 217, 0, ""}
		};
	};
	class CPOINT
	{
		displayName = "Created point";
		simulation = 0;
		startObjectRole = "";
		objects[] =
		{
			{"Land_Decal_ScorchMark_01_small_F", 0, 0, 0, 1.5, "effect"},
			{"PowerCable_01_Roll_F", 2.6624, 84.4819, 270, 0, ""},
			{"PowerCable_01_Roll_F", 2.76606, 200.125, 15, 0, ""},
			{"PowerCable_01_Roll_F", 2.5795, 308.355, 120, 0, ""},
			{"Land_BatteryPack_01_closed_black_F", 2.53954, 95.5261, 209.999, 0, ""},
			{"Land_BatteryPack_01_closed_black_F", 2.73694, 210.872, 315.003, 0, ""},
			{"Land_BatteryPack_01_closed_black_F", 2.5836, 319.822, 60.0015, 0, ""},
			{"SatelliteAntenna_01_Small_Black_F", 2.53324, 75.931, 255.002, 0, ""},
			{"SatelliteAntenna_01_Small_Black_F", 2.63895, 193.25, 15.0044, 0, ""},
			{"SatelliteAntenna_01_Small_Black_F", 2.47925, 300.402, 120, 0, ""}
		};
	};
	class POINT
	{
		displayName = "Point";
		simulation = 1;
		startObjectRole = "effect";
		objects[] = {};
	};
};

class CfgSounds
{
	#include "Sounds\_Sounds.hpp"
};

class CfgMusic
{
	#include "Sounds\_Music.hpp"
};
