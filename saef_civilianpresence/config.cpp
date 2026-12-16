class CfgPatches
{
	class SAEF_TOOLBOX_CIVILIANPRESENCE
	{
		version=3;
		units[]=
		{
			"SAEF_ModuleCivilianPresence",
			"SAEF_ModuleCivilianSetup",
			"SAEF_ModuleCivilianTown",
			"SAEF_ModuleCivilianHome",
			"SAEF_ModuleCivilianWorkplace",
			"SAEF_ModuleCivilianLeisure",
			"SAEF_ModuleCivilianPowerStation",
			"SAEF_ModuleCivilianDamage",
			"SAEF_ModuleCivilianExclusion"
		};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=2.20;
		requiredAddons[]=
		{
			"A3_Data_F",
			"A3_Modules_F",
			"3DEN",
			"cba_main",
			"SAEF_TOOLBOX_DIAGNOSTICS",
			"SAEF_TOOLBOX_HEADLESS",
			"SAEF_TOOLBOX_PLAYER",
			"SAEF_TOOLBOX_SCENERY"
		};
	};
};

/*
	SAEF civilian presence: a civilian population baked into each mission with Eden modules.

		Civilian Presence (master)	once per mission, the mission-wide settings
		Civilian Setup				Eden tool: Tools > Generate SAEF civilian setup fills its radius with the
									modules below, in a "Civilian Presence" layer with one sub-layer per town
		Town, Home, Workplace,		data the mission maker can move, edit, delete or add by hand; the server
		Leisure, Power Station		reads them into records when the mission starts and deletes them
*/

class CfgFunctions
{
	class SAEF_CIVP
	{
		class CivilianPresence
		{
			file = "saef_civilianpresence\Functions";
			class Agent {};						// Materialise, Dematerialise, Get, GetAll
			class Ambience {};					// Lights, TVs, radios, street lamps, dogs
			class Behaviour {};					// Update, NewTarget
			class Config {};					// GetEntry, GetTerrain, GetPopulation, ClassifyBuilding
			class Debug {};						// DrawTowns, LogStatus
			class Events {};					// Incident reporting on every machine, threat changes
			class Manager {};					// Init, Start, Loop, Tick, Failover, Register, settings
			class Insurgency {};				// The loose link to saef_insurgency (sympathisers)
			class ModuleCivilianPresence {};	// The master module's function
			class ModuleData {};				// The data modules' function (does nothing, the manager reads them)
			class Setup {};						// Eden: Generate, Furnish, Clear, Survey and their helpers
			class Resident {};					// Populate, Activity, Panic, Lose, Get, GetByTown, Random, Hash
			class Threat {};					// Report, Incident, Raise, Set, Decay, CheckCombat
			class Power {};						// Register, Check, SetPowered, IsPoweredAt, IsPowered, PublishState, GetZones
			class Town {};						// Register, Get, GetAll, PublishAreas, GetAreas
			class Vehicle {};					// Household cars, drivers, roadblocks and checkpoints
		};
	};
};

/*
	Defaults for every terrain. A mission (through the framework's description.ext) can define the same
	class with per-terrain entries; those win over these. Keywords are matched against the lower-case
	building class name, in the order garage, leisure, workplace, home; ignore wins over them. The power
	lists are exact class names and win over everything.
*/
class CfgSAEFCivilianPresence
{
	class Terrains
	{
		class Default
		{
			population = "Default";
			locationTypes[] = {"NameCityCapital", "NameCity", "NameVillage"};
			// {name, x, y, radius}; empty = the map's locations of locationTypes
			towns[] = {};
			maxTownRadius = 600;
			minTownRadius = 75;
			// Power: a generator station supplies this far (grid stations reach half way to the next one).
			// Power objects within the cluster radius of each other form one station, so damage to any of
			// them is an outage: clusterRadius for generators, gridClusterRadius for the grid (a power
			// plant's or substation's transformers can be a few hundred metres apart)
			generatorRadius = 200;
			clusterRadius = 40;
			gridClusterRadius = 400;
			// Eden: Generate looks for power objects this far around each town (every terrain object in range
			// is checked, so larger is slower); grid stations further out don't count as the next station
			powerSearchRadius = 2000;

			class Roles
			{
				// Homes, workplaces and leisure places need building positions, unless they match outdoor[]
				ignore[] = {"mil_", "cargo_", "bunker", "barracks", "military", "ruin", "_d_", "land_d_", "wreck", "lighthouse", "tower"};
				garage[] = {"garage", "metal_shed"};
				leisure[] = {"church", "chapel", "mosque", "pub", "cafe", "bar_", "kiosk", "hotel", "stadium", "gh_", "slidecastle", "playground"};
				workplace[] = {"shop", "store", "office", "carservice", "fuelstation", "fs_feed", "factory", "warehouse", "shed_ind", "ind_", "hangar", "school", "hospital", "medevac", "research", "market", "barn", "workshop"};
				home[] = {"house", "dum", "slum", "stone", "villa", "apartment", "flat", "home"};
				// Kiosks, fuel pumps, small factories and playgrounds work without going inside
				outdoor[] = {"kiosk", "fs_feed", "smallfactory", "slidecastle", "playground"};

				// Exact class names (not keywords). Grid stations power the area half way to the next grid
				// station; generators only their surroundings (generatorRadius)
				powerGrid[] =
				{
					"Land_PowLines_Transformer_F", "Land_PowerLine_distributor_F", "Land_PowerLine_part_F",
					"Land_PowerLine_03_pole_end_F", "Land_DPP_01_transformer_F", "Land_dp_transformer_F",
					"Land_PowLines_Transformer1_EP1", "Land_Trafostanica_mala", "Land_Trafostanica_velka"
				};
				powerGenerators[] =
				{
					"Land_PowerGenerator_F", "PowerGenerator", "PowerGenerator_EP1", "Land_PortableGenerator_01_F",
					"Land_PortableGenerator_01_black_F", "Land_PortableGenerator_01_sand_F",
					"Land_MobileRadar_01_generator_F", "PowGen_Big", "PowGen_Big_EP1", "Land_Portable_generator_F"
				};
			};
		};
	};

	class Populations
	{
		class Default
		{
			units[] =
			{
				"C_man_1", "C_man_1_1_F", "C_man_1_2_F", "C_man_1_3_F",
				"C_man_polo_1_F", "C_man_polo_2_F", "C_man_polo_3_F", "C_man_polo_4_F", "C_man_polo_5_F", "C_man_polo_6_F",
				"C_man_shorts_1_F", "C_man_shorts_2_F", "C_man_shorts_3_F", "C_man_shorts_4_F",
				"C_Man_casual_1_F", "C_Man_casual_2_F", "C_Man_casual_3_F", "C_Man_casual_4_F", "C_Man_casual_5_F", "C_Man_casual_6_F"
			};
			vehicles[] =
			{
				"C_Offroad_01_F", "C_Hatchback_01_F", "C_SUV_01_F", "C_Van_01_transport_F", "C_Truck_02_transport_F"
			};
			dogs[] = { "Fin_random_F", "Alsatian_Random_F" };
		};
	};

	/*
		Ambience sounds, played locally with playSound3D. Files that don't exist in the modset are skipped.
	*/
	class Ambience
	{
		radioSounds[] =
		{
			"A3\Sounds_F\sfx\radio\ambient_radio1.wss", "A3\Sounds_F\sfx\radio\ambient_radio2.wss",
			"A3\Sounds_F\sfx\radio\ambient_radio3.wss", "A3\Sounds_F\sfx\radio\ambient_radio4.wss",
			"A3\Sounds_F\sfx\radio\ambient_radio5.wss", "A3\Sounds_F\sfx\radio\ambient_radio6.wss",
			"A3\Sounds_F\sfx\radio\ambient_radio7.wss", "A3\Sounds_F\sfx\radio\ambient_radio8.wss"
		};
		tvSounds[] = {};
		barkSounds[] = {};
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

	// Shared base: data modules are read by the manager, never run on their own
	class SAEF_ModuleCivilianBase: Module_F
	{
		scope = 1;
		scopeCurator = 0;
		category = "SAEF_Modules";
		function = "SAEF_CIVP_fnc_ModuleData";
		functionPriority = 1;
		isGlobal = 0;
		isTriggerActivated = 0;
		isDisposable = 0;
		is3DEN = 0;
	};

	class SAEF_ModuleCivilianPresence: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Presence";
		function = "SAEF_CIVP_fnc_ModuleCivilianPresence";

		class Attributes: AttributesBase
		{
			class IntegrateInsurgency: Checkbox
			{
				property = "SAEF_ModuleCivilianPresence_IntegrateInsurgency";
				displayName = "Integrate Insurgency";
				tooltip = "Let the insurgency component recruit from the civilian population";
				defaultValue = "false";
			};

			class MinimumThreatLevel: Combo
			{
				property = "SAEF_ModuleCivilianPresence_MinimumThreatLevel";
				displayName = "Minimum Threat Level";
				tooltip = "No town drops below this level";
				typeName = "NUMBER";
				defaultValue = "0";
				class Values
				{
					class None			{ name = "0: None";					value = 0; };
					class Curfew		{ name = "1: Curfew";				value = 1; };
					class Shelter		{ name = "2: Shelter in place";		value = 2; };
					class Evacuate		{ name = "3: Evacuate";				value = 3; };
					class Warzone		{ name = "4: Active warzone";		value = 4; };
				};
			};

			class CurfewStart: Edit
			{
				property = "SAEF_ModuleCivilianPresence_CurfewStart";
				displayName = "Curfew Start (hour)";
				tooltip = "Hour of the day the curfew starts, for towns at threat level 1. A Town module can override it";
				typeName = "NUMBER";
				defaultValue = "21";
			};

			class CurfewEnd: Edit
			{
				property = "SAEF_ModuleCivilianPresence_CurfewEnd";
				displayName = "Curfew End (hour)";
				tooltip = "Hour of the day the curfew ends. A Town module can override it";
				typeName = "NUMBER";
				defaultValue = "6";
			};

			class WorkStart: Edit
			{
				property = "SAEF_ModuleCivilianPresence_WorkStart";
				displayName = "Work Start (hour)";
				tooltip = "Hour of the day working hours start. A Town module can override it";
				typeName = "NUMBER";
				defaultValue = "8";
			};

			class WorkEnd: Edit
			{
				property = "SAEF_ModuleCivilianPresence_WorkEnd";
				displayName = "Work End (hour)";
				tooltip = "Hour of the day working hours end. A Town module can override it";
				typeName = "NUMBER";
				defaultValue = "17";
			};

			class Population: Edit
			{
				property = "SAEF_ModuleCivilianPresence_Population";
				displayName = "Population";
				tooltip = "A population class from CfgSAEFCivilianPresence >> Populations. Empty uses the terrain's population";
				typeName = "STRING";
				defaultValue = "''";
			};

			class SpawnRange: Edit
			{
				property = "SAEF_ModuleCivilianPresence_SpawnRange";
				displayName = "Spawn Range (m)";
				tooltip = "Civilians exist as agents only within this distance of a player. Evacuees who leave it are gone for good";
				typeName = "NUMBER";
				defaultValue = "600";
			};

			class MaxAgents: Edit
			{
				property = "SAEF_ModuleCivilianPresence_MaxAgents";
				displayName = "Maximum Civilians";
				tooltip = "Most civilian agents alive at once, across all towns";
				typeName = "NUMBER";
				defaultValue = "48";
			};

			class ExecutionLocality: Combo
			{
				property = "SAEF_ModuleCivilianPresence_ExecutionLocality";
				displayName = "Run On";
				tooltip = "The machine that runs the civilians";
				typeName = "STRING";
				defaultValue = "'<any>'";
				class Values
				{
					class Any		{ name = "Least-loaded headless client";	value = "<any>"; };
					class HC1		{ name = "Headless Client 1";				value = "HC1"; };
					class HC2		{ name = "Headless Client 2";				value = "HC2"; };
					class HC3		{ name = "Headless Client 3";				value = "HC3"; };
					class Server	{ name = "Server";							value = "<no-target>"; };
				};
			};

			class AddToZeus: Checkbox
			{
				property = "SAEF_ModuleCivilianPresence_AddToZeus";
				displayName = "Add to Zeus";
				tooltip = "Civilians, their drivers and household cars can be edited by every Zeus as soon as they spawn";
				defaultValue = "true";
			};

			class Debug: Checkbox
			{
				property = "SAEF_ModuleCivilianPresence_Debug";
				displayName = "Debug";
				tooltip = "Draw towns and civilians on the map and log what the civilians do";
				defaultValue = "false";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Turns on civilian presence for the mission. Place once, then add a Civilian Setup module and use Tools > Generate SAEF civilian setup";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianSetup: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Setup";

		class Attributes: AttributesBase
		{
			class Radius: Edit
			{
				property = "SAEF_ModuleCivilianSetup_Radius";
				displayName = "Radius (m)";
				tooltip = "Towns within this distance get a setup. 0 covers the whole map";
				typeName = "NUMBER";
				defaultValue = "0";
			};

			class LimitToAO: Checkbox
			{
				property = "SAEF_ModuleCivilianSetup_LimitToAO";
				displayName = "Only Towns in the AO";
				tooltip = "Only towns inside the territory's playable AO markers (mkr_ao_)";
				defaultValue = "false";
			};

			class HomesPerTown: Edit
			{
				property = "SAEF_ModuleCivilianSetup_HomesPerTown";
				displayName = "Homes per Town";
				tooltip = "At most this many homes per town, spread evenly over it. 0 makes every house a home";
				typeName = "NUMBER";
				defaultValue = "20";
			};

			class OtherHouses: Combo
			{
				property = "SAEF_ModuleCivilianSetup_OtherHouses";
				displayName = "Other Houses";
				tooltip = "What happens to the houses beyond the town's homes: they get a Civilian Damage module";
				typeName = "NUMBER";
				defaultValue = "0";
				class Values
				{
					class Intact	{ name = "Leave intact";						value = 0; };
					class Damaged	{ name = "Damaged";								value = 1; };
					class Mixed		{ name = "Damaged, one in three destroyed";		value = 2; };
					class Destroyed	{ name = "Destroyed";							value = 3; };
				};
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Eden tool. Tools > Generate SAEF civilian setup places towns, homes, workplaces, leisure places and power stations within its radius, with at most Homes per Town homes spread evenly over each town; the other houses can be damaged or destroyed. Towns that already have a layer are left alone";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianTown: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Town";
		canSetArea = 1;
		canSetAreaShape = 1;

		class AttributeValues
		{
			size3[] = {200, 200, -1};
			isRectangle = 0;
		};

		class Attributes: AttributesBase
		{
			class TownName: Edit
			{
				property = "SAEF_ModuleCivilianTown_TownName";
				displayName = "Name";
				typeName = "STRING";
				defaultValue = "''";
			};

			class StartThreatLevel: Combo
			{
				property = "SAEF_ModuleCivilianTown_StartThreatLevel";
				displayName = "Starting Threat Level";
				tooltip = "The town's level when the mission starts; never below the master module's minimum";
				typeName = "NUMBER";
				defaultValue = "0";
				class Values
				{
					class None			{ name = "0: None";					value = 0; };
					class Curfew		{ name = "1: Curfew";				value = 1; };
					class Shelter		{ name = "2: Shelter in place";		value = 2; };
					class Evacuate		{ name = "3: Evacuate";				value = 3; };
					class Warzone		{ name = "4: Active warzone";		value = 4; };
				};
			};

			class CurfewStart: Edit
			{
				property = "SAEF_ModuleCivilianTown_CurfewStart";
				displayName = "Curfew Start (hour)";
				tooltip = "-1 uses the master module's value";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class CurfewEnd: Edit
			{
				property = "SAEF_ModuleCivilianTown_CurfewEnd";
				displayName = "Curfew End (hour)";
				tooltip = "-1 uses the master module's value";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class WorkStart: Edit
			{
				property = "SAEF_ModuleCivilianTown_WorkStart";
				displayName = "Work Start (hour)";
				tooltip = "-1 uses the master module's value";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class WorkEnd: Edit
			{
				property = "SAEF_ModuleCivilianTown_WorkEnd";
				displayName = "Work End (hour)";
				tooltip = "-1 uses the master module's value";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "A town. Homes, workplaces and leisure places inside its area belong to it. Sync it to a Civilian Power Station to put it on that station's grid";
			sync[] = {"SAEF_ModuleCivilianPowerStation"};
		};
	};

	class SAEF_ModuleCivilianHome: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Home";

		class Attributes: AttributesBase
		{
			class Residents: Edit
			{
				property = "SAEF_ModuleCivilianHome_Residents";
				displayName = "Residents";
				typeName = "NUMBER";
				defaultValue = "1";
			};

			class Garage: Checkbox
			{
				property = "SAEF_ModuleCivilianHome_Garage";
				displayName = "Garage";
				tooltip = "The household has a car";
				defaultValue = "false";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "A home: the building nearest to the module";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianWorkplace: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Workplace";

		class Attributes: AttributesBase
		{
			class Workers: Edit
			{
				property = "SAEF_ModuleCivilianWorkplace_Workers";
				displayName = "Workers";
				typeName = "NUMBER";
				defaultValue = "2";
			};

			class OpenHour: Edit
			{
				property = "SAEF_ModuleCivilianWorkplace_OpenHour";
				displayName = "Opens (hour)";
				tooltip = "-1 uses the town's working hours";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class CloseHour: Edit
			{
				property = "SAEF_ModuleCivilianWorkplace_CloseHour";
				displayName = "Closes (hour)";
				tooltip = "-1 uses the town's working hours";
				typeName = "NUMBER";
				defaultValue = "-1";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "A workplace: the building nearest to the module. Residents of the town work here during its hours";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianLeisure: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Leisure Place";

		class Attributes: AttributesBase
		{
			class OpenHour: Edit
			{
				property = "SAEF_ModuleCivilianLeisure_OpenHour";
				displayName = "Busy From (hour)";
				typeName = "NUMBER";
				defaultValue = "10";
			};

			class CloseHour: Edit
			{
				property = "SAEF_ModuleCivilianLeisure_CloseHour";
				displayName = "Busy Until (hour)";
				typeName = "NUMBER";
				defaultValue = "22";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "A cafe, place of worship, park or market where residents spend free time";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianPowerStation: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Power Station";
		canSetArea = 1;
		canSetAreaShape = 0;

		class AttributeValues
		{
			size3[] = {200, 200, -1};
			isRectangle = 0;
		};

		class Attributes: AttributesBase
		{
			class ClusterRadius: Edit
			{
				property = "SAEF_ModuleCivilianPowerStation_ClusterRadius";
				displayName = "Cluster Radius (m)";
				tooltip = "Power objects (transformers, distributors, generators) within this distance belong to the station: damage to any of them cuts the power";
				typeName = "NUMBER";
				defaultValue = "40";
			};

			class StartOff: Checkbox
			{
				property = "SAEF_ModuleCivilianPowerStation_StartOff";
				displayName = "Start Off";
				tooltip = "The station has no power when the mission starts; turn it on with SAEF_CIVP_fnc_Power SetPowered";
				defaultValue = "false";
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "A power station. Everything in its area has power while it works; where areas overlap, any working station is enough, so a generator keeps its surroundings lit when the grid is down. Damage to any power object within the cluster radius cuts it. Its variable name (or station_<n>) is the id for SAEF_CIVP_fnc_Power SetPowered";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianExclusion: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Exclusion";
		canSetArea = 1;
		canSetAreaShape = 1;

		class AttributeValues
		{
			size3[] = {15, 15, -1};
			isRectangle = 1;
		};

		class Attributes: AttributesBase
		{
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "Eden tool. Buildings in this area are left alone when generating the civilian setup: no homes, workplaces, leisure places, garages, damage or interiors (e.g. houses soldiers have taken over)";
			sync[] = {};
		};
	};

	class SAEF_ModuleCivilianDamage: SAEF_ModuleCivilianBase
	{
		scope = 2;
		displayName = "Civilian Damage";

		class Attributes: AttributesBase
		{
			class State: Combo
			{
				property = "SAEF_ModuleCivilianDamage_State";
				displayName = "State";
				typeName = "NUMBER";
				defaultValue = "1";
				class Values
				{
					class Damaged	{ name = "Damaged";		value = 1; };
					class Destroyed	{ name = "Destroyed";	value = 2; };
				};
			};

			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "The building nearest to the module starts the mission damaged (windows and some walls) or destroyed (a ruin). Works with a Civilian Presence module in the mission";
			sync[] = {};
		};
	};
};

// Eden: Tools > Generate / Clear SAEF civilian setup
class ctrlMenuStrip;
class display3DEN
{
	class Controls
	{
		class MenuStrip: ctrlMenuStrip
		{
			class Items
			{
				class Tools
				{
					items[] += {"SAEF_CIVP_GenerateSetup", "SAEF_CIVP_FurnishSetup", "SAEF_CIVP_SurveySetup", "SAEF_CIVP_ClearSetup"};
				};
				class SAEF_CIVP_FurnishSetup
				{
					text = "Furnish SAEF civilian buildings (ZEI)";
					action = "['Furnish'] call SAEF_CIVP_fnc_Setup;";
				};
				class SAEF_CIVP_GenerateSetup
				{
					text = "Generate SAEF civilian setup";
					action = "['Generate'] call SAEF_CIVP_fnc_Setup;";
				};
				class SAEF_CIVP_SurveySetup
				{
					text = "Survey SAEF civilian buildings";
					action = "['Survey'] call SAEF_CIVP_fnc_Setup;";
				};
				class SAEF_CIVP_ClearSetup
				{
					text = "Clear SAEF civilian setup";
					action = "['Clear'] call SAEF_CIVP_fnc_Setup;";
				};
			};
		};
	};
};
