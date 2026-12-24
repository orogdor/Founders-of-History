# Heritage houses

From the Stone Age to the Middle Ages the shell of a building (walls, storeys, roof, trade marks) is raised by `scripts/heritage_shell.gd`. Later periods, towers, docks and fortifications keep the former generator. Start the game with `--classic-houses` to see the former shells everywhere.

## What the player draws and what follows from it

The plan is unchanged: rooms, inner walls, doors, windows, an upper floor, the yard, fences and furnishings are read from the same design, so saved buildings open without conversion. The **House type** tab in the designer adds one field, `houseType`. A wall, roof, canopy, column or base picked by hand is listed in `shellChoices` and overrides what the type brings. Choosing another type clears the wall and roof choices and keeps the heights.

Without a choice the type comes from `data/heritage_houses.json`:

1. `buildings[era][kind]` names the usual type and the marks of the trade. Dwellings have a list; the plot decides, so a street is mixed while one plan always gives one house.
2. `climates` moves a type to a better suited one, such as flat mudbrick roofs to thatch in the wet.
3. `goods` changes the wall when the builder pays in stone, clay or timber.

Type and building costs are independent. A type does not change the bill.

## Files

| File | Part |
| --- | --- |
| `heritage_types.gd` | which type a plan gets, designer choices |
| `heritage_shell.gd` | rooms, storeys, jetties, ridges and valleys, porches |
| `heritage_walls.gd` | wall constructions, gables, doors, windows |
| `heritage_roofs.gd` | ridged, hipped, half-hipped, conical, polygonal, pent roofs |
| `heritage_marks.gd` | chimneys, signs, hoists, belfries, ovens, porticoes, cloth |
| `heritage_mesh.gd`, `heritage_materials.gd` | one mesh per building stage, shared materials |
| `heritage_surface.gdshader` | relief, stains, moss, rain and snow on the coverings |
| `heritage_fittings.gd` | small modelled parts drawn near the camera |
| `tools/heritage/bake_coverings.py`, `raster.c` | models straw, tiles, stones and bakes `assets/heritage` (Python and gcc) |
| `tools/heritage/build_fittings.py` | models the small parts in Blender (`pip install bpy`), writes `fittings.glb` |
| `tools/heritage/render_cards.gd` | pictures for the House type tab |

Sizes are metres. `building_fits.json` converts them to the plan scale. After changing a shell run `tools/bake_procedural_parcels.gd` and `tools/bake_parcel_bounds.gd`. Signs, awnings, cloth, open doors and hoists do not widen the plot.

## Detail

The houses are made for a computer; there is no mobile variant. The agreed level is in section 6 of [GAME_DESIGN.md](GAME_DESIGN.md).

| Distance from the camera | What is drawn |
| --- | --- |
| whole town | shell, roof courses, trade marks, map colours |
| under about 80 m | jetty brackets, ridge tiles, hinges, foot stones, antefixes, loose tiles, straw fringe on every course, brush ends under clay roofs, lashings, ivy |
| under about 50 m | pegs, studs, latches, nails (32 m) |
| under 34 m | relief traced through the height map |
| under 12 m | close grain, twice over |

Each fitting makes simpler versions of itself (`heritage_fittings.gd`, `lighter`), so the far ones cost little.

Seen from above, straw shows old and new patches under poles and stones against the wind, and earth roofs carry what a household dries, stores and mends (`heritage_marks.gd`, `roof_life`).

Edges and faces are not machine-made: beams and dressed stones have worn arrises, long poles bend and swell, plaster lies unevenly between corners and openings (`heritage_walls.gd`, `swell`), kerbs of clay roofs are rounded, a course of thatch ends in a round nose. Clay roofs drain through hollowed logs.

Every covering has three 2048 px maps for one repeat, which is 2 m for most of them: colour, normal, and a surface map with height, roughness and shade in red, green and blue. `surfaces.json` holds the measured relief in metres. The tests refuse smaller maps and fittings without a distance limit.

New maps need `compress/mode=2` and mipmaps in their `.import` file, and normal maps `compress/normal_map=1`.

## Where a house meets the ground

- Vertex alpha of the shell is 0 inside a room or under a roof, .5 at the ground and 1 from .75 m up. The surface shader uses it for splashed earth and algae. A drawn upper storey has 1 everywhere.
- `house_ground_blend.gd` adds bare earth under the eaves, a trodden patch at each outer door, and rank grass, nettles, ferns, mallows and stones along walls, yard walls and palisades. It works in every age. Doorsteps, roads and footways stay clear, and the biome sets how much grows.
- Plants are drawn in cells of 28 m and sink into the turf before 105 m. They are appearance only: no resources, navigation or saves.

## Types and evidence

Ground plans and their measurements come from [HISTORICAL_BUILDING_PLANS.md](HISTORICAL_BUILDING_PLANS.md). The upper parts below are reconstructions: walls above the footing rarely survive before the Middle Ages.

| Period | Types | Based on |
| --- | --- | --- |
| Stone Age | longhouse with low split-post walls under a large thatch, door in the gable | Linear Pottery houses 5.5-7 m wide and 20-45 m long, low outer walls ([overview](https://en.wikipedia.org/wiki/Neolithic_long_house)); 28.5 x 5.8 m example from Schwechat rebuilt at [MAMUZ Asparn](https://exarc.net/ark:/88735/10205). The game's hall is a shorter 7.2 x 17.1 m |
| | ring hut, hide tent, bark-roofed lake house, clay house, wind shelter | plans listed in the building survey |
| Bronze Age | Cretan town houses of two storeys with an attic room, red window crosses, timber lacing and round joist ends | the [Town Mosaic](https://digi.ub.uni-heidelberg.de/diglit/evans1921bd1/0342) from Knossos; an [experimental Minoan house](https://exarc.net/ark:/88735/10264) for joists and mudbrick |
| | megaron and mudbrick houses on a stone socle, flat or thatched | mainland [Helladic building](https://academic.oup.com/edited-volume/28133/chapter/212332818); the roof form is [not known for certain](https://en.wikipedia.org/wiki/Megaron), and Cretan roofs [were not all flat](https://greekreporter.com/2026/11/28/minoan-roofs-flat-archaeological-evidence/) |
| Iron Age | strip houses with the narrow end to the street, shops with rooms above, porticoed ranges, buttressed granaries | [Roman Britain](https://www.roman-britain.co.uk/place-type/roman-houses); timber upper floors follow the opus craticium of Herculaneum |
| | thatched farms, ring houses and log houses outside the towns | provincial building; ring walls never get tiles by default |
| Middle Ages | jettied timber frames, open halls with a louvre, thatched longhouses, stone merchants' houses, barns, churches | [hall houses](https://en.wikipedia.org/wiki/Hall-house), [Broadbottom, 1464](https://archaeologydataservice.ac.uk/catalogue/adsdata/arch-1893-1/dissemination/pdf/englishh2-366084_1.pdf) |
| | tannery with an open drying loft | tanners' [drying towers in York](https://www.yorkconservationtrust.org/our-buildings/35-41-north-street) (later survivals of the practice) |

Open questions: painted colours of domestic walls before the Middle Ages, the height of Stone Age roofs, and how common glazed windows were in ordinary medieval houses. The game glazes them for legibility.
