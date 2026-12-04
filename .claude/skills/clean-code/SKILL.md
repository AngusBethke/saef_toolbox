---
name: clean-code
description: Clean-code rules for SQF in the SAEF repos (summary of "Clean Code" by Robert C. Martin, adapted to Arma 3) — general and design rules, naming, functions, comments, structure, tests, code smells, and the SQF house rules (params, private, locality, scheduled code, no includes in .sqf). Use when writing or refactoring any SQF, config or tooling code, when asked "is this clean", "clean this up", or when judging the maintainability of a change under review.
---

# Clean Code

Code is clean if it can be understood easily – by everyone in the group who makes missions. Clean
code can be read and enhanced by a mission maker other than its original author.

## Scope

- Apply these rules to the code you write or change.
- Leave it better than you found it. When you change a function or method, also fix the
  convention sweeps (below) in that function or method, in the same PR. Don't bulk-rewrite files you
  had no other reason to touch. Flag bigger problems in surrounding code (much of it is years old)
  instead of rewriting them, unless cleaning them up is the task.
- When two rules conflict, readability for the next mission maker wins.
- When a rule here conflicts with how Arma or CBA works, the engine wins.

## General rules

- Follow standard conventions (BI and CBA function patterns, the toolbox's existing style).
- Keep it simple. Reduce complexity as much as possible.
- Always find the root cause. Read the RPT before changing code.

## Design rules

- Keep configurable data at high levels: per-mission switches in `description.ext`, unit lists and
  areas in `initMissionSetup.sqf`, not buried in functions.
- Prevent over-configurability. Add a parameter when a second mission needs it, not before.
- Pass what a function needs as parameters; don't reach for mission globals from inside a toolbox
  function.
- Reuse before writing: check the toolbox, CBA and BI functions (`BIS_fnc_*`) first.

## SQF house rules

- Every function starts with `params` and gives optional parameters defaults and types:
  `params ["_unit", ["_force", false, [false]]];`.
- Declare locals with `private` where they are first assigned: `private _group = group _unit;`.
  Never leak `_vars` into a caller's scope. Don't use the old `private ["_a", "_b"];` array form in
  new code; convert a file's arrays to inline `private` when you are changing that file anyway, not
  in a separate bulk rewrite.
- Read array elements with `params`, not `select` by index: `_position params ["_x", "_y"];`,
  `_this params [...]` (never `_this select 0`). Give defaults and types where a value can be
  missing. `select` stays for a computed index, filtering (`select {...}`) and ranges.
- Guard clauses with `exitWith` instead of deep `if` nesting.
- Call functions (`call`/`spawn SAEF_X_fnc_Y`), don't `execVM` paths. Compile-once functions are
  faster and show up by name in errors. `execVM` a path only where an API demands a path. Mission
  files run by path (`Loadouts\Core.sqf`, loadout scripts named in spawn configs) go through the
  compile-once loader (`RS_fnc_MissionScript`, saef_toolbox#96) rather than `execVM`, so they are not
  recompiled for every unit.
- No `#include` in `.sqf` files. Register functions through `CfgFunctions` instead.
- `call` when the caller is scheduled or the code is quick; `spawn` when the code `sleep`s,
  `waitUntil`s, or must not block an unscheduled caller (event handlers, triggers).
  Spawning a function and waiting on its handle (`waitUntil { sleep 0.1; scriptDone _h }`) from
  scheduled code is an accepted house pattern where the result isn't needed at once; don't flag it.
- Know where code runs. Check `isServer`, `hasInterface` and `local` at the top of anything that
  must run on one machine; use `remoteExec`/`remoteExecCall` with the narrowest target.
- Broadcast deliberately: `setVariable [..., true]` and `publicVariable` send to every machine and
  every JIP client. Only share what others need. Inside a loop, never broadcast a value without checking
  it changed: use `[_target, _name, _value] call RS_fnc_SetVariableIfChanged`. For a countdown,
  broadcast the end time once (`[CBA_missionTime + _seconds]`) and let clients work out the time left.
- `remoteExec` JIP: key a per-object call to its object (`remoteExec [..., 0, _object]`), not `true`,
  so the JIP entry is dropped when the object is deleted. An object holds one JIP entry, so several
  calls for one object become one method that does them all.
- Log through `RS_fnc_LoggingHelper` with the function name, not bare `diag_log`. Pass the message as a
  format array (`[_scriptTag, 4, ["Spawned %1 at %2", _group, _pos]]`), not `format [...]`: the
  helper formats it only when the level is logged.
- Positions: always use `getPosASL` / `setPosASL`. Use `getPosATL` / `setPosATL` only where the
  height above the terrain is the point (HALO and paradrop altitudes, placing something on the
  ground). Never use `getPos` / `setPos`: they are slower and measure height above whatever surface
  is below (a roof, a bridge), which puts spawns at odd heights.
- Strings: use `in` or `find` (with `toLower` on both sides for a case-insensitive match), not
  `BIS_fnc_inString`.
- Types: use `isEqualType` (or the type list in `params`), not `typeName` comparisons.
- Prefer events and timers to polling. No `onEachFrame`/`EachFrame` handlers for game logic: use a
  CBA per-frame handler with a delay (a timer), or an event. Before writing a `waitUntil` loop that
  watches for a death or an empty group, use a mission event handler (`EntityKilled`,
  `GroupDeleted`) or a unit `Killed` handler. Polling is fine when the condition has no event (a
  player coming within a radius).
- Shared counters change on the server, never read-add-broadcast from a client: two clients at once
  lose an update. Clients `remoteExecCall` the server, which owns the value.
- `remoteExec` a function or command by name. Never `remoteExec ["call", ...]` or
  `remoteExec ["execVM", ...]` with code or a path.
- Don't `remoteExec` a command that takes global arguments (`deleteVehicle`, `setDir` on most
  objects): run it where you are. Do `remoteExec` one that takes local arguments (`lockCargo`,
  `setCaptive`, `allowDamage`) to the owner.

### SQF gotchas

Each of these has caused a bug in the toolbox:

- `createTrigger` makes a global trigger by default, so every client evaluates it. Pass `false`
  (`createTrigger ["EmptyDetector", _pos, false]`) for server logic.
- `deleteWaypoint` re-indexes the rest: delete from the last waypoint to the first.
- Waypoint statements (`setWaypointStatements`) run on every machine. Guard broadcasts and side
  effects with `if (local this) then {...}`.
- `getRelDir` is relative to the object's facing; `getDir` with a target gives a bearing. Compare
  bearings with a wrapped difference, `((_a - _b + 540) mod 360) - 180`, and average them as vectors
  (`[sin _dir, cos _dir]`), so 350 and 10 average to 0, not 180. Keep headings in degrees at the
  edges of the code; convert to vectors only for the maths.
- A `waitUntil` needs a way out: `createUnit` returns the unit (or `objNull`) at once, so
  `waitUntil { !isNull _unit }` hangs forever when it fails. Check and exit instead, or add a timeout.
- A flag written on one namespace and read on another is always its default. Use one owner (a
  `Get`/`Set` method) for each variable.
- ACE medical state is in hashmaps now: `ace_medical_openWounds` is keyed by body part, each value a
  list of `[classID, amountOf, bleeding, damage]`. Check the ACE source
  (https://github.com/acemod/ACE3) before reading ACE variables.

### Convention sweeps (leave it better)

Mechanical fixes to make in any function or method you change. Each is safe on its own:

| Old | New |
| --- | --- |
| `BIS_fnc_inString` | `toLower _needle in toLower _haystack` (or `find`) |
| `getPos` / `setPos` | `getPosASL` / `setPosASL` (ATL where height above ground is the point) |
| `private ["_a", "_b"];` | `private _a = ...;` where first assigned |
| `typeName _x == "ARRAY"` | `_x isEqualType []` |
| `_this select 0` | `params [...]` |
| `format` inside a log call | the format array |
| `BIS_fnc_buildingPositions` | `_building buildingPos -1` |
| `BIS_fnc_compatibleMagazines` | `compatibleMagazines _weapon` (cache per weapon in a loop) |
| `BIS_fnc_endMissionServer` | `["end1"] remoteExecCall ["BIS_fnc_endMission", 0, true]` |
| `acex_*` variables | delete (ACEX is not in the modsets) |
| `setVariable [_n, _v, true]` read only locally | drop the `true` |
| undeclared `_local` | `private _local` |

## Names rules

- Choose descriptive and unambiguous names. `_extractionHeli`, not `_h`.
- Make meaningful distinctions. Use searchable names.
- Replace magic numbers with named values or parameters.
- Globals and `missionNamespace` variables carry a tag (`SAEF_`, `RS_`) so they don't collide with
  other mods.

## Functions rules

- Small. Do one thing. Prefer fewer arguments.
- No hidden side effects: a function's name (or method name, below) says what state it changes.
- Don't use boolean flag arguments to select behaviour. Use a separate method instead.

## Toolbox functions are "classes" with methods

New and refactored toolbox code follows the pattern in `saef_aidirector`: one `fn_<Class>.sqf` per
concept, called as `["<Method>", [<args>]] call SAEF_<TAG>_fnc_<Class>`.

```sqf
params ["_type", ["_params", []]];

private _scriptTag = "SAEF AID Player";

/*
	-- GETGROUPSTATUSFACTOR --
	What the method does, what it returns.
*/
if (toUpper _type == "GETGROUPSTATUSFACTOR") exitWith
{
	_params params ["_group", ["_logStatus", false]];
	...
};

[_scriptTag, 2, format ["Unrecognised type [%1], nothing is being executed!", _type]] call RS_fnc_LoggingHelper;
```

- Each method is one `if (toUpper _type == "METHOD") exitWith { ... };` block with its own
  `_params params [...]` and a header comment; the method name is PascalCase at the call site.
- Methods call each other through the function (`["Get"] call SAEF_AID_fnc_Difficulty`), and helper
  methods live in the same file as the methods that use them.
- The file ends by logging an unrecognised `_type`, so a typo shows in the RPT instead of doing
  nothing.
- State is not held by the function. Keep it in `missionNamespace` variables named
  `SAEF_<TAG>_<Name>`, read and written through `Get`/`Set` methods of the owning class so no other
  code touches the variable directly. Broadcast (`true`) only when other machines read it.
- Keep a class to one concept. When a file grows past a handful of unrelated methods, split it.
- Existing published functions keep working while they are converted (see review, toolbox API
  compatibility).

## Comments rules

- Explain yourself in code first.
- Don't be redundant or add obvious noise. Don't comment out code; delete it (git remembers).
- Use comments for intent, clarification, and warnings ("runs on every client", "must be spawned").
- Toolbox functions keep the documentation header (see naming-and-structure).

## Source code structure

- Separate concepts vertically; keep related code dense.
- Declare variables close to their usage.
- Keep lines at 120 characters or fewer. Tabs for indentation, as the existing code does.
- Don't break indentation.

## Tests

- One concept per test; several asserts are fine when they check the same behaviour
  (`SAEF_FMW_fnc_Assert`).
- Readable, fast, independent, repeatable. A test that needs a player connected says so.

## Code smells

- Rigidity: a small change causes a cascade of changes across missions.
- Fragility: one change breaks many missions. Run `saef check` on all of them.
- Immobility: code copied into every mission instead of shared through the framework or toolbox.
- Needless complexity. Needless repetition. Opacity.
