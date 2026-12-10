# Living settlements and building approaches

- **Culture in the streets.** Open a fair or stage a recorded story from the
  city overview. During the event, existing residents in reach can visit the
  market or theater during leisure time. They retain their work and home
  assignments, and resume ordinary routines after leaving. Essential work,
  basic needs and safety still take priority. Ready venues have entrance
  lights appropriate to the era, visible after dark. Cloth pennants mark the
  approach only while that staffed event is active.
- **Building preview.** The arrow points into the public entrance. A dotted
  line follows a walkable approach to a nearby worn street, not a straight
  line through objects. Finding no nearby street is advisory; the usual lot
  rules still decide whether construction is legal. The placement message
  gives the actual reason when blocked and marks an obstructing neighbor.
  With a mouse, hover shows the guide. On a tap-to-place screen, inspect the
  site on the first tap and confirm it with a second tap on the same spot.
- **Visible occupations.** At staffed saw benches, stonecutting stations,
  looms and pottery wheels, the props and worker gestures follow the actual
  production state. A worker travelling, off duty, or stopped by missing
  materials is not shown working. Rendering does not generate resources or
  allocate workers. During funded local garment work, an existing tailor
  resident visibly stitches cloth at the workshop; no new model is added.
- **Mythic village identity.** Goblin layouts remain compact and use
  salvaged material; orc layouts keep more open space at their hall and
  square. The visible tracks link useful places, including actual accessible
  freshwater where available. Neither species gains a well; seawater is not
  drinking water. See [Orc and goblin villages](MYTHIC_VILLAGES.md) for the
  simulation rules.

Targeted Godot checks, rather than a full campaign: `tests/culture_attendance.gd`,
`tests/culture_bunting.gd`, `tests/build_placement_guide.gd`,
`tests/build_preview_in_game.gd`,
`tests/workshop_animations.gd`, `tests/tailor_animation.gd` and the
village-specific regression tests.
