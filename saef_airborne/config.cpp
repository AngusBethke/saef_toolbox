class CfgPatches
{
	class SAEF_TOOLBOX_AIRBORNE
	{
		version=2;
		units[]={};
		weapons[]={};
		author="Rabid Squirrel";
		requiredVersion=0.1;
		requiredAddons[]=
		{
			"A3_Data_F",
			"SAEF_TOOLBOX_VEHICLE",
			"SAEF_TOOLBOX_ELECTRONICWARFARE"
		};
	};
};

/*
	Airborne insertion: the invasion (mass drop at mission start), beacon paradrops and cargo drops, ambient
	fly-overs and helicopter insertions. Replaces saef_invasion (RS_INV) and saef_supports\Insertion (SAEF_ASA_INS);
	see MIGRATION.md and saef_airborne\readme.md.
*/
class CfgFunctions
{
	class SAEF_ABN
	{
		class Airborne
		{
			file = "saef_airborne\Functions";
			class Aircraft {};		// ["Method", _params] class
			class Cargo {};			// ["Method", _params] class
			class Flares {};		// ["Method", _params] class
			class Flight {};		// ["Method", _params] class
			class Helicopter {};	// ["Method", _params] class
			class Init {};
			class Invasion {};		// ["Method", _params] class
			class Passenger {};		// ["Method", _params] class
		};
	};
};

/*
	Aircraft profiles: how each aircraft flies and how passengers leave it. A profile is found for the aircraft's
	class or the nearest parent class that has one, else Default. A mission can add or override profiles with its
	own CfgSAEFAirborneAircraft in description.ext (checked first, a property at a time).

	jumpStyle		EJECT (players get the parachute backpack and eject over the drop zone)
					or STATICLINE (IFA3 static line: stand up at the red light, jump from the door at the green)
	parachute		Backpack given to EJECT jumpers
	height			Cruise height above the terrain, in metres
	speed			Waypoint speed: LIMITED, NORMAL or FULL
	spawnSpeed		Forward speed given at spawn, in m/s (0: twice a plane's stall speed, none for a helicopter)
	doorAnimation	Animation opened on spawn (e.g. a cargo door), "" for none
	extraCrew[]		Unit classes added to the crew (aircraft whose crew the engine leaves short)
	cargoChute		Parachute used for cargo drops
	dummyChute		Empty parachute dropped by ambient fly-overs
	lights			IFA3: red and green jump lights; NONE: no lights
*/
class CfgSAEFAirborneAircraft
{
	class Default
	{
		jumpStyle = "EJECT";
		parachute = "ACE_NonSteerableParachute";
		height = 350;
		speed = "LIMITED";
		spawnSpeed = 0;
		doorAnimation = "";
		extraCrew[] = {};
		cargoChute = "B_Parachute_02_F";
		dummyChute = "B_Parachute_02_F";
		lights = "NONE";
	};

	class LIB_C47_Skytrain
	{
		jumpStyle = "STATICLINE";
		height = 300;
		speed = "FULL";
		spawnSpeed = 30;
		doorAnimation = "Hide_Door";
		dummyChute = "LIB_US_Parachute";
		lights = "IFA3";
	};

	class RHS_C130J
	{
		extraCrew[] = {"rhsusf_airforce_pilot"};
	};
};
