# Equipment workshop

Units of the Stone, Bronze, Iron and Middle Ages use the newer armoury described in [ATTIRE.md](ATTIRE.md). This page describes the workshop of the later ages, which is also the earlier one for all ages when `Attire.enabled` is off.

From **Recruitment → Equipment workshop**, choose a unit and design the kit
that future recruits of that type will receive in this city. A finished,
player-owned armour workshop also opens the designer from its building panel.

- **Generate set** makes an editable, period-appropriate kit. The shield and
  sword choices only appear if the selected unit already uses those props.
- **Keep cuts and materials** changes the ornament choices but keeps the
  equipment recipe and workshop time. Use **Undo** to step back or **Reset**
  to return to the unit's normal issue.
- A shield can follow the chest emblem or have its own emblem. The shield
  shape, crest, chest emblem and sword decoration are cosmetic. They do not
  add a weapon the unit did not already use, or alter combat statistics.
- Drag to rotate. Use the inspection buttons to see the full outfit or the
  upper detail. On touch screens, drag with one finger and pinch with two.
- **Use this design** records the city pattern without spending resources.
  Only recruiting the unit pays for selected cuts, binding, lining and finish
  through the existing recruitment system. Changing a design does not
  retroactively alter already-issued equipment.

The pre-existing city design, paid job and unit fields carry the cleaned
design; older omitted fields still select original designs. The preview
uses the game meshes, so the workshop does not have a separate set of
concept-only art.

## Designing one piece

Use the reroll next to headwear, armour, leg guards, shields or swords to
change just that part. The other parts stay as you designed them. Choose
a manual option to refine it, or use the main generator to start a new set.
The shield only follows a later chest-emblem change if you explicitly link
them. The clothing finish controls still work independently.

Leg guards include wraps, leather gaiters and era-appropriate metal or padded
variants. The leg inspection button is separate from the head/chest view.
These visual options do not increase armour, damage or any other combat stat.

## Helmet openings

Choose a fitted metal head pattern first. **Helmet opening** appears only on
supported patterns. An open cap can leave the entire face free; the bronze
patterns also offer cheek guards. The early medieval iron segmented helmet
offers a nasal guard and rounded spectacle-style openings. The steel great
helm offers a single horizontal opening, straight, angled or oval paired openings
with a central bridge. These are geometry changes on the worn mesh, not
painted black lines. The material still follows the chosen period pattern
and accepted surface finishes. Existing saved kits keep their original front.

The helmet die can vary the front when cuts are unlocked. Changing a front
alone does not alter recruitment costs or combat statistics. Forms are
stylistic game interpretations, informed by the Museum of the Viking Age's
[Gjermundbu helmet](https://www.vikingtidsmuseet.no/english/viking-age/power-and-weapons/the-gjermundbu-helmet.html)
and the Met's [visored bascinet](https://www.metmuseum.org/art/collection/search/21986);
this is not a reconstruction of either object.

## Precision forge
The **Precision forge** panel is still free to use. It edits real game mesh
parameters; switch between front and side views, drag the gold handles or
use the sliders, then confirm the design in the same recruitment workflow.
Undo treats a single drag as a single operation. Shields and weapons are
hidden in the forge preview only so they do not obscure the armour.

- **Helmets:** choose an unlocked base cut, vary the crown and neck guard,
  and assemble an open, nasal, spectacle or enclosed face where compatible.
  Enclosed and spectacle eye openings can vary in shape; the supported
  plates move with the actual changing holes, not an overpaint. Crown crest
  and side ornament are independent, with explicit mythological horns,
  wings and other options. Style starts can be edited in any direction.
- **Armour:** adjust the chest, each shoulder or matched shoulders, belt,
  hem and layered plates. Shape, cloth tone and trim are separate. A
  lighter garment does not automatically gain historically inappropriate
  steel plates. An armour family remains subject to its actual cut.
- These are game silhouettes, not exhaustive historical reproductions.
  As references see the [Gjermundbu helmet](https://www.vikingtidsmuseet.no/english/viking-age/power-and-weapons/the-gjermundbu-helmet.html)
  from the Museum of the Viking Age, the Met's [Corinthian-type helmet](https://www.metmuseum.org/art/collection/search/256133)
  and its [bascinet](https://www.metmuseum.org/art/collection/search/23239).
  The optional antlers and wings are labelled as mythological rather than
  representing authentic Viking combat headgear.
- Save fields `forge_helmet` and `armour_forge` are optional; unknown fields,
  impossible era/cut choices, non-finite numbers, and unsupported adornments
  are stripped. The original issue pattern is retained when the fields are
  absent. Cosmetic settings do not change resource costs or combat values.
  Base cuts and finish choices that already cost resources still do so.

The optional **Design library** keeps up to 24 named variants per town.
A remembered variant can replace the whole kit, only its helmet, or only
its armour. Only confirming the workshop saves it; neither saving nor
trying a variant submits a recruitment order. The iron riveted helmet
is available in the already-playable Iron Age; it does not move the age
cap or unlock later steel. Optional walking and an alternate camera let
you inspect a candidate before commissioning it.

### Expanded precision forge

Template filters separate historically inspired and deliberately mythic
starting points. Templates are optional and only modify the selected kit
slot. The active unit must still be able to equip the underlying cut.

- Helmet crowns add fluting, Attic crests, high conical forms and a
  segmented shape. Face pieces add arched openings, layered cheeks and a
  folded visor. Brow ornaments, neck protection, surface wear and edge
  tone can be edited independently. Side ornaments on modern designs
  can resize, tilt, and slide without changing the crest; older designs
  still use the original shared measures until an independent value is set.
- Armour options add chevron layers, a studded jack, crossed sash, draped
  mantle, crested caps and optional mythic feathering. The collar,
  clasp, belt panel, hem split and border use separate settings. Historically
  inspired recipes don't entail an exact replica or a new material.
- **Vary this part** changes only controls on the active tab and has a
  single undo. The original draft remains unchanged in an A/B comparison.
  Studio, daylight and dusk lighting plus an elevated overview are
  presentation-only and never change what is ordered or saved.

For verification, run `tests/equipment_precision_upgrade.gd` in the
game project. A destination supplied after `--` captures the actual
workshop if a rendering display is available. The fresh-city
`tests/equipment_precision_world.gd` fixture can take `--precision-v2`
after any optional PNG output path to exercise the new equipment through
normal training, stocks and campaign JSON.

Visual reference points for the new software-only designs: the Met's
[helmet combining Attic and Boeotian features](https://www.metmuseum.org/art/collection/search/777855)
and [jack (brigandine)](https://www.metmuseum.org/art/collection/search/34242),
and the Fitzwilliam Museum's [pot helmet](https://data.fitzmuseum.cam.ac.uk/id/object/18556).
These are references for silhouettes or surface treatments, not evidence that
the game's similar shapes share their historical date, construction or use.
