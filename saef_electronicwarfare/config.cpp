class CfgPatches
{
	class SAEF_TOOLBOX_ELECTRONICWARFARE
	{
		version=2;
		units[]=
		{
			"SAEF_ModuleEWDrones"
			,"SAEF_ModuleEWJammer"
			,"SAEF_ModuleEWAirDefence"
			,"SAEF_ModuleEWStandOff"
			,"SAEF_ModuleEWSignature"
			,"SAEF_ModuleEWArtillery"
			,"SAEF_ModuleEWResupply"
		};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		// saef_ai (SAEF_AI_fnc_PhysicalArtillery) is used at run time but not listed: it requires saef_automatedspawning,
		// which requires this addon, so listing it would make a loop
		requiredAddons[]=
		{
			"A3_Data_F",
			"A3_Modules_F",
			"cba_main",
			"SAEF_TOOLBOX_DIAGNOSTICS",
			"SAEF_TOOLBOX_HEADLESS",
			"SAEF_TOOLBOX_AMBIENTCOMBAT",
			"SAEF_TOOLBOX_TASKS",
			"SAEF_TOOLBOX_TFR",
			"SAEF_TOOLBOX_RIFT"
		};
	};
};

class CfgFunctions
{
	class SAEF_EW
	{
		class ElectronicWarfare
		{
			file = "saef_electronicwarfare\Functions";
			class Core
			{
				postInit = 1;		// PostInit, CanLaunch, DefaultClass, NearestEnemyPlayer, Hostile, Notify, Side
			};
			class Module {};		// Eden module handler, dispatches on the module class
			class Drone {};			// Spawn, Tick, Jammed, Spotter, Fpv, Grenade, Loiter, Resupply, Search, MoveTo, Order, PickTarget, Dive, Detonate, Offset, Remove
			class Launcher {};		// Start, Tick, Team
			class Guidance {};		// Missile, Steer, SteerStep, AimPoint, Up
			class Jammer {};		// Register, Remove, SetActive, IsJammed, State, AddAction, ClientInit, ClientTick
			class Detector {};		// Init, Has, Signals, Tick, Display, Scan
			class AirDefence {};	// Register, Town, Live, ServerTick, CoverAt, Launch, FireWatch, Fired, Watch, FindBattery, Intercept, Airburst, UseInterceptor
			class Strike {};		// Init, Salvo, Round, Warning, Fire, RegisterArtillery, Spotted, StandOffRegister, StandOffActions, StandOffAim, StandOffCancel, StandOffFire
			class Signature {};		// Register, ClientInit, Transmission, MarkDetected, Tick, Radio, Vehicles, Hit
			class PlayerDrone {};	// Init, MarkTarget, Arm, ArmLocal, Detonate, ResupplyRegister, ResupplyRequest
			class Tasks {};			// Track, Tick, HasTask, Destination
			class Briefing {};		// Init, Note, Publish, Show
			class Zeus {};			// Init, Drone, ServerDrone, Team, Jammer, Strike
		};
	};
};

class Extended_PreInit_EventHandlers
{
	class SAEF_ElectronicWarfare_PreInitEvent
	{
		init = "call compile preprocessFileLineNumbers 'saef_electronicwarfare\Functions\XEH_preInit.sqf'";
	};
};

// Radio static for a jammed radio (E2); the recordings ship with saef_rift
class CfgSounds
{
	class SAEF_EW_Static_01
	{
		name = "SAEF_EW_Static_01";
		sound[] = {"saef_rift\Sounds\riftradio\RiftRadio_01.ogg", 1, 1.0};
		titles[] = {0, ""};
	};
	class SAEF_EW_Static_02
	{
		name = "SAEF_EW_Static_02";
		sound[] = {"saef_rift\Sounds\riftradio\RiftRadio_04.ogg", 1, 1.0};
		titles[] = {0, ""};
	};
	class SAEF_EW_Static_03
	{
		name = "SAEF_EW_Static_03";
		sound[] = {"saef_rift\Sounds\riftradio\RiftRadio_07.ogg", 1, 1.0};
		titles[] = {0, ""};
	};
};

class CfgFactionClasses
{
	class NO_CATEGORY;
	class SAEF_Modules: NO_CATEGORY
	{
		displayName = "SAEF";
	};
};

class CfgVehicles
{
	class Logic;

	class Module_F: Logic
	{
		class AttributesBase
		{
			class Default;
			class Edit;
			class Combo;
			class Checkbox;
			class CheckboxNumber;
			class ModuleDescription;
			class Units;
		};
		class ModuleDescription
		{
			class AnyBrain;
		};
	};

	// Shared base: server-side, runs once at mission start (or when a synced trigger fires)
	class SAEF_ModuleEWBase: Module_F
	{
		scope = 1;
		scopeCurator = 0;
		category = "SAEF_Modules";
		function = "SAEF_EW_fnc_Module";
		functionPriority = 2;
		isGlobal = 0;
		isTriggerActivated = 1;
		isDisposable = 1;
		is3DEN = 0;
	};

	class SAEF_ModuleEWDrones: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Drone Launch Point";

		class Attributes: AttributesBase
		{
			class Kind: Combo
			{
				property = "SAEF_ModuleEWDrones_Kind";
				displayName = "Drone";
				tooltip = "Spotter orbits this point and reveals players. FPV, grenade drop and loitering munition hunt players near the point";
				typeName = "STRING";
				defaultValue = """FPV""";
				class Values
				{
					class Spotter	{ name = "Spotter (ISR)";		value = "SPOTTER"; };
					class Fpv		{ name = "FPV attack";			value = "FPV"; };
					class Grenade	{ name = "Grenade drop";		value = "GRENADE"; };
					class Loiter	{ name = "Loitering munition";	value = "LOITER"; };
				};
			};
			class Side: Combo
			{
				property = "SAEF_ModuleEWDrones_Side";
				displayName = "Side";
				typeName = "STRING";
				defaultValue = """EAST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class Fibre: Checkbox
			{
				property = "SAEF_ModuleEWDrones_Fibre";
				displayName = "Fibre-optic";
				tooltip = "Fibre-optic drones ignore jammers";
				defaultValue = "false";
			};
			class Radius: Edit
			{
				property = "SAEF_ModuleEWDrones_Radius";
				displayName = "Radius (m)";
				tooltip = "Spotter orbit radius, or how far FPV, grenade and loitering drones search from their target area";
				typeName = "NUMBER";
				defaultValue = "500";
			};
			class Activation: Edit
			{
				property = "SAEF_ModuleEWDrones_Activation";
				displayName = "Activation distance (m)";
				tooltip = "Drones launch only while a hostile player is this close to the point";
				typeName = "NUMBER";
				defaultValue = "2000";
			};
			class Stock: Edit
			{
				property = "SAEF_ModuleEWDrones_Stock";
				displayName = "Stock";
				tooltip = "How many drones this point launches in total (-1 for no limit)";
				typeName = "NUMBER";
				defaultValue = "-1";
			};
			class Interval: Edit
			{
				property = "SAEF_ModuleEWDrones_Interval";
				displayName = "Launch interval (s)";
				tooltip = "Seconds between launches. One drone from this point flies at a time";
				typeName = "NUMBER";
				defaultValue = "120";
			};
			class Class: Edit
			{
				property = "SAEF_ModuleEWDrones_Class";
				displayName = "Drone class (optional)";
				tooltip = "Vehicle class to fly; empty uses the side's Darter (or Greyhawk for loitering munitions)";
				defaultValue = """""";
			};
			class Tag: Edit
			{
				property = "SAEF_ModuleEWDrones_Tag";
				displayName = "Tag (optional)";
				tooltip = "Spotters with a tag only cue drone-spotted artillery with the same tag";
				defaultValue = """""";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Launches enemy drones from this point while hostile players are near";
		};
	};

	class SAEF_ModuleEWJammer: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Jammer";

		class Attributes: AttributesBase
		{
			class Side: Combo
			{
				property = "SAEF_ModuleEWJammer_Side";
				displayName = "Side";
				tooltip = "The side the jammer works for: it jams that side's enemies";
				typeName = "STRING";
				defaultValue = """WEST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class Radius: Edit
			{
				property = "SAEF_ModuleEWJammer_Radius";
				displayName = "Radius (m)";
				tooltip = "0 uses the CBA setting";
				typeName = "NUMBER";
				defaultValue = "0";
			};
			class Drones: Checkbox
			{
				property = "SAEF_ModuleEWJammer_Drones";
				displayName = "Jams drones";
				defaultValue = "true";
			};
			class Radio: Checkbox
			{
				property = "SAEF_ModuleEWJammer_Radio";
				displayName = "Jams radios (TFAR)";
				defaultValue = "false";
			};
			class Gps: Checkbox
			{
				property = "SAEF_ModuleEWJammer_Gps";
				displayName = "Denies GPS";
				defaultValue = "false";
			};
			class Active: Checkbox
			{
				property = "SAEF_ModuleEWJammer_Active";
				displayName = "Starts switched on";
				defaultValue = "true";
			};
			class Toggle: Checkbox
			{
				property = "SAEF_ModuleEWJammer_Toggle";
				displayName = "Players can switch it";
				tooltip = "Adds an ACE action to switch the jammer on and off";
				defaultValue = "true";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Makes each synced object a jammer; destroying the object removes it";
			sync[] = {"AnyVehicle"};
		};
	};

	class SAEF_ModuleEWAirDefence: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Air Defence Site";

		class Attributes: AttributesBase
		{
			class Name: Edit
			{
				property = "SAEF_ModuleEWAirDefence_Name";
				displayName = "Name";
				tooltip = "Without synced objects, looks for saef_ad_<name>_radar(_n) and saef_ad_<name>_launcher_<n>";
				defaultValue = """site""";
			};
			class Side: Combo
			{
				property = "SAEF_ModuleEWAirDefence_Side";
				displayName = "Side";
				typeName = "STRING";
				defaultValue = """EAST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class Radius: Edit
			{
				property = "SAEF_ModuleEWAirDefence_Radius";
				displayName = "Cover radius (m)";
				tooltip = "0 uses the CBA setting";
				typeName = "NUMBER";
				defaultValue = "0";
			};
			class Height: Edit
			{
				property = "SAEF_ModuleEWAirDefence_Height";
				displayName = "Detection height (m)";
				tooltip = "Aircraft and shots below this height (above the ground) are not seen. 0 uses the CBA setting";
				typeName = "NUMBER";
				defaultValue = "0";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Sync a radar and its launchers. Synced objects with weapons are launchers, the rest are radars";
			sync[] = {"AnyVehicle"};
		};
	};

	class SAEF_ModuleEWStandOff: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Stand-off Strike Support";

		class Attributes: AttributesBase
		{
			class Side: Combo
			{
				property = "SAEF_ModuleEWStandOff_Side";
				displayName = "Side that can call it";
				typeName = "STRING";
				defaultValue = """WEST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class Kind: Combo
			{
				property = "SAEF_ModuleEWStandOff_Kind";
				displayName = "Weapon";
				typeName = "STRING";
				defaultValue = """ROCKET""";
				class Values
				{
					class Rocket	{ name = "HIMARS rockets";	value = "ROCKET"; };
					class Glide		{ name = "Glide bomb";		value = "GLIDE"; };
					class Cruise	{ name = "Cruise missile";	value = "CRUISE"; };
				};
			};
			class Uses: Edit
			{
				property = "SAEF_ModuleEWStandOff_Uses";
				displayName = "Uses";
				typeName = "NUMBER";
				defaultValue = "2";
			};
			class TimeOfFlight: Edit
			{
				property = "SAEF_ModuleEWStandOff_TimeOfFlight";
				displayName = "Time of flight (s)";
				typeName = "NUMBER";
				defaultValue = "90";
			};
			class Rounds: Edit
			{
				property = "SAEF_ModuleEWStandOff_Rounds";
				displayName = "Rounds per strike";
				typeName = "NUMBER";
				defaultValue = "4";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Gives a side a map-click strike that lands on the grid after its time of flight";
		};
	};

	class SAEF_ModuleEWSignature: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Signature Strikes";

		class Attributes: AttributesBase
		{
			class Side: Combo
			{
				property = "SAEF_ModuleEWSignature_Side";
				displayName = "Striking side";
				typeName = "STRING";
				defaultValue = """EAST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class DirectionFinding: Checkbox
			{
				property = "SAEF_ModuleEWSignature_DirectionFinding";
				displayName = "Direction-find radio traffic";
				tooltip = "Long-range radio calls made from one spot draw strikes, and the briefing says so";
				defaultValue = "true";
			};
			class Vehicles: Checkbox
			{
				property = "SAEF_ModuleEWSignature_Vehicles";
				displayName = "Strike detected parked vehicles";
				defaultValue = "true";
			};
			class Kind: Combo
			{
				property = "SAEF_ModuleEWSignature_Kind";
				displayName = "Strike without synced guns";
				typeName = "STRING";
				defaultValue = """ARTY""";
				class Values
				{
					class Arty		{ name = "Artillery";	value = "ARTY"; };
					class Rocket	{ name = "Rockets";		value = "ROCKET"; };
					class Glide		{ name = "Glide bomb";	value = "GLIDE"; };
				};
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Strikes players who transmit too long from one spot or park together after being detected. Sync artillery to use real guns";
			sync[] = {"AnyVehicle"};
		};
	};

	class SAEF_ModuleEWArtillery: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Drone-spotted Artillery";

		class Attributes: AttributesBase
		{
			class Tag: Edit
			{
				property = "SAEF_ModuleEWArtillery_Tag";
				displayName = "Spotter tag (optional)";
				tooltip = "Only spotters with this tag cue these guns; empty listens to every spotter of the guns' side";
				defaultValue = """""";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "The synced guns fire on whatever their side's spotter drones find";
			sync[] = {"AnyVehicle"};
		};
	};

	class SAEF_ModuleEWResupply: SAEF_ModuleEWBase
	{
		scope = 2;
		displayName = "EW: Resupply Drone";

		class Attributes: AttributesBase
		{
			class Side: Combo
			{
				property = "SAEF_ModuleEWResupply_Side";
				displayName = "Side that can call it";
				typeName = "STRING";
				defaultValue = """WEST""";
				class Values
				{
					class East	{ name = "OPFOR";		value = "EAST"; };
					class West	{ name = "BLUFOR";		value = "WEST"; };
					class Guer	{ name = "Independent";	value = "GUER"; };
				};
			};
			class Class: Edit
			{
				property = "SAEF_ModuleEWResupply_Class";
				displayName = "Drone class (optional)";
				tooltip = "Empty uses the side's AL-6 Pelican";
				defaultValue = """""";
			};
			class Crate: Edit
			{
				property = "SAEF_ModuleEWResupply_Crate";
				displayName = "Crate class";
				defaultValue = """Box_NATO_Ammo_F""";
			};
			class Cooldown: Edit
			{
				property = "SAEF_ModuleEWResupply_Cooldown";
				displayName = "Cooldown (s)";
				typeName = "NUMBER";
				defaultValue = "600";
			};
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Players can call a drone from this point to drop a crate on them";
		};
	};
};
