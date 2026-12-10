/**
	@namespace SAEF_AAR
	@class AfterActionReport
	@file XEH_preInit.sqf
	@summary Adds the CBA settings for the after action report recorder
**/
/*
	XEH_preInit.sqf

	Description:
		CBA settings for the after action report recorder. SAEF's values are forced by the server through the modset's
		cba_settings.sqf; a mission can turn the recorder off in cba_settings.mission.sqf.
*/

private _category = "SAEF After Action Report";

["SAEF_AAR_Enabled", "CHECKBOX", ["Record after action report", "Records positions and events on the server for the after action report replay"], [_category, "General"], true, 1] call CBA_fnc_addSetting;
["SAEF_AAR_SampleSeconds", "SLIDER", ["Sample interval (s)", "How often unit and vehicle positions are sampled; only those that moved are written"], [_category, "General"], [1, 10, 1, 0], 1] call CBA_fnc_addSetting;
["SAEF_AAR_TrackAI", "CHECKBOX", ["Track AI", "Also record AI units and vehicles, not only players"], [_category, "General"], true, 1] call CBA_fnc_addSetting;
