### The Rift (`saef_rift`)

A second dimension players move into and out of through portals at rift sites, built for event missions
(Halloween). Everything is opt-in: nothing runs until the Rift is started.

#### Start it
- Framework missions: `SAEF_FMW_Rift = 1;` in `description.ext`.
- Otherwise: `["Init"] call SAEF_RIFT_fnc_Rift;` on every machine (`init.sqf`).

Optional settings in `initMissionSetup.sqf`, before the Rift starts:

| Variable | Default | What it does |
|---|---|---|
| `SAEF_RIFT_BeingSide` | `resistance` | The side of rift beings |
| `SAEF_RIFT_PlayerSide` | `civilian` | The side a player's group takes while inside the Rift |
| `SAEF_RIFT_LocatorAction` | `false` | Gives players the "Rift Interaction" locator self-actions |
| `SAEF_RIFT_InteractionPointObjects` | `[]` | Variable names of objects where players can open a rift point |

#### Build it (server)
- Sites: `["Create", [rift_site_1, "CTRL"]] spawn SAEF_RIFT_fnc_Site;`
  - `CTRL`: controlled site, enter and exit showers, camera screens.
  - `UCTRL`: uncontrolled crater portal; a third parameter of `1` makes it an exit.
  - `CPOINT`: small device point, effects only.
  - `POINT`: effects on the start object.
  - Add your own in `description.ext` under `CfgSAEFRiftSites` (same format as `saef_rift\config.cpp`).
- Rift beings and objects: spawn beings in groups of the being side, then
  `["Register", [_unit]] call SAEF_RIFT_fnc_Dimension;` for each.
- Control devices: `["Register", ["rift_device_1", 30]] call SAEF_RIFT_fnc_Control;` on every machine.
  Players disable them with an ACE action; the server lists them in `SAEF_RIFT_ControlObjects_Disabled`.
- Zone markers: any map marker with `rift_zone` in its name gets a fuzzy area marker while the Rift is open.
- Close it: `["Close"] call SAEF_RIFT_fnc_Rift;`. Force a player out: `["ForceExit"] remoteExec ["SAEF_RIFT_fnc_Rift", _player];`.

#### How it behaves
- A player's dimension is `SAEF_RIFT_State` on the player (`OUTSIDE`, `TRANSITION`, `INSIDE`).
- Rift objects and beings are hidden from players outside, and shown to players inside and to Zeus. Players who
  enter flicker out for everyone outside.
- Rift beings are friendly to every side except the inside-the-Rift player side, so they only fight players
  inside the Rift. Normal enemies leave those players alone too.
- Inside: dimension filters, snowfall, scrambled TFAR radios, and damage every few seconds without a gas mask.
