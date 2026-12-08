# Rival town planning

This policy follows the game's existing European/Mediterranean art direction. It is a historical approximation, not a reconstruction of every culture or a claim that every ancient settlement had walls.

## Protected core and suburbs

The AI ranks the hall, first well, food storage, market, religious buildings and military facilities toward the protected town. Ordinary crafts such as smithing and baking remain valid inside. Additional services and houses may grow along streets in suburbs when the existing growth model calls for expansion. Deposit-based work still follows the actual resource location; a water source or harbor is not moved inland just to satisfy an abstract zone.

Large fields and pastures must fit wholly outside the planned enclosure, including their footprint and a margin. Small household gardens are not classified as these large agricultural plots. Fire-intensive production prefers the town edge rather than a separate, universally forbidden industrial zone.

Buildings cannot occupy the planned wall corridor, tower access or the approach to a gate. These checks use parent-city coordinates for districts and run in every era. Candidate houses are checked again after their design and rotation are chosen. Artillery-era towns keep an additional clear strip outside the perimeter; this is a gameplay clearance rule, not a newly modeled ditch or full geometric bastion system.

## Dense walled towns

A fortified Bronze or Iron Age town was a built-up place. Computer-run towns now treat the land inside their curtain accordingly:

- Charcoal clamps, smelters, bronze foundries, pottery kilns and the timber and stone yards prefer a site just outside the curtain, near its edge. Bakeries, smiths, weavers, shops and civic buildings stay inside. Pompeii's potteries and Bibracte's metalworking quarter lay by gates and roads; open fires were a danger to packed roofs. This is a placement preference, not a ban.
- Towns whose street survey is founded after this change use shallower plots (7.6–10.3 m) and closer streets inside the walls (block rows 3 m closer, ridge branches every 23 m instead of 27 m). Older towns keep their founding street network.
- In these towns, plots against the inside of the curtain are offered once the surveyed streets are full, so homes gather around the centre first.
- A plot that would put a house too close to a mineral deposit is no longer listed for sale; such listings used to fail at the sale and delay growth.
- Trees inside the planned curtain of a computer-run town are felled a few at a time, nearest the centre first. A quarter of the timber goes to the town store and the cleared ground does not regrow. The player's own towns are left to the player.

The size of the first curtain is unchanged. A test with a smaller capital enclosure stalled house growth, because a smaller ring left too little room for homes before a later ring could be planned.

### Party walls and storeys

- Street plots in a surveyed row touch with no gap. Every other pair of neighbours builds wall to wall: the first house stands against its right boundary, the next against its left, so each pair shares a party wall and keeps an open side passage to the yards. A new house joins a neighbour whose wall already stands on the shared boundary and turns its own party wall away from a neighbour's side passage, so a row keeps its pairs whatever order the houses are built in. Rooms never cross the plot boundary; the eave clearance between two street-line houses may overlap, as on a continuous street front. If a house does not fit against its boundary (for example where a curving street turns the neighbouring plot), it is placed in the ordinary way.
- An upper storey never carries a heavier wall than the floor below: masonry (stone, brick, rendered masonry) may not stand on timber or mud brick, and mud brick may not stand on timber. Timber over masonry is allowed, as in Pompeian upper rooms over masonry shops. A household that wants a masonry upper floor on a lighter ground floor rebuilds the ground floor in the upper floor's masonry first, at an extra stone cost; if it cannot pay, the upper floor is built in the ground floor's material. The house editor refuses the forbidden order. Older automatic houses are corrected on load; a player's own design is not changed silently.
- An upper storey no longer repeats the ground floor's yard walls, gates or yard objects.
- In a 40-minute Iron Age test run every computer-run street house took a party-wall side (about one in five fell back to the ordinary placement first), house numbers did not fall (53/55/65 houses against 45/50/62 without party walls), and no house had a masonry storey on a lighter ground floor.
- The board wall texture is a straight, weathered board finish of unequal widths (`tools/make_plank_texture.py`); its in-game variants are no longer warped into wavy boards.

## Fortifications across eras

- Stone Age towns use timber when threats, services and supplies justify construction.
- Bronze, Iron and medieval towns can start a first curtain even if they were founded after the Stone Age. Researched masonry is preferred where the local prerequisites exist; timber remains a fallback.
- Gunpowder-era new construction prefers reinforced walls when available. Existing walls retain their construction era until a paid reconstruction changes it.
- Industrial and modern growth does not commission new medieval-style rings. Existing construction, repairs and inherited historic walls remain supported.

Normal costs, construction queues, terrain, navigation and research checks still apply. A gatehouse's requirement for a completed stone wall must not prevent planning the first masonry curtain: a wall section can be built first, then its gate. Later-era initial plans continue through the existing paid repair system.

A missing gate is repaired as a gate, never sealed merely because another gate survives. Legacy double-width gateways fill their actual opening. Paid tower reconstruction invalidates the old guard elevation without resetting the guards' health or ammunition.

Existing saved buildings and standing fortifications are retained. When later construction obstructs an inherited curtain, the AI searches for a buildable connection around the obstruction and updates its reserved boundary. It can reuse adjacent standing wall pieces, including several shorter pieces covering one planned section. Matching centers alone no longer count as a complete wall. Gate passages remain reserved; obstructed, unbuilt optional towers can be omitted from the plan so they do not block curtain completion. Construction still needs resources, builders, access and a viable route.

High exposed cliff faces participate in both city navigation and terrain-aware wall planning. Walls may terminate in an impassable cliff or mountain interval. Low ledges, gentle shoulders and river openings do not count as a defensive barrier. Integrity diagnostics test the actual completed fortification geometry with gates assumed shut, including a one-meter flood test from the town core to the exterior. Missing sections and incomplete construction are reported separately.

Saved Iron Age AI houses without a saved design receive the current Roman courtyard models when loaded or simulated. The automatic choice prefers the medium courtyard; tight inherited lots use the compact two-storey variation. Existing custom designs, player houses, locations, health and upgrades are preserved. Existing walls retain their construction era when runtime data is rebuilt, until a paid reconstruction updates it.

## Historical basis

- [University of Cambridge: Mycenae](https://www.classics.cam.ac.uk/museum/exhibitions/exhibitions/mycenae-myth-history) describes housing, workshops, stores and religious buildings within fortified walls. This supports mixed uses inside a protected core rather than excluding every workshop.
- [Pompeii archaeological park guide](https://pompeiisites.org/wp-content/uploads/Pompei-ING-LR-link.pdf) documents urban houses, shops and public buildings; its necropolises lay outside the walls. The current patch does not add a cemetery system.
- [English Heritage: Berwick](https://www.english-heritage.org.uk/visit/places/berwick-upon-tweed-castle-and-ramparts/history/) describes medieval curtains, later artillery ramparts and the survival of older defenses. It informs the era distinction and retention of inherited walls.
- [National Park Service: the glacis](https://www.nps.gov/places/advanced-redoubt-tour-stop-1-the-glacis.htm) explains the exposed artillery approach. The in-game clearance distance is a scaled design choice, not a measured historic universal.

## Verification

`tests/walled_town_density.gd` checks the outside preference for fire works and yards, the compact walled survey and the woodland clearance.

`tests/historic_city_layout.gd` checks seven-era placement, full agricultural footprints, rotated gate access, actual plot ranking, research/material choice, paid first-wall construction and continuation, historic upgrades and wide gates. Existing wall-construction and navigation suites cover neighboring behavior.

An isolated native run from the prior accelerated test save advanced ten game minutes without extra resources, population or research. Six new building records appeared, including a paid wall repair and the founding of another rival town; none violated the new wall, gate, tower or agricultural placement checks at creation. Legacy conflicts were reported separately. Screenshots show the actual simulation state, including unfinished defenses, rather than a hand-arranged showcase.

The subsequent enclosure regression loads that same save, supplies construction stock and accelerates completion in an isolated test. The actual AI placement rules repair three obstructed runs and close the tested town: zero missing sections, zero pending sections, and no open ground route through the finished ring with gates shut. All 27 legacy AI houses receive current Roman models. This is a funded construction regression, not evidence that an unassisted town finishes its walls immediately. `tests/ai_perimeter.gd` also exercises obstruction rerouting, retained structures, full-span coverage, wall joins with normal resource requirements, rotated gate access, cliff closures and house migration.
