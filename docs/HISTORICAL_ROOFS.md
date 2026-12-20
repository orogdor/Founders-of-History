# Roofs for the surveyed houses

This update applies to the [surveyed floor plans](HISTORICAL_BUILDING_PLANS.md) from Bronze through Medieval. There are 31, 43 and 60 standard plans respectively, plus frontage and residential variants. Stone uses its existing builders. Later eras and projects without a survey identifier keep the previous construction path. Medieval is available in the model and design previews with the existing campaign era cap.

## Evidence behind the choices

Archaeological plans rarely record the complete roof. The catalogue identifies the origin of the floor plan. These sources inform the roof type, assembly and visible proportions. The reference slopes, colour variations, climate thresholds, vent positions and dimensions of decorative details are reconstruction choices for play. A single surviving example cannot establish a typical pitch for a whole era.

| Reference | Feature transferred to the game |
|---|---|
| G. Maspero, [Manual of Egyptian Archaeology](https://www.gutenberg.org/ebooks/14400), ch. I, domestic construction around figs. 9–11 | Closely spaced branches or poles carrying an earthen covering. His description itself marks the material identification as probable. Short exposed ends show the bearing. |
| G. Perrot and C. Chipiez, [A History of Art in Ancient Egypt II](https://www.gutenberg.org/ebooks/40149), pp. 33–34, figs. 18–19 | Low parapet, lightweight shade carried on painted posts. On a suitable terrace a woven screen occupies a free corner away from the hearth. |
| J. Baikie, [The Sea-Kings of Crete](https://www.gutenberg.org/ebooks/19328), reconstruction of Knossos | Low independent terraces over stepped ranges, with painted edges on palace structures. The dry-climate solution needs a compatible plaster or earth wall. |
| A. Mau, [Pompeii, Its Life and Art](https://www.gutenberg.org/ebooks/42715), building materials and atrium reconstruction, figs. 114 and 117 | Roman flanged pans (tegulae) with curved covers (imbrices) over the joints. The documented pan is about 61 by 48–51 cm. The texture repeats six pans across 2.88 m and six courses over 3.06 m, allowing for overlap. |
| E. Viollet-le-Duc, [Dictionnaire II](https://www.gutenberg.org/ebooks/30782), Bardeau, and [III](https://www.gutenberg.org/ebooks/30783), Charpente | Split wood shingles, tie beams, struts and the shift to steeper medieval roofs. These are European analogues. Large open workshops can show the timber truss end. |
| E. Viollet-le-Duc, [VI](https://www.gutenberg.org/ebooks/30786), Lucarne, figs. 7–8, and [IX](https://www.gutenberg.org/ebooks/30789), Tuile | Framed dormers with boarded cheeks and a small roof returning into the main slope. Plain tiles sit in staggered courses. Each dormer checks for enough roof depth and for hearth openings. |

## Building and climate rules

The [schedule](../scripts/historical_roof_profiles.gd) runs when creating the draft and when adapting a design to local construction. It considers the plan, both wall levels, occupation, exposed or shared edges and climate. The primary Roman references represent the Mediterranean part of the game's broad Iron Age. Reed, board, slate and split-wood alternatives represent vernacular materials. In particular, the medieval slate option is a regional approximation for substantial roofs. The schedule does not claim that slate was available to every settlement.

| Assembly | Reference inclination before climate adjustments |
|---|---|
| Earth on close poles | 1.65° fall toward a free edge with a scupper |
| Reed | 47° in Bronze and Iron, 50° in Medieval |
| Boards | 36° in Bronze, 39° otherwise |
| Roman pan and cover | 19° on the pediment scheme, 23° on ordinary ranges |
| Plain fired tiles | 31° in dry or southern examples, 45° otherwise |
| Split shingles | 42° or 48° |
| Slate | 45° or 52° |

Cold zones add 6°, wet and monsoon zones add 3°. Dry zones reduce selected pitched covers by 3°. Earth keeps its drainage grade. A cold or wet locality can replace an earth roof. Timbers and fieldstone receive pitched roofs. The monsoon option extends the eave and favours hips. Attached houses shed water away from party walls. Individual ranges can end at an adjoining wall or meet at a shared gutter. A circular mill uses a conical cap. A colonnade gets one full-width lean-to that falls toward the street. Its rise is limited by the wall above it.

The height control scales the rise of pitched roofs about their material-specific nominal slope. The render path reads the plan without changing it. The new rules leave wall bearings, yard, circulation, economic coefficients and the research tree in place. There is no save migration. Previously saved custom plans retain their stored cover and controls. A draft can be renewed through the usual building workflow.

## Rendering and verification

[Range geometry](../scripts/historical_roof_mesh.gd) provides the roof outline and planes. Texture coordinates measure fitted metres along the eave and up each slope. This keeps individual tiles the same size as the building grows. Detailed roofs use [paired materials](../scripts/historical_roof_materials.gd) with the existing painted surface shader. The colour and linear height channels share UVs. Mipmaps, rain, snow, the material cache and distance fading remain active. The parallax contribution fades out by 34 m in view space and the relief normal by 56 m. The distant city view keeps the cheaper atlas and the period silhouette.

Four new pairs are generated offline from the same functions for both channels. The assets are checked in as PNG files with Godot import settings. To regenerate them deliberately, run `godot --headless -s res://tools/bake_historical_roofs.gd` and reimport the project. This is unnecessary for normal gameplay.

Run the following checks after Godot has imported the project. The last two require a working display. They compare two repeat frames with a frame using the same pigment and zero relief. Set `FOH_ROOF_PROOF` to an existing output directory to keep the image pairs.

```sh
godot --headless -s res://tests/historical_roofs.gd
godot --headless -s res://tests/historical_building_access.gd
godot --headless -s res://tests/historical_world_models.gd
godot --rendering-method gl_compatibility --rendering-driver opengl3 --resolution 896x504 -s res://tests/historical_roof_relief.gd
godot --rendering-method mobile --rendering-driver vulkan --resolution 896x504 -s res://tests/historical_roof_relief.gd
```
