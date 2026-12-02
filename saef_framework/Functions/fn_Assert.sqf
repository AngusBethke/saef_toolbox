/*
	fn_Assert.sqf

	Description:
		Records one test result in the RPT as "[SAEF TEST] PASS <name>" or "[SAEF TEST] FAIL <name>: <detail>".
		Used by test scripts that 'saef test' injects into a mission build.

	Parameters:
		_name		String: dotted test name, e.g. "init.mission_setup"
		_condition	Bool or Code returning Bool
		_detail		(Optional) String: shown when the assertion fails

	Returns:
		Bool: whether the assertion passed

	How to Call:
		["init.mission_setup", (missionNamespace getVariable ["initMissionSetup_Complete", false]), "initMissionSetup.sqf did not finish"] call SAEF_FMW_fnc_Assert;
*/

params
[
	"_name",
	"_condition",
	["_detail", ""]
];

private _passed = if (_condition isEqualType {}) then { [] call _condition } else { _condition };
if (isNil "_passed" || {!(_passed isEqualType true)}) then { _passed = false; _detail = format ["condition did not return a boolean. %1", _detail]; };

if (_passed) then
{
	SAEF_FMW_Test_Passed = (missionNamespace getVariable ["SAEF_FMW_Test_Passed", 0]) + 1;
	diag_log text format ["[SAEF TEST] PASS %1", _name];
}
else
{
	SAEF_FMW_Test_Failed = (missionNamespace getVariable ["SAEF_FMW_Test_Failed", 0]) + 1;
	diag_log text format ["[SAEF TEST] FAIL %1: %2", _name, _detail];
};

_passed
