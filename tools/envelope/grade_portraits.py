"""Second step of render_portraits.gd: gives the raw cards the depth of the painted ones.

python3 tools/envelope/grade_portraits.py <raw folder> assets/house_designer/period_portraits [file ...]

Never point both arguments at the same folder: a card that is graded twice turns black.
"""
import glob
import os
import sys

import cv2
import numpy as np


def grade(picture):
    hsv = cv2.cvtColor(picture, cv2.COLOR_BGR2HSV).astype(np.float32)
    # The meadow leans towards yellow under the low sun; the buildings keep their colours.
    green = np.clip(1.0 - np.abs(hsv[..., 0] - 42.0) / 20.0, 0.0, 1.0)
    hsv[..., 0] += 4.0 * green
    hsv[..., 1] *= 1.0 - 0.17 * green
    f = cv2.cvtColor(np.clip(hsv, 0, [179, 255, 255]).astype(np.uint8), cv2.COLOR_HSV2BGR).astype(np.float32) / 255.0
    height, width = f.shape[:2]
    light = (f @ np.array([0.114, 0.587, 0.299], np.float32))[..., None]
    f = np.clip(light + (f - light) * 1.06, 0.0, 1.0) ** 1.16
    f += 0.32 * (f * f * (3.0 - 2.0 * f) - f)
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    away = np.hypot((x - width / 2) / (height * 0.62), (y - height * 0.53) / (height * 0.62))
    f *= (1.0 - 0.42 * np.clip((away - 0.62) / 0.75, 0.0, 1.0) ** 1.4)[..., None]
    f += np.clip(1.0 - light * 2.2, 0.0, 1.0) * np.array([0.020, 0.006, -0.004], np.float32)
    return np.clip(f * 255.0 + 0.5, 0, 255).astype(np.uint8)


def main():
    source, target, only = sys.argv[1], sys.argv[2], sys.argv[3:]
    if os.path.realpath(source) == os.path.realpath(target):
        sys.exit("The raw cards and the finished ones need folders of their own.")
    os.makedirs(target, exist_ok=True)
    count = 0
    for path in sorted(glob.glob(os.path.join(source, "*.jpg"))):
        name = os.path.basename(path)
        if only and name not in only:
            continue
        cv2.imwrite(os.path.join(target, name), grade(cv2.imread(path)), [cv2.IMWRITE_JPEG_QUALITY, 84])
        count += 1
    print(count, "cards")


if __name__ == "__main__":
    main()
