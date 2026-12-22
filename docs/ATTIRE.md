# Clothes, armour, weapons and hair up to the Middle Ages

Everything worn or carried in the Stone, Bronze, Iron and Middle Ages was made anew. Later ages keep their earlier cuts.
Looks only: prices follow the materials as before, and fighting values never change.

## What there is

| Age | Everyday dress | Armour and headgear | Weapons and shields |
| --- | --- | --- | --- |
| Stone | fringed buckskin, fur vest and cape, hide leggings, loincloth, moccasins, fur boots, thong belt, tooth and amber necklaces | laced rawhide armour, bracers, beaded band, fur hat | flint and fire-hardened spears, stone axe, club, stone mace, flint knife, sling, self bow, hide shield |
| Bronze | short tunic, wrap-around gown on shoulder straps, blouse with corded or long skirt, peplos, kilt, cloak | glued linen cuirass, muscle cuirass, scale shirt, greaves; boar-tusk, bell, crested and Corinthian helmets | bronze spear, crescent axe, khopesh, mace, leaf sword, composite bow; embossed bronze, ox-hide and round shields |
| Iron | belted tunic, plaid trousers, leg wraps, peplos with overfold and brooches, veil, hood, torc | mail shirt, lamellar, linen cuirass; Negau, Montefortino and banded helmets | iron spear, javelins, gladius, spatha, seax, bearded axe, longbow; long oval and round shields |
| Middle | cote with buttons, kirtle with lacing, robe, hose, hood with a tail, coif, veil and wimple, mantle | quilted gambeson, hauberk, coat of plates, mail and plate leg harness, shoulder lames; kettle hat, nasal helmet, great helm, bascinet, mail coif | arming sword, falchion, flanged mace, war hammer, halberd, bill, poleaxe, crossbow, lance; heater, kite and round shields |

Hair: 14 cuts for men, 10 for women and 6 beards, among them the side knot, limed swept-back hair, bowl and page cuts, tonsure, plaits, braided crown and coiled braids. Hair shows below the rim of caps and open helmets.

## The armoury

`scripts/attire_workshop.gd` opens for units up to the Middle Ages (the earlier workshop still serves later ages). Each part of the kit has its own page with pictures of the pieces. The player chooses the piece, its colour, weave, band and emblem, paints the shield field, and picks the weapon, hair and beard. *Random kit* makes a matching set; *Undo* and *Ordinary issue* step back. The design library works as before.

A design is stored in the kit draft under `attire`; `Attire.clean` drops anything the age cannot make. Saves without it open as before, and cuts named in older saves and clothing orders are replaced by their successors (`legacy` in `data/attire.json`).

## How the pieces are made

`tools/heritage/attire/` (Python, NumPy, SciPy, Blender's `bpy` for the cloth):

1. `loft.py` measures the body with rays and lays each garment round it as grids in metres; `cuts.py` and `armour.py` hold the cuts.
2. `drape.py` lets loose cloth hang on the body with its arms lowered (Blender cloth solver) and returns it to the rest pose, so the folds are real ones.
3. `build.py` writes a skinned mesh, a light copy with about a tenth of the points, and the mask of skin it covers. `hair.py` grows hair lock by lock; `arms.py` makes weapons and shields.
4. `bake_cloth.py` draws sixteen 2048 px surfaces: linen, twill, felt, leather, buckskin, fur, mail, metal, wood, bone, flint, damask, straw, ground stone, hair and painted wood.
5. `catalog.py` writes `data/attire.json`: names, slots, fabrics, unit kits (a star marks the piece in the banner colour), town racks and masks.

```
python3 tools/heritage/attire/build.py <dir> both
python3 tools/heritage/attire/hair.py  <dir>
python3 tools/heritage/attire/arms.py  <dir>
python3 tools/heritage/attire/bake_cloth.py assets/heritage/attire
python3 tools/heritage/attire/catalog.py <dir>      # then copy the .glb files to assets/heritage/attire
```

In the game `scripts/attire.gd` dresses people and units, `scripts/attire.gdshader` paints every surface, `scripts/hairdo.gd` chooses hair and `scripts/heritage_arms.gd` weapons and shields. Lower layers are cut away under upper ones by rest-pose height and sleeve length, so a shirt never pokes through a coat. People change to the light copies beyond 13 m; soldiers beyond 60 m keep the older far figure.

`Attire.enabled=false` brings back the earlier cuts everywhere.

## Historical ground

The cuts follow well-known finds and pictures in general outline, not one object: Egtved and Skrydstrup (blouse, corded skirt), Muldbjerg and Trindhøj (wrap-around gown), Dendra and Mycenaean boar-tusk helmets, Thorsberg (tunic and trousers), Negau, Montefortino, the Osterby head (side knot), Maciejowski Bible (hauberk, surcoat, coif), Visby (coat of plates). This is a game's reading of them and has not been checked by a specialist.
