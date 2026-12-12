"""Tileable RGB and displacement pairs for Founders of History.

Usage: python tools/envelope/coverings.py OUTPUT
The same analytic butt joints, raised seams and hand-tool marks are used
for the pigment and the displacement. No imported imagery. Requires numpy,
Pillow and Python 3.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
Y,X = (np.indices((N,N))+.5)/N
TAU = np.pi*2
rng = np.random.default_rng(128624)


def noise(nx,ny):
    # Wrap the coarse lattice at all four edges before interpolation.
    values = rng.standard_normal((ny,nx))
    ix,iy = (X*nx).astype(int),(Y*ny).astype(int)
    a,b = X*nx-ix,Y*ny-iy
    a,b = a*a*(3-2*a),b*b*(3-2*b)
    upper = values[iy,ix]*(1-a)+values[iy,(ix+1)%nx]*a
    lower = values[(iy+1)%ny,ix]*(1-a)+values[(iy+1)%ny,(ix+1)%nx]*a
    return (1-b)*upper+b*lower


def rgb(code):
    return np.array(list(bytes.fromhex(code)),dtype=float)


def ease(a,b,v):
    t = np.clip((v-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def mix(a,b,t):
    return a+(b-a)*t


def paint(code,light):
    return rgb(code)*light[...,None]


def lay(out,name,tint,h,edge=.46):
    # A consistent grazing key light keeps the joints readable even when
    # the runtime fades out the height pass in distant districts.
    h = np.clip(h,.025,.97)
    slope = (np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.47
    slope += (np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.76
    fleck = .55*noise(171,96)+.25*noise(34,28)+.34*noise(N,N)
    light = 1.+edge*slope+.052*fleck
    tint = tint*light[...,None]+noise(12,9)[...,None]*[2,0,-2.8]
    Image.fromarray(np.uint8(np.clip(tint,0.,255.))).save(out/(name+'.png'))
    Image.fromarray(np.uint8(h*255.)).save(out/(name+'_height.png'))


def bond(nx,ny,shift=.5,jitter=.005):
    y = (Y+jitter*noise(6,6))*ny
    iy = np.floor(y).astype(int)
    x = (X+jitter*.5*noise(5,5))*nx + shift*(iy%2)
    ix = np.floor(x).astype(int)
    tile = rng.uniform(-1.,1.,(ny,nx))[iy%ny,ix%nx]
    return x%1.,y%1.,tile


def taper(u,v,power=5):
    return ((np.abs(u*2-1.))**power+(np.abs(v*2-1.))**power)**(1/power)


def adobe(out):
    # Broad sun-dried bricks. Raised rounded cores separated by shallow,
    # irregular mud joints and interrupted by islands of eroded plaster.
    u,v,clay = bond(5,10,.5,.0067)
    pits = np.clip(-1.-noise(58,45),0,1)
    cuts = taper(u,v,7)+.031*noise(58,40)
    body = 1.-ease(.81,1.,cuts)
    brush = noise(26,14)*.044+noise(103,21)*.031
    raw = paint('c78a58',.98+.102*clay+.15*(v-.5)+brush)
    mud = paint('916043',.95+brush)
    h = .217+.37*body+.109*clay*body+brush-.09*pits
    render = ease(.82,1.51,noise(4,4)+noise(17,17)*.23+noise(57,58)*.135)
    col = mix(mud,raw,body[...,None])
    col = mix(col,paint('ddb082',.97+brush),render[...,None])
    lay(out,'adobe',col,mix(h,.71+brush,render),.43)


def masonry(out):
    u,v,heat = bond(7,18,.5,.0014)
    chips = noise(66,72)
    r = taper(u,v,12)+.02*chips
    joint = ease(.78,1.0,r)
    mortar = paint("b3987b",1.+.045*chips)
    brick = paint("a14f39",1.+.185*heat+.046*noise(58,55))
    col = mix(brick,mortar,joint[...,None])
    height = .16+(.55+.065*heat)*(1.-joint)+.044*chips
    lay(out,'kiln',col,height,.37)


def weathered_board(out):
    v = (Y*10+.04*noise(4,6))%1.
    enamel = noise(7,83)
    brush = .036*noise(21,152)+.03*enamel+.025*noise(9,43)
    lifted = ease(.015,.13,v)
    chip = ease(.62,1.6,noise(18,124)+.4*noise(55,39))
    pigment = mix(paint('e4d7ba',.93+brush),paint('bd936c',.97+brush),chip[...,None]*.6)
    lay(out,'clapboard',pigment*(.49+.51*lifted)[...,None],.14+.59*v+brush-.09*chip,.43)


def scales(out,name,code,nx,ny,wood):
    u,v,age = bond(nx,ny,.5,.0029 if wood else .0012)
    wave = .009*noise(34,7)
    butt = np.abs(u-.5)*2.
    # Split boards have irregular tips and grain down the fall. Slate is
    # dressed along both arrises and loses a small triangular corner.
    tip = np.maximum(0.,butt-.74)*(.21 if wood else .34)
    tip += .018*(1.+age) + wave
    surface = 1-ease(.965,1.001,v+tip)
    seam = 1.-ease(.903,1.,butt+wave)
    lip = ease(.009,.17,v)
    grain = noise(149,19)*.055+noise(51,7)*.043 if wood else noise(41,36)*.034+noise(38,106)*.037
    split = ease(1.34,2.,noise(187,16))*ease(.42,.93,v) if wood else 0.
    h = .099 + (.34+.34*v+.061*age+grain-.15*split)*seam*surface
    tint = paint(code,.86+.13*age+.14*v+grain-.129*split)
    lichen = ease(.83,1.61,noise(8,9)+.32*noise(64,58))
    tint = mix(tint,paint("a59353",.8+grain),lichen[...,None]*.22)
    shadow = .45+.55*seam*surface*(.60+.40*lip)
    lay(out,name,tint*shadow[...,None],h,.41)


def earth(out):
    dust = noise(9,14)*.055+noise(38,86)*.032+noise(98,41)*.034
    grooves = .038*noise(9,87)
    pebble = ease(1.35,1.95,noise(116,113))
    lay(out,'rammed',paint('bc8653',1.+dust+grooves+.09*pebble),
        .49+dust+grooves+.254*pebble,.25)


def plank(out):
    u = X*9.+.013*noise(11,5)
    seed = rng.uniform(-1.,1.,9)[np.floor(u).astype(int)%9]
    x = u%1.
    grain = .04*noise(184,19)+.034*noise(71,5)
    groove = ease(.025,.079,x)*(1.-ease(.954,.996,x))
    lay(out,'boarding',paint('906343',(.96+seed*.12+grain)*(.46+.54*groove)),
        .12+(.49+grain+seed*.092)*groove,.45)


def seam_roof(out):
    # Lead-grey standing seams and folded ridges, not corrugated siding.
    u=(X*5.)%1.
    seam=1.-ease(.01,.055,np.minimum(u,1.-u))
    weather=noise(52,6)*.025+.027*noise(9,3)
    lay(out,'standing',paint('55717a',1.+weather+seam*.11),
        .23+.63*seam+weather,.66)


def pantile(out):
    u,v,firing = bond(8,7,0.,.0009)
    barrel = (.5+.5*np.cos(TAU*u))**1.65
    height = .10 + barrel*.55 + v*.268 + .024*noise(72,52)
    colour = .84+.22*barrel+.103*firing+.034*noise(25,38)
    colour *= .46+.54*ease(.0,.13,v)
    lay(out,'channel',paint('b55330',colour),height,.57)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    folder=parser.parse_args().output
    folder.mkdir(parents=True,exist_ok=True)
    adobe(folder)
    masonry(folder)
    weathered_board(folder)
    scales(folder,'slate','586371',8,8,False)
    scales(folder,'shakes','a57649',10,7,True)
    scales(folder,'split','877041',9,7,True)
    earth(folder)
    plank(folder)
    seam_roof(folder)
    pantile(folder)
