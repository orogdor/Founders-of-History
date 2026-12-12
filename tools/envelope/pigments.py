"""Bake the joiner's swatches. RGB is pigment, alpha is relief, never opacity.

Requires Python 3, numpy and Pillow. No source photographs or external assets.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

SIZE = 256
RNG = np.random.default_rng(128411)
Y, X = (np.indices((SIZE, SIZE)) + .5) / SIZE
TAU = np.pi * 2.


def grain(w, h):
    src = RNG.standard_normal((h, w)).astype('float32')
    return np.asarray(Image.fromarray(src).resize((SIZE, SIZE), Image.Resampling.BICUBIC))


def wood(vertical, knots, painted=False):
    u, v = (Y, X) if vertical else (X, Y)
    def grain_map(a, b):
        return grain(b, a) if vertical else grain(a, b)
    bend = grain_map(3, 5) * .010 + grain_map(6, 40) * .003
    cut = 0.
    for a, b in knots:
        r = np.hypot((u-a)*.40, v-b)
        bend += .032 * np.sin((v-b)*43) * np.exp(-r*22.)
        cut += np.exp(-r*85)
    ring = .5 + .5*np.cos((v+bend)*22*TAU + np.sin(v*TAU*3))
    strands = grain_map(22, 185)
    bands = grain_map(4, 33)
    seam = ring**6
    height = .57 - .14*seam + .08*bands + .05*strands - .35*cut
    brush = .14*bands + .07*strands - .15*seam + .19*(1-ring)**4 - .42*cut
    if painted:
        brush = brush*.47 + .10*grain(9, 9)
        flake = grain(32, 29) + grain_map(15, 70)
        brush += np.where(flake>2.65, .21, 0)
        height -= np.where(flake>2.65, .2, 0)
    return height, brush


def grit(scale, pitting):
    body = grain(5, 6)*.09 + grain(17, 15)*.055
    grit_map = grain(scale, scale)
    flakes = np.clip(-1.35 - grit_map, 0, 1)
    return .57+body+.045*grit_map-pitting*flakes, body+.076*grit_map-.16*flakes


def fibre(plait=False):
    a = TAU*X*(15 if plait else 31)
    b = TAU*Y*12
    if plait:
        heights = np.maximum(.44*np.cos(a)+.21*np.cos(b/2)*np.cos(a/2),
                             .44*np.cos(b)-.21*np.cos(b/2)*np.cos(a/2))
    else:
        heights = np.cos(a + .31*grain(63, 5))*.44
    return .44+.66*heights, .36*heights+.06*grain(128, 16)


def pigment(rgb, noise, factor=1.):
    height, brush = noise
    tint = np.array(list(bytes.fromhex(rgb)))
    crest = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    soft = grain(11, 12) + .4*grain(43, 41)
    light = (1 + brush*factor + .22*crest + .035*soft + .018*grain(SIZE, SIZE))
    channels = light[:, :, None]*tint + soft[:, :, None]*[1., .3, -1.6]
    return np.clip(np.dstack((channels, height*255.)), 0, 255).astype('uint8')


def glazing():
    """Ripples, air seeds and soft strokes of reflected sky. Alpha is relief."""
    ripple = .03*grain(9,7) + .008*grain(3,41)
    arch = X + .42*Y + ripple
    gleam = np.exp(-((arch-.74)*6)**2)
    light = .12*gleam + .08*np.exp(-((arch-.54)*46)**2)
    light += .026*grain(7,15) - .17*Y + .074
    tip = np.clip(np.minimum.reduce([X, Y, 1.-X, 1.-Y])*18.,0,1)
    relief = .21 + tip*(.39+ripple*1.2)
    for x,y,r in RNG.uniform([.08,.04,.003],[.94,.97,.019],size=(13,3)):
        d = np.hypot(X-x,(Y-y)*1.3)
        air = np.exp(-((d-r)*190)**2)
        relief -= np.exp(-np.power(d/r,2))*.27
        light += air*.17
    rgb = np.array([.50,.777,.79]) + light[...,None]
    rgba = np.dstack((rgb*(.69+.31*tip)[...,None],relief))
    return np.uint8(np.clip(rgba*255.,0,255))


def bake(out):
    swatches = [
        pigment("965733", wood(False, [(.35,.5),(.86,.23)])),
        pigment("bf824b", wood(True, [(.18,.33),(.68,.75)])),
        pigment("603824", wood(False, [(.23,.41)])),
        pigment("467572", wood(True, [(.78,.28)], True)),
        pigment("dec699", grit(54,.29), .76),
        pigment("9d9380", grit(42,.42)),
        pigment("b25936", grit(97,.19)),
        pigment("f2dfbe", grit(76,.12), .56),
        pigment("393537", grit(42,.12), 1.24),
        pigment("cc9346", grit(59,.17), 1.04),
        pigment("718389", grit(102,.08), .56),
        pigment("407567", grit(53,.13), 1.38),
        pigment("d39c5d", fibre(True)),
        pigment("c08553", grit(79,.18)),
        pigment("d5ac71", fibre()),
        pigment("a33c29", wood(True, [(.37,.5)], True)),
    ]
    sheet = np.vstack([np.hstack(swatches[i:i+4]) for i in range(0,16,4)])
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(out/'joinery.png', compress_level=9)
    Image.fromarray(glazing()).save(out/'panes.png', compress_level=9)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    bake(parser.parse_args().output)
