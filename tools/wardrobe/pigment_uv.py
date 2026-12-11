"""Rasterize bind-pose positions and normals on the original character UVs."""
import numpy as np
from scipy.ndimage import distance_transform_edt


def surface_map(part, faces, size, pad=None):
    """Padding protects island borders when the engine generates mipmaps."""
    uv = part["TEXCOORD_0"] * size
    data = np.zeros((size, size, 6), np.float32)
    occupied = np.zeros((size, size), bool)
    attributes = np.column_stack((part["POSITION"], part["NORMAL"]))
    for face in faces:
        tri = uv[face]
        lo = np.clip(np.floor(tri.min(0)).astype(int), 0, size-1)
        hi = np.clip(np.ceil(tri.max(0)).astype(int), 0, size-1)
        mat = np.stack((tri[1]-tri[0], tri[2]-tri[0]), axis=1)
        if abs(np.linalg.det(mat)) < 1e-8:
            continue
        x, y = np.meshgrid(np.arange(lo[0],hi[0]+1)+.5, np.arange(lo[1],hi[1]+1)+.5)
        bary = np.stack((x-tri[0,0],y-tri[0,1]),axis=-1) @ np.linalg.inv(mat).T
        hits = (bary.min(2) >= 0) & (bary.sum(2) <= 1.)
        if not hits.any():
            continue
        weights = np.column_stack((1.-bary[hits].sum(1), bary[hits]))
        rows, cols = np.where(hits)
        rows += lo[1]
        cols += lo[0]
        data[rows,cols] = weights @ attributes[face]
        occupied[rows,cols] = True
    if not occupied.any():
        raise ValueError("The surface does not cover any texels")
    distance, nearest = distance_transform_edt(~occupied,return_indices=True)
    data = data[tuple(nearest)]
    return data[:,:,:3], data[:,:,3:], (occupied if pad is None else distance <= pad)
