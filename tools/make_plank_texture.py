#!/usr/bin/env python3
"""Paint the board wall texture (assets/house_designer/proc-plank.webp).

Weathered vertical planks of unequal width: riven or adzed boards, not
identical machine-sawn strips. The image tiles in both directions. Run
tools/build_painted_variants.gd for designer_proc-plank afterwards to make
the eight in-game variants with height and normal maps.

    python3 tools/make_plank_texture.py [output.webp]
"""
import math
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SIZE = 1024
SEED = 1757
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/house_designer/proc-plank.webp"

rng = np.random.default_rng(SEED)
ys = np.arange(SIZE, dtype=np.float32)
xs = np.arange(SIZE, dtype=np.float32)
Y, X = np.meshgrid(ys, xs, indexing="ij")


def periodic(freqs, amp_falloff=0.55, axis_mix=0.0):
    """Smooth tileable noise from integer-frequency sines."""
    field = np.zeros((SIZE, SIZE), np.float32)
    amp = 1.0
    for f in freqs:
        for _ in range(3):
            fx = int(rng.integers(-f, f + 1))
            fy = int(rng.integers(-f, f + 1))
            if fx == 0 and fy == 0:
                fy = f
            phase = rng.uniform(0, math.tau)
            field += amp * np.sin(math.tau * (fx * X + fy * Y) / SIZE + phase)
        amp *= amp_falloff
    field -= field.min()
    return field / max(field.max(), 1e-6)


# Board widths sum exactly to the tile width.
widths = []
left = SIZE
while left > 0:
    w = int(rng.integers(104, 172))
    if left - w < 96:
        w = left
    widths.append(w)
    left -= w
edges = np.cumsum([0] + widths)

palette = np.array([
    [118, 96, 74], [108, 90, 74], [128, 104, 80], [100, 84, 70],
    [122, 100, 80], [112, 94, 78], [132, 108, 84], [104, 88, 72],
], np.float32)

img = np.zeros((SIZE, SIZE, 3), np.float32)
height = np.zeros((SIZE, SIZE), np.float32)
board_of = np.zeros(SIZE, np.int32)
for i in range(len(widths)):
    board_of[edges[i]:edges[i + 1]] = i

slow = periodic([1, 2, 3])            # broad weathering patches
mottle = periodic([5, 9, 14], 0.6)    # small stains
# Long grain: white noise smeared along the board, wrapping at the tile edge.
grain = gaussian_filter(rng.standard_normal((SIZE, SIZE)).astype(np.float32), sigma=(38, 1.2), mode="wrap")
grain += 0.6 * gaussian_filter(rng.standard_normal((SIZE, SIZE)).astype(np.float32), sigma=(90, 3.5), mode="wrap")
grain = (grain - grain.mean()) / max(grain.std(), 1e-6)
checks = gaussian_filter((rng.random((SIZE, SIZE)) > 0.9965).astype(np.float32), sigma=(26, 0.6), mode="wrap")
checks /= max(checks.max(), 1e-6)
for i, w in enumerate(widths):
    x0, x1 = edges[i], edges[i + 1]
    cols = slice(x0, x1)
    base = palette[int(rng.integers(0, len(palette)))] * rng.uniform(0.93, 1.07)
    u = (X[:, cols] - x0) / max(w, 1)
    g = np.roll(grain, int(rng.integers(0, SIZE)), axis=0)[:, cols]
    tone = 1.0 + 0.075 * g
    tone *= 0.90 + 0.18 * slow[:, cols]
    tone *= 0.95 + 0.08 * mottle[:, cols]
    tone *= 1 - 0.35 * checks[:, cols]
    # Grey weathering, strongest towards the board ends of each patch.
    grey = 0.16 + 0.26 * slow[:, cols]
    colour = base[None, None, :] * tone[..., None]
    lum = colour.mean(axis=2, keepdims=True)
    colour = colour * (1 - grey[..., None]) + lum * np.array([1.02, 1.0, 0.97]) * grey[..., None]
    img[:, cols] = colour
    # Slightly rounded board face for the height map.
    face = np.sin(np.clip(u, 0, 1) * math.pi) ** 0.35
    height[:, cols] = 0.55 + 0.35 * face + 0.04 * g

# Knots, wrapping across the tile edges.
for _ in range(7):
    cx = rng.uniform(0, SIZE)
    cy = rng.uniform(0, SIZE)
    b = board_of[int(cx) % SIZE]
    cx = min(max(cx, edges[b] + 22), edges[b + 1] - 22)
    rx = rng.uniform(7, 13)
    ry = rx * rng.uniform(1.6, 2.4)
    dx = (X - cx + SIZE / 2) % SIZE - SIZE / 2
    dy = (Y - cy + SIZE / 2) % SIZE - SIZE / 2
    r = np.sqrt((dx / rx) ** 2 + (dy / ry) ** 2)
    core = np.clip(1.2 - r, 0, 1)
    ring = np.exp(-((r - 1.6) ** 2) / 0.35) * 0.35
    shade = 1 - 0.55 * core - 0.18 * ring
    img *= shade[..., None]
    height -= 0.12 * core

# Joints between boards: a dark gap, a shadowed edge and a lit edge.
for e in edges[:-1]:
    for off, k, h in [(-3, 0.82, -0.2), (-2, 0.55, -0.45), (-1, 0.32, -0.6), (0, 0.24, -0.65), (1, 0.4, -0.55), (2, 0.7, -0.3), (3, 0.9, -0.1), (4, 1.06, 0.03)]:
        col = (e + off) % SIZE
        # Joint width varies a little along the board.
        wobble = 1 + 0.08 * np.sin(math.tau * 2 * ys / SIZE + e)
        img[:, col] *= (k * wobble)[:, None]
        height[:, col] += h * 0.5


img = np.clip(img, 0, 255).astype(np.uint8)
Image.fromarray(img, "RGB").save(OUT, quality=92)
print("PLANK_TEXTURE", OUT, len(widths), "boards")
