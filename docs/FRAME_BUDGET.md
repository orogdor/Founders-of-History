# Keeping the picture moving

- **Second core.** `scripts/aside.gd` runs the economy of towns that are not on screen, and the wall surveys, on a worker while the picture is drawn (`frame_pre_draw`). It stops before the game reads input or takes a step (`process_frame`, `physics_frame`, `window_input`). Both sides never touch the game state at the same time.
- **Rules for a job.** No nodes; `Aside.later()` or `Aside.settled()` hands a call to the main thread. Every longer function on that path begins with `Aside.breathe()`; without it the frame waits.
- **Saving, loading, opening a town** first finish or forget the jobs (`drain`, `forget`).
- **Headless runs** and tests take every step at once on the main thread. `FOH_ASIDE=1` turns the worker on there too.
- **People** move in every frame in every visible town, district and neighbouring tile (`move_visible_people`), also when their economy steps only a few times a second. `smooth_point` adapts to the length of the last step.
- **New figures** appear a few per frame (`newcomers`); the look over trees and animals is spread over a second (`keep_resources`).
- **Work on the look** of a tile goes through `submit_look(job, uses)`. The job may read plain variables of the `uses`, but asks nothing of them as nodes; a node named there calls `Aside.going(self)` in `NOTIFICATION_PREDELETE`, so that it is not freed under a job. `drain` drops these jobs instead of finishing them and counts them in `dropped`; whoever waits for one looks at that number. Pass a method to `later()`, not a lambda of a node that may be freed.
- **Beside the picture** now: near grass, streets, borders of realms, houses of an arriving town, mineral hills, camps, and the land one tile outside the ring.
- **Arriving tiles** (`arrivals` in `detail_view.gd`) take one step per frame: plants, ground cover, hall, houses, people, streets. A town stays hidden until it is whole. `finish_arrival()` ends it at once.
- Tests: `tests/aside_worker.gd`, `tests/smooth_crossing.gd`.

Measured on the T140 save, main thread only, 25 s in the town: 99th percentile 52 ms → 21 ms, longest frame 232 ms → 45 ms.

Travelling over eight borders of the same save at 45 m/s (3440 frames, script time on a slow test machine without a graphics card): longest frame 726 ms → about 80 ms, frames over 33 ms 121 → 29–54, longest wait for the worker 83 ms → about 20 ms.
