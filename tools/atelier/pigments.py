"""Paint the original timber, pots, cloth and inlay atlas for Blender and Godot.

Every piece uses one atlas. Reserve the last three rows for matching sets of
fabrics, glaze and lacquer, so a change of dye needs no new texture or mesh.
"""
from math import cos, sin, pi
from random import Random

import numpy as np
if '--reuse' not in __import__('sys').argv:
    from PIL import Image, ImageDraw

CELL = 256
GUTTER = 8
SPAN = CELL - GUTTER * 2
SWATCHES = """
oak cedar walnut ash smoked lime cherry birch
bronze iron hide limestone maize wicker rush ember
bark straw linen wool fur parchment book rice
coal glaze clay slip honey stone loaf moss
copper jade ivory carving oakend slate glass leaf
""".split()
DYES = "felt silk vine brocade stripe jar paint border".split()
# Background, shadow, edging, countercolour, highlight.
PALETTES = [
    ('a14230', '632638', 'edb55f', '397276', 'ffe6ab'),
    ('277378', '143f50', 'e2ae53', 'a7442e', 'fdf1be'),
    ('c18236', '814829', 'f5d490', '27646a', 'ffedbc')
]
SWATCHES.extend(k + str(i) for i in range(3) for k in DYES)
TILE = {name: divmod(i, 8) for i, name in enumerate(SWATCHES)}


def uv(name, u, v):
    row, col = TILE[name]
    return ((col * CELL + GUTTER + SPAN * u) / (8 * CELL),
            (row * CELL + GUTTER + SPAN * v) / (8 * CELL))


def rgb(s):
    return tuple(bytes.fromhex(s))


def col(s):
    return np.array(rgb(s), dtype=float)


def blend(a, b, amount):
    t = np.clip(amount, 0., 1.)[..., None]
    return a * (1. - t) + b * t


def noise(rng, w, h):
    p = Image.fromarray(rng.normal(0., 1., (h, w)).astype('float32'))
    return np.asarray(p.resize((SPAN, SPAN), Image.Resampling.BICUBIC))


y, x = np.mgrid[0:SPAN, 0:SPAN] / (SPAN - 1.)
edge = np.minimum.reduce([x, y, 1 - x, 1 - y])
tau = 2 * pi


def timber(r, p, q, count):
    # Draw growth lines that bend around a pair of eyes instead of uniform stripes.
    u = x + .012 * np.sin(y * 6 + x * 14)
    v = y + .028 * np.sin(7 * x + 3 * y) + noise(r, 4, 6) * .007
    pores = np.zeros_like(y)
    for sx, sy, width in [(r.uniform(.12, .48), .32, .14), (r.uniform(.6, .93), .76, .09)]:
        dx = (u - sx) / width
        dy = (y - sy) / (width * .53)
        dist = np.hypot(dx, dy)
        v -= (y - sy) * np.exp(-dist * dist * .26) * 1.32
        pores += ((np.cos(dist * 12) + .5) * .32 * np.exp(-dist * .82)
                  + np.exp(-dist * dist * 5.) * .62)
    g = (v + .006 * np.sin(28 * y + 5 * x)) * tau * count
    stroke = np.sin(g) * .5 + .5
    grain = (.51 + .19 * np.sin(g * .33) - stroke ** 8 * .27
             + (.5 + .5 * np.sin(g - .77)) ** 9 * .19 - pores
             + noise(r, 5, 65) * .076 + noise(r, 3, 18) * .082)
    return blend(col(p), col(q), grain)


def osier(r, kind):
    # Woven bands have separate rounded faces, cast shadows and split canes.
    weft = y * (18 if kind == 'wicker' else 24) + .065 * noise(r, 5, 10)
    warp = x * (13 if kind == 'wicker' else 20) + .078 * noise(r, 10, 4)
    cross = ((np.floor(weft) + np.floor(warp)) % 2 == 0)
    a, b = weft % 1., warp % 1.
    band = np.where(cross, a, b)
    touch = np.where(cross, b, a)
    value = (.36 + .38 * np.sin(band * pi) + .10 * np.sin(band * tau)
             - .37 * (band < .1) + .08 * np.sin(touch * pi) + .045 * np.sin(band * 27.)
             + .07 * noise(r, 12, 16))
    return blend(col('593126' if kind == 'wicker' else '755235'),
                 col('daa15a' if kind == 'wicker' else 'ead6a1'), value)


def textile(a, weave):
    # Chunky weft at reading distance, short broken threads at close range.
    top = 1. + .025 * np.cos(x * tau * 78) + .036 * np.sin(y * tau * 53.)
    return a * (top + weave * .024)[..., None]


def scumble(r, name):
    patch = noise(r, 4, 5) * .037 + noise(r, 12, 13) * .025
    dry = noise(r, 14, 70) * .013 + noise(r, 220, 202) * .009
    return (patch + dry) * (1.55 if name in ['stone', 'ember', 'slate', 'loaf'] else 1.)


def base_map(r, name):
    timber_colors = {
        'oak': ('62321e', 'bf7940'), 'cedar': ('71351d', 'e0a052'),
        'walnut': ('3d211b', '88502d'), 'ash': ('9a623b', 'efd196'),
        'smoked': ('27191a', '683c29'), 'lime': ('7b8778', 'dfdabe'),
        'cherry': ('582327', 'ae5735'), 'birch': ('956d44', 'e6ad67'),
    }
    colors = dict(hide='77412a', limestone='b49875', maize='d59335',
                  ember='ff7821', linen='e5cea6', wool='b48761',
                  rice='e4ca8e', fur='b37a46', parchment='f0d7a4',
                  book='833429', coal='3b3031', glaze='326880',
                  clay='b0522c', slip='e6bc7e', honey='db8936', stone='897c6d',
                  loaf='d38337', moss='405833', jade='286163', ivory='f1dba3',
                  slate='465057', glass='83afba', leaf='74953f', straw='bf934d')
    if name in timber_colors:
        return timber(r, *timber_colors[name], r.integers(10, 18))
    if name in ['wicker', 'rush']:
        return osier(r, name)
    if name == 'oakend':
        radius = np.hypot((x - .35) * 1.18, y - .56) + noise(r, 6, 8) * .011
        rings = np.sin(radius * 114)
        return blend(col('5f321e'), col('d59a5b'), .58 + .2 * rings - .24 * (rings < -.88))
    if name in ['bronze', 'iron', 'copper']:
        a, b = {'bronze': ('764125','f9c865'), 'iron': ('252331','91968a'),
                'copper': ('742b24','d48845')}[name]
        streak = y + .34 * x + .01 * noise(r, 3, 4)
        return blend(col(a), col(b), .49 + .19 * np.sin(14 * streak) +
                     .28 * np.exp(-((streak - .53) * 20.) ** 2) + .067 * noise(r, 6, 22))
    if name == 'bark':
        w = y + noise(r, 3, 7) * .032
        return blend(col('33201c'), col('955d32'), .4 + .24 * np.cos(w * 73)
                     - .21 * np.cos(w * 141) + noise(r, 4, 38) * .11)
    if name == 'carving':
        return timber(r, '4c291e', 'aa693b', 14)
    if name[-1].isdigit():
        ground, dark, gold, second, cream = PALETTES[int(name[-1])]
        tone = col(ground) if name[:-1] != 'silk' else col(second)
        if name[:-1] == 'jar':
            return blend(tone, col(dark), .05 + y * y * .32 + .035 * np.sin(44 * y))
        return textile(tone, noise(r, 50, 37))
    tone = np.broadcast_to(col(colors[name]), (SPAN, SPAN, 3)).copy()
    if name in ['linen', 'wool', 'book']:
        tone = textile(tone, noise(r, 68, 51))
    if name in ['glaze', 'slip', 'clay']:
        tone *= (1. + .04 * np.sin(52 * y + np.sin(x * 7)) - .18 * y ** 3)[..., None]
    if name == 'ember':
        return blend(col('ec4720'),col('ffe16c'),np.clip(.1+1.18*y+.061*noise(r,7,5),0,1))
    if name == 'glass':
        tone += (32 * np.sin((x + y) * 7) + 32 * (np.sin((x + y) * 12) > .91))[..., None]
    if name == 'leaf':
        vein = np.abs(abs(y - .5) - ((x * 5.3) % 1.) * .48)
        tone *= (.75 + x * .26 + .15 * (vein < .025) + .23 * (abs(y - .5) < .024))[..., None]
    if name == 'loaf':
        tone = blend(col('743a21'), col('eda951'), np.sin(pi * y) ** .68)
    return tone


class Brush:
    def __init__(self, base):
        self.page = Image.fromarray(np.uint8(np.clip(base, 0, 255))).resize((768, 768))
        self.ink = ImageDraw.Draw(self.page, 'RGBA')

    def line(self, pts, paint, w=1.5, alpha=255):
        self.ink.line([(u*3, v*3) for u, v in pts], fill=(*rgb(paint), alpha),
                      width=max(1, round(3*w)), joint='curve')

    def patch(self, pts, paint, alpha=255):
        self.ink.polygon([(u*3,v*3) for u,v in pts], fill=(*rgb(paint), alpha))

    def bead(self, u, v, radius, paint):
        self.ink.ellipse(((u-radius)*3,(v-radius)*3,(u+radius)*3,(v+radius)*3), fill=rgb(paint))

    def dot(self, u, v, radius, paint):
        self.patch([(u-radius,v),(u,v-radius),(u+radius,v),(u,v+radius)], paint)

    def stripe(self, v, w, paint):
        self.line([(0,v),(256,v)], paint, w)

    def wreath(self, u, v, size, petals, dark, light):
        for i in range(petals):
            a = tau*i/petals
            def p(t, b):
                return u+size*t*cos(a+b), v+size*t*sin(a+b)
            self.patch([p(.19,0),p(.58,-.26),p(.95,0),p(.59,.25)],dark)
            self.patch([p(.25,0),p(.62,-.13),p(.89,0),p(.6,.11)],light)
        self.bead(u,v,size*.2,dark)
        self.bead(u,v,size*.116,light)

    def border(self, y0, h, dark, gold, cream, second, step=32):
        self.stripe(y0,h,dark)
        for side in [-1, 1]:
            self.stripe(y0+h*.45*side, 2, gold)
            self.stripe(y0+h*.61*side, 1.25, cream)
        for u in range(0,256,step):
            a = u+step*.5
            self.patch([(u,y0),(a,y0-.4*h),(u+step,y0),(a,y0+.4*h)],gold)
            self.dot(a,y0,h*.27,second)
            self.dot(a,y0,h*.11,cream)

    def result(self):
        return np.asarray(self.page.resize((SPAN, SPAN), Image.Resampling.LANCZOS)).astype(float)


def decorate(b, name, rng):
    if name in ['linen','wool']:
        for v in [18, 19, 26, 230, 237, 238]:
            b.stripe(v, 1.1, 'be8b59' if name == 'linen' else 'edd49d')
    if name in ['straw','fur','hide']:
        for _ in range(1350 if name!='hide' else 230):
            u,v = rng.uniform(-5.,260.), rng.uniform(-25.,265.)
            length=rng.uniform(6.,24.)
            dx=sin(u*.09+v*.025)*6.+rng.uniform(-4.,4.)
            tone=rng.choice(['fbda92','b1612a','f0a74a','623220','5a3423','f4c983'])
            b.patch([(u,v),(u+dx*.7-1.6,v+length*.58),(u+dx,v+length),
                     (u+dx*.7+1.9,v+length*.36)],tone,75 if name!='hide' else 43)
    if name == 'maize':
        for i in range(712):
            u,v=rng.uniform(-4,259),rng.uniform(-4,259)
            dx=rng.uniform(-5.,5.)
            b.line([(u,v),(u+dx,v+7)],'823c15',5.5,160)
            b.line([(u-.7,v-.6),(u-.7+dx,v+6)],rng.choice(['fcc45e','ef9e3b','ffd992']),3.4,245)
    if name == 'parchment':
        for j in range(9):
            for i in range(17):
                u=27+i*11
                v=43+j*17
                if rng.random()>.8: continue
                b.line([(u,v),(u+3,v-rng.random()*10.),(u+6,v+2),(u+10,v-4)],
                       '904037' if j==0 else '815337',1.8,170)
        b.wreath(202,211,25,8,'782820','ca4832')
    if name == 'loaf':
        for u in [40,111,190]:
            b.line([(u-20,154),(u+5,118),(u+22,108)],'9b491f',10,170)
            b.line([(u-20,150),(u+3,119),(u+21,108)],'ffdb90',7,235)
    if name in ['book','carving']:
        for n in [8,15]:
            b.line([(n,n),(256-n,n),(256-n,256-n),(n,256-n),(n,n)],'d1974c',2)
        b.wreath(128,128,65,10,'532617','e4a957')
        for u in [49,207]:
            for v in [49,207]:
                b.wreath(u,v,25,6,'572115','ce8f43')
    if not name[-1].isdigit():
        return
    ground, dark, gold, second, cream = PALETTES[int(name[-1])]
    motif=name[:-1]
    if motif == 'vine':
        for u in range(0,256,64):
            b.wreath(u+32,128,34,8,dark,gold)
            for s in [-1,1]:
                b.line([(u+32,128+s*28),(u+32,128+s*52),(u,128+s*79),
                        (u,128+s*87),(u+12,128+s*91)],gold,4)
                b.dot(u+32,128+s*74,9,cream)
        for v in [12,22,234,244]:
            b.stripe(v,4,gold)
    if motif in ['brocade','border']:
        for j in range(-1,6):
            for i in range(-1,6):
                u,v = i*64+(j%2)*32, j*48+8
                b.line([(u-32,v),(u,v-48),(u+32,v),(u,v+48),(u-32,v)],dark,2,140)
                if motif=='brocade':
                    b.wreath(u,v,17,6,dark,gold)
                else:
                    b.dot(u,v,6,gold)
        if motif=='border':
            for v in [34,222]:
                b.border(v,35,dark,gold,cream,second)
    if motif=='jar':
        b.stripe(26,37,dark)
        for v in [11,39,47,62,185,194,228]:
            b.stripe(v,4 if v!=62 else 10,gold)
        for k in range(8):
            u=k*32
            b.line([(u,139),(u+16,96),(u+32,139)],cream,5)
            b.line([(u,153),(u+16,110),(u+32,153)],gold,3)
            b.bead(u+16,165,5,dark)
            b.bead(u+16,165,2,gold)
    if motif=='stripe':
        for center in [40,216]:
            b.stripe(center,45,second)
            b.stripe(center,24,dark)
            for s in [-1,1]:
                b.stripe(center+s*17,2,cream)
                b.stripe(center+s*31,3,gold)
            for i in range(16):
                b.dot(i*16+8,center,7,gold)
        for v in range(92,173,9):
            b.line([(0,v),(256,v)],dark,1,88)
    if motif=='paint':
        for k in [6,14]:
            b.line([(k,k),(256-k,k),(256-k,256-k),(k,256-k),(k,k)],gold,3)
        for u in [50,128,206]:
            b.wreath(u,128,44 if u==128 else 32,8,dark,cream)
        for v in [40,216]:
            b.border(v,20,dark,gold,cream,second)


def paint(path):
    atlas=Image.new('RGB',(CELL*8,CELL*8))
    for k,name in enumerate(SWATCHES):
        r=np.random.default_rng(k+6539)
        b=Brush(base_map(r,name))
        decorate(b,name,Random(k+109))
        value=(1.+scumble(r,name)+.075*np.sin(y*pi)-.09*y
               -.22*np.exp(-edge*65.)+.062*np.exp(-abs(edge-.028)*107.))
        rgb8=np.uint8(np.clip(b.result()*value[...,None],0,255))
        tile=np.pad(rgb8,((GUTTER,GUTTER),(GUTTER,GUTTER),(0,0)),mode='edge')
        atlas.paste(Image.fromarray(tile),(CELL*(k%8),CELL*(k//8)))
    atlas.save(path,compress_level=8)
