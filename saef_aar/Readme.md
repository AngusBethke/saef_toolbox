# SAEF After Action Report Toolset
Records a mission as it happens so it can be replayed afterwards on a map, and keeps an attendance record
(who was there and what they did). Runs on the server by itself (post-init); nothing to call.

## When recording starts
Place one **AAR Start (Area of Operations)** module (`SAEF_ModuleAARStart`) and size its area over the AO.
Time 0 of the replay is the moment the first player walks into that area, so the briefing and kit-up are
skipped. Without the module the recorder starts 10 seconds into the mission and logs a warning; `saef check`
warns about missions that have no module.

## What is recorded
One JSON object per line (JSON Lines), each with `t`, seconds since time 0, and `k`, the kind:

| `k` | When | Fields |
|---|---|---|
| `start` | Time 0 | `mission`, `title`, `world`, `worldSize`, `sample`, `date`, `utc`, `missionTime`, `ao`, `firstIn` |
| `ent` | An entity is first seen | `id`, `kind` (man, car, tank, heli, plane, ship, static, other), `side`, `class`, `name`, `player`, `group` |
| `pos` | Every sample (1 s) | `p`: `[id, x, y, heading, flags]` for entities that moved 2 m, turned 15 degrees or changed state (flags: 1 = unconscious) |
| `in` / `out` | A man boards or leaves a vehicle | `id`, `veh`, `seat` |
| `gone` | An entity was deleted | `id` |
| `kill` | Something was destroyed or killed | `id`, `at`, `by`, `weapon`, `dist`, `ff` (friendly fire), `civ` |
| `down` / `wake` | ACE unconscious and back | `id`, `by` / `medic` (the last medic to treat them in the past 5 minutes) |
| `treat` | ACE treatment succeeded | `medic`, `patient`, `what`, `part`, `at` |
| `respawn` | A player respawned | `id`, `at`, `prev` |
| `task` | A task changed state (polled every 5 s) | `task`, `title`, `state`, `at`, `near` |
| `join` / `leave` | A player connected or left | `name` |
| `end` | The mission ended | `ending`, `missionTime` |

Player UIDs are never written to the replay. They go into a separate attendance file (players, join and leave
times, kills, friendly and civilian kills, deaths, downs, treatments, revives, objectives), rewritten every
5 minutes and at the end, for the website's admin section.

## Where it goes
- **With the server extension** (`@saef_aar_server`, see `extensions/README.md`): files in the server's `aar`
  folder (or `SAEF_AAR_FOLDER`). At mission end the replay is gzipped to `<session>.aar.jsonl.gz`, next to
  `<session>.attendance.json`.
- **Without it** (local tests, or if the extension fails): lines go to the RPT, prefixed `SAEF_AAR` (replay)
  and `SAEF_AAR_ATT` (attendance), split into chunks under 1 KB. `saef aar extract <rpt>` in the mission
  framework tools rebuilds the same two files.

Upload is by hand. The replay viewer lives in the mission framework (`tools/AarViewer`).

## CBA settings
| Setting | Default | Meaning |
|---|---|---|
| `SAEF_AAR_Enabled` | on | Record this mission (turn off per mission in `cba_settings.mission.sqf`) |
| `SAEF_AAR_SampleSeconds` | 1 | Seconds between position samples |
| `SAEF_AAR_TrackAI` | on | Record AI and empty vehicles, not only players and their vehicles |

## Not covered
- Stat-track (`saef_stattrack`) still runs on its own. Once a few missions have been recorded, it can be
  removed if the attendance file covers it.
- ACE treatment is forwarded from the medic's machine; without ACE medical there are no `treat`, `down` or
  `wake` records.
