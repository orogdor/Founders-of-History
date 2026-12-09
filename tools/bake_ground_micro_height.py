"""Regenerate the linear RGB detail-ground height plate (NumPy and Pillow).
R: close-cropped grass crowns; G: loose earth; B: gravel. The pattern wraps.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N = 512
ROOT = Path(__file__).resolve().parents[1]
rng = np.random.default_rng(433071)
y, x = np.indices((N,N), dtype=np.float32)

def periodic_noise(cells):
    grid = rng.random((cells, cells))
    u, v = x*cells/N, y*cells/N
    i, j = u.astype('int32'), v.astype('int32')
    s, t = u-i, v-j
    s, t = s*s*(3-2*s), t*t*(3-2*t)
    a = grid[j,i]*(1-s)+grid[j,(i+1)%cells]*s
    b = grid[(j+1)%cells,i]*(1-s)+grid[(j+1)%cells,(i+1)%cells]*s
    return a*(1-t)+b*t

def scatter(count, size, stretch, lift):
    plate = np.zeros((N,N), np.float32)
    for k in range(count):
        cx, cy = rng.uniform(0,N,2)
        sx = rng.uniform(*size)
        sy = sx*rng.uniform(*stretch)
        angle = rng.uniform(0, 2*np.pi)
        radius = int(np.ceil(max(sx,sy)))+2
        u = np.arange(int(cx)-radius,int(cx)+radius+1)
        v = np.arange(int(cy)-radius,int(cy)+radius+1)
        a,b = np.meshgrid(u-cx, v-cy)
        ax = (a*np.cos(angle)+b*np.sin(angle))/sx
        bx = (b*np.cos(angle)-a*np.sin(angle))/sy
        d = (ax*ax+bx*bx)*(1+.12*np.sin(np.arctan2(bx,ax)*5+angle))
        crest = np.maximum(0,1-d)**1.4*rng.uniform(*lift)
        ind = np.ix_(v%N,u%N)
        plate[ind] = np.maximum(plate[ind], crest)
    return plate

grass = .29+.21*periodic_noise(11)+scatter(360,(6,26),(.46,1.10),(.10,.45))
earth = .23+.19*periodic_noise(17)+.13*periodic_noise(59)+scatter(1250,(2,11),(.60,1.37),(.045,.31))
gravel = .22+.18*periodic_noise(12)+scatter(660,(3,19),(.40,1.22),(.16,.54))
out = np.round(255*np.clip(np.dstack((grass,earth,gravel)),0,1)).astype('uint8')
Image.fromarray(out).save(ROOT/'assets/painted/nature/ground_micro_height.png', optimize=True)
