/**
	@namespace SAEF_EW
	@class Guidance
	@method SAEF_EW_fnc_Guidance
	@file fn_Guidance.sqf
	@summary Velocity guidance on a timer for dives, strikes, SAMs and interceptors: Missile, Steer, SteerStep, AimPoint, Up

	@param string _type The method
	@param ?array _params The method's parameters
	@usage ```["Missile", ["M_Titan_AT", _fromASL, _direction, 40, _target]] call SAEF_EW_fnc_Guidance;```
**/

/*
	fn_Guidance.sqf

	Description:
		Puts a munition or a drone on a target by setting its velocity, never every frame:

		- Missile: creates a munition pointing and moving at the target (the engine only locks inside the missile's
		  cone), then hands it to the engine's own guidance, which homes at full rate: setMissileTarget for an object;
		  setMissileTargetPos (ATL) for a position with manualControl ammo; otherwise a laser spot placed at the
		  position. Only a munition the engine refuses is flown with Steer.
		- Steer: re-aims the object on a timer (every few tenths of a second), leading a moving target. Between ticks
		  the engine carries it in a straight line. Munitions go off by themselves when they hit something; when the
		  object is less than one tick from the target, a timed fuse is set for its arrival (for an airburst, or a
		  drone that has to detonate), so a slow frame cannot carry it past.

		Both run where they are called; the munition or object must be local there.

	How to Call:
		private _missile = ["Missile", [_ammo, _fromASL, _direction, _speed, _targetObjectOrPosASL, _maxTime, _interval]] call SAEF_EW_fnc_Guidance;
		["Steer", [_object, _targetObjectOrPosASL, _speed, {params ["_object", "_target", "_arguments"]; ...}, _maxTime, _arguments, _interval]] call SAEF_EW_fnc_Guidance;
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
	_params params ["_ammo", "_from", "_direction", ["_speed", 50], "_target", ["_maxTime", 30], ["_interval", 0.5]];

	private _missile = createVehicle [_ammo, ASLToAGL _from, [], 0, "CAN_COLLIDE"];
	_missile setPosASL _from;
	_missile setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];
	_missile setVelocity (_direction vectorMultiply _speed);

	// The engine locks only on what is inside the missile's cone, so it is pointed at the target first (above).
	// Tested on the current build: setMissileTarget returns true and hits; setMissileTargetPos returns nothing but
	// hits for manualControl ammo when given ATL (ASL misses by kilometres).
	private _locked = false;
	private _lockObject = objNull;

	if (_target isEqualType objNull) then
	{
		_locked = _missile setMissileTarget _target;
	}
	else
	{
		if ((getNumber ((configOf _missile) >> "manualControl")) > 0) then
		{
			_missile setMissileTargetPos (ASLToATL _target);
			_locked = true;
		}
		else
		{
			// No manual control (cruise missiles, guided bombs): lock onto a laser spot placed at the point
			_lockObject = createVehicle ["LaserTargetW", ASLToAGL _target, [], 0, "CAN_COLLIDE"];
			_lockObject setPosASL _target;
			_locked = _missile setMissileTarget _lockObject;
			[{ deleteVehicle _this; }, _lockObject, _maxTime] call CBA_fnc_waitAndExecute;
		};
	};
	if (isNil "_locked") then { _locked = false; };

	if !(_locked isEqualTo true) then
	{
		[_scriptTag, 3, format ["Engine lock refused for [%1], steering instead", _ammo]] call RS_fnc_LoggingHelper;

		["Steer", [_missile, _target, (_speed max 250), {
			params ["_missile"];
			triggerAmmo _missile;
		}, _maxTime, [], _interval]] call SAEF_EW_fnc_Guidance;
	};

	_missile
};

/*
	-- STEER --
	Flies an object at a target by setting its velocity every interval (seconds), leading a moving target. When it is
	less than about one interval from the target, or the time runs out, the arrival code runs ([_object, _target,
	_arguments]) after the time it needs to get there, unless the object is gone by then (it hit something). A
	target object that disappears is replaced by its last known position.
*/
if (toUpper _type == "STEER") exitWith
{
	_params params
	[
		"_object",
		"_target",
		["_speed", 40],
		["_onArrive", {}],
		["_maxTime", 6],
		["_arguments", []],
		["_interval", 0.2]
	];

	private _aim = ["AimPoint", [_target]] call SAEF_EW_fnc_Guidance;
	private _state = [_object, _target, _speed, _onArrive, time + _maxTime, _aim, _arguments, _interval];

	// First aim straight away, then on the timer
	if (["SteerStep", [_state]] call SAEF_EW_fnc_Guidance) then
	{
		[{
			params ["_state", "_handle"];
			if !(["SteerStep", [_state]] call SAEF_EW_fnc_Guidance) then
			{
				[_handle] call CBA_fnc_removePerFrameHandler;
			};
		}, _interval, _state] call CBA_fnc_addPerFrameHandler;
	};
};

/*
	-- STEERSTEP --
	One re-aim of a steered object. Returns false when steering is over (the object is gone, or its arrival is
	timed).
*/
if (toUpper _type == "STEERSTEP") exitWith
{
	_params params ["_state"];
	_state params ["_object", "_target", "_speed", "_onArrive", "_end", "_aim", "_arguments", "_interval"];

	if (isNull _object) exitWith { false };

	private _from = getPosASL _object;

	if !(_target isEqualType objNull && {isNull _target}) then
	{
		_aim = ["AimPoint", [_target]] call SAEF_EW_fnc_Guidance;

		// Lead a moving target by where it will be when we get there
		if (_target isEqualType objNull) then
		{
			private _eta = (_from distance _aim) / _speed;
			_aim = _aim vectorAdd ((velocity _target) vectorMultiply _eta);
		};

		_state set [5, _aim];
	};

	private _direction = _from vectorFromTo _aim;
	_object setVectorDirAndUp [_direction, ["Up", [_direction]] call SAEF_EW_fnc_Guidance];
	_object setVelocity (_direction vectorMultiply _speed);

	private _eta = (_from distance _aim) / _speed;
	if ((_eta > (_interval * 1.5)) && {time < _end}) exitWith { true };

	// Close enough: the fuse is timed for the arrival, and does nothing if the object already hit something
	[{
		params ["_object", "_target", "_arguments", "_onArrive"];
		if (!isNull _object) then { [_object, _target, _arguments] call _onArrive; };
	}, [_object, _target, _arguments, _onArrive], (_eta min (_interval * 1.5))] call CBA_fnc_waitAndExecute;

	false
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
