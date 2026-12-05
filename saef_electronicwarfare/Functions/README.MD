### Electronic warfare (`saef_electronicwarfare`)

Drones, jammers, air defence and strikes for missions set after the drone war: enemy spotter, FPV, grenade and
loitering drones; jammers that blind drones, radios and GPS; radar sites with counter-missile batteries that shoot
down missiles and bombs fired from altitude; strikes that punish long radio calls and parked vehicles; and the
players' own drones, detector and stand-off strikes.

Everything is set up with the **EW:** Eden modules (category SAEF), the **AI Spawn Drone Operator Team** module in
Automated Spawning, or the Zeus modules. Without a module nothing spawns or fires; every mission still starts the
players' light checks (jammers once a second, the detector twice a second, both stopping early when there is
nothing to check), the radio handlers and the "Drones and fires" menu. Functions are `SAEF_EW_fnc_<Class>` and are
called as `["Method", [params]] call SAEF_EW_fnc_<Class>`.

#### Eden modules

| Module | Sync | What it does |
|---|---|---|
| EW: Drone Launch Point | – | Launches one drone at a time (spotter, FPV, grenade drop or loitering munition) while a hostile player is within the activation distance. Spotters orbit the point; attack drones go for the nearest player. Runs on a headless client if there is one |
| EW: Jammer | Objects | Each object jams drones, TFAR radios and/or GPS for the side's enemies within the radius. Destroy it to stop it; players can switch it with an ACE action |
| EW: Air Defence Site | Radar and launchers | Aircraft above the detection height in its cover get a lock warning, then a SAM. Missiles, rockets and bombs fired into it from above that height are shot down by the launchers (counter-missile batteries) until they run dry. Kill the radar to take the site down. Without synced objects it looks for `saef_ad_<name>_radar` / `_radar_<n>` and `saef_ad_<name>_launcher_<n>` |
| EW: Stand-off Strike Support | – | Gives a side map-click rockets, a glide bomb or a cruise missile (self-action "Drones and fires" > "Stand-off strike"). Enemy air defence can intercept it |
| EW: Signature Strikes | Guns (optional) | Direction-finds long-range radio calls and spots parked vehicles near detected players, then strikes them. The first strikes land safely around the players as a warning |
| EW: Drone-spotted Artillery | Guns | The guns fire on whatever their side's spotters find (a tag limits them to spotters with the same tag) |
| EW: Resupply Drone | – | Players of the side call a drone from this point to drop a crate on them |
| AI Spawn Drone Operator Team | – | Spawns a team from the tag's units when players come near. It launches drones until it is killed, moves after each launch, and shows on the detector while a drone is up |

Every module that adds a threat also adds a line to the players' **Threat environment** briefing page. Set
`SAEF_EW_BriefingText` (replaces the page) or `SAEF_EW_BriefingExtra` (adds to it) on the server in
`initMissionSetup.sqf` to write your own.

When a player comes within `SAEF_EW_TaskDistance` of an enemy jammer, radar, battery, gun or drone team, their side
gets an optional task to destroy it, unless a task already points within 100 m of it. Set `SAEF_EW_NoTask` to
`true` on an object to leave it out.

#### For players

All under the self-action **Drones and fires**:

- **Scan for drones** (carrying the spectrum device): bearing and rough range to the strongest hostile signal. The
  device also beeps faster as a drone closes in, and shows signals on its screen when held.
- **Stand-off strike**: opens the map; click to aim.
- **Mark drone target** (flying a UAV): marks where the camera points on the group map.
- **Detonate FPV** (flying an armed drone).
- **Request resupply drone**.

On a Darter-type drone, the ACE action **Arm as FPV** uses a demolition charge to turn it into an FPV.

A jammed radio plays static and says "Signal jammed" when keyed. Inside GPS jamming the GPS panel goes dark (the
player's own map marker is set by the server's difficulty settings and stays).

#### Zeus

With Zeus Enhanced: **SAEF Drones and EW** > Launch drone, Drone operator team (place on a unit), Jammer (place on an
object), Stand-off strike.

#### Calling it from script (server)

```sqf
["Register", [jammer_1, west, 300, true, ["DRONE", "RADIO"], true]] call SAEF_EW_fnc_Jammer;
["Register", ["north", [radar_1], [sam_1, sam_2], 4000, 100, east]] call SAEF_EW_fnc_AirDefence;
["Start", ["FPV", east, getPosASL launch_1, 500]] call SAEF_EW_fnc_Launcher;
["Salvo", [getPosASL target_1, "ROCKET", 4, 40, west]] call SAEF_EW_fnc_Strike;
["Register", [east, [arty_1], true, true, "ARTY"]] call SAEF_EW_fnc_Signature;
["Note", ["GROUND", "Minefields cover the northern approach."]] call SAEF_EW_fnc_Briefing;
```

A unit's group becomes an operator team where the group is local:
`["Team", [_group, "FPV", 120, -1, 300, false]] call SAEF_EW_fnc_Launcher;`

#### CBA settings

Category **SAEF Electronic Warfare**: difficulty (scales drone caps and how fast spotters find players), the load
guard (no launches below an FPS), drone caps per kind, spotting time and range, dive mode (engine-guided warhead or
steered), warhead and ammo classes, jammer radius and radio range factor, detector class and range, air-defence
radius, height, warning and ammo, interceptor stock, reload, hit chance and margin, signature thresholds (radio
seconds, cluster size and minutes, warning strikes, cooldown) and the optional-task distance.

#### How it stays light

- Drones fly on the engine's own waypoints. Each drone's logic runs on a timer (every 0.5 to 2 seconds), not every
  frame, and only on the machine that owns it.
- Nothing runs every frame. Missiles are pointed at their target and handed to the engine's own guidance, which
  homes at full rate: `setMissileTarget` for vehicles and aircraft, `setMissileTargetPos` (ATL) for a position with
  `manualControl` ammo. Cruise missiles, bombs and rockets (no manual control), anything the engine refuses,
  interceptors and steered drone dives are flown by setting their velocity on a timer (0.1 to 0.5 seconds,
  leading a moving target); they go off on impact, and a timed fuse covers the arrival so a slow frame cannot carry
  them past.
- Jammers and air-defence sites are short lists broadcast when they change; clients check distance against them.
- Launches stop while the owning machine is under the load-guard FPS, and each side has a cap per drone kind.
