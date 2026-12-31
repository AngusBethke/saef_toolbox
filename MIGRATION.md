# Migrating to the toolbox `_type` classes

103 toolbox functions were grouped into 22 classes (20 since `saef_acemedical` was removed and civilian
presence was rewritten). A class is one function that takes the method name first and the method's
parameters second:

```sqf
["Method", [param1, param2]] call TAG_fnc_Class;
```

The old functions **no longer exist**. Each method takes exactly the parameters the old function took, so
porting a call is mechanical: put the method name in front and wrap the old argument in a second element.
The tables at the end list every old function and its replacement.

## How to port each kind of call

### `call` and `spawn`

The old argument, whatever it was, becomes the second element. That covers an array, a variable or an
expression in brackets.

```sqf
// before
[_queueName, [_vehicle], "MyQueueHandler"] call RS_MQ_fnc_MessageEnqueue;
_vehicle spawn SAEF_VEH_fnc_RnR_Rearm;
(_args select 0) call RS_PLYR_fnc_GetClosestPlayer;

// after
["Enqueue", [_queueName, [_vehicle], "MyQueueHandler"]] call RS_MQ_fnc_Message;
["Rearm", _vehicle] spawn SAEF_VEH_fnc_RnR;
["GetClosest", (_args select 0)] call RS_PLYR_fnc_Players;
```

An old call with no left argument (`call RS_fnc_Admin_CheckAdmin;`) passed the caller's `_this`, so it becomes
`["CheckAdmin", _this] call RS_fnc_Admin;`. Where the old call was used as a value, the new call returns the
same value.

### `remoteExec` and `remoteExecCall`

The function name becomes the class and the arguments get wrapped the same way. The targets and JIP flag
don't change.

```sqf
// before
[_vehicle] remoteExecCall ["SAEF_VEH_fnc_RnR_PlayerSetup", 0, false];

// after
["PlayerSetup", [_vehicle]] remoteExecCall ["SAEF_VEH_fnc_RnR", 0, false];
```

### Function names passed as strings

Some toolbox systems take a function **name** and call it later with parameters you give alongside it. Pass
the class name and wrap those parameters with the method:

| System | Before | After |
|---|---|---|
| Message queue (`["Enqueue", [...]] call RS_MQ_fnc_Message`) | `[_queue, _params, "SAEF_VEH_fnc_RnR_PlayerSetup"]` | `[_queue, ["PlayerSetup", _params], "SAEF_VEH_fnc_RnR"]` |
| `RS_fnc_ExecScriptHandler` | `[[], "RS_INS_fnc_SwitchToInsurgent", "call"]` | `[["Switch", []], "RS_INS_fnc_Insurgent", "call"]` |
| `RS_MQ_fnc_DistributedHandler` evaluation functions | `["SAEF_AS_fnc_EvaluationParameter", "SAEF_AS_fnc_EvaluateAiCount", "SAEF_AS_fnc_UpdateAiCount"]` | `["SAEF_AS_fnc_EvaluationParameter", {["Evaluate", _this] call SAEF_AS_fnc_AiCount}, {["Update", _this] call SAEF_AS_fnc_AiCount}]` (these entries now take code as well as names) |

### In `mission.sqm`

Trigger and init fields hold the same code with doubled quotes, so they port the same way:

```
// before
onActivation="call{_nul = [[], ""RS_INS_fnc_SwitchToInsurgent"", ""call""] spawn RS_fnc_ExecScriptHandler;}";
// after
onActivation="call{_nul = [[""Switch"", []], ""RS_INS_fnc_Insurgent"", ""call""] spawn RS_fnc_ExecScriptHandler;}";
```

### Finding old calls

Search `.sqf`, `.sqm`, `.ext` and `.hpp` files for the names in the tables below. In the SAEF Mission
Framework, `saef check` fails on any mission that still calls one, and names the replacement
(the list lives in its `tests\removed-functions.txt`).

## Every old function and its replacement

### Civilian presence (saef_civilianpresence)

Civilian presence was rewritten under the `SAEF_CIVP` tag and no longer uses BIS civilian presence. There is no
one-to-one replacement: `RS_CP_fnc_Core` and its methods, every other `RS_CP_fnc_*` function, the
`RS_CP_ModuleCivilianPresence` module and all `SAEF_CivilianPresence_*` CBA settings are gone. A mission that
wants civilians places a **Civilian Presence** module and a **Civilian Setup** module and generates its towns in
Eden; see `saef_civilianpresence\Readme.md`. `saef check` names any leftover use.

### `RS_INS_fnc_Insurgent` (saef_insurgency)

| Old function | New call |
|---|---|
| `RS_INS_fnc_SpawnInsurgent` | `["Spawn", _params] call RS_INS_fnc_Insurgent` |
| `RS_INS_fnc_SpawnInsurgents` | `["SpawnMany", _params] call RS_INS_fnc_Insurgent` |
| `RS_INS_fnc_SwitchToInsurgent` | `["Switch", _params] call RS_INS_fnc_Insurgent` |
| `RS_INS_fnc_SwitchToInsurgent_Individual` | `["SwitchIndividual", _params] call RS_INS_fnc_Insurgent` |

### `RS_INV_fnc_Client` (saef_invasion)

| Old function | New call |
|---|---|
| `RS_INV_fnc_Client_AddDropAction` | `["AddDropAction", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_Flak` | `["Flak", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_Invasion` | `["Invasion", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_JumpMoveToDoor` | `["JumpMoveToDoor", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_JumpMoveToJumpMaster` | `["JumpMoveToJumpMaster", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_JumpMoveToStand` | `["JumpMoveToStand", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_MisDropItems` | `["MisDropItems", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_MountPlayer` | `["MountPlayer", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_MoveIn` | `["MoveIn", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_PlayerParaTouchDown` | `["PlayerParaTouchDown", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_RemoteParaPlane` | `["RemoteParaPlane", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_Reset` | `["Reset", _params] call RS_INV_fnc_Client` |
| `RS_INV_fnc_Client_Screen` | `["Screen", _params] call RS_INV_fnc_Client` |

### `RS_INV_fnc_Server` (saef_invasion)

| Old function | New call |
|---|---|
| `RS_INV_fnc_Server_AAFire` | `["AAFire", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_AAGuns` | `["AAGuns", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_AmbientAirDrop` | `["AmbientAirDrop", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_AmbientAirDropPara` | `["AmbientAirDropPara", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_Invasion` | `["Invasion", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_ParaDelete` | `["ParaDelete", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_PlaneCleanup` | `["PlaneCleanup", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_PlaneLights` | `["PlaneLights", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_PlanePosDebug` | `["PlanePosDebug", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_PlayerAirDrop` | `["PlayerAirDrop", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_SpawnExtraAI` | `["SpawnExtraAI", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_SpawnPlane` | `["SpawnPlane", _params] call RS_INV_fnc_Server` |
| `RS_INV_fnc_Server_WatchCargoNumber` | `["WatchCargoNumber", _params] call RS_INV_fnc_Server` |

### `RS_MQ_fnc_Message` (saef_messagequeue)

| Old function | New call |
|---|---|
| `RS_MQ_fnc_MessageDequeue` | `["Dequeue", _params] call RS_MQ_fnc_Message` |
| `RS_MQ_fnc_MessageEnqueue` | `["Enqueue", _params] call RS_MQ_fnc_Message` |
| `RS_MQ_fnc_MessageExecuter` | `["Executer", _params] call RS_MQ_fnc_Message` |
| `RS_MQ_fnc_MessageHandler` | `["Handler", _params] call RS_MQ_fnc_Message` |

### `RS_PLYR_fnc_Players` (saef_player)

| Old function | New call |
|---|---|
| `RS_PLYR_fnc_GetClosestPlayer` | `["GetClosest", _params] call RS_PLYR_fnc_Players` |
| `RS_PLYR_fnc_GetClosestPlayerObject` | `["GetClosestObject", _params] call RS_PLYR_fnc_Players` |
| `RS_PLYR_fnc_GetMarkerNearPlayer` | `["GetMarkerNear", _params] call RS_PLYR_fnc_Players` |
| `RS_PLYR_fnc_GetTruePlayers` | `["GetTrue", _params] call RS_PLYR_fnc_Players` |

### `RS_Radiation_fnc_GasMask` (saef_radiation)

| Old function | New call |
|---|---|
| `RS_Radiation_fnc_GasMaskHandler` | `["Handler", _params] call RS_Radiation_fnc_GasMask` |
| `RS_Radiation_fnc_GasMaskSound` | `["Sound", _params] call RS_Radiation_fnc_GasMask` |

### `RS_Radiation_fnc_Marker` (saef_radiation)

| Old function | New call |
|---|---|
| `RS_Radiation_fnc_MarkerAceAction` | `["AceAction", _params] call RS_Radiation_fnc_Marker` |
| `RS_Radiation_fnc_MarkerHandler` | `["Handler", _params] call RS_Radiation_fnc_Marker` |

### `RS_ST_fnc_StatLog` (saef_stattrack)

| Old function | New call |
|---|---|
| `RS_ST_fnc_LogInfo` | `["Info", _params] call RS_ST_fnc_StatLog` |
| `RS_ST_fnc_LogOnEnd` | `["OnEnd", _params] call RS_ST_fnc_StatLog` |

### `RS_ST_fnc_StatTracker` (saef_stattrack)

| Old function | New call |
|---|---|
| `RS_ST_fnc_TrackDeaths` | `["Deaths", _params] call RS_ST_fnc_StatTracker` |
| `RS_ST_fnc_TrackPlayers` | `["Players", _params] call RS_ST_fnc_StatTracker` |

### `RS_fnc_Admin` (saef_admin)

| Old function | New call |
|---|---|
| `RS_fnc_Admin_3denHelper` | `["3denHelper", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_AddMissionAction` | `["AddMissionAction", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_CheckAdmin` | `["CheckAdmin", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_CheckTrigger` | `["CheckTrigger", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_CheckTrigger_SearchString` | `["CheckTriggerSearchString", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_CreateRespawnPos` | `["CreateRespawnPos", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_MissionMakerHelper` | `["MissionMakerHelper", _params] call RS_fnc_Admin` |
| `RS_fnc_Admin_RunScriptOnServer` | `["RunScriptOnServer", _params] call RS_fnc_Admin` |

### `RS_fnc_RespawnHandler` (saef_respawn)

| Old function | New call |
|---|---|
| `RS_fnc_Handler_TimedRespawn` | `["TimedRespawn", _params] call RS_fnc_RespawnHandler` |
| `RS_fnc_Handler_WaveRespawn` | `["WaveRespawn", _params] call RS_fnc_RespawnHandler` |
| `RS_fnc_Handler_WaveRespawn_PenaltyHandler` | `["WaveRespawnPenaltyHandler", _params] call RS_fnc_RespawnHandler` |
| `RS_fnc_Handler_WaveRespawn_Player_PenaltyTime` | `["WaveRespawnPlayerPenaltyTime", _params] call RS_fnc_RespawnHandler` |

### `RS_fnc_RespawnPlayer` (saef_respawn)

| Old function | New call |
|---|---|
| `RS_fnc_RespawnPlayerHandler` | `["Handler", _params] call RS_fnc_RespawnPlayer` |
| `RS_fnc_RespawnPlayerInit` | `["Init", _params] call RS_fnc_RespawnPlayer` |

### `SAEF_ASA_INS_fnc_Helicopter` (saef_supports)

| Old function | New call |
|---|---|
| `SAEF_ASA_INS_fnc_HelicopterInsertion_AddAction` | `["AddAction", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_EnsureDoorsAreOpen` | `["EnsureDoorsAreOpen", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_HandleFastRope` | `["HandleFastRope", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_HandleLanding` | `["HandleLanding", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_HandleRecursion` | `["HandleRecursion", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion` | `["Insertion", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_NoPlayersInVehicle` | `["NoPlayersInVehicle", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_PlayerFastRope` | `["PlayerFastRope", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_WaitForStart` | `["WaitForStart", _params] call SAEF_ASA_INS_fnc_Helicopter` |
| `SAEF_ASA_INS_fnc_HelicopterInsertion_Waypoints` | `["Waypoints", _params] call SAEF_ASA_INS_fnc_Helicopter` |

### `SAEF_ASA_INS_fnc_Paradrop` (saef_supports)

| Old function | New call |
|---|---|
| `SAEF_ASA_INS_fnc_HandleParadrop_Cargo` | `["Cargo", _params] call SAEF_ASA_INS_fnc_Paradrop` |
| `SAEF_ASA_INS_fnc_HandleParadrop_Player` | `["Player", _params] call SAEF_ASA_INS_fnc_Paradrop` |

### `SAEF_ASA_fnc_MSO` (saef_supports)

| Old function | New call |
|---|---|
| `SAEF_ASA_fnc_MSO_AddActions` | `["AddActions", _params] call SAEF_ASA_fnc_MSO` |
| `SAEF_ASA_fnc_MSO_AddSubFolders` | `["AddSubFolders", _params] call SAEF_ASA_fnc_MSO` |

### `SAEF_ASA_fnc_PlayerActions` (saef_supports)

| Old function | New call |
|---|---|
| `SAEF_ASA_fnc_Player_PersonalSupportActions` | `["PersonalSupport", _params] call SAEF_ASA_fnc_PlayerActions` |
| `SAEF_ASA_fnc_Player_VehicleInteraction` | `["VehicleInteraction", _params] call SAEF_ASA_fnc_PlayerActions` |

### `SAEF_ASA_fnc_SupportHandler` (saef_supports)

| Old function | New call |
|---|---|
| `SAEF_ASA_fnc_SupportHandler_Player` | `["Player", _params] call SAEF_ASA_fnc_SupportHandler` |
| `SAEF_ASA_fnc_SupportHandler_Server` | `["Server", _params] call SAEF_ASA_fnc_SupportHandler` |

### `SAEF_AS_fnc_AiCount` (saef_automatedspawning)

| Old function | New call |
|---|---|
| `SAEF_AS_fnc_EvaluateAiCount` | `["Evaluate", _params] call SAEF_AS_fnc_AiCount` |
| `SAEF_AS_fnc_UpdateAiCount` | `["Update", _params] call SAEF_AS_fnc_AiCount` |
| `SAEF_AS_fnc_UpdateAiCount_Remote` | `["UpdateRemote", _params] call SAEF_AS_fnc_AiCount` |

### `SAEF_AS_fnc_ConfigCore` (saef_automatedspawning)

| Old function | New call |
|---|---|
| `SAEF_AS_fnc_ConfigCore3DENValidation` | `["3DENValidation", _params] call SAEF_AS_fnc_ConfigCore` |
| `SAEF_AS_fnc_ConfigCoreValidation` | `["Validation", _params] call SAEF_AS_fnc_ConfigCore` |

### `SAEF_VEH_fnc_RnR` (saef_vehicle)

| Old function | New call |
|---|---|
| `SAEF_VEH_fnc_RnR_ActionRearm` | `["ActionRearm", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_ActionRespawn` | `["ActionRespawn", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_AddToInitQueue` | `["AddToInitQueue", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_GlobalRename` | `["GlobalRename", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_InitQueueHandler` | `["InitQueueHandler", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_PlayerSetup` | `["PlayerSetup", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_Rearm` | `["Rearm", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_Respawn` | `["Respawn", _params] call SAEF_VEH_fnc_RnR` |
| `SAEF_VEH_fnc_RnR_Setup` | `["Setup", _params] call SAEF_VEH_fnc_RnR` |

## Removed without a replacement

These functions are gone and nothing replaces them. `saef check` in the SAEF Mission Framework flags any
mission that still calls one.

| Function | Removed with | Why / instead |
|---|---|---|
| `RS_fnc_PreventFullHeal` (and the old `RS_fnc_PFH_*` names) | `saef_acemedical` | Retired since the ACE medical rewrite (2020); nothing called it |
| `RS_DS_fnc_TaskPatrol` | saef_dynaspawn cleanup | Replaced by `RS_DS_fnc_TaskPatrolV2` |
| `RS_DIAG_fnc_GetGlobalVariableWithDefault` | saef_diagnostics cleanup | Use `missionNamespace getVariable [_name, _default]` |
| `RS_Radiation_fnc_GetGridInfo` | saef_radiation cleanup | Unused grid maths; nothing called it |
| `SAEF_TSK_CUS_fnc_Create` | saef_tasks aliases | `SAEF_TSK_fnc_Create`, same parameters |
| `SAEF_TSK_CUS_fnc_Handle` | saef_tasks aliases | `SAEF_TSK_fnc_Handle`, same parameters |

## The Rift: saef_therift became saef_rift

The Rift was rebuilt as `saef_rift` (`SAEF_RIFT` classes). It is opt-in: `["Init"] call SAEF_RIFT_fnc_Rift` on every machine, or `SAEF_FMW_Rift = 1;` in a framework mission. No mission used the old functions.

| Old function | New call |
|---|---|
| `RS_Rift_fnc_CreateRiftInteractionCamera` | `["Camera", [...]] call SAEF_RIFT_fnc_Control` |
| `RS_Rift_fnc_CreateRiftInteractionPoint` | `["Create", [_startObject, _type, _direction]] spawn SAEF_RIFT_fnc_Site` |
| `RS_Rift_fnc_CreateRiftInteractionSounds` | `["Sounds", [_object, _variable]] spawn SAEF_RIFT_fnc_Effects` |
| `RS_Rift_fnc_CreateRiftInteractionTrigger` | `(part of Site Create / SetupLocal)` |
| `RS_Rift_fnc_CreateRiftParticleEffect` | `["Particles", [_object]] call SAEF_RIFT_fnc_Effects` |
| `RS_Rift_fnc_DeleteRiftParticleEffects` | `(particles go with their object)` |
| `RS_Rift_fnc_FindRiftInteractionPoint` | `["Locator"] call SAEF_RIFT_fnc_Effects` |
| `RS_Rift_fnc_FindRiftInteractionPointAceAction` | `["Locator"] call SAEF_RIFT_fnc_Effects` |
| `RS_Rift_fnc_FlickerObject` | `["Flicker", [_unit, _state]] spawn SAEF_RIFT_fnc_Dimension` |
| `RS_Rift_fnc_GetNearestRiftInteractionPoint` | `["GetNearest", [_unit]] call SAEF_RIFT_fnc_Site` |
| `RS_Rift_fnc_Init` | `["Init"] call SAEF_RIFT_fnc_Rift` |
| `RS_Rift_fnc_ObjectHideHandler` | `["ApplyAll"] call SAEF_RIFT_fnc_Dimension` |
| `RS_Rift_fnc_PostProcessEffectsHandler` | `["PostProcess", [_state]] spawn SAEF_RIFT_fnc_Effects` |
| `RS_Rift_fnc_RegisterRiftControlObject` | `["Register", [...]] call SAEF_RIFT_fnc_Control` |
| `RS_Rift_fnc_RiftControlObjectTimeout` | `["Timeout", [_delay]] call SAEF_RIFT_fnc_Control` |
| `RS_Rift_fnc_RegisterRiftInteractionPoint` | `(part of Site Create)` |
| `RS_Rift_fnc_RiftControlObject` | `["Register", [_objectName, _delay]] call SAEF_RIFT_fnc_Control` |
| `RS_Rift_fnc_RiftDamageHandler` | `["Damage"] spawn SAEF_RIFT_fnc_Hazard` |
| `RS_Rift_fnc_RiftForcefulExit` | `["ForceExit"] spawn SAEF_RIFT_fnc_Rift` |
| `RS_Rift_fnc_RiftMarkerHandler` | `["Markers"] spawn SAEF_RIFT_fnc_Site` |
| `RS_Rift_fnc_RiftSwitch` | `["Switch", [_state]] spawn SAEF_RIFT_fnc_Rift` |

### `SAEF_VD_fnc_ViewDistance` (saef_viewdistance)

The view distance was redesigned rather than ported one to one. Missions use the View Distance module and
need no changes; these functions were only called by the module.

| Before | After |
|---|---|
| `SAEF_VD_fnc_Init` | `["Init", [...]] call SAEF_VD_fnc_ViewDistance` (three new optional parameters at the end) |
| `SAEF_VD_fnc_PlayerInit` | `(sent to every client by Init)` |
| `SAEF_VD_fnc_HeightBasedViewDistance` | `(part of the client sample loop)` |
| `["PLAYER"] call SAEF_VD_fnc_ViewDistance` | `(part of the client sample loop)` |
| `player setVariable ["SAEF_HeightBasedViewDistance_Run", false]` | `["SetEnabled", [false]] call SAEF_VD_fnc_ViewDistance` |

## Airborne: saef_invasion and saef_supports Insertion became saef_airborne

The invasion toolkit (`RS_INV`) and the deployment-beacon insertion (`SAEF_ASA_INS`) were merged into one
component, `saef_airborne` (`SAEF_ABN` classes), built around a server-side flight. The old classes in the two
tables above (`RS_INV_fnc_Client`, `RS_INV_fnc_Server`, `SAEF_ASA_INS_fnc_Helicopter`, `SAEF_ASA_INS_fnc_Paradrop`)
and the plain `SAEF_ASA_INS_fnc_*` functions are gone too. No mission called them directly; missions only set
variables, renamed as follows. See `saef_airborne\readme.md`.

| Old variable | New variable |
|---|---|
| `SAEF_ASA_INS_ParadropVehicles` | `SAEF_ABN_ParadropAircraft` |
| `SAEF_ASA_INS_HeavyParadropVehicles` | `SAEF_ABN_CargoAircraft` |
| `SAEF_ASA_INS_ParadropVehicle_Side` | `SAEF_ABN_ParadropSide` |
| `SAEF_ASA_INS_ParadropCargoItems` | `SAEF_ABN_CargoItems` |
| `SAEF_ASA_INS_Helicopters` | `SAEF_ABN_Helicopters` |
| `RS_INV_*` set by the old `Invasion_Start_Server.sqf` | one `SAEF_ABN_Invasion` array (see `fn_Invasion.sqf`) |
| `RS_MissionPhase` (stopped the AA guns and ambient planes) | `["End"] call SAEF_ABN_fnc_Invasion` on the server, or the ambient timeout (third value of the ambient array, 7200 s by default, 0 for never) |

| Old function | New call |
|---|---|
| `SAEF_ASA_INS_fnc_Init` | `[] call SAEF_ABN_fnc_Init` (server; the framework runs it) |
| `SAEF_ASA_INS_fnc_HandleInsertion` (`"PARA"`) | `["Request", ["PARA", _beacon, player]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2]` |
| `SAEF_ASA_INS_fnc_HandleInsertion` (`"CARGO"`) | `["Request", ["CARGO", _beacon, player, [_class, _scripts]]] remoteExecCall ["SAEF_ABN_fnc_Flight", 2]` |
| `SAEF_ASA_INS_fnc_SpawnVehicle` | `["Create", [...]]` then `["Start", [_id]] call SAEF_ABN_fnc_Flight` |
| `SAEF_ASA_INS_fnc_Paradrop` (`Player`) | `["Board", ...]` and `["Jump", ...]` of `SAEF_ABN_fnc_Passenger`, sent by the flight |
| `SAEF_ASA_INS_fnc_Paradrop` (`Cargo`) | `["Drop", [_aircraft, _class, _scripts]] spawn SAEF_ABN_fnc_Cargo` |
| `SAEF_ASA_INS_fnc_Helicopter` (every method) | the same method of `SAEF_ABN_fnc_Helicopter`; `EnsureDoorsAreOpen` is `["Doors", [_vehicle]] spawn SAEF_ABN_fnc_Aircraft` |
| `RS_INV_fnc_Server` `Invasion` and the mission's `Invasion_Start_Server.sqf` | `["Start"] spawn SAEF_ABN_fnc_Invasion` (framework missions: the "Start Invasion" admin action) |
| `RS_INV_fnc_Client` `Invasion` and the mission's `Invasion_Start_Client.sqf` | (nothing: the server moves each player aboard) |
| `RS_INV_fnc_Client` `AddDropAction` | `["AddBoardAction", [_object]]` of `SAEF_ABN_fnc_Invasion` (from the config's board objects) |
| `RS_INV_fnc_Client` `MountPlayer` | `["JoinLate", [player]] remoteExecCall ["SAEF_ABN_fnc_Invasion", 2]` |
| `RS_INV_fnc_Client` `Screen`, `MoveIn` | `["Board", ...]` of `SAEF_ABN_fnc_Passenger` |
| `RS_INV_fnc_Client` `JumpMoveToJumpMaster`, `JumpMoveToStand` | `["Stand", [_aircraft, _isJumpMaster]]` of `SAEF_ABN_fnc_Passenger` |
| `RS_INV_fnc_Client` `JumpMoveToDoor`, `RemoteParaPlane` | `["Jump", [_aircraft]]` of `SAEF_ABN_fnc_Passenger` |
| `RS_INV_fnc_Client` `PlayerParaTouchDown` | `["Land", [_hideHud]]` of `SAEF_ABN_fnc_Passenger` |
| `RS_INV_fnc_Client` `Flak`, `MisDropItems`, `Reset` | `Flak`, `Misdrop`, `Reset` of `SAEF_ABN_fnc_Passenger` |
| `RS_INV_fnc_Server` `AAGuns`, `AAFire`, `AmbientAirDrop` | `AAGuns`, `AAFire`, `AmbientWave` of `SAEF_ABN_fnc_Invasion` |
| `RS_INV_fnc_Server` `SpawnPlane`, `SpawnExtraAI`, `WatchCargoNumber`, `PlayerAirDrop` | `Create` and `Start` (fillers, seats, phases) of `SAEF_ABN_fnc_Flight` |
| `RS_INV_fnc_Server` `PlaneCleanup`, `PlanePosDebug`, `PlaneLights` | `Cleanup`, `Watchdog`, `Lights` of `SAEF_ABN_fnc_Aircraft` |
| `RS_INV_fnc_Server` `AmbientAirDropPara`, `ParaDelete` | `["Dummies", [_aircraft]] spawn SAEF_ABN_fnc_Cargo` |
