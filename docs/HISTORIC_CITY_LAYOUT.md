# Rival town planning

This policy follows the game's existing European/Mediterranean art direction. It is a historical approximation, not a reconstruction of every culture or a claim that every ancient settlement had walls.

## Protected core and suburbs

The AI ranks the hall, first well, food storage, market, religious buildings and military facilities toward the protected town. Ordinary crafts such as smithing and baking remain valid inside. Additional services and houses may grow along streets in suburbs when the existing growth model calls for expansion. Deposit-based work still follows the actual resource location; a water source or harbor is not moved inland just to satisfy an abstract zone.

Large fields and pastures must fit wholly outside the planned enclosure, including their footprint and a margin. Small household gardens are not classified as these large agricultural plots. Fire-intensive production prefers the town edge rather than a separate, universally forbidden industrial zone.

Buildings cannot occupy the planned wall corridor, tower access or the approach to a gate. These checks use parent-city coordinates for districts and run in every era. Candidate houses are checked again after their design and rotation are chosen. Artillery-era towns keep an additional clear strip outside the perimeter; this is a gameplay clearance rule, not a newly modeled ditch or full geometric bastion system.

## Fortifications across eras

- Stone Age towns use timber when threats, services and supplies justify construction.
- Bronze, Iron and medieval towns can start a first curtain even if they were founded after the Stone Age. Researched masonry is preferred where the local prerequisites exist; timber remains a fallback.
- Gunpowder-era new construction prefers reinforced walls when available. Existing walls retain their construction era until a paid reconstruction changes it.
- Industrial and modern growth does not commission new medieval-style rings. Existing construction, repairs and inherited historic walls remain supported.

Normal costs, construction queues, terrain, navigation and research checks still apply. A gatehouse's requirement for a completed stone wall must not prevent planning the first masonry curtain: a wall section can be built first, then its gate. Later-era initial plans continue through the existing paid repair system.

A missing gate is repaired as a gate, never sealed merely because another gate survives. Legacy double-width gateways fill their actual opening. Paid tower reconstruction invalidates the old guard elevation without resetting the guards' health or ammunition.

Existing saved buildings are retained. The new rules prevent new conflicts; they do not teleport houses or erase fields that earlier AI versions placed in a planned corridor. Such conflicts may still prevent completion of an inherited wall. A completed ring is therefore not guaranteed for every existing town, especially without resources or a viable site.

## Historical basis

- [University of Cambridge: Mycenae](https://www.classics.cam.ac.uk/museum/exhibitions/exhibitions/mycenae-myth-history) describes housing, workshops, stores and religious buildings within fortified walls. This supports mixed uses inside a protected core rather than excluding every workshop.
- [Pompeii archaeological park guide](https://pompeiisites.org/wp-content/uploads/Pompei-ING-LR-link.pdf) documents urban houses, shops and public buildings; its necropolises lay outside the walls. The current patch does not add a cemetery system.
- [English Heritage: Berwick](https://www.english-heritage.org.uk/visit/places/berwick-upon-tweed-castle-and-ramparts/history/) describes medieval curtains, later artillery ramparts and the survival of older defenses. It informs the era distinction and retention of inherited walls.
- [National Park Service: the glacis](https://www.nps.gov/places/advanced-redoubt-tour-stop-1-the-glacis.htm) explains the exposed artillery approach. The in-game clearance distance is a scaled design choice, not a measured historic universal.

## Verification

`tests/historic_city_layout.gd` checks seven-era placement, full agricultural footprints, rotated gate access, actual plot ranking, research/material choice, paid first-wall construction and continuation, historic upgrades and wide gates. Existing wall-construction and navigation suites cover neighboring behavior.

An isolated native run from the prior accelerated test save advanced ten game minutes without extra resources, population or research. Six new building records appeared, including a paid wall repair and the founding of another rival town; none violated the new wall, gate, tower or agricultural placement checks at creation. Legacy conflicts were reported separately. Screenshots show the actual simulation state, including unfinished defenses, rather than a hand-arranged showcase.
