"""Brush the exposed limbs in anatomical coordinates on each HC skin atlas.

The marks are defined relative to the actual elbows, knees and finger joints.
This keeps a continuous stroke across UV seams on both rigs and saves a
material sample on every person in the city.
"""
import numpy as np
from fit import GLB, PEOPLE
from pigment_uv import surface_map


def ease(lo, hi, value):
    t = np.clip((value-lo)/(hi-lo), 0., 1.)
    return t*t*(3.-2.*t)


def capsule(u, v, start, end, width, bend=0.):
    """A tapered brush ribbon between two points on a landmark plane."""
    delta = np.subtract(end,start)
    length = max(np.linalg.norm(delta), .001)
    along = ((u-start[0])*delta[0]+(v-start[1])*delta[1])/(length*length)
    t = np.clip(along,0,1)
    across = ((v-start[1])*delta[0]-(u-start[0])*delta[1])/length
    across -= bend*np.sin(np.pi*t)
    radius = width*(.10+.90*np.maximum(0.,np.sin(np.pi*t))**.65)
    return (1.-ease(radius*.35,radius*1.35,abs(across)))*((along > 0) & (along < 1))


def body_wash(source, sex):
    glb = GLB(PEOPLE/f"hc/base/base_{sex}.glb")
    _, part, faces = next(glb.parts())
    xyz, normals, mask = surface_map(part,faces,source.shape[0],pad=9)
    names, positions = glb.bind()
    joint = dict(zip(names,positions))
    out = source.copy()
    p, n = xyz[mask], normals[mask]
    x, y, z = p.T
    _, ny, nz = n.T
    ax = abs(x)
    elbow, wrist, shoulder = [joint[k+"_l"] for k in ("lowerarm","hand","upperarm")]
    knee, ankle, hip = [joint[k+"_l"] for k in ("calf","foot","thigh")]
    warm = np.zeros(len(x))
    cool = np.zeros(len(x))
    ochre = np.zeros(len(x))
    # Upper and lower arm wrap: angle zero is the visible front of the arm.
    a = np.arctan2(y-elbow[1],z-elbow[2])
    arm = (ax > shoulder[0]*.78) & (abs(y-elbow[1]) < .16)
    u = (ax-shoulder[0])/(elbow[0]-shoulder[0])
    warm += arm*(.76*capsule(u,a,(-.09,.60),(.50,1.18),.15,-.1) +
                 .82*capsule(u,a,(.19,.12),(.90,.37),.19,.17))
    cool += arm*(.65*capsule(u,a,(.07,-.20),(.85,-.56),.22,.13) +
                 .68*capsule(u,a,(.77,-.80),(1.05,-.10),.12,-.07))
    u = (ax-elbow[0])/(wrist[0]-elbow[0])
    warm += arm*(.88*capsule(u,a,(.02,.54),(.87,.86),.14,.20) +
                 .57*capsule(u,a,(.14,.20),(.95,.44),.10,.18))
    cool += arm*(.72*capsule(u,a,(.11,-.07),(.86,.21),.13,.14) +
                 .60*capsule(u,a,(.04,-.96),(.69,-.61),.14,.19))
    ochre += arm*.55*np.exp(-((u-.04)/.16)**2)*ease(.05,.70,-nz)
    # Back of the hands, finger tendons and the paired warm joint planes.
    for finger in ("index","middle","ring","pinky","thumb"):
        base = joint.get(finger+"_01_l")
        tip = joint.get(finger+"_03_l")
        if base is None or tip is None:
            continue
        top = ease(.04,.67,ny)*(abs(y-wrist[1]) < .09)
        start = (wrist[0]+.015, wrist[2]+(base[2]-wrist[2])*.34)
        end = (base[0],base[2])
        warm += top*.73*capsule(ax,z,start,end,.0058,.0018)
        warm += top*.66*capsule(ax,z,(base[0]+.002,base[2]),(tip[0],tip[2]),.0038)
        cool += top*.60*capsule(ax,z,(base[0]-.007,base[2]-.008),(base[0]+.009,base[2]+.006),.0031)
        ochre += top*.58*np.exp(-((ax-base[0])/.013)**2-((z-base[2])/.009)**2)
    # The shin crest, kneecap and the outside of the calf, in the bind pose.
    angle = np.arctan2(ax-knee[0],z-knee[2])
    leg = (y < hip[1]-.02) & (ax < .28)
    h = (y-ankle[1])/(knee[1]-ankle[1])
    warm += leg*(.88*capsule(h,angle,(.16,.19),(.95,.16),.14,.09) +
                 .52*capsule(h,angle,(.34,1.13),(.83,1.38),.17,.17))
    cool += leg*.84*capsule(h,angle,(.21,.56),(.91,.42),.17,.12)
    ochre += leg*.62*np.exp(-((h-1.)/.11)**2)*ease(.25,.78,nz)
    h = (y-knee[1])/(hip[1]-knee[1])
    warm += leg*.69*capsule(h,angle,(.11,.22),(.87,.64),.25,-.16)
    cool += leg*.61*capsule(h,angle,(.10,-.33),(.76,-.54),.18,-.12)
    # Sloped clavicle planes tie torso and neck into the painted face.
    neck = joint["neck_01"]
    collar = (y > neck[1]-.16) & (ax < shoulder[0]+.03)
    front = collar*ease(-.02,.68,nz)
    v = y-neck[1]
    warm += front*.83*capsule(ax,v,(.018,-.073),(shoulder[0]*.89,-.046),.008,.007)
    cool += front*.70*capsule(ax,v,(.018,-.087),(shoulder[0]*.88,-.059),.009,.008)
    warm += front*.54*capsule(ax,v,(.022,-.012),(.053,.081),.0058,.003)
    # Underpainting is multiplicative so dark complexions retain chroma.
    rgb = out[mask].astype(float)/255.
    rgb *= 1.-np.minimum(cool,1.)[:,None]*np.array([.15,.20,.09])
    rgb += np.minimum(warm,1.)[:,None]*(1.-rgb)*np.array([.155,.109,.063])
    rgb *= 1.+np.minimum(ochre,1.)[:,None]*np.array([.046,-.036,-.064])
    out[mask] = np.uint8(np.clip(rgb,0,1)*255)
    return out
