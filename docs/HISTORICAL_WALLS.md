# Fitted walls, Bronze Age to Middle Ages

The detailed house renderer dresses solid wall spans in eras 1, 2 and 3. It reads the saved finish on each span, including overrides in the house editor. It keeps the plan, bill of materials, party-wall flags, doors, windows, paths and roof profile intact. The survey covers 31 Bronze Age, 43 Iron Age and 60 medieval plans. Of those plans, 117 have walls at ground level and 17 have open ground floors. The medieval hall has an enclosed chamber above its arcade.

## How the facing fits

1. The house model splits each wall at its openings and changes of finish. The normal comes from the actual floor polygons. A party wall gets no projecting skin. The measurement pass skips the decorative mesh. The selection ray still uses the individual structural pieces, so a single facing batch cannot intercept a click across the courtyard.
2. The wall panel converts fitted coordinates to metres. It inherits corner mitres and the changing width of a battered wall. A common station on each elevation carries the masonry bond and wood grain across openings. A deterministic seed varies colour, wear, chip placement and board widths.
3. Ashlar, rubble, adobe, fired brick and turf use separate course dimensions. The recessed bed supports bevelled pieces, while diagonal Roman masonry is clipped at jambs. Lime wash has an undulating surface. Timber frames use squared beams, braces, rails and pegs. The grain follows each member. Logs have separate inside and outside surfaces, projecting ends and end grain. Where an upper storey exists, the apron closes the existing floor joint.
4. The end-wall batch uses the same paint and material families. It cuts each face at the roof plane, including the fall across projecting pieces. The roof preview hides that batch with its roof. The roof covering and pitch are unchanged.

The artwork applies to detailed house models. Distant regional map symbols, special fortifications and open stalls retain their dedicated renderers. The medieval assets can be viewed through the existing model previews. This change does not unlock eras in the campaign.

## Texture scale and rendering cost

The original wall colour sheet measured 384 × 384. The shared linear WebP now packs three native 4096 × 4096 height fields for lime, stone and wood in the red, green and blue channels. Each axis has twice the samples of the previous 2048 × 2048 detail sheet. The generator keeps broad strokes, knots and splits in physical scale and draws additional grains of shell, pinholes and wood vessels. Heights use eight bits per channel instead of the earlier six-bit quantization. Visible detail depends on projection, distance and filtering.

One shared source file is about 27.4 MiB. A full mip chain would use about 64 MiB in RGB8 or 85.3 MiB if uploaded as RGBA8. The driver and import settings determine actual GPU use. These figures apply to the shared texture, independent of building count.

### Response to light

The opaque batch stores dry roughness in vertex alpha and the material family in UV2.x. Adding eight to the family tags inside faces. UV2.y retains the seed and storey. The shader distinguishes porous mortar, dressed stone, brick, lime, wood, end grain and iron fasteners. Only the metal receives metallic reflection. Variable roughness, ambient occlusion and the shading normal use the same height fields as the painted colour. Godot supplies the scene lights.

A bounded surface gradient in view space handles rotated and mirrored faces. Below 1.45 mm per pixel on the material plane, a four-tap central difference softens highlights while the pigment keeps the full texture. The filter fades out at ordinary camera scales. At distance the shader drops high-frequency grain and antialiases the annual rings. The existing founders_rain global changes absorption and roughness on outer faces according to their orientation, patina and height above the ground. This approximates exposure without tracing shadows from every overhang.

The near pass blends three shifted samples using a skewed lattice, preserving the orientation of timber. Broader wear uses model coordinates. A shared shader serves the whole building set. The model caches retain one additional indexed mesh per dressed storey. The existing end-wall mesh is replaced in place. Distance levels discard hardware and bevel returns. Plain structural plaster uses fewer interior vertices where the new facing carries the fine wear.

Across one copy of each of the 134 models the maximum-detail triangle count changed from 8,851,931 to 8,839,410. The new facings and end walls account for 1,307,381 of the latter, with 351,057 triangles in their simplest index sets. Individual costs vary. The monastery grew from 90,455 to 211,167 triangles at maximum detail. These are geometry counts. They cannot establish a frame rate or memory budget on a particular GPU.

## Regression checks

Run these commands from an imported Godot 4 project.

```sh
godot --headless -s res://tests/historical_walls.gd -- full
godot --headless -s res://tests/historical_roofs.gd
godot --headless -s res://tests/house_envelopes.gd
godot --headless -s res://tests/historical_building_access.gd
godot --headless -s res://tests/party_walls_and_storeys.gd
godot --rendering-method gl_compatibility --resolution 1024x512 -s res://tests/historical_wall_relief.gd
godot --rendering-method mobile --rendering-driver vulkan --resolution 1024x512 -s res://tests/historical_wall_relief.gd
godot --rendering-method forward_plus --rendering-driver vulkan --resolution 1024x512 -s res://tests/historical_wall_relief.gd
```

The optional full pass adds 180 climate and resource combinations and 64 editor choices across the three periods. The display tests need a rendering surface. Set FOH_WALL_PROOF to an existing directory to save the material samples. The test compares relief enabled and disabled under identical light, then checks horizontal brightness-gradient correlation at offsets of 0.5, 1, 1.5 and 2 metres. A value near 1 indicates an obvious repeat at that spacing. It also reverses the light at 0.24 mm per pixel, compares against a flat normal, and changes rain on two faces in one batch to verify the inner face stays dry.

To rebake the shared height texture after changes to the generator, run `godot --headless -s res://tools/bake_historical_walls.gd` and reimport it in Godot. Keep lossless import, linear data sampling and mipmaps enabled.
