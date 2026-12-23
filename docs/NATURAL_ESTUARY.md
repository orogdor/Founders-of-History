# Natural river mouths

## Design references

- [Russian River at Jenner, NOAA photo](https://commons.wikimedia.org/wiki/File:The_mouth_of_the_Russian_River_north_of_San_Francisco.jpg): a sand spit offsets the actual channel; waves break along the exposed coast but not in an unbroken strip across the outflow.
- [Salmon River estuary, USGS aerial photograph](https://www.usgs.gov/media/images/view-salmon-river-estuary-oregon-above): the channel and neighboring headland, separated wetland margins.
- [Ebro Delta, NASA/USGS Landsat 8](https://science.nasa.gov/earth/earth-observatory/the-sculpting-of-ebro-delta-91832/): curved spits and a connected channel crossing the coast.
- [Fraser River, NASA ISS photograph](https://science.nasa.gov/earth/earth-observatory/plume-from-the-fraser-river-85028/): suspended sediment visible beyond the shore.
- [Guadalquivir River, NASA MODIS comparison](https://science.nasa.gov/earth/earth-observatory/sediment-plume-along-the-coast-of-spain-79677/): the offshore plume is lopsided and broken rather than a symmetric fan.
- [Selja River mouth, Marko Vainu, CC BY-SA 4.0](https://commons.wikimedia.org/wiki/File:Selja_j%C3%B5e_suue.JPG): a much smaller opening near a sandy shore. External reference only; photos are not game assets.

## Implemented

Three profiles share the same outlet reference across streamed detail tiles. A steep coast gets a narrow rocky passage. A lower coast develops a one-sided sand spit and leeward flora, without blocking the center. A large river on a mild gradient gets below-water shoals and a more dispersed offshore sediment front. The footprint is local; inland rivers, dry coast outside the outlet, and work/settlement clocks do not acquire a new rule.

The location is taken from the detailed shoreline, not the center of the next marked sea tile. Terminal splines can adjust slightly to find real water. Graph-local caches are not shared by saved-terrain worker jobs. Existing scene cover clearance remains in charge of rocks and plants.

The river plane and detail ocean use shared coordinates, a continuous material hand-off, and the same depth texture. The outbound sediment moves along a widening, turning current and slows offshore. Sea waves dissipate near the throat, with some smaller broken crests outside it. This is a procedural visual model, not a tide or hydraulic solver.

## Verification fixtures

`tests/natural_estuary_gallery.gd` validates three controlled cases including exact signed-height continuity on both axes between streamed tiles. It captures the actual Godot terrain, river/ocean shaders and scenery, using seeded controlled coast layouts. `tests/natural_estuary_atlas_fixture.gd` samples six procedurally generated continental maps at the small preset size and checks each terminal outlet reaches a true shoreline with a valid direction. The comparison can be captured with the gallery in graphical Compatibility mode; no Windows GPU run is implied.

Separately included: the already requested player-home opt-in fix; native/visible Stone Age window, fireplace and doorway improvements; independent visual daylight (sunrise 04:00 and sunset 20:00 without calendar or work-clock changes).

## One mouth for both maps (23.12.2026)

`scripts/river_mouth.gd` holds the shape. The campaign terrain (`world_terrain.gd`, `coast_height`) and the detail terrain (`visual_river.gd`, `flare_at`) both call `ground()`, so the two views show one mouth.

- **Shape.** A smooth minimum of two profiles: the river's bank and the beach. In the corner between them both give way, so each bank curves outward and becomes the seashore. The full shape reaches 38 atlas units upstream and is gone at 74; inland rivers do not change.
- **Ford.** A ford inside a mouth keeps a bed at `FORD_BED` under the same rounded shoreline.
- **Lake heads.** A broad river that starts beside a lake gets a visual reach from that lake (`Rivers.lake_springs`). It is drawing and terrain only; `riverTo` in the world data is untouched.
- **Water.** `river_tone.gdshaderinc` gives the river strip and the sea surface the same fresh water. The strip fades inside the mouth and the plume thins out at sea. Current marks use sixteen fixed directions; marks turned by the tangent itself become whorls in a bend.
- **Tiles.** `detail_landscape.gd` widens its search by the river's width, so a broad river also crosses into the next tile. River banks always draw below the water.
- **Beach.** Ground at the waterline of a mouth is painted with the beach materials, also under water.

`tests/river_mouths.gd` checks the profile, tile seams, water in every mouth, fords and an unchanged inland river.
