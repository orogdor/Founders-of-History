# Life on the map

`scripts/ambient_life.gd` adds small signs of life around the camera in the detail view. It is presentation only: it does not touch the simulation or save games, and nothing in it can be hunted or harvested. Whether wild animals should become huntable resources with populations is still an open design decision (`docs/GAME_DESIGN.md` §5).

| What | When and where |
| --- | --- |
| Butterflies (18) | Daytime (08:00–19:30), spring and summer, on dry land. White, yellow, orange, blue and red wings flap while the butterflies flutter around their anchor point. |
| Fireflies (48) | Summer nights. They glow and pulse low over the grass. |
| Bird flock (26 birds) | Daytime (06:00–20:30), all seasons, not over the sea. The flock circles 10–16 m above the ground and swells and contracts as it flies, alternating between flapping and gliding. |
| Leaping fish | One leap every 4–9 s somewhere in deeper water near the camera. A ring of ripples spreads where the fish leaves and re-enters the water. In winter in cold climates the fish do not leap. |

There are no insects in rain, in cold climates (snow, tundra, taiga, cool tiles), in deserts or over the sea. Butterflies and fireflies are anchored to dry ground within about 22 m of the camera. If the camera is over water, the search widens to 44 m. The creatures are anchored again whenever the camera moves more than 12 m. The view's clock stops when the game is paused.

The flight paths and wing beats are computed in the shader (`scripts/ambient_life.gdshader`, MultiMesh). The CPU only sets the anchors, the clock and the centre of the flock, so the cost is the same everywhere. Leaping fish use a small pool of meshes.

## Check

```sh
godot --headless --path . -s tests/ambient_life.gd
godot --path . --resolution 1600x900 -s tests/ambient_life.gd -- out/life
```

The test creates a world and opens a river tile through the player's map selection. It then checks the following:

- On a summer day there are butterflies and birds but no fireflies.
- On a summer night there are fireflies but no butterflies or birds.
- In winter there are no insects.
- Butterflies are anchored on dry ground.
- Within 30 s at least one fish leaps, and only in water.

Setting `FOH_DEBUG_MAP=1` prints a rough map of dry land and water for the tile.
