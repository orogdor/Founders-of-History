# Heritage houses

From the Stone Age to the Middle Ages the shell of a building (walls, storeys, roof, trade marks) is raised by `scripts/heritage_shell.gd`. Later periods, towers, docks and fortifications keep the former generator. Start the game with `--classic-houses` to see the former shells everywhere.

## What the player draws and what follows from it

The plan is unchanged: rooms, inner walls, doors, windows, an upper floor, the yard, fences and furnishings are read from the same design, so saved buildings open without conversion. The **House type** tab in the designer adds one field, `houseType`. A wall, roof, canopy, column or base picked by hand is listed in `shellChoices` and overrides what the type brings. Choosing another type clears the wall and roof choices and keeps the heights.

Without a choice the type comes from `data/heritage_houses.json`:

1. `buildings[era][kind]` names the usual type and the marks of the trade. Dwellings have a list; the plot decides, so a street is mixed while one plan always gives one house.
2. `climates` moves a type to a better suited one, such as flat mudbrick roofs to thatch in the wet.
3. `goods` changes the wall when the builder pays in stone, clay or timber.

Type and building costs are independent. A type does not change the bill.

## Stature

A house must not look like a tower or a board (`heritage_shell.gd`):

- `steady()` leaves out storeys that the narrow side cannot carry: walls up to the narrow side for a dwelling, 1.05 to 1.2 times for other buildings, 1.35 times under a flat roof; a long range gets 15 % of the difference of its sides on top.
- `pitch_of()` flattens the roof over upper storeys, from 48° over a broad house to 38° over a slim one.
- `range_for()` turns the ridge along the longer side where the gable would be more than 1.3 times wider than the house is deep.
- `carry_through()` handles a range less than 2.8 m deep with a broader room behind it: the broader room carries its roof through to the street and the rest of the range becomes an annex. Only the roofs are divided anew, the plan is untouched.
- A dwelling with a drawn upper floor is always of a town type, the same on both floors (`shellType`). Roman ones carry a tiled eave between the storeys (`skirt()`).
- `model.get_meta("stature")` holds the sides, the top of the walls and the ridge in metres; `tests/heritage_houses.gd` measures them.

New town houses are drawn out before they are offered to a plot (`house_site_plans.gd roomier()`): no range under 2.6 m, 3.9 m of width under an upper storey, a long range at least 42 % as deep as it is wide. The plan as it was is tried next, so a tight plot still gets its house. The bill does not change.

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

## Where one material ends and the next begins

Two materials never meet on a ruled line. Three things work together.

- **Stones with a body.** `tools/heritage/trace_stones.py` reads the height maps of fieldstone, rubble and ashlar back and writes the outline and crown of every stone to `assets/heritage/stones.json`. `heritage_stones.gd` lays the same stones as relief in front of the wall that shows them on its map: whole stones up to 58 mm proud, trimmed at corners, jambs and under beams. They are drawn within 44 m. Run the tool again after changing one of these maps.
- **Seams.** A strip of wall bends from the face of one covering to the face of the next (`heritage_walls.gd`, `SECTIONS` and `strip`). Its material is named `seam:lower:upper:kind`. It is `heritage_surface.gdshader` with `SEAM` defined: the upper coat runs into the joints first, leaves the crowns of the stones bare, wanders, frays, throws a little shade and washes clay over the stones below. `heritage_materials.gd`, `SEAMS`, holds the reach of every kind; the first and last row of a section must match it.

| Kind | Where |
| --- | --- |
| coat | plaster or mudbrick over fieldstone and rubble |
| fine | plaster over dressed stone, plaster of garden walls |
| bed | mortar or clay under a sill beam or the first course of bricks, smeared up over it here and there |
| skirt | daub over wattle |
| foot | daub over the stones that level the ground on a slope |
| patch | plaster that has come away in the middle of a wall |
| cove | clay floor drawn up against the walls of a room (up to the Bronze Age) |
| haunch | sloping mortar above the footing of the houses after the Middle Ages |

- **Bedding on a slope.** Each house notes the outer faces of its walls (`wall_feet`). `house_foundation.gd` carries the footing down to the ground in the same stones, flush with the wall. Terraces have retaining walls and steps of the same masonry. A building that brings no feet uses `STONEWORK`.
- **Later periods.** The houses after the Middle Ages come from the older wall builder (`house_plan_model.gd`). `later_footing.gd` sets the same masonry in front of the foot of their walls, with a sloping bed of mortar above it, in place of the ruled moulding: rubble under boards, dressed blocks under brick and concrete. It takes no more room on the plot.

Dressed plinths, painted dados and timbers were straight and stay so.

UV2 of a seam holds the height of the border and the packed tint of the upper covering. `tests/wall_transitions.gd` checks every wall construction for gaps, stones out of place and missing seams.

## Where a house meets the ground

- `house_ground_blend.gd`, `bank`: earth lies 3 to 15 cm high against every wall face, higher here and lower there, climbs into the joints and runs out into the grass over about a metre. Doorways and gateways stay clear. The same bank, scaled, stands at garden walls (`fence_feet`), curtain walls, towers, gates and terraces.
- Each building keeps its own mesh of earth, so a new house does not touch the earth of the others.
- Vertex alpha of the shell is 0 inside a room or under a roof, .5 at the ground and 1 from .75 m up. The surface shader uses it for splashed earth and algae. A drawn upper storey has 1 everywhere.
- Paving (`yard_paving.gdshader`) ends where turf and earth creep into its joints. At a wall that stands on paving only a little dirt gathers in the corner.
- It also adds bare earth under the eaves, a trodden patch at each outer door, and rank grass, nettles, ferns, mallows and stones along walls, yard walls and palisades. It works in every age. Doorsteps, roads and footways stay clear, and the biome sets how much grows.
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
