# Interface and light

## Interface
- `scripts/ui_theme.gd`: typefaces (Source Sans 3, Cinzel; OFL, `assets/ui/fonts`), `plate()`, `button_plate()`, `sheet()`, `make_primary()`. New panels take their surfaces from here.
- `scripts/web_hud.gd`: `layout()` places the top bar, `place_selection()` the selection card, `*_facts()` its lines, `fit_window()` scales everything for windows larger than 1920×1080 (`content_scale_factor`). Mouse look uses `screen_relative`, and tree detail uses real pixels, so neither depends on that factor.
- `scripts/dock_menu.gd`: `PAGES` are the tabs, `PARENTS` the sub-pages; `tile()` draws towns, settlers, armies and ships. `room` is the space of a page; do not size content from `scroller.size` while a page is being replaced.
- `msgctxt "menu"` keeps "Build" (the tab) apart from "Build" elsewhere.

## Light
- `scripts/landscape_lighting.gd` holds every colour and energy: key, sky bounce, golden hour, moon, filmic tone, `paper_light()` for the unknown chart.
- World-map shadows are drawn when `zoom < WORLD_SHADOW_ZOOM` (46). They add about 6 million triangles to a frame with 4 million; the shadow setting turns them off.
- Towns carry one unshadowed `TownLight` each after dark (`world_towns.gd light_windows`); a detail town has up to 12 real lamps (`detail_lights.gd MAX_LAMPS`).
- Checked by `tests/landscape_lighting.gd` and `tests/beauty_details.gd`.

## Forward+ light
- The game starts in OpenGL and restarts itself into the saved renderer (`scripts/renderer_settings.gd`). `vulkan` is Forward+, `vulkan_basic` is the lighter Mobile renderer. If Forward+ does not start, the next start steps down to basic Vulkan, and from there to OpenGL.
- `scripts/scene_light.gd` holds everything that only Forward+ draws. `rich()` is false in the other renderers and the picture is then the one `landscape_lighting.gd` made.
- **Bounced light:** `shade_colors()` splits the ambient light: what faces up gets sky light, what faces down gets light from the sunlit ground (tile colour, sun height, woods and snow count). It goes through the radiance pass of `detail_period_sky.gdshader`, so it costs nothing per pixel. On High, SSIL adds colour from nearby walls and roofs. Godot's SDFGI was tried and dropped: with 0.24 m cells, rooms behind thin walls went black and leaked light in bands.
- `update_scene_light()` runs every frame, not with the camera. Mist, daylight and fading shadows go on while the camera stands still.
- **Corners:** SSAO. Its radius follows the camera distance.
- **Light shafts:** volumetric fog. `haze()` gives an optical depth, not a density, so the look does not change with zoom. Mist belongs to the morning; woods hold more of it.
- **Flames:** pass a new flame light through `flame()` and its pole through `post()`. `share_shadows()` gives shadows to the nearest eight (High) or four (Medium) and fades them. Fixtures are all real lights here; the painted pool on the ground is weaker.
- Checked by `tests/scene_light.gd`. Pictures need Vulkan; a software driver such as lavapipe is enough, but on two processor cores Godot 4.7.2 can stop while it compiles shaders unless `threading/worker_pool/max_threads` is at least 3.
