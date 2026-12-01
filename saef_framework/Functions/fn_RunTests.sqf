/*
	fn_RunTests.sqf

	Description:
		Runs the test scripts listed in FMW\Tests\TestList.sqf. That file only exists in builds made by
		'saef test', so normal missions never run tests. Logs "[SAEF TEST] START", one line per assertion,
		and "[SAEF TEST] DONE <passed>/<total>" for the runner to parse.

	How to Call:
		Started by SAEF_FMW_fnc_InitServer when FMW\Tests\TestList.sqf exists.
*/

if (!isServer) exitWith {};
if (!canSuspend) exitWith { _this spawn SAEF_FMW_fnc_RunTests; };

SAEF_FMW_Test_Passed = 0;
SAEF_FMW_Test_Failed = 0;
diag_log text "[SAEF TEST] START";

// TestList.sqf sets any test data and returns the list of test scripts to run
private _tests = [] call compile preprocessFileLineNumbers "FMW\Tests\TestList.sqf";

{
	diag_log text format ["[SAEF TEST] SUITE %1", _x];
	private _handle = [] spawn (compile preprocessFileLineNumbers _x);
	private _timeout = time + 300;
	waitUntil { sleep 1; (scriptDone _handle) || (time > _timeout) };
	if (!scriptDone _handle) then
	{
		terminate _handle;
		[format ["suite.timeout %1", _x], false, "suite did not finish within 300 seconds"] call SAEF_FMW_fnc_Assert;
	};
} forEach _tests;

private _total = SAEF_FMW_Test_Passed + SAEF_FMW_Test_Failed;
diag_log text format ["[SAEF TEST] DONE %1/%2", SAEF_FMW_Test_Passed, _total];
