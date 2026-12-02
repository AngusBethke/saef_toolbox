class CfgPatches
{
	class SAEF_TOOLBOX_THERIFT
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
	class RS_Rift
	{
		class TheRift
		{
			file = "saef_therift\Functions";
			class CreateRiftInteractionCamera {};
			class CreateRiftInteractionPoint {};
			class CreateRiftInteractionSounds {};
			class CreateRiftInteractionTrigger{};
			class CreateRiftParticleEffect {};
			class DeleteRiftParticleEffects {};
			class FindRiftInteractionPoint {};
			class FindRiftInteractionPointAceAction {};
			class FlickerObject {};
			class GetNearestRiftInteractionPoint {};
			class Init {};		// not post-init: a mission that uses the Rift calls [] call RS_Rift_fnc_Init on every machine
			class ObjectHideHandler {};
			class PostProcessEffectsHandler {}; 
			class RegisterRiftControlObject {};
			class RiftControlObjectTimeout {};
			class RegisterRiftInteractionPoint {};
			class RiftControlObject {};
			class RiftDamageHandler {};
			class RiftForcefulExit {};
			class RiftMarkerHandler {};
			class RiftSwitch {};
		};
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