"""Packs the output of world_ground_bake.c into the two pictures the campaign map loads.
Usage: python3 tools/world_ground_pack.py <bake folder> assets/world/ground"""
import sys
import numpy as np
from PIL import Image
src,out=sys.argv[1:3]
layers=[np.fromfile(f"{src}/layer{i}.rgba",np.uint8).reshape(1024,1024,4) for i in range(8)]
Image.fromarray(np.vstack(layers)).save(f"{out}/swatches.webp",quality=90,method=5,exact=True)
Image.fromarray(np.fromfile(f"{src}/relief.rgba",np.uint8).reshape(2048,2048,4)).save(f"{out}/relief.webp",quality=94,method=5,exact=True)
