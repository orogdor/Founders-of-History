# Orc and goblin villages

A village has three dwellings, a common square, a chief's hall, a dry food
store, a material shelter, and a general workshop. A bucket cache marks the
direction of freshwater. House entrances and the resident schedules use the
same blueprint; the square stays open. Nomadic orcs use a larger hide tent as
their hall and become a permanent village at Bronze Age. Goblins reuse the
sod-roof prototype on dry banks and use the stilt-house version on low wet
banks; neither village uses a cave as a home.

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

Godot regression: `godot --headless -s tests/mythic_villages.gd`; related:
`tests/mythic_world.gd`, `tests/mythic_campaign.gd`,
`tests/mythic_village_view.gd`, `tests/mythic_activity_schedule.gd` (every
activity appears in two game days and has a clip), and
`tests/mythic_activity_showcase.gd` (each clip with its tool; with an output
folder it renders `tegevused_<kind>.png`).
