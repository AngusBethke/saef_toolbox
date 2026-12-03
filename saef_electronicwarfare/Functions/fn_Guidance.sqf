/**
	@namespace SAEF_EW
	@class Guidance
	@method SAEF_EW_fnc_Guidance
	@file fn_Guidance.sqf
	@summary Guided flight for dives, SAMs and interceptors: Missile, Steer, AimPoint

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Missile", ["M_Titan_AT", _fromASL, _direction, 40, _target]] call SAEF_EW_fnc_Guidance;```
**/

/*
	fn_Guidance.sqf

	Description:
		Two ways to put something on a target without depending on the frame rate:

		- Missile: creates a munition and, for an object target, hands it to the engine's own guidance with
		  setMissileTarget, so the engine homes at full rate. A position target, or an object the engine refuses (it
		  refused scripted munitions in server tests), is flown with Steer.
		- Steer: sets the object's velocity towards the target every frame, for a few seconds at most. The engine moves
		  it smoothly between ticks, and the arrival radius grows with speed times the last frame's length, so a slow
		  frame cannot carry it past the target. Used for the last seconds of a dive and for scripted strikes.

		Both run where they are called; the munition or object must be local there.

	How to Call:
		private _missile = ["Missile", [_ammo, _fromASL, _direction, _speed, _targetObjectOrPosASL, _maxTime]] call SAEF_EW_fnc_Guidance;
		["Steer", [_object, _targetObjectOrPosASL, _speed, {params ["_object", "_target", "_arguments"]; ...}, _maxTime, _arguments]] call SAEF_EW_fnc_Guidance;
*/

params ["_type", ["_params", []]];

private _scriptTag = "SAEF_EW_fnc_Guidance";

/*
	-- MISSILE --
	Creates the munition at the position, pointing and moving along the direction, and guides it to the target.
	Returns the munition.
*/
if (toUpper _type == "MISSILE") exitWith
{
	_params params ["_ammo", "_from", "_direction", ["_speed", 50], "_target", ["_maxTime", 30]];

	private _missile = createVehicle [_ammo, ASLToAGL _from, [], 0, "CAN_COLLIDE"];
	_missile setPosASL _from;
	_missile setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];
	_missile setVelocity (_direction vectorMultiply _speed);

	// The engine can home on an object. setMissileTargetPos returns nothing on the current build, so whether it took
	// can't be told: a position target is always steered.
	private _locked = false;
	if (_target isEqualType objNull) then
	{
		_locked = _missile setMissileTarget _target;
		if (isNil "_locked") then { _locked = false; };
	};

	if !(_locked isEqualTo true) then
	{
		[_scriptTag, 3, format ["Engine guidance refused for [%1], steering instead", _ammo]] call RS_fnc_LoggingHelper;

		["Steer", [_missile, _target, (_speed max 250), {
			params ["_missile"];
			triggerAmmo _missile;
		}, _maxTime]] call SAEF_EW_fnc_Guidance;
	};

	_missile
};

/*
	-- STEER --
	Flies an object at a target by velocity, every frame, until it arrives (then the arrival code runs with
	[_object, _target, _arguments]) or the time runs out (the arrival code runs where the object is). A target object
	that disappears is replaced by its last known position.
*/
if (toUpper _type == "STEER") exitWith
{
	_params params ["_object", "_target", ["_speed", 40], ["_onArrive", {}], ["_maxTime", 6], ["_arguments", []]];

	private _aim = ["AimPoint", [_target]] call SAEF_EW_fnc_Guidance;

	[{
		params ["_args", "_handle"];
		_args params ["_object", "_target", "_speed", "_onArrive", "_end", "_last", "_aim", "_arguments"];

		private _now = diag_tickTime;
		private _step = _now - _last;
		_args set [5, _now];

		if (isNull _object) exitWith { [_handle] call CBA_fnc_removePerFrameHandler; };

		if !(_target isEqualType objNull && {isNull _target}) then
		{
			_aim = ["AimPoint", [_target]] call SAEF_EW_fnc_Guidance;
			_args set [6, _aim];
		};

		private _from = getPosASL _object;
		private _arrivalRadius = 3 max (_speed * _step * 1.5);

		if ((_now > _end) || {(_from distance _aim) < _arrivalRadius}) exitWith
		{
			[_handle] call CBA_fnc_removePerFrameHandler;
			[_object, _target, _arguments] call _onArrive;
		};

		private _direction = _from vectorFromTo _aim;
		_object setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];
		_object setVelocity (_direction vectorMultiply _speed);
	}, 0, [_object, _target, _speed, _onArrive, diag_tickTime + _maxTime, diag_tickTime, _aim, _arguments]] call CBA_fnc_addPerFrameHandler;
};

/*
	-- AIMPOINT --
	Where to aim at a target: an object's aim point, or the position itself (ASL).
*/
if (toUpper _type == "AIMPOINT") exitWith
{
	_params params ["_target"];

	if (_target isEqualType objNull) exitWith { aimPos _target };

	_target
};

/*
	-- UP --
	An up vector at right angles to the direction, for setVectorDirAndUp.
*/
if (toUpper _type == "UP") exitWith
{
	_params params ["_direction"];

	private _side = _direction vectorCrossProduct [0, 0, 1];
	if ((vectorMagnitude _side) < 0.001) exitWith { [0, 1, 0] };

	vectorNormalized (_side vectorCrossProduct _direction)
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
