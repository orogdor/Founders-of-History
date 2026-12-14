# Civic watch and late Stone Age capital defense

- A real, usable town hall supports two civic guards. A staffed Civic Watch House adds two more, without creating an army. It costs 16 wood and 4 stone and is available in the Stone Age.
- Patrols cover inhabited city districts within two world tiles. A distant village can install a separate post. Its virtual hall does not create another pair of guards.
- In the first four game minutes after founding a city, raiders cannot select it. Early gangs have a pressure rating of 3; pressure escalates toward the end of the Stone Age and in the Bronze Age. An organized late Stone Age raid can deliberately target a nearby established capital.
- From minute 24, a credible nearby raider settlement triggers a one-time capital warning. From minute 32, a stronger organized band can hit a mature capital. A standing palisade enclosing the physical hall adds defense; an unfinished gate, broken segment, or a wall enclosing a different district does not. A single tower helps but cannot substitute for a full enclosure; a sufficiently strong army can.
- AI priorities include fortification research and completing the capital curtain, after protecting civilian reserves. Founding another town and researching the next age are not gated on completing the wall.

Deterministic check: `godot --headless --path . --script res://tests/civic_watch.gd` (after normal project import). The test exercises both factions, real wall geometry, staffing, a village raid, and the late Stone Age capital response. It is not a full campaign or a target-device performance test.


When terrain and existing buildings allow, the AI closes a compact hall-core circuit before spending on the outer enclosure. A previously built wall is retained. The test `res://tests/civic_wall_deadline.gd` runs the builder, payment, labor, and physical enclosure checks from minute 24 to minute 32 with fixed starting stocks. An ordinary wooden section costs 1.5 wood and takes 6 seconds of build work; a wooden gate costs 3 wood and takes 8 seconds of work, excluding travel and material delivery. A ten-part core ring costs 18 wood before depot trips. The enhanced timber and stone recipes are unchanged. An especially timber-poor settlement retains the civilian reserve instead of spending freely.
