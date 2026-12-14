"""Generate exposed rock and clay for the editable early extraction sites.
blender -b --factory-startup --python-exit-code 1 --python tools/build_early_banks.py -- ../early-art
"""
from pathlib import Path
import math
import sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_early_town as kit
from build_early_town import V, X, Y, Z, face, U, rng, cos, sin, tau

def flake(at,size,tile,n=7):
    """Split rock with an uneven weathered shoulder and an inclined cut face."""
    p=V(at)
    w,h,d=size
    n=5 if kit.far else n
    phi=U(0,tau)
    base=[];ledge=[];cap=[]
    lean=U(-.15,.15)
    for i in range(n):
        angle=phi+(i+U(-.17,.17))*tau/n
        v=V((cos(angle)*w*U(.43,.58),0,sin(angle)*d*U(.43,.58)))
        base.append(p+v*.93-Y*h*.13)
        ledge.append(p+v+Y*h*(U(.46,.79)+lean*sin(angle)))
        cap.append(p+v*U(.61,.86)+Y*h*(U(.86,1.04)+lean*sin(angle)))
    top=p+Y*h*1.03
    for i in range(n):
        j=(i+1)%n
        outline=base[i]+base[j]-p*2
        if kit.far:face([base[i],base[j],cap[j],cap[i]],tile,outline)
        else:
            face([base[i],base[j],ledge[j],ledge[i]],tile,outline)
            face([ledge[i],ledge[j],cap[j],cap[i]],tile,outline+Y*.1)
        uv=lambda v:(.5+(v.x-p.x)/(1.22*w),.5+(v.z-p.z)/(1.22*d))
        tri=[top,cap[i],cap[j]]
        face(tri,tile,Y,[uv(v) for v in tri])

def ledge(clay,advanced):
    rng.seed(7931+clay*517+advanced*19)
    kit.group(('Cut' if advanced else 'Wild')+('Clay' if clay else 'Stone'))
    colors=[4,6,6,4,7] if clay else [4,5,7,6,7,6]
    w=1.61 if clay else 1.86
    h=.76 if clay else 1.3
    # A broken oval, sheared toward the back on each layer. Successive beds
    # share their vertices so bare ground cannot show through the seams.
    count=14 if kit.far else 27
    rim=[]
    for j in range(count):
        u=(j+U(-.23,.23))*tau/count
        r=U(.88,1.045)
        x=w*math.copysign(abs(cos(u))**.81,cos(u))*r
        z=math.copysign(abs(sin(u))**.79,sin(u))*r
        rim.append((x,z,U(-.054,.054)))
    previous=None
    beds=[(-.085,1.,1.),(.24,.96,.93),(.34,.95,.89),(.41,.9,.70),(.67,.87,.61),(.71,.85,.58),(.77,.77,.41),(.96,.72,.34),(1.,.69,.31)]
    if not advanced:beds=[(y,r,.52*p+.46*r) for y,r,p in beds]
    if kit.far:beds=[beds[k] for k in (0,3,6,8)]
    for level,(rise,rx,rz) in enumerate(beds):
        points=[]
        for x,z,d in rim:
            displacement=-.28*rise
            jitter=d*.6+U(-.024,.024)
            points.append(V(((rx+jitter)*x-.09*rise, (rise*(1.-abs(x/w)**3*.29-.13*x/w)+d+U(-.014,.014))*h,displacement+z*(rz if z>0 else rx*.95)+jitter)))
        if previous:
            tile=([4,7,6,4,7,6,6,13] if clay else [5,4,6,7,5,4,7,6])[level-1]
            for j in range(count):
                k=(j+1)%count
                a,b,c,d=previous[j],previous[k],points[k],points[j]
                u0=j%4*.25;u1=u0+.25
                face([a,b,c,d],tile,(c+d)*.5-Y*.82*h*rise+Y*.19+Z*rise*.3,[(u0,.09),(u1,.07),(u1,.62),(u0,.65)])
        previous=points
    top=V((-.13,h*1.03,-.39))
    for j in range(count):
        tri=[top,previous[j],previous[(j+1)%count]]
        face(tri,13 if clay else 7,Y,[(.5+v.x/(w*1.81),.55+v.z*.36) for v in tri])
    # Quarry spalls are irregular. Clay has thinner curving shelves with a
    # grassy lip. The Bronze Age working face has wider, cleaner steps.
    for i in range(6 if kit.far else 11):
        u=(i+.48)/(6 if kit.far else 11)
        x=(u*2-1)*w
        z=.57-.67*(x/w)**2+U(-.21,.17)
        if advanced and abs(x)<.76:z-=.1
        span=U(.48,.93)
        ht=U(.27,.64)*h
        if clay:ht*=.57
        flake((x,-.013,z),(span,ht,span*U(.63,1.26)),rng.choice(colors))
    if kit.far:return
    for i in range(52):
        x=U(-w,w)
        z=U(.67,1.23)-.41*(x/w)**2
        d=U(.055,.29)*(1.-(z-.78)*.67)
        flake((x,.024,z),(d*U(.76,1.41),d*U(.27,.89),d),rng.choice(colors),5)
    for j in range(18 if clay else 7):
        idx=rng.randrange(count//2+2,count-1)
        root=previous[idx].lerp(top,U(.09,.43))-Y*.021
        for i in range(5):
            angle=U(0,tau)
            forward=X*cos(angle)+Z*sin(angle)
            side=forward.cross(Y)*.023
            base=root+forward*U(.0,.075)
            face([base-side,base+side,base+Y*U(.092,.23)+forward*.091],13,forward)

if __name__=='__main__':
    for kit.far in [False,True]:
        for age in [0,1]:
            for clay in [False,True]:ledge(clay,age)
    kit.make('outcrops','Kivimurd-ja-savi')
