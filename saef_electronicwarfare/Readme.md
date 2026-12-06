# SAEF Electronic Warfare Toolset
Drones, jammers, air defence and strikes for missions set after the drone war: enemy spotter, FPV, grenade and
loitering drones; jammers that blind drones, radios and GPS; radar sites with counter-missile batteries that shoot
down missiles and bombs fired from altitude; strikes that punish long radio calls and parked vehicles; and the
players' own drones, detector and stand-off strikes.

Everything is set up with the **EW:** Eden modules (category SAEF), the **AI Spawn Drone Operator Team** module in
Automated Spawning, or the Zeus modules. Without a module nothing spawns or fires. Every mission still starts the
players' light checks (jammers once a second, the detector twice a second, both stopping early when there is
nothing to check), the radio handlers and the "Drones and fires" self-action menu.

Needs CBA, ACE (interaction menus) and TFAR 1.0 for radio jamming and direction finding. Zeus modules need Zeus
Enhanced. The detector is Contact's spectrum device (`hgun_esd_01`) unless the setting says otherwise.

## Setting up a mission
1. **Threats:** place an **EW: Drone Launch Point** where the enemy flies from, or an **AI Spawn Drone Operator
   Team** module (configured with a spawn tag, like Hunter Killer) for a team players can hunt down. Use a spotter
   plus **EW: Drone-spotted Artillery** (synced to guns) for the "seen, then shelled" loop.
2. **Jamming:** place an **EW: Jammer** and sync it to the objects that jam (a truck, an antenna). Set the side it
   works *for*; it jams that side's enemies.
3. **Air defence:** place an **EW: Air Defence Site** and sync its radar and launchers, or name them
   `saef_ad_<name>_radar` and `saef_ad_<name>_launcher_1` ... `_9` and leave the module unsynced.
4. **Pressure:** an **EW: Signature Strikes** module (optionally synced to guns) punishes long radio calls and
   parked vehicle clusters once the players have been detected.
5. **Player support:** **EW: Stand-off Strike Support** and **EW: Resupply Drone** give the players' side map-click
   strikes and crate drops.
6. Check the briefing: every module adds a line to the players' **Threat environment** page.

Modules run on the server when the mission starts, or when a synced trigger fires.

## Eden modules
### EW: Drone Launch Point
Launches one drone at a time while a hostile player is within the activation distance and the side's cap allows
it. Spotters orbit the point and reveal players they keep in sight; attack drones go for the nearest player and
search from there. Runs on a headless client if there is one.

| Attribute | Default | Meaning |
|---|---|---|
| Drone | FPV attack | Spotter (ISR), FPV attack, Grenade drop or Loitering munition |
| Side | OPFOR | The side flying the drones |
| Fibre-optic | off | Fibre-optic drones ignore jammers |
| Radius (m) | 500 | Spotter orbit radius, or how far attack drones search from their target area |
| Activation distance (m) | 2000 | Launches only while a hostile player is this close |
| Stock | -1 | Drones launched in total (-1 for no limit) |
| Launch interval (s) | 120 | Seconds between launches; one drone from the point flies at a time |
| Drone class | (empty) | Vehicle class to fly; empty uses the side's Darter (Greyhawk for loitering munitions) |
| Tag | (empty) | Spotters with a tag only cue drone-spotted artillery with the same tag |

### EW: Jammer
Sync it to one or more objects. Each one jams for the side's enemies within the radius. Destroying the object stops
it; players can switch it on and off with an ACE action (enemy jammers too, if they reach them).

| Attribute | Default | Meaning |
|---|---|---|
| Side | BLUFOR | The side the jammer works for |
| Radius (m) | 0 | 0 uses the *Jammer radius* setting (300) |
| Jams drones | on | Attack drones inside fall; spotters, resupply drones and players' UAVs lose their link |
| Jams radios (TFAR) | off | Radio range collapses; keying the radio plays static and says "Signal jammed" |
| Denies GPS | off | The GPS panel goes dark (the player's own map marker comes from the difficulty settings and stays) |
| Starts switched on | on | |
| Players can switch it | on | Adds the ACE action |

### EW: Air Defence Site
Aircraft above the detection height inside the cover get a lock warning, then a SAM. Missiles, rockets and bombs
fired into the cover from above that height are shot down by the launchers (counter-missile batteries) until they
run dry and reload. Kill the radar (every radar, if there are several) to take the site down. Parachutes are never
engaged, and an aircraft that drops below the height gets a fresh warning when it climbs again.

| Attribute | Default | Meaning |
|---|---|---|
| Name | site | Used to find `saef_ad_<name>_radar(_n)` / `saef_ad_<name>_launcher_<n>` when nothing is synced |
| Side | OPFOR | The side the site defends |
| Cover radius (m) | 0 | 0 uses the *Cover radius* setting (4000) |
| Detection height (m) | 0 | Height above the ground; 0 uses the *Detection height* setting (100) |

Synced objects with no weapons count as radars, armed ones as launchers.

### EW: Stand-off Strike Support
Gives a side map-click strikes: self-action **Drones and fires > Stand-off strike**, then click the map (closing the
map cancels). The rounds land after the time of flight; enemy air defence can intercept them.

| Attribute | Default | Meaning |
|---|---|---|
| Side that can call it | BLUFOR | |
| Weapon | HIMARS rockets | HIMARS rockets, Glide bomb or Cruise missile |
| Uses | 2 | Strikes available |
| Time of flight (s) | 90 | Delay between the click and the impact |
| Rounds per strike | 4 | |

### EW: Signature Strikes
The enemy direction-finds long-range radio calls (TFAR) and spots parked vehicles near players it has detected,
then strikes them, with the synced guns if any. The first strikes land safely around the players as a warning,
and each 200 m square is struck at most once per cooldown.

| Attribute | Default | Meaning |
|---|---|---|
| Striking side | OPFOR | |
| Direction-find radio traffic | on | Long-range calls adding up to *Radio seconds* within 300 m in ten minutes draw a strike |
| Strike detected parked vehicles | on | *Cluster size* vehicles parked within 50 m for *Cluster minutes* near detected players |
| Strike without synced guns | Artillery | Artillery, Rockets or Glide bomb, used when no synced gun can fire |

### EW: Drone-spotted Artillery
Sync it to guns. They fire on whatever their side's spotters find (once a minute at most).

| Attribute | Default | Meaning |
|---|---|---|
| Spotter tag | (empty) | Only spotters with this tag cue these guns; empty listens to every spotter of the guns' side |

### EW: Resupply Drone
Players of the side use **Drones and fires > Request resupply drone** to call a drone from this point. It flies to
the caller and drops the crate under a parachute.

| Attribute | Default | Meaning |
|---|---|---|
| Side that can call it | BLUFOR | |
| Drone class | (empty) | Empty uses the side's AL-6 Pelican |
| Crate class | Box_NATO_Ammo_F | |
| Cooldown (s) | 600 | Time between calls |

### AI Spawn Drone Operator Team (Automated Spawning)
Spawns a team from a tag's configured units (the same `SAEF_AreaMarkerTags` configuration as Hunter Killer) when a
player comes within the activation distance. The team launches drones at nearby players until it is killed, moves
after each launch, and shows on the detector while one of its drones is up.

| Attribute | Default | Meaning |
|---|---|---|
| Spawn Tag | first tag | Tag in `SAEF_AreaMarkerTags` whose units and side the team uses |
| Drone | FPV attack | Spotter (ISR), FPV attack, Grenade drop or Loitering munition |
| Team size | 3 | Units in the team (at least 2) |
| Activation distance (m) | 2000 | The team spawns when a player comes this close |
| Launch interval (s) | 120 | |
| Stock | -1 | Drones launched in total (-1 for no limit) |
| Move after launch (m) | 300 | How far the team moves after each launch (0 stays put) |
| Fibre-optic | off | Fibre-optic drones ignore jammers |

## Briefing and optional tasks
Every module that adds a threat adds a line to the players' **Threat environment** briefing page. Set these on the
server in `initMissionSetup.sqf` to write your own:

```sqf
missionNamespace setVariable ["SAEF_EW_BriefingText", "Replaces the whole page."];
missionNamespace setVariable ["SAEF_EW_BriefingExtra", "Added below the generated lines."];
```

When a player comes within *Optional task distance* of an enemy jammer, radar, battery, gun or drone team, their
side gets an optional task to destroy it, unless an open task already points within 100 m of it. Set
`SAEF_EW_NoTask` to `true` on an object to leave it out (`this setVariable ["SAEF_EW_NoTask", true];` in its init).

## For players
All under the self-action **Drones and fires**:

- **Scan for drones** (carrying the spectrum device): bearing and rough range to the strongest hostile signal
  (drone, operator or jammer). The device also beeps faster as a drone closes in, and shows signals on its own
  screen when held.
- **Stand-off strike**: opens the map; click to aim, close the map to cancel.
- **Mark drone target** (flying a UAV): marks where the camera points on the group map.
- **Detonate FPV** (flying an armed drone).
- **Request resupply drone**.

On a Darter-type drone, the ACE action **Arm as FPV** uses a demolition charge to turn it into an FPV that goes
off on impact, when shot down, or on **Detonate FPV**.

## Zeus
With Zeus Enhanced: **SAEF Drones and EW** > Launch drone, Drone operator team (place on a unit), Jammer (place on an
object), Stand-off strike. Each asks for its settings in a dialog.

## Calling it from script (server)
Functions are `SAEF_EW_fnc_<Class>`, called as `["Method", [params]] call SAEF_EW_fnc_<Class>`.

```sqf
// Jammer: object, side it works for, radius, active, modes, players can switch it
["Register", [jammer_1, west, 300, true, ["DRONE", "RADIO"], true]] call SAEF_EW_fnc_Jammer;
["SetActive", [jammer_1, false]] call SAEF_EW_fnc_Jammer;

// Air defence: name, radars, launchers, radius, detection height, side
["Register", ["north", [radar_1], [sam_1, sam_2], 4000, 100, east]] call SAEF_EW_fnc_AirDefence;

// Drone launch point: kind, side, position, radius (runs where it is called; a headless client is best)
["Start", ["FPV", east, getPosASL launch_1, 500]] call SAEF_EW_fnc_Launcher;

// Strikes: target, kind (ARTY, ROCKET, GLIDE, CRUISE), rounds, spread, firing side
["Salvo", [getPosASL target_1, "ROCKET", 4, 40, west]] call SAEF_EW_fnc_Strike;

// Signature strikes: side, guns, direction finding, parked vehicles, strike kind without guns
["Register", [east, [arty_1], true, true, "ARTY"]] call SAEF_EW_fnc_Signature;

// A briefing line under SKY, GROUND or RADIO
["Note", ["GROUND", "Minefields cover the northern approach."]] call SAEF_EW_fnc_Briefing;
```

A unit's group becomes an operator team where the group is local:
`["Team", [_group, "FPV", 120, -1, 300, false]] call SAEF_EW_fnc_Launcher;`

## CBA settings
Category **SAEF Electronic Warfare**. SAEF's values are forced through the modset's `cba_settings.sqf`; a mission
can override them in `cba_settings.mission.sqf`.

**General**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Difficulty | `SAEF_EW_Difficulty` | 1 | Multiplies the drone caps and divides the time a spotter needs to spot a player |
| Load guard (FPS) | `SAEF_EW_LoadGuardFps` | 20 | No new drones launch while the launching machine runs below this frame rate |

**Drones**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Max FPVs per side | `SAEF_EW_MaxFpv` | 4 | Active FPV drones per side |
| Max spotters per side | `SAEF_EW_MaxSpotter` | 2 | Active spotter drones per side |
| Max grenade drones per side | `SAEF_EW_MaxGrenade` | 2 | Active grenade-drop drones per side |
| Max loitering munitions per side | `SAEF_EW_MaxLoiter` | 1 | Active loitering munitions per side |
| Seconds to spot | `SAEF_EW_SpotSeconds` | 20 | Time a player in the open must stay in a spotter's view to be spotted |
| Spotter range (m) | `SAEF_EW_SpotRange` | 600 | How far a spotter drone can see a player |
| Reveal radius (m) | `SAEF_EW_RevealRadius` | 1000 | Enemy groups this close to a spotted player learn where they are |
| Dive | `SAEF_EW_DiveMode` | GUIDED | GUIDED hands the last seconds to an engine-guided munition; STEER flies the drone into the target by velocity |
| Dive distance (m) | `SAEF_EW_DiveDistance` | 150 | FPVs start their dive this close to the target |
| Anti-vehicle warhead | `SAEF_EW_WarheadAT` | `M_Titan_AT` | Ammo class an FPV uses on vehicles |
| Anti-personnel warhead | `SAEF_EW_WarheadAP` | `M_Titan_AP` | Ammo class an FPV uses on infantry |
| Loitering munition warhead | `SAEF_EW_WarheadLoiter` | `M_Scalpel_AT` | Ammo class a loitering munition dives with |
| Dropped grenade | `SAEF_EW_GrenadeAmmo` | `G_40mm_HE` | Impact-fused ammo class a grenade drone drops |
| Player FPV charge | `SAEF_EW_FpvChargeMagazine` | `DemoCharge_Remote_Mag` | Magazine a player spends to arm a Darter as an FPV |

**Jamming**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Jammer radius (m) | `SAEF_EW_JammerRadius` | 300 | Default radius of a jammer |
| Jammed radio range | `SAEF_EW_RadioJamFactor` | 0.1 | TFAR send and receive range multiplier inside an enemy radio jammer |
| Scramble jammed radios | `SAEF_EW_RadioScramble` | off | Also scrambles channels and frequencies inside an enemy radio jammer |
| Detector weapon | `SAEF_EW_DetectorClass` | `hgun_esd_01` | Part of the class name of the weapon that works as a drone detector (Contact's spectrum device) |
| Detector range (m) | `SAEF_EW_DetectorRange` | 800 | How far the detector picks up drones, operators and jammers |
| Detector beep | `SAEF_EW_DetectorSound` | `FD_Timer_F` | CfgSounds class the detector beeps with |

**Air defence**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Cover radius (m) | `SAEF_EW_ADRadius` | 4000 | Default radius of an air-defence site around its radar |
| Detection height (m) | `SAEF_EW_ADHeight` | 100 | Aircraft and shots below this height above the ground are not seen |
| Lock warning (s) | `SAEF_EW_ADWarning` | 5 | Seconds between the lock warning and the missile |
| Off-map missiles | `SAEF_EW_ADOffMap` | on | A site with no live launcher still fires, from off-map |
| SAM | `SAEF_EW_SamAmmo` | `ammo_Missile_mim145` | Ammo class fired at aircraft |
| Interceptor | `SAEF_EW_InterceptorAmmo` | `ammo_Missile_rim116` | Ammo class fired at incoming missiles and bombs |
| Interceptors per battery | `SAEF_EW_Interceptors` | 8 | Interceptors a battery holds before it must reload |
| Battery reload (s) | `SAEF_EW_InterceptorReload` | 120 | Time an empty battery takes to reload |
| Intercept chance | `SAEF_EW_InterceptChance` | 0.9 | Chance an interceptor destroys its target |
| Engagement margin (m) | `SAEF_EW_InterceptMargin` | 2000 | Batteries engage shots this far outside the cover radius |
| Intercept rockets | `SAEF_EW_InterceptRockets` | off | Batteries also engage stand-off rockets (HIMARS) |

**Strikes**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Radio seconds | `SAEF_EW_RadioSeconds` | 120 | Long-range transmission time from one spot (in 10 minutes) that draws a strike |
| Cluster size | `SAEF_EW_ClusterSize` | 3 | Parked vehicles together that count as a target |
| Cluster minutes | `SAEF_EW_ClusterMinutes` | 5 | Minutes a detected cluster must stay parked to draw a strike |
| Warning strikes | `SAEF_EW_WarningStrikes` | 2 | Strikes on an area that land safely around players before a real one |
| Strike cooldown (s) | `SAEF_EW_StrikeCooldown` | 180 | Minimum time between strikes on one area |
| Artillery shell | `SAEF_EW_ArtilleryAmmo` | `Sh_155mm_AMOS` | Ammo class of scripted artillery |
| Rocket | `SAEF_EW_RocketAmmo` | `R_230mm_HE` | Ammo class of stand-off rockets |
| Glide bomb | `SAEF_EW_BombAmmo` | `Bomb_04_F` | Ammo class of glide bombs |
| Cruise missile | `SAEF_EW_CruiseAmmo` | `ammo_Missile_Cruise_01` | Ammo class of cruise missiles |

**Tasks**

| Setting | Variable | Default | What it does |
|---|---|---|---|
| Optional task distance (m) | `SAEF_EW_TaskDistance` | 1000 | Players this close to an enemy radar, battery, jammer, drone team or spotted battery get an optional task to destroy it (0 turns it off) |

## How it stays light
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
