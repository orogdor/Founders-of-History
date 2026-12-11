"""Paint folds, worn edges and material swatches for the shared wardrobe atlas.

Each plate has separate dark paint, light paint and accent channels. The same
plate can therefore be overdyed by the player. Tapered bands are drawn by cut,
starting at actual sources of tension such as sleeves, the waist and knees.
"""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from portrait_pigment import ribbon

CELL=256
S=CELL
ATLAS=Path("assets/painted/people/costume_brushwork.png")


class Plate:
    def __init__(self):
        self.layers=[Image.new("L",(S,S)) for _ in range(3)]
        self.draw=[ImageDraw.Draw(im) for im in self.layers]

    def band(self,points,width,shadow=160,light=148,edge=40,offset=(.013,-.012)):
        p=np.array(points)*S
        ribbon(self.draw[0],p,width*S,shadow,.03)
        if light:
            q=p+np.array(offset)*S
            ribbon(self.draw[1],q,width*S*.48,light,.03)
        if edge:
            q=p+np.array(offset)*S*1.22
            ribbon(self.draw[2],q,width*S*.14,edge,.035)

    def fold(self,x,y,xx,yy,curve=0.,w=.06,power=1.,offset=(.016,-.013)):
        dx=xx-x;dy=yy-y
        self.band([(x,y),(x+.25*dx+curve,y+.34*dy),(x+.7*dx+curve,yy-.24*dy),(xx,yy)],
                  w,int(188*power),int(177*power),int(72*power),offset)

    def mirror_fold(self,x,y,xx,yy,curve=0.,w=.06,power=1.):
        self.fold(x,y,xx,yy,curve,w,power)
        self.fold(1-x,y+.024,1-xx,yy-.025,-curve,w*.90,power*.85,(-.012,-.015))

    def image(self):
        channels=[]
        for i,layer in enumerate(self.layers):
            soft=layer.filter(ImageFilter.GaussianBlur(2.8 if i==0 else 1.65))
            channels.append(Image.blend(layer,soft,.72))
        return Image.merge("RGB",channels)


def upper(p):
    p.mirror_fold(-.11,.115,.39,.39,-.07,.102,.88)
    p.mirror_fold(.02,.23,.40,.48,-.01,.058,.71)
    p.mirror_fold(.03,.46,.32,.61,-.015,.082,.85)
    p.fold(.13,.73,.60,.61,.09,.062,.76)
    p.fold(.77,.68,.59,.79,.015,.065,.63)
    p.fold(.16,.88,.47,.77,.03,.067,.75)
    p.fold(.75,.79,.91,1.05,-.055,.084,.89)


def skirt(p,start=.48):
    for i,(root,foot) in enumerate([(0.12,-.07),(.28,.11),(.39,.30),(.55,.53),(.66,.77),(.79,1.03)]):
        p.fold(root,start+(i%3)*.035,foot,1.04-(i%2)*.025,(-1)**i*.025,
               [.090,.080,.110,.064,.105,.094][i],.79+.15*(i%2),(.023,-.003))
    p.fold(.07,.77,.27,.68,.015,.04,.48)


def plate(index):
    p=Plate()
    if index==0:return p.image()
    if index in (1,9,15):
        upper(p)
        if index==9:
            p.mirror_fold(.05,.14,.33,.32,-.035,.10,.9)
        elif index==15:
            p.fold(.21,.02,.47,.28,.04,.035,.68)
            p.fold(.79,.03,.54,.31,-.02,.04,.78)
    if index==2:
        p.mirror_fold(.04,.11,.44,.28,.012,.073,.82)
        p.mirror_fold(.05,.31,.47,.38,-.01,.046,.74)
        skirt(p,.39)
    if index==3:
        for i,(start,end) in enumerate([(.18,-.21),(.28,.03),(.39,.19),(.50,.39),(.65,.73),(.73,1.12)]):
            p.fold(start,.02+(i%3)*.024,end,1.07-(i%2)*.08,-.055+i*.015,.105-(i%2)*.032,.85)
        p.fold(.05,.30,.57,.10,.13,.076,.76)
    if index==4:
        p.mirror_fold(.06,.05,.42,.23,-.025,.080,1.)
        p.mirror_fold(.11,.38,.35,.47,-.035,.082,.9)
        p.mirror_fold(.08,.51,.40,.57,.04,.070,.82)
        p.mirror_fold(.14,.66,.32,.58,-.095,.052,.75)
        p.mirror_fold(.06,.87,.40,.76,.045,.080,.76)
        p.mirror_fold(.19,.96,.39,.88,.018,.055,.7)
    if index==5:
        p.mirror_fold(.02,.08,.23,.37,-.035,.076,.84)
        p.fold(.06,.55,.49,.42,-.017,.072,.63)
        skirt(p,.53)
    if index==6:
        p.mirror_fold(.06,.16,.41,.30,-.015,.067,.82)
        p.mirror_fold(.12,.40,.47,.55,.004,.09,.89)
        p.mirror_fold(.04,.61,.43,.70,-.06,.067,.8)
        p.band([(.06,.85),(.26,.64),(.71,.63),(.94,.82)],.046,143,158,105)
    if index==7:
        for y in (.16,.81):
            p.band([(-.06,y),(.25,y+.05),(.71,y-.055),(1.05,y)],.055,148,175,131)
        for x,y in [(.10,.52),(.38,.34),(.65,.63),(.72,.42)]:
            p.fold(x,y,x+.095,y-.08,.018,.019,.78)
    if index==8:
        for x,xx in [(.31,-.12),(.39,.13),(.47,.35),(.55,.71),(.64,.99)]:
            p.fold(x,.025,xx,.90,-.025,.082,.8)
        p.band([(-.04,.84),(.22,.74),(.70,.80),(1.06,.76)],.058,156,167,90)
    if index in (10,11,13):
        if index==11:
            p.band([(.41,-.04),(.35,.25),(.25,.55),(.12,.69)],.16,165,208,110,(-.04,0))
            p.band([(.53,-.01),(.65,.20),(.81,.40),(.91,.67)],.10,119,145,66)
            p.band([(-.02,.72),(.22,.62),(.72,.58),(1.02,.69)],.061,211,228,190,(.001,-.017))
        else:
            p.mirror_fold(-.10,.10,.43,.39,-.04,.16,.90)
            p.mirror_fold(-.05,.72,.47,.88,.07,.095,.85)
            p.fold(.26,.66,.65,.27,.07,.16,.74)
    if index==12:
        for row in range(5):
            for col in range(7):
                x=(col-.5+.5*(row%2))/6.;y=(row-.2)/5.
                p.fold(x,y,x+.065*math.sin(1.+col),y+.21,.018,.060,.65+(.13*((col+row)%3)))
    if index==14:
        for i in range(5):
            y=.10+i*.18
            p.fold(-.10,y+.05,.78 if i%2 else .59,y+.21,-.055,.10,.79)
            p.fold(.23,y+.23,1.07,y+.085,.05,.064,.68)
    return p.image()


def reverse_plate(kind):
    """Back panels hang from a yoke, a hood, a belt or an armour strap."""
    p=Plate()
    if kind in (0,1,2,7):
        # Shoulder blades turn into the armhole. A centre-back dart gives
        # the waist a different pattern of tension from the button side.
        p.mirror_fold(-.05,.14,.40,.32,-.02,.087,.83)
        p.mirror_fold(.02,.33,.32,.49,-.025,.060,.76)
        p.band([(.50,.07),(.49,.26),(.53,.43),(.51,.58)],.045,117,86,37,(.017,0))
    if kind==0:
        p.fold(.04,.77,.48,.56,.06,.076,.78)
        p.fold(.93,.68,.59,.78,-.03,.073,.77)
        p.fold(.10,.91,.62,.78,.08,.063,.76)
    elif kind==1:
        skirt(p,.47)
    elif kind==2:
        for i in range(5):
            x=.32+i*.091
            p.fold(x,.18+(i%2)*.025,x+(x-.5)*1.9,1.04,-.04+i*.016,.105-i%2*.035,.91)
        p.band([(.01,.18),(.25,.34),(.68,.35),(.97,.17)],.055,104,121,43)
    elif kind==3:
        p.mirror_fold(.06,.14,.38,.26,-.04,.061,.70)
        p.mirror_fold(.10,.38,.44,.49,-.08,.12,.87)
        p.mirror_fold(.12,.59,.37,.53,.065,.09,.83)
        p.mirror_fold(.11,.87,.41,.83,.03,.063,.73)
    elif kind==4:
        # The steel backplate turns over the shoulder and flares at the waist.
        p.mirror_fold(.09,.07,.29,.45,.05,.152,.83)
        p.band([(.50,.12),(.45,.32),(.47,.67),(.50,.80)],.075,173,179,93)
        p.band([(-.06,.71),(.21,.60),(.68,.62),(1.05,.72)],.075,178,180,118)
        p.band([(-.04,.83),(.25,.76),(.75,.77),(1.03,.86)],.039,146,153,95)
    elif kind==5:
        for x in (.12,.34,.49,.65,.82):
            p.fold(.5+(x-.5)*.49,.07,x,.89,-.035,.10,.77)
        p.band([(-.05,.83),(.19,.74),(.70,.77),(1.05,.86)],.055,151,154,89)
    elif kind==6:
        p.mirror_fold(.08,.47,.42,.52,-.04,.097,.89)
        p.mirror_fold(.12,.59,.39,.62,-.015,.072,.77)
        p.mirror_fold(.12,.73,.43,.69,.055,.061,.75)
    elif kind==7:
        p.band([(-.04,.22),(.27,.20),(.66,.27),(1.04,.21)],.041,145,131,85)
        p.mirror_fold(.38,.25,.23,.79,-.08,.056,.77)
        p.fold(.53,.47,.52,1.02,-.018,.070,.73)
        p.fold(.04,.78,.39,.65,.07,.062,.77)
    return p.image()


def surface(kind):
    rng=np.random.default_rng(9541+kind)
    base=Image.new("RGB",(S,S),(128,0,120))
    d=ImageDraw.Draw(base)
    # Draw across the boundaries of this square to make the stroke field tile.
    for i in range([170,210,95,220,70,120,168,96][kind]):
        x,y=rng.uniform(0,S,2)
        theta=rng.normal([-.40,.06,-.72,1.43,-.29,-.44,-.91,.61][kind],[.25,.13,.45,.17,.14,.10,.15,.25][kind])
        length=rng.uniform(9.,39.)*(1.55 if kind in (3,4,5) else 1.)
        dx,dy=length*math.cos(theta),length*math.sin(theta)
        width=rng.uniform(1.3,[7.,4.,5.,8.,5.5,6.7,4.2,5.][kind])
        pigment=int(rng.choice([79,96,109,142,156,178]));glint=int(rng.uniform(48,142)) if pigment>135 else 0
        points=np.array([[x,y],[x+dx*.32-dy*.1,y+dy*.32],[x+dx*.65,y+dy*.65+dx*.055],[x+dx,y+dy]])
        for sx in (-S,0,S):
            for sy in (-S,0,S):
                q=points+[sx,sy]
                if q[:,0].max() < -6 or q[:,0].min()>S+6 or q[:,1].max() < -6 or q[:,1].min()>S+6:continue
                ribbon(d,q,width,(pigment,glint,int(np.clip(134+1.5*(pigment-128),0,255))))
    return base


def construction_ink(kind):
    """The unused blue channel of the brush grounds carries construction.

    A pair of rows repeats continuously. Links have an over/under crossing;
    the padded lozenge has a softer welt and isolated running stitches.
    """
    y,x=(np.indices((S,S))+.5)/S
    def transition(a,b,t):
        t=np.clip((t-a)/(b-a),0,1)
        return t*t*(3.-2.*t)
    if kind==0:
        a=(x+y)%1.;b=(x-y)%1.
        distance=np.minimum(abs(a-.5),abs(b-.5))
        bulge=transition(.025,.34,distance)
        seam=np.exp(-(distance/.029)**2)
        ridge=np.exp(-((distance-.092)/.055)**2)
        lit=.5+.5*np.cos((a+b)*np.pi*2.-.42)
        stitch=(np.cos((x-y)*np.pi*12.)>.12)*np.exp(-((a-.50)/.018)**2)
        stitch+=(np.cos((x+y)*np.pi*12.)>.28)*np.exp(-((b-.50)/.018)**2)
        value=.40+.27*bulge+.13*ridge*(.28+.72*lit)-.24*seam+.22*stitch
    elif kind==1:
        value=np.full_like(x,.075)
        for row in range(-1,4):
            for col in range(-1,4):
                dx=x*2.-col-.5*(row%2)
                dy=(y*2.-row)*.52
                skew=1. if row%2 else -1.
                oval_x=dx+skew*dy*.26;oval_y=dy*1.12
                r=np.hypot(oval_x,oval_y);angle=np.arctan2(oval_y,oval_x)
                wire=1.-transition(.052,.109,abs(r-.455))
                crest=np.exp(-((r-.447)/.052)**2)*(.20+.80*np.maximum(0.,np.cos(angle+1.55))**1.5)
                # Repaint the continuous top section last so neighbouring
                # rings have a visible underpass, even on a small sleeve.
                tone=.34+.32*(1.-abs(r-.455)/.12).clip(0,1)+.36*crest
                value=value*(1.-wire)+tone*wire
    elif kind==2:
        value=np.full_like(x,.34)
        for row in range(-2,3):
            dx=((x*2.+.5*(row%2))%1.-.5)*1.8
            v=y*2.-row
            bottom=.39+.56*np.sqrt(np.maximum(0.,1.-dx*dx))
            scale=(v>-.04)&(v<bottom)
            dome=.14*np.clip(1.-dx*dx,0,1)
            rim=.27*np.exp(-((v-bottom+.07)/.048)**2)
            value=np.where(scale,.43+dome+.08*(1.-v)-.13*dx+rim,value)
    elif kind==3:
        row=np.floor(y*2)
        u=(x*2.+.5*(row%2))%1.;v=(y*2.)%1.
        edge=np.minimum(np.minimum(u,1.-u),np.minimum(v,1.-v)*2.8)
        border=transition(.022,.095,edge)
        value=.23+border*(.34+.20*(1.-u)+.09*(1.-v))
        for hole in (.32,.68):
            dot=np.hypot(u-hole,(v-.21)*2.3)
            value-=.37*np.exp(-(dot/.074)**2)
        value+=.24*np.exp(-((v-(.20+.095*(u-.5)))/.021)**2)*transition(.28,.34,u)*(1.-transition(.66,.72,u))
    else:
        # Broad, tileable handling marks for wear. An authored ground replaces
        # two live multi-octave noise evaluations on every garment pixel.
        from scipy.ndimage import gaussian_filter
        rng=np.random.default_rng(21611+kind)
        seed=rng.normal(size=(S,S));value=np.full_like(x,.50)
        for radius,weight in [(21.,.12),(7.5,.071),(2.3,.047)]:
            wash=gaussian_filter(seed,radius,mode="wrap")
            value+=weight*(wash-wash.mean())/max(.001,wash.std())
    return np.uint8(np.clip(value,0,1)*255)


def build():
    atlas=np.zeros((CELL*8,CELL*4,3),np.uint8)
    for i in range(32):
        img=np.asarray(plate(i) if i<16 else (surface(i-16) if i<24 else reverse_plate(i-24)))
        if 16<=i<24:
            img=img.copy()
            img[:,:,2]=construction_ink(i-16)
        y,x=divmod(i,4)
        atlas[y*CELL:(y+1)*CELL,x*CELL:(x+1)*CELL]=img
    Image.fromarray(atlas).save(ATLAS,optimize=True)


if __name__=="__main__":build()
