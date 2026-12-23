# Keeping the picture moving

- **Second core.** `scripts/aside.gd` runs the economy of towns that are not on screen, and the wall surveys, on a worker while the picture is drawn (`frame_pre_draw`). It stops before the game reads input or takes a step (`process_frame`, `physics_frame`, `window_input`). Both sides never touch the game state at the same time.
- **Rules for a job.** No nodes; `Aside.later()` or `Aside.settled()` hands a call to the main thread. Every longer function on that path begins with `Aside.breathe()`; without it the frame waits.
- **Saving, loading, opening a town** first finish or forget the jobs (`drain`, `forget`).
- **Headless runs** and tests take every step at once on the main thread. `FOH_ASIDE=1` turns the worker on there too.
- **People** move in every frame in every visible town, district and neighbouring tile (`move_visible_people`), also when their economy steps only a few times a second. `smooth_point` adapts to the length of the last step.
- **New figures** appear a few per frame (`newcomers`); the look over trees and animals is spread over a second (`keep_resources`).
- Test: `tests/aside_worker.gd`.

Measured on the T140 save, main thread only, 25 s in the town: 99th percentile 52 ms → 21 ms, longest frame 232 ms → 45 ms.
