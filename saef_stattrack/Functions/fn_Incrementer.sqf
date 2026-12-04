/**
	@namespace RS_ST
	@class StatTrack
	@method RS_ST_fnc_Incrementer
	@file fn_Incrementer.sqf
	@summary Adds given increment to given variable

	@param string _variable
	@param string _value
	@param ?bool _pureValue
	@param ?bool _broadcast Also send the new value to every machine (default false: the stats live on the server)

**/

/*
	fn_Incrementer.sqf
	Description: Adds given increment to given variable
	Author: Angus Bethke (a.k.a. Rabid Squirrel)
*/

params
[
	"_variable",
	"_value",
	["_pureValue", false]
	,["_broadcast", false]
];

private
[
	"_retrievedVariable"
];

// Decider based on whether value is an array
if (_pureValue) then
{
	_retrievedVariable = missionNamespace getVariable [_variable, 0];
	_retrievedVariable = _retrievedVariable + _value;
	missionNamespace setVariable [_variable, _retrievedVariable, _broadcast];
}
else
{
	_retrievedVariable = missionNamespace getVariable [_variable, []];
	_retrievedVariable pushBack _value;
	missionNamespace setVariable [_variable, _retrievedVariable, _broadcast];
};