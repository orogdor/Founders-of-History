# Orc and goblin villages

A village has three dwellings, a common square, a chief's hall, a dry food
store, a material shelter, and a general workshop. In the detail view a worn path runs all the way to a surveyed freshwater
bank; the pots are set back from the waterline. House entrances and the resident schedules use the
same blueprint; the square stays open. Nomadic orcs use a larger hide tent as
their hall and become a permanent village at Bronze Age. Goblins reuse the
sod-roof prototype on dry banks and use the stilt-house version on low wet
banks; neither village uses a cave as a home.

## Reading a settlement from above

The layouts are different plans, not a rescaled grid. Orcs use a broad
horseshoe around the meeting fire; when the map offers both wood and open
country they prefer a woodland margin. Goblins stagger houses around a shorter
service lane. The food store, material shelter and general craft bench have
separate doors. The goblin workshop hangs everyday tools on a salvaged wooden
hoop beside a pieced-together slat chest. The hide tents/permanent orc
buildings and dry-bank sod/wet-bank stilt goblin homes are preserved.

A single ground-following earth mesh feathers each footway into the ground.
The plaza, seven doorways, direct store-to-workshop lane and waterside path
share the same entrance geometry as the residents. The route and buildings
avoid existing resource trunks, solid deposits, cliff faces, steep steps and
wet ground. A gently sloping freshwater beach may have a short terminal
footway on the **exposed** foreshore between the ordinary +5 cm navigation
margin and the visible waterline. The actor stops on dry terrain; the visual
water surface must connect to the classified lake. There is no new bridge or ford. If the original anchor is
obstructed the detail view seeks a nearby clearing on the **same world tile**,
then tries small individual parcel adjustments. This does not move the tribe
in the campaign, fell a tree or modify a save.

Water runners pause to scoop on land beside the actual water surface and carry
the load home; distance does not cause a turnaround half-way down the path.
Guard duty, sleep, raids and migration retain priority. Surveyed paths are
visual: they do not depend on watching the village to produce water. A local
reach or an adjoining source tile can be surveyed. A legacy long-distance
source, a spring with no rendered stream, or a wholly obstructed bank is not
represented by a fake water pickup. On such sites the worker stays on the
village side and the established atlas supply rule remains unchanged.

## Water and supplies

* New sites and the destination of an orc migration are eligible only on
  walkable land adjoining a freshwater bank. New settlements are displaced
  toward that bank within their tile. Saltwater is not a water source.
* Rivers (including streams), inland lakes and flagged springs count. Lakes use
  the atlas's bounded, enclosed water-body rule. The water search follows
  walkable land to a shore; it does not route over mountains or through water.
* Existing saves keep their villages, discoveries, residents and loot. They
  may fetch from a bank up to three walkable tiles away; a village without a
  route lives on its initial stored water and can run out. No new wells appear.
* The water reserve is consumed by living members. A dry workshop does not
  produce tools, wounded orcs no longer heal from supplies and goblins do not
  leave on fresh raids. In-progress raids can still finish. The workshop spends
  wood to make a bounded local stock of everyday tools, separate from techniques
  that goblins only learn by successfully returning with stolen samples.
* The creature atlas reports water, food/timber and tools; no kingdom's stocks
  or construction lists are used to store tribal goods.

## Daily activities and animations

Residents follow a day plan (`scripts/mythic_village_life.gd`). Orcs work by
day, goblins and trolls by night. The guard, the craftsperson and the water
runner are assigned as before, so workshop production and the choice of the
goblin raider still follow the same duties (`trap` counts as outdoor work for
the raider, like `loot`, `sneak`, `patrol` and `carry`).

| Kind | Work | Around the fire |
|---|---|---|
| Orc | chop wood, scrape hides, haul loads, patrol, tend the sacred grove (new), spar with the training dummy (new); craftsperson hammers or sharpens blades; water runner scoops and carries | eats from a bowl, roasts meat on a spit, gnaws a bone, drinks from a horn; sits, drums, sharpens, laughs |
| Goblin | rummage through and count loot, sneak, haul, patrol, set traps at the camp edge (new); craftsperson tinkers with a stolen gadget | eats, gnaws, drinks; sits, laughs, counts coins, dances |
| Troll | smash rocks with a club, carry a boulder on the shoulder, patrol, push boulders (new) | gnaws, eats, drinks; sits, stretches and scratches, laughs |

Every activity has its own clip (`scripts/mythic_creature_motion.gd`). The
clips are built once per model from the rigged idle/walk/attack clips: the
base motion is stretched to the activity length and each of the 17 bones gets
the activity's offset; the hips drop for sitting, kneeling and crouching. The
elbow bends as a hinge in the plane of the arm and the forward direction, so
hands reach the mouth, the workpiece or the ground. A simple tool appears in
the right hand for the activity (axe, hammer, club, blade, bone, horn, spit,
gadget, coin, stick, bundle of logs, bucket; a troll carries a boulder on the
shoulder). Variants of the same duty alternate about every 45 game minutes and
differ between residents. New props: a sacred grove with young trees and a
training dummy in orc villages, trap stakes around goblin camps.

All of this is visual. Resources, raids and saves are unchanged.

### Movement and gaze

`scripts/mythic_villager_motion.gd` makes how residents move more natural. The day plan stays the same.

- **Pace.** Each resident has an individual pace (±12 %). They speed up from a standstill, brake before the destination, and the walk clip plays at the actual speed, so the feet do not slide.
- **Spacing.** A walking resident keeps about a metre from others instead of walking through them.
- **Pauses.** On arrival a resident stands for 0.8–2.2 s before starting work. Someone who was sitting gets up (0.7 s) before walking off.
- **Gaze around the fire.** One resident at a time is the speaker (the role changes every 5.5 s), and the listeners look at the speaker. The speaker looks at the listeners in turn.
- **Other gaze.** A walking resident sometimes glances at someone passing nearby. A resident who has just stopped looks around. During work the head stays on the task.
- **Implementation.** The neck and head are turned after the animation: in the village, the animation is advanced manually so the order is fixed. When a resident leaves village life (alert, raid, migration, death), the animation runs automatically again.

Tests: `tests/mythic_villager_motion.gd` (pace, acceleration, spacing, pauses, gaze, head turn on an orc model) and `tests/mythic_village_behaviour.gd` (a real world with an orc and a goblin village; `-- <dir>` writes pictures).

Godot regression: `godot --headless -s tests/mythic_villages.gd`; related:
`tests/mythic_world.gd`, `tests/mythic_campaign.gd`,
`tests/mythic_village_view.gd`, `tests/mythic_activity_schedule.gd` (every
activity appears in two game days and has a clip), and
`tests/mythic_activity_showcase.gd` (each clip with its tool; with an output
folder it renders `tegevused_<kind>.png`).

Additional focused checks: `tests/mythic_village_trails.gd` (dry corridors,
obstacles, parcel density and waterline) and
`tests/mythic_village_identity_view.gd -- OUTPUT_DIR 3141` (real seeded
campaign, standard atlas -> detail control; omit a display for headless
assertions, or use one to capture the village and its bank).
