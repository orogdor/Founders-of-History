#!/usr/bin/env python3
"""Outlines of the stones in the baked masonry coverings.

The coverings carry their stones as colour, normals and height. This reads the height map
back and writes the outline and the crown of every stone, so that a wall can show the same
stones as real relief near the camera (scripts/heritage_stones.gd).

    python3 tools/heritage/trace_stones.py            # writes assets/heritage/stones.json
"""
import json
import math
import os

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "..", "..", "assets", "heritage")
SIZE = 1024          # working pixels a side
METRES = 2.0         # one repeat of the map
PAD = 400
# name: (height at which a stone leaves its joint, blur before the cut in pixels, smallest and
#        largest stone in square metres, corners of the outline, rings of the crown inside it
#        as shares of the outline)
KINDS = {
    "fieldstone": (0.17, 2.2, 0.008, 0.16, 9, (0.87, 0.58)),
    "rubble": (0.15, 2.2, 0.0022, 0.07, 7, (0.80,)),
    "ashlar": (0.24, 0.7, 0.03, 0.40, 8, (0.95,)),
}


def stones(name):
    level, blur, least, most, corners, rings = KINDS[name]
    image = cv2.imread(os.path.join(FOLDER, name + "_surface.webp"), cv2.IMREAD_COLOR)[:, :, 2]
    small = cv2.resize(image, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    wide = cv2.copyMakeBorder(small, PAD, PAD, PAD, PAD, cv2.BORDER_WRAP)
    soft = cv2.GaussianBlur(wide, (0, 0), blur).astype(np.float32) / 255.0
    mask = (soft > level).astype(np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_OPEN, np.ones((7 if blur > 1.0 else 5,) * 2, np.uint8))
    count, labels, stats, centres = cv2.connectedComponentsWithStats(mask, connectivity=4)
    scale = METRES / SIZE
    crown = cv2.GaussianBlur(wide, (0, 0), 7.0).astype(np.float32) / 255.0
    result = []
    for i in range(1, count):
        area = stats[i, cv2.CC_STAT_AREA] * scale * scale
        cx, cy = centres[i]
        if not (PAD <= cx < PAD + SIZE and PAD <= cy < PAD + SIZE) or not least < area < most:
            continue
        x, y, w, h = stats[i, :4]
        part = (labels[y:y + h, x:x + w] == i).astype(np.uint8)
        found, _ = cv2.findContours(part, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        hull = cv2.convexHull(max(found, key=cv2.contourArea))[:, 0, :].astype(np.float64) + (x, y)
        # Two stones that touch make one patch; its hull is far larger than the patch.
        if cv2.contourArea(hull.astype(np.float32)) > stats[i, cv2.CC_STAT_AREA] * 1.22:
            continue
        rim = outline(hull, (cx, cy), corners, name == "ashlar")
        rows = []
        for share in rings:
            row = []
            for px, py in rim:
                qx, qy = cx + (px - cx) * share, cy + (py - cy) * share
                row.append(round(float(crown[int(round(qy)), int(round(qx))]), 3))
            rows.append(row)
        result.append({
            "at": [round((cx - PAD) * scale, 4), round((cy - PAD) * scale, 4)],
            "rim": [[round((px - cx) * scale, 4), round((py - cy) * scale, 4)] for px, py in rim],
            "high": rows,
            "top": round(float(crown[int(round(cy)), int(round(cx))]), 3),
        })
    return result


def outline(hull, centre, corners, square):
    cx, cy = centre
    if square:
        x0, y0 = hull.min(axis=0)
        x1, y1 = hull.max(axis=0)
        cut = min(x1 - x0, y1 - y0) * 0.07
        return [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)]
    # Where rays from the centre leave the hull; the first ray points at its farthest corner.
    far = hull[np.argmax(np.hypot(hull[:, 0] - cx, hull[:, 1] - cy))]
    start = math.atan2(far[1] - cy, far[0] - cx)
    points = []
    n = len(hull)
    for k in range(corners):
        a = start + math.tau * k / corners
        dx, dy = math.cos(a), math.sin(a)
        best = 0.0
        for i in range(n):
            ax, ay = hull[i][0] - cx, hull[i][1] - cy
            bx, by = hull[(i + 1) % n][0] - cx, hull[(i + 1) % n][1] - cy
            ex, ey = bx - ax, by - ay
            det = dx * -ey - dy * -ex
            if abs(det) < 1e-9:
                continue
            t = (ax * -ey - ay * -ex) / det
            s = (dx * ay - dy * ax) / det
            if t > 0 and -1e-6 <= s <= 1 + 1e-6:
                best = max(best, t)
        points.append((cx + dx * best, cy + dy * best))
    return points


def main():
    book = {}
    for name in KINDS:
        book[name] = {"rings": KINDS[name][5], "stones": stones(name)}
        area = sum(abs(cv2.contourArea(np.array(s["rim"], np.float32))) for s in book[name]["stones"])
        print(name, len(book[name]["stones"]), "stones,", round(area / METRES ** 2 * 100), "% of the face")
    path = os.path.join(FOLDER, "stones.json")
    with open(path, "w") as out:
        json.dump(book, out, separators=(",", ":"))
    print(os.path.getsize(path) // 1024, "kB")


if __name__ == "__main__":
    main()
