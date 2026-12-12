# Household furniture

Godot uses the eight collections in `assets/domestic/atelier` and a shared
paint atlas. The game has no Blender or Python dependency. The source models
and procedural textures in this directory were made for Founders of History.

## Rebuild

From the repository root, use Blender 4.3 with NumPy and Pillow available to
its Python interpreter. Godot 4.7 imports the collections and renders the cards.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/atelier/workshop.py
godot --headless --import
godot --rendering-method gl_compatibility -s tools/atelier/cards.gd
godot --headless --import
godot --headless -s tests/household_models.gd
godot --headless -s tests/domestic_furnishings.gd
```

The card renderer needs a graphical display. To inspect the high-detail
models in a single editable Blender file without changing the game assets,
choose two output paths after the separator.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/atelier/workshop.py -- /tmp/Furniture.blend /tmp/furniture-collections
```

The file contains eight collections and the packed atlas. It lays out the
period variants in age order on the left and other furnishings on the right.
The GLBs include additional distance meshes at the same origin as the
detailed models. Their materials are supplied by Godot.

## Art and game rules

* Keep the identifiers, prices, placement and availability in the game
  catalogue. `household_models.gd` selects the model and card for a given
  identifier and plan era. A saved plan retains its own era as the city grows.
* Dimensions are in metres, with Y up and +Z facing forward. The workshop
  fits the full object and its distance meshes to the existing plan at
  73 pixels per metre. The main model places the stove pipe separately to
  fit the wall height and orientation.
* `joinery.py` builds the geometry and bakes contact shading to the Patina
  vertex colour. `pigments.py` paints 64 swatches. The final three rows have
  corresponding designs in different colours. Keep their order and the
  metal and ember positions in sync with `household_paint.gdshader`.
* `distance.py` makes two simpler shapes. Keep the scene import script
  assigned in each GLB import file. It converts smaller shapes into Godot
  LOD indices on the original mesh and discards redundant levels. The
  shared materials, colours and UVs stay on a single surface.
* To add an appearance, register the kind in the workshop collection and
  the matching Godot library. Use the same era suffix on both sides.
  Rebuild the models and item cards and check the existing plan tests.
