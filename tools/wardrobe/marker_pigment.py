"""Repaint the four existing distant figures in their original UV layouts.

These scanned models have thousands of little UV islands. Mix pigment on the
surface in bind space: an elbow keeps one brushstroke even when it spans
several islands, and the belt keeps its dark edge against the tunic.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from fit import GLB, PEOPLE
from pigment_uv import surface_map

ART = Path("assets/painted/people")
FIGURES = ("human_far","spearman_v262","axeman_v262","slinger_v262")


def average_strokes(rgb, xyz, normals, scale):
    x,y,z = xyz.T
    # Long diagonal brush marks on dress and body follow the same form at
    # the hip, but change direction at knees and elbows.
    side = np.where(x < 0,-1.,1.)
    tilt = np.where(y < .44,.29,.45)
    coords = np.column_stack((x-side*tilt*y, y+.14*z, z+.19*x))
    cells = np.floor((coords+[.85,.40,.73])*np.array([1.5,.70,1.52])/scale).astype(np.int32)
    value = rgb @ [.29,.58,.13]
    dark = np.floor(value*7).astype(int)
    # Discontinuities in the source pigment or the surface normal are not
    # averaged across. This protects slings, faces, and narrow fur edging.
    normal_bin = np.argmax(abs(normals),axis=1)*2 + (np.take_along_axis(normals,np.argmax(abs(normals),axis=1)[:,None],1)[:,0] > 0)
    key = ((((cells[:,0]*512+cells[:,1])*512+cells[:,2])*16+dark)*8+normal_bin)
    _, group, counts = np.unique(key,return_inverse=True,return_counts=True)
    total = np.column_stack([np.bincount(group,weights=channel)/counts for channel in rgb.T])
    return total[group]


def paint(name):
    src = Image.open(ART/(name+".webp"))
    original = np.asarray(src.convert("RGB"),dtype=float)/255.
    glb = GLB(PEOPLE/(name+".glb"))
    prim = glb.doc["meshes"][0]["primitives"][0]
    part = {k:glb.array(v) for k,v in prim["attributes"].items()}
    faces = glb.array(prim["indices"]).reshape(-1,3)
    coords, normals, used = surface_map(part,faces,src.width)
    xyz = coords[used]
    n = normals[used]
    n /= np.maximum(.001,np.linalg.norm(n,axis=1,keepdims=True))
    rgb = original[used]
    large = average_strokes(rgb,xyz,n,.046)
    fine = average_strokes(rgb,xyz,n,.021)
    head = (xyz[:,1] > .82) & (abs(xyz[:,0]) < .087)
    strength = np.where(head,.51,.73)[:,None]
    pigment = rgb*(1.-strength)+strength*(large*.64+fine*.36)
    y = xyz[:,1]
    lum = pigment @ [.29,.58,.13]
    wash = np.floor(lum*11.+.5)/11.
    pigment += ((wash-lum)*.34)[:,None]
    facing = n @ np.array([-.30,.74,.53])
    hollow = np.clip((.27-facing)*.79,0,1)*(.52+.48*(1.-lum))
    crest = np.clip((facing-.25)*1.24,0,1)
    pigment *= 1.-hollow[:,None]*np.array([.14,.16,.09])
    pigment += crest[:,None]*(1.-pigment)*np.array([.110,.085,.055])
    # Edge light on the upper turn of each sleeve or pad, with a warmer
    # pigment on skin and an ashen one on fur. Keep the existing hue family.
    warm = np.clip((rgb[:,0]-rgb[:,2]-.07)*2.1,0,1)
    crest = np.clip((n[:,1]-.50)*1.8,0,1) * np.clip((lum-.19)*2.,0,1)
    accent = np.column_stack((.13+warm*.013,.12-warm*.024,.13-warm*.060))
    pigment += (1.-pigment)*accent*crest[:,None]
    colour = np.zeros_like(original)
    colour[used] = np.clip(pigment,0,1)
    _, nearest = distance_transform_edt(~used,return_indices=True)
    # Fill padding for distant mip levels. The original opacity is preserved.
    out = Image.fromarray(np.uint8(colour[tuple(nearest)]*255))
    if "A" in src.mode:
        out.putalpha(src.getchannel("A"))
    out.save(ART/("illustrated_"+name+".webp"),quality=94,method=6)


if __name__ == "__main__":
    for name in FIGURES:
        paint(name)
