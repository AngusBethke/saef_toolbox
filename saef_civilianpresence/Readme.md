# SAEF Civilian Presence
Living towns: residents with homes, jobs and bedtimes, who react to fighting, flee, drive off, and whose
lights go out when the power does. Tag `SAEF_CIVP`. Nothing runs unless the mission has a **Civilian
Presence** module and a generated setup.

## Setting up a mission
1. Place a **Civilian Presence** module (module category *SAEF*) and set its attributes (below).
2. Place a **Civilian Setup** module. *Radius* 0 covers the whole map; *Only Towns in the AO* keeps the towns
   inside the hex territory AO markers (`mkr_ao_`). *Homes per Town* (20; 0 for every house) keeps that many
   homes, spread evenly over each town. *Other Houses* decides what happens to the rest: left intact, damaged
   (windows and some walls broken), damaged with one in three destroyed, or all destroyed. Fewer homes also
   means fewer furnished buildings, and the damaged ones read as the places the fighting happened.
   To leave houses alone (say, a block soldiers have taken over), place a **Civilian Exclusion** module over
   them before generating and size its area to cover them. Excluded houses get no modules, no damage and no
   interiors.
3. **Tools > Generate SAEF civilian setup.** Eden fills a *Civilian Presence* layer with one sub-layer per town:
   a **Civilian Town** module sized to its buildings, a **Civilian Home**, **Workplace** or **Leisure Place**
   module on each building, **Civilian Damage** modules in a *Damaged Houses* sub-layer, and **Civilian Power
   Station** modules in a *Power* layer (see Power below). The server damages or destroys the Damage modules'
   buildings as the mission starts (no effects).
4. Edit by hand: move or delete modules, rename towns, change residents, workers or opening hours, resize a
   power station's supply area or cluster radius. Generating again only adds towns that have no Town module yet. **Clear** removes
   the whole layer. One Ctrl+Z undoes either.
5. Optional: **Tools > Furnish SAEF civilian buildings (ZEI)** puts ZEI civilian interiors in every home,
   workplace and leisure building (simple objects, an *Interiors* layer per town). Needs ZEI loaded in Eden;
   ZEI has civilian templates for vanilla and Global Mobilization buildings. CUP and IFA buildings come
   furnished. Full-map bakes make the mission.sqm large, so prefer *Only Towns in the AO*.

Towns come from the framework's terrain config (`FMW\Civilians\Terrains.hpp`, generated with `saef civilians`
and reviewed by hand), or from the map's city and village locations when a terrain has none. Building roles
come from class-name keywords (`CfgSAEFCivilianPresence >> Terrains >> Default >> Roles`). Homes, workplaces and
leisure places must be enterable, except the ones `outdoor[]` names (kiosks, fuel pumps, small factories,
playgrounds). **Tools > Survey SAEF civilian buildings** lists every building class in range with the role it
gets, on the clipboard.

## Civilian Presence module
| Attribute | Default | Meaning |
|---|---|---|
| Integrate Insurgency | off | About one resident in twenty is a sympathiser who takes up arms (saef_insurgency) when the town reaches threat 2 |
| Minimum Threat Level | 0 | No town's threat goes below this (0 none, 1 curfew, 2 shelter in place, 3 evacuate, 4 active warzone) |
| Curfew Start / End | 21 / 6 | Curfew hours at threat 1; a Town module can set its own |
| Work Start / End | 8 / 17 | Work hours; Town and Workplace modules can set their own |
| Population | (terrain's) | A class in `CfgSAEFCivilianPresence >> Populations`: unit classes, household cars and dogs |
| Spawn Range | 600 | Residents exist as agents only within this distance of a player; evacuees who leave it are gone for good |
| Max Agents | 48 | Most civilian agents at once |
| Execution Locality | any | Headless client to run on; the server takes over if it leaves |
| Add to Zeus | on | Civilians, drivers and household cars are editable by every Zeus as they spawn |
| Debug | off | Town markers coloured by threat, and a status line in the RPT every minute |

## How it behaves
- **Residents.** Every home holds its residents (Home module, 1 by default), each with a wake time, a bedtime,
  maybe a job at a workplace in the town, and clothes from the population. Near players they become agents,
  created out of sight inside buildings, and turn back into records when nobody is near or looking.
- **The day.** Asleep from bedtime to waking; at work during work hours; otherwise at home, in a café or
  church that is open, visiting a neighbour, or staying in. Rain and the dark keep more of them indoors.
  Every half hour each resident makes new choices, the same on every machine.
- **Threat.** Shots near a town raise it to 1 (2 after five shots in two minutes), explosions and AI fighting in
  the town to 2, a death to 3, three deaths in five minutes or two AI sides fighting there to 4. It drops a
  level after 10 quiet minutes. At 1 everyone is in during curfew; at 2 everyone runs home; at 3 everyone
  leaves for the nearest calmer town (on foot, or in the household car); at 4 everyone hides in the nearest
  building. Shots within 70 m send a civilian running for cover whatever the level, and that resident stays
  indoors for the next five minutes.
- **Cars.** A home with a garage (its Garage box) has a car parked by the garage while players are near:
  at the roadside nearest the garage, or open ground beside it, wherever a car's footprint is clear. It
  can't be damaged for its first 5 seconds.
  When the town evacuates, the household drives off in it.
- **Roadblocks and checkpoints.** Roadblocks can't be passed: drivers take a detour through a point 300, 600
  or 1000 m to either side, try the next nearest town if there is none, and otherwise stop at the roadblock.
  Checkpoints can be passed: drivers stop 30 m short, wait 30-90 seconds, then drive through. Both are markers
  (`civ_roadblock...`, `civ_checkpoint...`; their area, or 30 m for an icon) or added from script.
- **Power.** Power objects come from exact class lists (`Roles >> powerGrid[]`: transformers, distributors,
  substations; `powerGenerators[]`: generators). Terrain objects often have no class, so they are also
  matched by the classes' models. Generate looks within `powerSearchRadius` (2 km) of each town. Objects
  within the cluster radius of each other (`gridClusterRadius` 400 m for the grid, as a power plant's
  transformers can be far apart; `clusterRadius` 40 m for generators) make one **Power Station** module. Its area is what it supplies: half way to the next grid station for the grid
  (which can be far), 200 m for a generator; both can be changed. Damage to any object in the cluster
  (destroyed or half damaged), or a mission turning it off, cuts the power in its area: street lamps, house
  lights, TVs and radios go off at once. Where areas overlap, any working station is enough, so a generator
  keeps its surroundings lit when the grid is down. Places no station covers always have power. Tick a
  station's **Start Off** to begin the mission without its power. Street lamps belong to the stations, not the
  towns: when a station's power changes, every lamp in its supply area follows it, in towns or not,
  spreading outwards from the station by 500 m every half second.
- **Ambience** (local to each player). House lights while a household is up after dark, going out one
  household at a time as each goes to bed; flickering TVs in the evening; radios by day; dogs in some yards.
- **Ruins.** When a furnished building becomes a ruin, the server removes its interior objects.

## Calls for missions
```sqf
// Any machine: switch a power station (its module's variable name, or station_0, station_1, ... in module order)
["SetPowered", ["station_0", false]] call SAEF_CIVP_fnc_Power;

// Any machine: is there power here?
["IsPoweredAt", [getPosASL player]] call SAEF_CIVP_fnc_Power;

// Owner (the server or the headless client running civilians): set a town's threat
["Set", ["Kavala", 3, "mission"]] call SAEF_CIVP_fnc_Threat;

// Any machine: report an incident at a position ("shot", "explosion", "death", "civilianDeath")
["Report", [getPosASL _object, "explosion"]] call SAEF_CIVP_fnc_Threat;

// Owner: roadblocks (drivers route around) and checkpoints (drivers stop, wait and pass)
["AddRoadblock", ["bridge_closed", getPosASL _barrier, 40]] call SAEF_CIVP_fnc_Vehicle;
["AddCheckpoint", ["checkpoint_1", getPosASL _gate, 40]] call SAEF_CIVP_fnc_Vehicle;
["RemoveRoadblock", ["bridge_closed"]] call SAEF_CIVP_fnc_Vehicle;
["RemoveCheckpoint", ["checkpoint_1"]] call SAEF_CIVP_fnc_Vehicle;
```

CBA events: `SAEF_CIVP_ThreatChanged` [town id, old, new] and `SAEF_CIVP_PowerChanged` [station id, powered,
town ids] everywhere; `SAEF_CIVP_CivilianKilled` [agent, killer, instigator, town id] and
`SAEF_CIVP_InsurgentActivated` [unit, town id] on the server.

## Classes
| Class | Runs on | Does |
|---|---|---|
| `SAEF_CIVP_fnc_Setup` | Eden | Generate, Furnish, Survey, Clear |
| `SAEF_CIVP_fnc_Manager` | server, owner | Settings, registering the modules, picking the owner, the 5-second loop, failover |
| `SAEF_CIVP_fnc_Town` | owner | Town records from the modules |
| `SAEF_CIVP_fnc_Resident` | owner | Residents and their daily schedule |
| `SAEF_CIVP_fnc_Agent` | owner | Creating and removing agents |
| `SAEF_CIVP_fnc_Behaviour` | owner | Walking, idling, going in, hiding, evacuating |
| `SAEF_CIVP_fnc_Threat` | any, owner | Incidents, threat levels, decay, evacuation targets |
| `SAEF_CIVP_fnc_Vehicle` | owner | Household cars, drivers, roadblocks and checkpoints |
| `SAEF_CIVP_fnc_Power` | any, owner | Power stations and the published town state |
| `SAEF_CIVP_fnc_Ambience` | players, owner | Lights, TVs, radios, street lamps, dogs |
| `SAEF_CIVP_fnc_Insurgency` | owner | Sympathisers for saef_insurgency |
| `SAEF_CIVP_fnc_Events` | every machine | Shot, explosion and death reports, threat and power changes, ruins |
| `SAEF_CIVP_fnc_Config`, `SAEF_CIVP_fnc_Debug` | any | Config lookups; debug markers and status |

## Replaces
The old `RS_CP` functions, the `RS_CP_ModuleCivilianPresence` module and every `SAEF_CivilianPresence_*` CBA
setting are gone (see MIGRATION.md). Missions that used them need the modules above.
