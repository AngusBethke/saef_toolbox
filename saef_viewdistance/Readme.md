# SAEF View Distance Toolset
Adaptive view distance, set up by the **View Distance** module (`SAEF_ModuleViewDistance`). Place one module
in the mission; it runs on the server and starts every client, including players who join later.

## How it works
Each client works out a target view distance every 2 seconds (every 0.5 seconds in the air) and blends
towards it frame by frame, so changes never jump. The per-frame blend only runs while the view distance is
changing. Everything after start-up is local: nothing is broadcast.

- **Aircraft, parachutes, UAVs, free fall:** object view distance follows height above the ground or sea,
  from the player view distance at the surface to the aircraft view distance at the fixed ceiling.
- **High ground** (*High Ground Sightlines*): three rays go out where the player is looking (straight ahead
  and 30 degrees either side). Each aims sight lines at the ground 30%, 50%, 70% and 100% of the aircraft view
  distance out (1.5 to 5 km at 5000 m), carried a quarter further, and `terrainIntersectAtASL` gives where
  each first meets the terrain: ground the player can see. A ray's sight distance is the farthest of those
  whose sight line passes well above the ground somewhere (20 m at 2 km), so a far hillside counts even when
  the valley before it is hidden, and a flat plain doesn't. The view distance rises to the middle of the three
  sight distances (capped at the aircraft value). Only the view ahead counts, so running down a hill keeps the
  distance up, and turning more than 25 degrees starts a new sample straight away.
- **Towns, forest, indoors** (*Enclosed Areas*): when buildings or trees close a player in within 150 m in
  every direction, object view distance drops towards 500 m. The longest clear line decides, so a long
  street or a gap towards open ground keeps the distance up.
- **Limits in every case:** object view distance stays between 500 and 3000 m, and terrain view distance
  between 800 and 5000 m (aircraft, high ground, towns and the terrain override included). Terrain follows
  how far the player can see up to 5000 m, so distant hills keep their shape while objects stop at 3000 m.
- **Haze and Dust**: local haze and drifting dust fade in as the view distance drops, so the edge reads as
  weather instead of a cut-off. Fog can't do this, because the server sets fog for everyone.

## Module attributes
| Attribute | Default | Meaning |
|---|---|---|
| Server View Distance | 1200 | The server's own view distance |
| Player View Distance | 1200 | Players' object view distance on open ground |
| Aircraft View Distance | 5000 | Farthest the player can see (aircraft at the ceiling, high ground); terrain follows it up to 5000 m, objects stop at 3000 m |
| Shadow View Distance | 50 | Shadow distance for everyone |
| Fixed Ceiling | 150 | Height (m) at which aircraft reach the aircraft view distance |
| High Ground Sightlines | on | Raise the view distance on high ground |
| Enclosed Areas | on | Lower the view distance in towns and forest |
| Haze and Dust | on | Show haze and dust when the view distance is lowered |

`SAEF_ViewDistance_TerrainDistanceOverride` (a number in `missionNamespace`) fixes the terrain view
distance. Set it on the server before the module runs, or change it during the mission with
`publicVariable`. Clients pick up a change at their next sample, within 2 seconds. Set it to 0 or less to
go back to the adaptive terrain view distance.

## Functions
```sqf
// Server: what the module calls
["Init", [_serverVD, _playerVD, _aircraftVD, _shadowVD, _fixedCeiling, _sightlines, _enclosure, _atmosphere]]
	call SAEF_VD_fnc_ViewDistance;

// Client: turn the adaptive view distance off or on for this player (for a cutscene, say)
["SetEnabled", [false]] call SAEF_VD_fnc_ViewDistance;
```

## Debugging
Run this in the debug console with **Local Exec** to see what the view distance measures. Use **Global Exec** to
turn it on for every player.
```sqf
["SetEnabled", [true]] call SAEF_VD_fnc_Debug;   // false turns it off
```
Every sample (2 seconds on the ground), the rays it cast are drawn in the world, and a hint shows the
measured values, the targets and the current view distance.

| Colour | Ray |
|---|---|
| Green | Eye-level ray that reached 150 m without a hit |
| Red | Eye-level ray, drawn up to what it hit |
| Yellow / grey | Overhead ray: roof found / open sky (only cast when enclosed) |
| Cyan (thick) | Look ray to the farthest point the player can see over open country |
| Orange (thick) | Look ray along which nothing beyond the player view distance can be seen |

The thin eye-level rays go all round the player on purpose: anyone behind you can still see you. The three thick look
rays end at the farthest point seen. The hint also shows each ray's sight distance and how long the
high-ground check took (a rough figure: the scheduler can pause the script mid-check).
Turning more than 25 degrees starts a new sample straight away.

The eye-level rays are only cast with *Enclosed Areas* on, and the high-ground rays only when the player
isn't enclosed and *High Ground Sightlines* is on. Nothing is drawn in the air.
