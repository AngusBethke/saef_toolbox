### Airborne insertion

Everything that puts players (or cargo) on the ground from the air: the invasion (a mass drop at mission
start), paradrops and cargo drops over deployment beacons, ambient fly-overs, and helicopter insertions.

A **flight** is one aircraft on one route with a drop zone. The server keeps every flight in a registry
(`SAEF_ABN_fnc_Flight`) and walks it through its phases as the aircraft closes on the drop zone. The aircraft, its crew
and any AI aboard are created on the headless client with the fewest AI, or on the server if none is connected:

| Phase | When | What happens |
|---|---|---|
| `BOARDING` | Spawned | Players are booked a seat and moved aboard behind a black screen |
| `CLOSED` | Seats full, or `closeDistance` out | No more boarding |
| `RED` | `redDistance` out | The aircraft unlocks; static-line jumpers stand up |
| `GREEN` | `greenDistance` out | Players jump one by one; cargo or empty chutes drop |
| `EGRESS` | After the drop | The aircraft flies on and is deleted at the end of its route |

How players leave the aircraft comes from its profile in `CfgSAEFAirborneAircraft` (see `config.cpp`):
`EJECT` gives them the parachute backpack and ejects them (any modern transport), `STATICLINE` uses the IFA3
static line (the C-47). A mission can add profiles for its own aircraft in `description.ext`:

```cpp
class CfgSAEFAirborneAircraft
{
	class RHS_C130J
	{
		height = 400;
		speed = "NORMAL";
	};
};
```

Properties it leaves out come from the mod's profile for the class (or its nearest parent), then `Default`.

#### The invasion

Set the config in `initMissionSetup.sqf` (all the options are described in `Functions\fn_Invasion.sqf`):

```sqf
missionNamespace setVariable ["SAEF_ABN_Invasion", [
	"LIB_C47_Skytrain",
	INDEPENDENT,
	["airborne_start", "airborne_drop", "airborne_end"],
	4,
	[5, 500],
	"June 6th, 1944",
	["LIB_US_rifleman"],
	[["AntiAirGun_Spawn_", ["LIB_FlaK_30", "LIB_FlaK_38"], true], ["SpotLight_Spawn_", ["LIB_GER_SearchLight"], false]],
	WEST,
	[2, 8],
	["invasion_airdrop_radio_1"],
	[true, true, true]
], true];
```

In a framework mission an admin starts it with the "Start Invasion" admin action once everyone is ready;
anywhere else, run `["Start"] spawn SAEF_ABN_fnc_Invasion;` on the server (a server-only trigger). The AA fire and
ambient planes keep the sky busy for the whole mission, and stop after the ambient timeout (the third ambient
value, two hours by default; `0` never stops). Stop them sooner with
`missionNamespace setVariable ["SAEF_ABN_Invasion_Stop", true, true];`. The guns and missile teams are spread over
the headless clients, one at a time, like the aircraft. Swap the C-47 for a modern transport (and
drop the IFA3 guns) for a modern mass drop.

##### Flares and missiles

For a modern invasion, add one more value to the end of the config. The aircraft then drop flares every 15 to 45
seconds, and missile teams on the ground sometimes fire at them:

```sqf
	[true, true, true],
	[
		"MissileTeam_Spawn_",					// a team stands on every marker with this prefix
		["rhs_vdv_aa", "rhs_Igla_AA_pod_vdv"],	// soldiers or crewed launchers
		0.3,									// chance that a drop of flares draws a missile
		"M_Titan_AA"							// the missile's ammo class
	]
```

The machine that owns the aircraft makes the flares, and the machine that owns the team flies the missile. A missile
bursts at its flare without its warhead, but one that hits something on the way there does go off. The teams never fire
at the players' own aircraft, and killing a team stops its missiles. `SAEF_ABN_Invasion_Stop` stops all of it with the rest of the ambience.

Beacon paradrops always use ACE parachutes, whatever the aircraft's profile says.

#### Beacon paradrops and cargo drops

The deployment beacons (`saef_supports`) send requests to the flight. Set the aircraft in
`initMissionSetup.sqf`; several beacons can have a drop in the air at once, and players asking for the same
beacon share an aircraft while it has seats.

```sqf
missionNamespace setVariable ["SAEF_ABN_ParadropAircraft", ["RHS_C130J"], true];
missionNamespace setVariable ["SAEF_ABN_ParadropSide", WEST, true];
missionNamespace setVariable ["SAEF_ABN_CargoItems", [["B_supplyCrate_F", "Ammo Crate", []]], true];
```

#### Helicopter insertions

List Eden-placed helicopters and their beacons in `SAEF_ABN_Helicopters` (see `Functions\fn_Init.sqf`).
