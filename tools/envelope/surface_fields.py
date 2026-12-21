"""Bake the linear, repeatable height fields used by close_surface.gdshaderinc.

Run with Python, NumPy, SciPy and Pillow. No source artwork is required.
One sheet in memory, no per-building texture generation.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

N = 1536
rng = np.random.default_rng(95214)
y, x = np.indices((N, N), dtype=np.float32)


def field(w, h=None):
    """Periodic cubic noise with independent horizontal and vertical scales."""
    a = rng.standard_normal((h or w, w), dtype=np.float32)
    return map_coordinates(a, (y * (len(a) / N), x * (w / N)), mode="grid-wrap", order=3)


def spots(count, radius, elongation=1.0, grooved=False):
    """Scatter local mineral chips or knots, wrapping the complete outline."""
    plate = np.zeros_like(x)
    for _ in range(count):
        cx, cy = rng.integers(N, size=2)
        r = rng.uniform(*radius)
        ratio = elongation * rng.uniform(.72, 1.27)
        angle = rng.uniform(-.18, .18) if grooved else rng.uniform(-np.pi, np.pi)
        a, b = np.cos(angle), np.sin(angle)
        d = int(np.ceil(r * max(1, ratio) * 1.2))
        u, v = np.ogrid[-d:d+1, -d:d+1]
        s, t = (a*v+b*u)/(r*ratio), (a*u-b*v)/r
        rho = np.sqrt(s*s+t*t)
        if grooved:
            patch = np.maximum(1-rho, 0) ** 1.55
        else:
            faceted = np.maximum(rho*.83, np.maximum(np.abs(s), np.abs(t + .17*s)))
            patch = np.clip((1-faceted)*3.2, 0., 1.) * (.86+.1*s-.1*t)
            patch -= .32*np.exp(-((faceted-1.018)*10)**2)
        dest = ((u+cy) % N, (v+cx) % N)
        plate[dest] += rng.uniform(.48, 1.)*patch
    return plate


def pack(values):
    return np.clip(128 + 255*(values-values.mean()), 1, 254).round().astype(np.uint8)


def stone():
    veins = field(9, 21)*.72 + field(32, 54)*.23 + field(132)*.06
    mineral = np.exp(-np.square(veins*18)) - .65*np.exp(-np.square((veins-.09)*28))
    split = np.clip(.52+.28*field(12), 0, 1)*mineral
    chisel = np.sin((x*74+y*143)*(2*np.pi/N)+field(27)*1.5+field(99)*.35)
    return pack(.086*field(19,38) + .061*field(84) + .053*field(286) +
                .034*field(764) + .13*split + .048*chisel*np.clip(field(16), 0, 1) -
                .39*spots(1650,(1.2,6.1),1.35) + .31*spots(2900,(1.,3.1)))


def oak():
    # The long axis is U. Bend spring rings and narrow latewood together
    # around knot hearts, then split the driest bands along the fibres.
    knots = spots(14, (49, 112), 2.45, True)
    deflect = gaussian_filter(knots, 3.3, mode='wrap')
    warp = 14*field(4,8) + 2.7*field(9,27) + .6*field(36,80)
    grain = y + warp + 63*deflect
    phase = (2*np.pi*87/N)*grain
    lines = (.5+.5*np.cos(phase))**8
    knot = np.clip(knots*1.95, 0, 1)
    rings = (.5+.5*np.sin(deflect*138 + 1.5*field(23)))**3
    fibre = map_coordinates(field(22, 690), (grain, x), mode="grid-wrap", order=1)
    scars = np.clip((fibre-1.1)*.84, 0, 1) * np.clip(field(10,52)+.23,0,1)
    return pack(.067*field(7,86) + .036*field(99,612) + .069*fibre + .066*np.sin(phase)
                - .205*lines - .31*scars - knot*(.25+.29*rings) + .024*field(812))


def earth():
    pebbles = spots(1250,(3,15),1.26) + .53*spots(6500,(1,4.2))
    litter = spots(275,(1,2.4),9.)
    distribution = np.clip(.79+.38*field(9), .1, 1.)
    return pack(.074*field(22) + .056*field(89) + .049*field(346) + .039*field(888)
                + distribution*(.41*pebbles+.28*litter) - .17*spots(570,(2,6)))


def plaster():
    spatula = field(9, 22) + field(27,65)*.3
    lip = np.exp(-np.square(spatula*15))*np.clip(field(17),0,1)
    return pack(.052*spatula + .12*lip + .04*field(74,114) + .062*field(321)
                + .06*field(892) - .35*spots(4200,(.8,3.8)))


if __name__ == "__main__":
    path = Path(__file__).resolve().parents[2] / "assets/domestic/shell/surface_fields.png"
    Image.fromarray(np.stack([stone(), oak(), earth(), plaster()], axis=-1)).save(path)
