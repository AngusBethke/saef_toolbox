# The SAEF Mission Making Toolbox
Within this toolbox you will find a bunch of useful tools designed to aid in mission making the SAEF way.

## Tool-sets
The modset has been functionally split up into sets of different tools, each tool-set provides its own functions that focus on a specific area of concern. For more information on the function of each tool-set please see each tool-set's readme.

## Functions you call yourself

Most of the toolbox runs on its own (post-init, the SAEF Mission Framework's init steps, or Eden modules).
These functions are for mission makers and admins to call directly; nothing in the toolbox calls them.

| Function | Component | What it's for | Call |
|---|---|---|---|
| `SAEF_AS_fnc_Variable` | saef_automatedspawning | Spawner gate: holds a queued spawn until a mission variable is `true` (a sibling of `SAEF_AS_fnc_Radius`) | `[_spawnParams, "SAEF_AS_fnc_Spawner", "MyMission_Phase2"] spawn SAEF_AS_fnc_Variable;` then `missionNamespace setVariable ["MyMission_Phase2", true, true];` |
| `RS_LD_fnc_AddBalancedItems` | saef_loadouts | In a loadout: spreads items over uniform, vest and backpack up to a cap | `[_unit, _type, ["ACE_fieldDressing"], 10] call RS_LD_fnc_AddBalancedItems;` |
| `RS_fnc_ForceRespawnSelf` | saef_respawn | Admin: force-respawn yourself | `[] call RS_fnc_ForceRespawnSelf;` |
| `RS_fnc_RespawnLogic` | saef_respawn | Places a respawn point exactly, height included (a ship's deck, a roof): put a game logic there in Eden and name it after the marker, e.g. `respawn_logic` for `respawn`. Framework missions need no call | `["MoveMarkers"] call RS_fnc_RespawnLogic;` in `initServer.sqf`, `["PlaceUnit", [player]] call RS_fnc_RespawnLogic;` in `onPlayerRespawn.sqf` |
| `RS_fnc_ExecScriptHandler` | saef_headless | One-off: run a function on a headless client (named, or the least loaded), or the server if none is connected; server only. For spawn waves use a distributed message queue | `[[_group, _area], "SAEF_AS_fnc_HunterKiller"] call RS_fnc_ExecScriptHandler;` |
| `RS_fnc_TransferOwnershipToHeadless` | saef_headless | Debug console: move units' groups to the headless client `HC1` | `[unit_1, unit_2] call RS_fnc_TransferOwnershipToHeadless;` |
| `RS_PLYR_fnc_TellServerPlayerMods` | saef_player | Mod debugging: logs your loaded mods in the server RPT | `[] call RS_PLYR_fnc_TellServerPlayerMods;` |
| `RS_PLYR_fnc_TogglePlayerHud` | saef_player | Adds a Tools self-action to hide and restore the HUD; framework missions switch it on with `SAEF_FMW_Player_HudToggle = 1;` | `[] call RS_PLYR_fnc_TogglePlayerHud;` |
| `SAEF_AB_fnc_Voices` | saef_ambvoices | WW2 ambient voice lines near players (server); framework missions use `SAEF_FMW_Server_AmbientVoices = 1;` | `["us", 120] spawn SAEF_AB_fnc_Voices;` (`us`, `uk`, `ger`, `rus`, `jap`) |
| `SAEF_ABN_fnc_Invasion` | saef_airborne | Mass airborne drop at mission start: planes in lanes, AA fire, ambient planes; works with a C-47 static line or ACE parachutes. Configure `SAEF_ABN_Invasion` (see `saef_airborne\readme.md`) | `["Start"] spawn SAEF_ABN_fnc_Invasion;` (server-only trigger) |
| `SAEF_ABN_fnc_Helicopter` | saef_airborne | Helicopter insertion to a deployment beacon (land or fast-rope); framework missions list them in `SAEF_ABN_Helicopters` (see `saef_airborne\Functions\fn_Init.sqf`) | `["Insertion", [heli_1, "saef_deploy_beacon_1", "Objective", true, true, 30, "FASTROPE"]] call SAEF_ABN_fnc_Helicopter;` (server) |
| `RS_INS_fnc_InsurgencyHandler` | saef_insurgency | Creates insurgency zones and preps their spawners | `[true, false] call RS_INS_fnc_InsurgencyHandler;` |
| `SAEF_RIFT_fnc_Rift` | saef_rift | The Rift, a second dimension for event missions (opt-in; framework missions use `SAEF_FMW_Rift = 1;`). See `saef_rift/Functions/README.MD` | `["Init"] call SAEF_RIFT_fnc_Rift;` (every machine) |
| `SAEF_SH_fnc_AddObjectsToRoad` | saef_scenery | Server: scatters the given objects (wrecks, clutter) along roads in a radius | `[getPosASL player, 2000, ["Land_Wreck_Truck_F"]] call SAEF_SH_fnc_AddObjectsToRoad;` |
| `SAEF_SH_fnc_GetSafeMarkerName` | saef_scenery | Returns a marker name with the given tag that isn't in use yet | `private _name = ["my_tag"] call SAEF_SH_fnc_GetSafeMarkerName;` |
| `SAEF_LRRP_fnc_Init` | saef_lrrp | Starts the long-range recon patrol mechanics (tents, command tent, bergens, gear); call on every machine | `[] call SAEF_LRRP_fnc_Init;` in `init.sqf` |

Electronic warfare (`saef_electronicwarfare`: drones, jammers, air defence, signature strikes) is set up with its
**EW:** Eden modules and Zeus modules; see `saef_electronicwarfare/Readme.md`.

The spectator (`saef_spectator`) starts itself (post-init) for players in a Virtual Spectator slot.
