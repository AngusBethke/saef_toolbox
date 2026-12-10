class CfgPatches
{
	class SAEF_TOOLBOX_AAR
	{
		version=2;
		units[]=
		{
			"SAEF_ModuleAARStart"
		};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=2.18;		// toJSON
		requiredAddons[]=
		{
			"A3_Data_F",
			"A3_Modules_F",
			"cba_main",
			"SAEF_TOOLBOX_DIAGNOSTICS"
		};
	};
};

class CfgFunctions
{
	class SAEF_AAR
	{
		class AfterActionReport
		{
			file = "saef_aar\Functions";
			class Core
			{
				postInit = 1;		// PostInit, ForwardTreatment
			};
			class Recorder {};		// Init, WaitForStart, Start, Started, Ended, Time, Write, End
			class Entity {};		// Id, Register, Tracked, Kind, Side, Name, At
			class Sampler {};		// Start, Tick, Candidates
			class Events {};		// Init, Killed, Unconscious, Treatment, Respawned
			class Tasks {};			// Start, Tick, Ids, Destination, Title
			class Attendance {};	// Start, Sweep, Connected, Disconnected, Player, LinkEntity, Add, Write
			class Sink {};			// Open, Mode, Write, Attendance, Close, Rpt
			class Module {};		// Eden module handler for the AAR Start module
		};
	};
};

class Extended_PreInit_EventHandlers
{
	class SAEF_AAR_PreInitEvent
	{
		init = "call compile preprocessFileLineNumbers 'saef_aar\Functions\XEH_preInit.sqf'";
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

	class SAEF_ModuleAARStart: Module_F
	{
		scope = 2;
		scopeCurator = 0;
		displayName = "AAR Start (Area of Operations)";
		category = "SAEF_Modules";

		function = "SAEF_AAR_fnc_Module";
		functionPriority = 1;
		isGlobal = 0;
		isTriggerActivated = 0;
		isDisposable = 1;
		is3DEN = 0;

		// The area is set like a trigger's: the after action report's clock starts when the first player enters it
		canSetArea = 1;
		canSetAreaShape = 1;
		canSetAreaHeight = 0;

		class AttributeValues
		{
			size3[] = {500, 500, -1};
			isRectangle = 0;
		};

		class Attributes: AttributesBase
		{
			class ModuleDescription: ModuleDescription{};
		};

		class ModuleDescription: ModuleDescription
		{
			description = "After action report: marks the area of operations. Recording starts (time 0) when the first player enters the area, so the briefing and staging are left out of the replay. One per mission.";
			sync[] = {};
		};
	};
};
