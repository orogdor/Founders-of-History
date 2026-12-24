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
