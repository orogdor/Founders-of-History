# Water and banks

This visual pass follows the dry-land relief review branch. It does not alter
world generation, the river spline, coast geometry, depth values, navigation,
flood timing, bridges or the save format. The atlas bank mesh carries one
additional UV coordinate in its existing channel, not additional vertices.

- The sea grades from a deep cool blue to a translucent green shelf.
  Waves break along depth contours, with scattered foam and damp marks rather
  than one continuous line around the shoreline. The absolute atlas anchor
  keeps the water pigment and wave phase stable when the detail tile recentres.
- River pigment follows the direction of the existing local flow. Fast reaches
  show short bright streaks, quiet and silty reaches have calmer darker water,
  and more of the bed shows at the edges and open gravel fords.
- Dry grass, damp earth, stones and the submerged shelf blend into each other.
  The original coastal habitat palettes remain, including reeds, beach and
  bedrock. Flooding still suppresses the visible open gravel bar.

The first bank-material pass introduced no new mesh subdivision, screen texture read, screen-space reflection pass,
render layer, or texture asset was introduced. Device performance is not
inferred from a software renderer.

## Reproduce

```sh
godot --path . --rendering-method gl_compatibility \
  -s tests/water_material_views.gd -- /tmp/foh-water
godot --headless --path . -s tests/river_reaches.gd
godot --headless --path . -s tests/cascade_terrace.gd
godot --headless --path . -s tests/coastal_buildings.gd
```

The native material probe renders the real shaders on a controlled section.
It checks that changing water never paints dry ground and that animation
remains but the wave phase does not jump when the detail view is recentered.
Measured in display RGB levels (0–255): dry-bank leakage **0.0**, animation
**4.30**, and recentering delta **0.0012** versus **3.303** with the previous
material. River current also produced a measurable animation delta. This is a
render regression, not a navigation or device benchmark.


## Moving sea surface and broken currents

The detail scene, its explored neighbouring tiles and the battle view now
share one 16×16-quad ocean mesh (289 vertices / 512 triangles). A completely
dry signed elevation field creates no water mesh, draw call or depth texture.
Waves are visual only: the baseline water level, river course, ford state,
walkability, building sites and save format are unchanged. The atlas keeps
its existing geometry and uses the same absolute painted phases.

A gently asymmetric seed-oriented swell displaces the shared detail surface.
The maximum possible crest is 0.465 scene metres above still water; displacement
tapers to zero in the last 0.20 m of depth. Changing the breeze affects the
appearance without rotating the whole sea around the world origin. Oblique chop,
a blue-grey sky wash at low angles, and fine broken foam on incoming shallow
crests read at different camera distances. Distant crests filter to their mean;
open sea skips shoreline foam work. There are no screen reads or reflection
passes. River folds flow along the existing spline tangent. Shallow rough runs
have short divergent riffles, while calm reaches get interrupted, low-contrast
strokes rather than a procession of bright ovals.

The native material probe above also compares two actual wet tile meshes against
one equivalent continuous patch along each axis and applies a deliberately bad
atlas-origin control. Its low-angle, solid-background test measures movement of
the **silhouette**, not just of the pigment. Results are render regressions from
Linux Compatibility/Mesa software rendering, not Windows/Android benchmarks.
