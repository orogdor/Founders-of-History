# Interface and light

## Interface
- One style everywhere, taken from the top bar and the map corner: carved gilt, navy enamel, parchment, round medallions. Do not draw a new panel out of `StyleBoxFlat`; take it from the theme.
- `tools/interface/make_kit.py` carves every frame, plate, ring, ribbon, control, shield and the title into `assets/ui/kit` (`gilt.py` is the relief and its light). Sizes are interface units at 1920×1080; each picture holds two to four pixels per unit. Needs numpy, OpenCV, Pillow, and fontTools with brotli for the title. After a change import once and keep `mipmaps/generate=true` in the `.import` files. The HD bake leaves this folder alone, because `gilt_box.gd` cuts by pixels per unit.
- `scripts/gilt_box.gd`: the StyleBox behind it all (nine-slice frame, enamel ground, shade, studs, ribbon). `Gilt.kit(name)` is a picture, `Gilt.make()` a box.
- `scripts/ui_theme.gd`: typefaces (Source Sans 3, Cinzel; OFL, `assets/ui/fonts`) and the building parts:
  - surfaces `window_box()`, `sheet()`, `card()`, `field()`, `tip()`, `gauge()`; `button_plate()`; `make_primary()`, `make_danger()`, `choose()` (one of several, gilt when chosen), `card_button()`
  - pieces `heading()`, `banner()`, `crown()` (a name on parchment over a panel), `tag()`, `portrait()` (round picture in a ring), `round_button()`, `close_button()`, `divider()`
  - `style_dialog()` / `style_window()` for real windows
  - gilt buttons need dark letters: use `choose()` or `make_primary()` instead of setting the plate alone
- `scripts/choice_row.gd` shows an `OptionButton` as a row of plates or picture cards; the option stays the owner of the value. `scripts/page_tabs.gd` makes tabs with pages. `scripts/realm_shield.gd` draws the shield of a realm. `ActionArt.coin()` turns a square painting into a round icon.
- `scripts/game_menu.gd`: title, new game, settings, saves, pause and loading are pages of one window; `layout_menu()` sizes it by its content.
- The six round cards at the foot become the tabs of the dock panel while a page is open (`place_cards()`).
- `scripts/research_portraits.gd` cuts building pictures out of `assets/ui/research_buildings.webp` in the order of `data/research_building_sheet.json`. A building that is added later has no picture until `tools/envelope/render_research.gd` draws the sheet and the list again; `tests/interface_kit.gd` says when that is due.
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
