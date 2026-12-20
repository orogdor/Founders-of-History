"""Build the two early periods' new, staged town assets in Blender.
Run from project root: blender -b --factory-startup --python-exit-code 1
--python tools/build_early_town.py -- <folder for packed Blender project>
For just the square towers and stair-free high curtain, run
blender -b --factory-startup --python-exit-code 1 --python tools/build_early_town.py -- --timber-forts
Lengths are game metres. Working axes match Godot (X, up, street).
"""
from pathlib import Path
import bpy,sys,math,random,struct,zlib
import numpy as np
from math import cos,sin,pi,tau,atan2,ceil
from mathutils import Vector as V, Matrix
folder=Path(__file__).resolve().parents[1]/'assets/domestic/early'
folder.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
rng=random.Random(13724)
U=rng.uniform
def pigment():
    res=512
    y,x=np.mgrid[0:res,0:res].astype('f')/res
    rng=np.random.default_rng(7633)
    def noise(w,h):
        a=rng.uniform(-1,1,(h+1,w+1))
        tx=x*w;ty=y*h
        u=tx.astype(int);v=ty.astype(int)
        fx=tx-u;fy=ty-v;fx*=fx*(3-2*fx);fy*=fy*(3-2*fy)
        return (a[v,u]*(1-fx)+a[v,u+1]*fx)*(1-fy)+(a[v+1,u]*(1-fx)+a[v+1,u+1]*fx)*fy
    def rgb(h):return np.array(list(bytes.fromhex(h)))/255.
    colors=['795034','a87140','56341f','c8a572','9f8464','746456','b9a68f','907e71',
            '204561','c96639','347068','e1c98a','c38b52','6b6433','e49b31','ffc456']
    def tile(k):
        rough=noise(4,4)*.1+noise(17,19)*.064+noise(59,55)*.084+noise(133,131)*.065+rng.normal(0,.039,x.shape)
        v=rough.copy()
        p=np.broadcast_to(rgb(colors[k]),(*x.shape,3)).copy()
        if k<3:
            # Knots and cracks bend the fibres locally.
            a=x*24+noise(5,3)*.51+noise(20,5)*.24+noise(39,7)*.09
            for u,h in [(.29,.83),(.78,.32),(.19,.12)]:
                d=np.hypot((x-u)*1.5,y-h)
                a+=(x-u)*60*np.exp(-d*d*103)
                v-=.35*np.exp(-d*d*880)
                v+=.138*np.sin(270*d)*np.exp(-d*d*320)
            v+=noise(117,6)*.124+noise(28,4)*.12+noise(290,35)*.065
            v-=.24*abs(np.cos(pi*a))**14+.27*((np.abs(np.cos(a*pi*.38))>.992)&(noise(43,7)>-.06))
            v+=.07*(y-.16)
        elif k==3:
            v+=.23*np.sin(128*y+36*x+noise(6,5))+.093*np.cos(518*y+140*x)
        elif k<8:
            v+=noise(6,6)*.12+noise(49,31)*.135+noise(127,136)*.09
            h=noise(5,4)+noise(15,9)*.18+noise(56,46)*.06
            v-=.22*np.exp(-h*h*1200)
            v+=.053*np.sin(y*60+noise(4,3)*7)
            v-=np.exp(-np.minimum.reduce([x,y,1-x,1-y])*18)*.24
            p[:,:,2]+=noise(4,3)*.037
        elif k in [8,9,10,11]:
            if k!=8:
                xx=x+.004*noise(17,11);yy=y+.008*noise(9,8)
                pat=np.abs(abs(((xx*3) % 1)-.5)*1.17+.21-yy)
                border=(abs(abs(yy-.5)-.38)<.018)|(abs(abs(yy-.5)-.34)<.008)
                pattern=border|((pat<.044)&(abs(yy-.5)<.292))|(np.hypot((xx*3%1)-.5,yy-.596)<.047)
                p[pattern]=rgb('ecd89d' if k!=11 else '934525')
            v+=.05*np.sin(x*732)+.073*np.sin(y*519)+noise(94,8)*.121
        elif k==12:
            v+=noise(49,3)*.28+np.sin(x*231+noise(24,7)*2.)*.13
        elif k==13:v+=noise(77,48)*.2
        elif k==15:p[:,:,1]+=.17*y
        return np.dstack((np.clip(p*(1.+v[:,:,None]),0,1),np.clip(.57+v*.78,.035,.97)))
    def chunk(t,b):return struct.pack('>I',len(b))+t+b+struct.pack('>I',zlib.crc32(t+b)&0xffffffff)
    rows=[]
    for j in range(3,-1,-1):
        a=np.hstack([tile(4*j+i) for i in range(4)])
        rows.append(b''.join(b'\0'+p.tobytes() for p in (a[::-1]*255+.5).astype('uint8')))
    data=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',4*res,4*res,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows),6))+chunk(b'IEND',b'')
    (folder/'town.png').write_bytes(data)
if not (folder/'town.png').exists() or '--repaint' in sys.argv:pigment()
mat=bpy.data.materials.new('Hand-hewn oak, hillside stone and woven dyes')
mat.use_nodes=True
tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(folder/'town.png'))
tex.image.alpha_mode='CHANNEL_PACKED';tex.image.pack();tex.location=(-625,155)
bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.84
bump=mat.node_tree.nodes.new('ShaderNodeBump');bump.location=(-291,-155)
bump.inputs['Distance'].default_value=.015;bump.inputs['Strength'].default_value=.53
for output,input in [(tex.outputs['Color'],bs.inputs['Base Color']),(tex.outputs['Alpha'],bump.inputs['Height']),(bump.outputs['Normal'],bs.inputs['Normal'])]:
    mat.node_tree.links.new(output,input)
X=V((1,0,0));Y=V((0,1,0));Z=V((0,0,1))
I=Matrix.Identity(3)
basis=I;origin=V((0,0,0))
far=False
parts={}
def pose(angle=0,at=(0,0,0)):
    global basis,origin
    basis=Matrix.Rotation(angle,3,'Y');origin=V(at)
def group(name):
    global key
    key=name
    pose();stage(0)
def stage(step):
    global verts,faces,uvs
    name=key+('Far' if far else '')+str(step)
    verts,faces,uvs=parts.setdefault(name,([],[],[]))
def face(points,k,out,uv=None):
    points=list(map(V,points))
    if uv is None:uv=[(0,0),(1,0),(1,1),(0,1)][:len(points)]
    if (points[1]-points[0]).cross(points[2]-points[0]).dot(out)<0:points.reverse();uv=uv[::-1]
    faces.append(tuple(range(len(verts),len(verts)+len(points))))
    for q in points:
        p=origin+basis@q
        verts.append((p.x,-p.z,p.y))
    uvs.extend([((k%4+.03+.94*u)*.25,(k//4+.03+.94*v)*.25)for u,v in uv])
def box(p,size,k,R=I):
    p=V(p);axes=[R@a*d*.5 for a,d in zip((X,Y,Z),size)]
    for i in range(3):
        u,v=[a for j,a in enumerate(axes) if i!=j]
        if k<3 and u.length>v.length:u,v=v,u
        for sign in (-1,1):
            o=axes[i]*sign;h=p+o
            face([h-u-v,h+u-v,h+u+v,h-u+v],k,o)
def rod(p,q,r,k,n=8,tip=.95,wobble=.03):
    p=V(p);q=V(q);d=(q-p).normalized()
    u=d.cross(Y if abs(d.y)<.8 else Z).normalized();v=d.cross(u)
    rings=[]
    for ctr,s in [(p,1),(q,tip)]:
        rings.append([ctr+(u*cos(tau*j/n)+v*sin(tau*j/n))*r*s*U(1-wobble,1+wobble) for j in range(n)])
    A,B=rings
    for i in range(n):
        j=(i+1)%n;t=(i%3)*.23
        face([A[i],A[j],B[j],B[i]],k,A[i]+A[j]-p*2,[(t,0),(t+.3,0),(t+.3,1),(t,1)])
    for a,d in [(A,-d),(B,d)]:
        face(a,k,d,[(.5+.46*cos(tau*j/n),.5+.46*sin(tau*j/n)) for j in range(n)])
def timber(p,q,w,d,k,bevel=.014):
    p=V(p);q=V(q);a=(q-p).normalized()
    side=(a.cross(Z) if abs(a.z)<.87 else Y.cross(a)).normalized();b=side.cross(a)
    if far:box((p+q)*.5,(w,(q-p).length,d),k,Matrix((side,a,b)).transposed());return
    x=w*.5;z=d*.5;r=min(x*.48,z*.48,bevel)
    corners=[(-x+r,-z),(x-r,-z),(x,-z+r),(x,z-r),(x-r,z),(-x+r,z),(-x,z-r),(-x,-z+r)]
    A=[p+side*i+b*j for i,j in corners];B=[q+(side*i+b*j)*U(.975,1.015) for i,j in corners]
    for i in range(8):
        j=(i+1)%8
        face([A[i],A[j],B[j],B[i]],k,A[i]+A[j]-2*p,[(.025,0),(.958 if i%2==0 else .156,0),(.964 if i%2==0 else .151,1),(.025,1)])
    for c,t in [(A,-a),(B,a)]:face(c,k,t,[(u/w+.5,v/d+.5)for u,v in corners])
def bindings(p,r,n=3):
    if far:return
    p=V(p)
    for j in range(n):
        rod(p+Y*j*.035,p+Y*(j+.86)*.035,r*(1+.028*sin(2.4*j)),3,10,1,.04)
def stone(c,size,k,weather=.038):
    if far:box(c,size,k);return
    w,h,d=size;w*=.5;h*=.5;d*=.5
    x,y,z=c
    r=min(h*.42,d*.42,w*.42,weather)*U(.78,1.22)
    outline=[(-w+r,-h),(w-r,-h),(w,-h+r),(w,h-r),(w-r,h),(-w+r,h),(-w,h-r),(-w,-h+r)]
    rings=[[V((x+i*a+U(-.18,.18)*r,y+j*b+U(-.18,.18)*r,z+t+U(-.14,.14)*r)) for i,j in outline] for a,b,t in [(1-r/w,1-r/h,-d),(1,1,-d+r),(1,1,d-r),(1-r/w,1-r/h,d)]]
    for A,B in zip(rings,rings[1:]):
        for i in range(8):
            j=(i+1)%8
            face([A[i],A[j],B[j],B[i]],k,A[i]+A[j]+B[j]+B[i]-V(c)*4)
    for ring,out in [(rings[0],-Z),(rings[-1],Z)]:
        face(ring,k,out,[(.5+i/(2*w),.5+j/(2*h)) for i,j in outline])
def lamp(x,y,z):
    rod((x,y-.14,z),(x,y+.31,z),.052,2,6)
    rod((x,y+.22,z),(x,y+.33,z),.066,5,7,1.48)
    rod((x,y+.31,z),(x+.018,y+.65,z),.089,15,7,.074)
def hdeck(rx,rz,y,hole=None):
    n=ceil(2*rx/.274) if not far else 2
    xs=[-rx+2*rx*i/n for i in range(n+1)]
    if hole:xs.extend([-hole[0],hole[0]])
    xs.sort()
    for a,b in zip(xs,xs[1:]):
        if b-a<.004:continue
        segments=[(-rz,rz)]
        if hole and abs((a+b)*.5)<hole[0]:segments=[(-rz,hole[1]),(hole[2],rz)]
        for p,q in segments:
            box(((a+b)*.5,y-.084,(p+q)*.5),(b-a+.0002,.168,q-p),rng.choice([0,1]))
def ladder(y,z,w):
    for side in (-1,1):rod((side*w,0,z+.31),(side*w,y+.395,z-.036),.062,0,5 if far else 8)
    steps=int(y/.29)
    for j in range(steps):
        h=y*(j+1)/(steps+1)
        box((0,h,z+.31*(1-h/y)+.04),(w*2+.13,.073,.105),1)
def watch(small):
    group('Village' if small else 'TimberTower')
    w,d,wx,dz,y,a,b,door=(1.79,1.79,1.59,1.59,2.1,1.87,1.87,.625) if small else (3.05,3.05,2.61,2.61,4.85,3.05,3.05,.86)
    ry=y+(2.32 if small else 2.64)
    for side in (-1,1):
        for other in (-1,1):
            stone((side*w,.07,other*d),(.43,.285,.44),5)
    box((0,.027,d-.24),(door*2,.056,1.28),0)
    stage(1)
    for s in (-1,1):
        for f in (-1,1):
            p=V((w*s,-.32,d*f));q=V(((wx-.035)*s,y,dz*f))
            rod(p,q,.183,2,6 if far else 10)
            rod(q,((wx-.09)*s,ry-.08,dz*f),.14,0,6 if far else 10)
            for h in (y+.84,ry-.39):bindings((s*(wx-.05),h,dz*f),.152)
        if small and s==1:
            for a0,b0 in [(-wx,-door),(door,wx)]:rod((a0,y-.2,dz-.14),(b0,y-.2,dz-.14),.12,2)
        else:rod((-wx,y-.2,s*(dz-.14)),(wx,y-.2,s*(dz-.14)),.124,2)
        rod((s*(wx-.28),y-.2,-dz),(s*(wx-.28),y-.2,dz),.12,2)
        rod((s*(door+.12),-.32,d),(s*(door+.105),min(y,2.2),dz+.09),.133,0)
    hatch=(.45,-1.34,-.62) if small else (.52,-2.36,-1.43)
    hdeck(wx,dz,y,hatch)
    ladder(y,-1.24 if small else -2.23,.306 if small else .35)
    stage(2)
    for i in range(4):
        pose(i*pi*.5)
        l,z,L,Zs=(w,d,wx,dz) if i%2==0 else (d,w,dz,wx)
        span=2*l;count=round(span/(.296 if small else .332));step=span/count
        if far:count=max(6,int(count*.62));step=span/count;z-=.063
        for j in range(count):
            u=(j+.5)/count*2-1
            r=step*.574
            if i==0 and abs(u*l)<door+r*.51:
                p=V((u*L,min(y,2.22),Zs))
            else:p=V((u*l,-.64,z))
            ht=y+(.565 if small else .74)+U(-.072,.072)
            if not small and i%2 and abs(u*L)<.98:ht=y-.62
            q=V((u*L,ht,Zs))
            n=5 if far else 9
            rod(p,q,r,rng.choice([0,0,1,2]),n,.88)
            rod(q-Y*.015,q+V((.012,U(.29,.418),0)),r*.896,rng.choice([0,1]),n,.025)
            if p.y<0:
                low=p.lerp(q,(y*.437-p.y)/(ht-p.y))
                rod(low,low+(q-p).normalized()*min(.212,y*.10),r*.978,8,n,1,0)
        for h in [.18,y-.086]:
            dx=l+(L-l)*min(1,h/y)+.11
            dep=z+(Zs-z)*min(1,h/y)+.131
            for x1,x2 in ([(-dx,-door),(door,dx)] if i==0 and h<2.2 else [(-dx,dx)]):
                timber((x1,h,dep),(x2,h,dep),.142,.139,2)
                if not far:
                    for m in range(ceil(x2-x1)):
                        xx=x1+.22+(x2-x1-.44)*(m+.5)/ceil(x2-x1)
                        rod((xx,h,dep+.06),(xx,h,dep+.09),.036,1,7)
        if i==0:
            lintel=min(2.25,y-.108)
            timber((-door-.235,lintel,Zs+.128),(door+.235,lintel,Zs+.128),.189,.23,0)
            for s in [-1,1]:
                bindings((s*(door+.121),lintel-.28,Zs+.105),.158)
                bindings((s*(door+.121),.226,z-.061),.152)
    pose()
    stage(3)
    tilt=-.081 if small else -.14
    R=Matrix.Rotation(-tilt,3,'X')
    roof=lambda x,h,z:V((0,ry,0))+R@V((x,h,z))
    for side in (-1,1):
        timber(roof(-a,-.15,side*dz),roof(a,-.15,side*dz),.185,.18,2)
        timber(roof(side*wx,-.096,-b),roof(side*wx,-.096,b),.158,.215,2)
        for s in (-1,1):
            timber((s*(wx-.072),ry-.7,dz*side),roof(s*(wx-.616),-.17,side*dz),.115,.115,0)
    count=int(a*2/.26) if not far else 3
    for j in range(count):
        x=-a+(j+.5)*2*a/count
        end=U(-.043,.067)
        timber(roof(x,.007,-b),roof(x,.007,b+end),2*a/count-.003,.124,rng.choice([0,0,1,2]),.019)
        if not far:
            for z in (-dz,dz):rod(roof(x,.058,z),roof(x,.083,z),.029,2,6)
    box((0,ry-.055,0),(2*a-.11,.048,2*b-.1),2,R)
    for s in (-1,1):
        p=roof(s*(a-.27),.07,-b+.27);lamp(*p)
    lamp(-door-.29,1.15,d+.27)
    rod((-door-.29,1.04,d-.09),(-door-.29,1.15,d+.27),.065,2)

def bond(width,h0,h1,depth,k=4,step=.87,rowh=.425,pattern=0):
    # Rows with staggered joints, raked mortar and unequal corner stones.
    box((0,(h0+h1)*.5,0),(width-.025,h1-h0,depth-.128 if not far else depth),5 if not far else k)
    if far:return
    num=max(1,round((h1-h0)/rowh));rh=(h1-h0)/num
    for j in range(num):
        cuts=[-width*.5];x=cuts[0]
        if (j+pattern)%2:x+=step*.5
        else:x+=step
        while x<width*.5-step*.32:
            cuts.append(x);x+=step*U(.85,1.15)
        cuts.append(width*.5)
        for a,b in zip(cuts,cuts[1:]):
            stone(((a+b)*.5,h0+(j+.5)*rh,0),(b-a-.012,rh-.014,depth+U(-.042,.042)),rng.choice([k,k,k,6,7,5]),.057)
def wall(stem,y,height=0.):
    group(stem)
    w=7.
    if stem.startswith('Logs'):
        small=stem=='LogsHedge';high=stem=='LogsTall'
        z=-1.05 if high else -.48
        if not small:box((0,.026,z),(w,.122,.47),5)
        else:box((0,.025,z),(w,.092,.35),5)
        for x in [-2.8,-1.23,.11,1.72,3.18]:stone((x,.052,z-.207),(.42,.225,.208),4)
        top=1.36 if small else y+(.89 if high else .24)
        stage(1)
        for s in [-1,1]:
            x=2.52*s
            rod((x,-.31,z+.19),(x,top-.12,z+.19),.116 if small else .159,2,6)
            if not small:
                rod((x,-.4,.91),(x,y+.05,.91),.142,0,7)
                timber((x,y-.23,z),(x,y-.23,1.04),.19,.166,0)
                timber((x,.075,z+.17),(x,y-.29,.85),.16,.139,0)
        for h in [.26,top-.39]:
            timber((-3.5,h,z+.19),(3.5,h,z+.19),.144,.13,2)
        stage(2)
        n=round(w/(.21 if small else .32)) if not far else (17 if small else 12)
        for j in range(n):
            x=-3.5+w*(j+.5)/n
            h=top+U(-.096,.09);r=w/n*.542
            k=rng.choice([0,2,1,0])
            rod((x,-.65,z),(x,h,z),r,k,5 if far else 8,.954)
            rod((x,h-.01,z),(x+U(-.028,.028),h+(.32 if small else .44),z),r*.953,1,5 if far else 8,.04)
        if not small:hdeck(3.5,.87 if high else .941,y)
        stage(3)
        for h in [.31,top-.43]:
            timber((-3.5,h,z-.17),(3.5,h,z-.17),.129,.085,2)
            if not far:
                for j in range(6):
                    x=-2.87+j*1.14
                    for a in [-.037,0,.037]:rod((x+a,h-.089,z-.207),(x+a+.042,h+.089,z-.207),.018,3,5)
        # Access stairs are fitted at surveyed public landings in the game.
        return
    bond(w,-.44,.507,2.12,5,1.33,.48)
    stage(1)
    bond(w,.507,y*.51,1.96,4,1.18,.49)
    stage(2)
    bond(w,y*.51,y-.318,1.844,4,1.081,.425,1)
    box((0,y-.244,0),(w,.159,1.956),5)
    box((0,y-.082,0),(w,.164,2.168),6)
    stage(3)
    for s in [-1,1]:
        box((0,y-.272,s*.993),(7.,.104,.061),9 if stem=='Rampart' else 2)
        for j in range(7):
            x=j-3
            stone((x,y+.216,s*.869),(.997,.432,.486),4)
            stone((x,y+.711,s*.869),(.61,.561,.486),6 if j%3 else 4)
            stone((x,y+1.055,s*.869),(.666,.149,.52),5)
            if not far and stem=='Rampart':box((x,y+.701,s*1.118),(.163,.342,.023),10)
def roof(rx,rz,y,rise,k):
    for i in range(4):
        pose(i*pi*.5)
        w,d=(rx,rz) if i%2==0 else (rz,rx)
        timber((-w,y-.06,d),(w,y-.06,d),.16,.13,0)
        face([(-w,y,d),(0,y+rise,0),(w,y,d)],k,Y)
        if not far:
            rows=max(4,round(d/.454))
            for j in range(rows):
                t0=j/rows;t1=(j+1)/rows
                n=max(1,round(2*w*(1-t0)/.458))
                for u in range(n):
                    x0=2*u/n-1;x1=2*(u+1)/n-1
                    h=y+rise*t0+U(.048,.09)
                    p=V((x0*w*(1-t0),h,d*(1-t0)+.039));q=V((x1*w*(1-t0)-.009,h,p.z))
                    a=V((x0*w*(1-t1),y+rise*t1+.022,d*(1-t1)));b=V((x1*w*(1-t1),a.y,a.z))
                    tile=rng.choice([k,k,1,0])
                    face([p,q,b,a] if j+1<rows else [p,q,b],tile,Y)
                    face([p,q,q-Y*.056,p-Y*.056],2,Z)
            rod((w,y+.09,d),(0,y+rise+.09,0),.067,2,7)
    pose()
def gatemodel(name,y,timber_gate):
    group(name)
    for s in [-1,1]:
        pose(0,(s*2.65,0,0))
        bond(1.7,-.44,.27,2.05 if timber_gate else 3.19,5,.9)
    stage(1)
    for s in [-1,1]:
        pose(0,(s*2.65,0,0))
        if not timber_gate:bond(1.71,.27,y-.18,3.,4,1.0,.525)
        for x in [-.742,.742]:
            for z in [-.89,.89] if timber_gate else [-1.52,1.52]:
                timber((x,.22,z),(x,y+2.248 if timber_gate else y-.094,z),.221,.219,0 if timber_gate else 5)
    pose()
    for z in [-.72,.72]:timber((-3.5,y-.309,z),(3.5,y-.309,z),.287,.238,0 if timber_gate else 4)
    stage(2)
    hdeck(3.5,1.081 if timber_gate else 1.59,y)
    for s in [-1,1]:
        for f in [-1,1]:
            if timber_gate:
                for j in range(6):rod((s*2.65-.638+j*.254,.212,f*.839),(s*2.65-.638+j*.254,y-.125,f*.839),.156,j%2,5 if far else 8)
                timber((s*2.65-.872,y+.79,f*.921),(s*2.65+.872,y+.79,f*.921),.142,.131,2)
                timber((s*2.65-.922,y+2.15,f*.921),(s*2.65+.922,y+2.15,f*.921),.151,.131,2)
            else:
                stone((s*2.65,2.38,f*1.56),(1.834,.24,.315),6)
                stone((s*2.65,y-.36,f*1.56),(1.834,.189,.315),6)
            timber((s*1.769,.015,.42),(s*1.769,y-.347,.42),.173,.224,0)
    if not timber_gate:
        stone((0,y-.542,0),(4.36,.74,3.082),4)
        for z in [-1.58,1.58]:box((0,y-.53,z),(4.32,.391,.052),9)
    stage(3)
    for s in [-1,1]:
        for j in range(7):box((1.734*s,1.236,-.138+.214*j),(.124,2.481,.207),j%2)
        for h in [.384,2.061]:box((1.655*s,h,.49),(.074,.141,1.444),2)
        for f in [-1,1]:
            if timber_gate:
                for j in range(4):
                    rod((s*(2.03+.406*j),y,f*.92),(s*(2.03+.406*j),y+.75,f*.92),.135,j%2,6)
                bindings((s*1.908,y+1.899,f*.89),.174)
                box((s*2.67,y-.645,1.025*f),(.59,.891,.037),10)
            else:
                for j in range(7) if s==1 else []:
                    stone((j-3,y+.254,f*1.323),(.998,.51,.51),4)
                    stone((j-3,y+.77,f*1.323),(.65,.53,.49),6)
                box((s*2.639,1.661,f*1.571),(.582,1.316,.064),10)
                timber((s*2.144,2.374,f*1.721),(s*3.124,2.374,f*1.721),.069,.074,2)
    if timber_gate:
        roof(3.716,1.371,y+2.293,.876,0)
        for j in range(11):
            x=(j-5)*.298
            rod((x,y-.036,-.974),(x,y+.714,-.974),.16,j%2,6)
            rod((x,y+.714,-.974),(x,y+.945,-.974),.147,1,6,.01)
    else:
        for s in [-1,1]:
            for j in range(6):
                f=.24+j*.257
                box((s*f,y-.549,1.633),(.118,.118,.053),14,Matrix.Rotation(.785,3,'Z'))
def stone_tower():
    group('StoneTower')
    # Chamfered courses break the silhouette and wrap all four corners.
    for phase,h0,h1,r in [(0,-.52,.51,4.32),(1,.51,2.81,4.22),(2,2.81,5.48,4.11)]:
        stage(phase)
        for i in range(4):
            pose(i*pi*.5)
            for sx in [-1,1] if i==0 and phase<2 else [0]:
                a,b=(-r+.33,r-.33) if sx==0 else ((-r+.33,-.873) if sx==-1 else (.873,r-.33))
                pose(i*pi*.5,Matrix.Rotation(i*pi*.5,3,'Y')@V(((a+b)*.5,0,r-.408)))
                bond(b-a,h0,h1,.807,4,1.29,.526,phase)
            pose(i*pi*.5)
            stone((r-.32,(h0+h1)*.5,r-.32),(.648,h1-h0,.648),5) if not far else None
        pose()
        if phase==1:
            for x in [-1.06,1.06]:stone((x,1.391,4.216),(.386,2.791,.291),6)
            stone((0,2.83,4.173),(2.917,.49,.468),6)
        if phase==2:box((0,5.474,0),(8.44,.252,8.44),5)
    stage(3)
    for i in range(4):
        pose(i*pi*.5)
        box((0,5.156,4.141),(8.461,.225,.205),9)
        box((0,5.322,4.15),(8.55,.133,.311),6)
        for j in range(8):
            x=(j-3.5)*1.028
            if i%2 and abs(x)<1.02:continue
            stone((x,5.937,3.891),(1.02,.68,.567),4)
            if not far:stone((x,6.352,3.891),(1.034,.177,.603),6)
        for x in [-3.649,0,3.649]:
            if i%2 and not x:continue
            if not far:
                stone((x,5.791,3.746),(.611,.382,.523),5)
                rod((x,5.923,3.749),(x,7.99,3.749),.209,0,9,1.13)
                for h in [6.379,7.857]:rod((x,h,3.749),(x,h+.107,3.749),.265,14,9)
            else:box((x,6.8,3.747),(.39,2.42,.39),0)
        box((0,7.976,3.746),(7.996,.322,.426),2)
        box((0,8.043,3.984),(7.858,.165,.075),10)
        if not far:
            for x in [-2.95,2.95]:
                box((x,4.063,4.19),(.69,1.928,.052),10)
                timber((x-.51,5.063,4.233),(x+.51,5.063,4.233),.074,.089,2)
    pose()
    roof(4.493,4.493,8.216,1.127,0)


def jetty():
    group('Jetty')
    for s in (-1,1):
        for i,z in enumerate((-5.65,-2,2,5.65)):
            x=s*1.46
            rod((x,-4.02,z),(x,.77,z),.188,0 if i%2 else 2,6 if far else 11,.84)
            if not far:
                rod((x,.76,z),(x,.782,z),.146,1,11,1)
    stage(1)
    for s in (-1,1):
        x=s*1.46
        timber((x,.13,-6),(x,.13,6),.25,.32,0)
        if not far:
            for z in (-5.65,-2,2,5.65):
                timber((x,-.69,z),(x-s*.94,.155,z),.154,.17,2)
                for d in (-1,1):
                    if abs(z+d)>5.9:continue
                    timber((x,-.8,z),(x,.11,z+d*1.12),.144,.154,1)
    for z in (-5.65,-2,2,5.65):timber((-1.42,.15,z),(1.42,.15,z),.22,.21,2)
    stage(2)
    if far:box((0,.384,0),(3.3,.19,12.),1)
    else:
        for i in range(38):
            z=-6+(i+.5)*12/38
            over=U(-.019,.039)
            timber((-1.65-over,.385,z),(1.65+over,.385,z),.19,.296,i%2)
            for s in (-1,1):
                x=s*1.19
                rod((x,.47,z),(x,.49,z),.028,2,6)
    stage(3)
    for s in (-1,1):
        for i,z in enumerate((-5.65,-2,2,5.65)):
            x=s*1.46
            bindings((x,.506,z),.181,4)
            if i in (0,3):
                rod((x,.645,z-.226),(x,.645,z+.226),.042,0,7)
                if not far:
                    for j in range(3):
                        r=.225+.043*j
                        for h in range(14):
                            a=tau*h/14;b=tau*(h+1)/14
                            rod((x-s*.18+cos(a)*r,.506,z+sin(a)*r),(x-s*.18+cos(b)*r,.506,z+sin(b)*r),.024,3,5,1)
            if not far:
                for j in range(2):
                    y=.653+j*.052
                    rod((x,y,z),(x,y+.05,z),.162,8 if j==0 else 11,11,1)
def sites():
    # Packed as separate motifs for stamping individual hand-drawn lots.
    if far:return
    group('Footstone')
    stone((0,.035,.01),(.40,.16,.29),5)
    stone((.215,.026,-.074),(.16,.103,.15),4)
    stone((.134,.028,.156),(.093,.076,.084),7)
    group('ParcelStake')
    rod((0,.025,0),(.012,.65,-.015),.064,0,7,.8)
    bindings((.009,.399,-.011),.062,3)
    rod((.012,.56,-.014),(.012,.609,-.015),.056,10,7,1)
    group('ParcelWicker')
    for i in range(4):
        for j in range(5):
            a=V((j/5-.50,.114+i*.071,.036*(-1)**(j+i)))
            b=V(((j+1)/5-.50,.114+i*.071,.036*(-1)**(j+i+1)))
            rod(a,b,.029,1 if i%2 else 0,5,1)
    for j in (1,2,3,4):
        rod((j/5-.50,0,0),(j/5-.50,.401-.033*(j%2),0),.026,2,5)
    group('ReedSheaf')
    for x,z,h in [(-.12,-.07,.64),(.12,-.091,.75),(.035,.124,.58)]:
        for j in range(8):
            a=tau*j/8
            rod((x+cos(a)*.116,.007,z+sin(a)*.116),(x+cos(a)*.056,h+U(-.06,.07),z+sin(a)*.056),.038,(3,12,1,12)[j%4],5,.62)
        bindings((x,h*.46,z),.133,2)
    group('ToolStack')
    for i in range(6):
        x,z=U(-.22,.22),U(-.125,.125)
        stone((x,.074+.116*(i//3),z),(.24,.182,.237),4+i%4)
    rod((-.25,.089,.129),(.20,.446,.013),.036,1,7)
    stone((.17,.449,.023),(.13,.129,.19),6,.021)
    group('Woodlot')
    for row in range(3):
        for j in range(3-row):
            z=(j-1+row*.5)*.212;y=.114+row*.173
            l=U(.40,.56)
            rod((-l,y,z),(l,y,z),.107,2 if j==0 else 0,9,.98)
            for s in (-1,1):
                rod((s*l,y,z),(s*(l+.011),y,z),.085,1,9,1)
    for x in (-.26,.26):
        for s in (-1,1):
            rod((x,.014,.33*s),(x,.49,.35*s),.052,0,7)
            bindings((x,.314,.344*s),.059,2)
    group('CutBlocks')
    for row in range(2):
        for i in range(2):
            stone(((i-.5)*.39,.139+.281*row,0),(.383,.274,.523),4+(i+row)%3)
    for z in (-.12,.12):
        box((0,.567,z),(.772,.037,.039),3)
    group('QuarrySled')
    for x in [-.301,.301]:
        timber((x,.093,-.57),(x,.093,.535),.123,.133,0)
        timber((x,.093,.485),(x,.22,.673),.125,.121,0)
    for i in range(5):
        z=i*.2-.4
        timber((-.39,.197,z),(.39,.197,z),.085,.18,i%2)
    stone((0,.377,-.15),(.546,.317,.558),5)
    if not far:
        for i in range(5):
            stone((U(-.19,.21),.267+U(.0,.08),.273+U(-.1,.12)),(.146,.166,.142),4 if i%2 else 7)
    group('Waterside')
    for x in (-.28,.28):
        rod((x,.015,0),(x,.584,0),.052,0,8)
        bindings((x,.303,0),.057,2)
    for j in range(4):
        x=(j-1.5)*.142
        timber((x,.126,-.152),(x,.126,.159),.131,.103,j%2)
    for s in (-1,1):
        timber((-.354,.22,s*.171),(.354,.22,s*.171),.173,.064,0)
        timber((s*.301,.22,-.13),(s*.301,.22,.13),.082,.175,0)
    box((0,.273,0),(.516,.023,.274),10)
    group('StakeRope')
    for i in range(5):
        a,b=i*.2,(i+1)*.2
        rod((a-.50,.42-.09*sin(pi*a),0),(b-.50,.42-.09*sin(pi*b),0),.017,3,5,1)


def map_parts():
    if not far:return
    for name in ['HutLot','CourtyardLot','YardLot']:
        group(name)
        hut=name=='HutLot';open_site=name=='YardLot'
        h=.93 if open_site else 1.07 if hut else 2.26
        box((0,.027,0),(6,.25,4.76),4)
        for side in (-1,1):
            box((0,.177,side*1.94),(5.4,.225,.374),5)
        stage(1)
        for x in [-2.57,0,2.57]:
            for z in [-1.96,1.96]:
                box((x,h*.5,z),(.235,h,.235),0)
            if hut:
                for s in (-1,1):timber((x,h,s*1.97),(x,h+2.36,0),.246,.239,0)
        if not open_site:
            for z in [-1.96,1.96]:box((0,h,z),(5.41,.2,.24),0)
        stage(2)
        if open_site:
            for z in [-1.23,-.61,0,.61,1.23]:box((0,.16,z),(5.22,.177,.36),0)
        else:
            box((0,h*.5,0),(5.102,h,3.966),1 if hut else 6)
            if hut:
                for s in (-1,1):
                    box((0,h+.985,s*1.151),(5.8,.26,3.51),12,Matrix.Rotation(s*.817,3,'X'))
            else:box((0,h+.08,0),(5.56,.226,4.4),4)
        stage(3)
        if open_site:
            for x in [-1.1,1.37]:box((x,.51,1.1),(.64,.89,.76),12)
        else:
            box((0,.66,2.02),(.9,1.33,.16),2)
            box((0,1.36,2.05),(1.14,.2,.23),1)

def boundaries():
    if far:return
    # Precise one-metre courses tile inside the clipped spans from the editor.
    group('FarmRail')
    for x in [-.5,.5]:
        rod((x,-.06,.0),(x,.824,0),.061,0,7)
        bindings((x,.591,0),.069,2)
    for y in [.29,.646]:
        rod((-.531,y,.064),(.53,y,.064),.049,1,7)
    group('OakFence')
    for i in range(6):
        x=(i+.5)/6-.5;h=1.48+U(-.042,.042)
        rod((x,-.06,0),(x,h,0),.088,i%3,8,.95)
        rod((x,h-.006,0),(x,h+.172,0),.084,1,8,.04)
        if i%2==0:bindings((x,1.096,0),.09,2)
    for y in [.45,1.146]:rod((-.50,y,.089),(.50,y,.089),.049,0,7)
    group('EarthBase')
    for s in (-1,1):
        a,b=1.23*s,.41*s
        face([(-.5,-.05,a),(.5,-.05,a),(.5,.925,b),(-.5,.925,b)],13,Z*s)
        face([(-.5,.925,0),(.5,.925,0),(.5,.925,b),(-.5,.925,b)],13,Y)
        for x in [-.5,.5]:
            face([(x,-.05,0),(x,-.05,a),(x,.925,b),(x,.925,0)],4,X*x)
    group('DryStone')
    for row in range(3):
        nr=[2,3,2][row]
        for j in range(nr):
            stone(((j+.5)/nr-.5,row*.222+.079,0),(.993/nr,.231,.442-row*.025),4+(row+j)%4)
    group('DryCap')
    for j in range(2):
        stone((j*.5-.25,.645,0),(.491,.107,.481),6)
    group('YardCurtain')
    for row in range(6):
        n=1 if row%2==0 else 2
        for j in range(n):
            stone(((j+.5)/n-.5,.144+row*.358,0),(.999/n,.353,1.34+.012*(row%2)),4+(row+j)%4)
    stone((0,2.155,0),(.996,.13,1.401),6)
    group('Parapet')
    stone((0,.238,0),(.998,.481,.173),5)
    stone((0,.727,0),(.631,.535,.196),4)
    stone((0,1.005,0),(.688,.110,.22),6)
    group('GatePier')
    for j in range(6):
        stone((0,(j+.5)/6.,0),(.95,.165,.99),4+j%4,.028)
    group('GatePost')
    timber((0,-.021,0),(0,1.,0),1.,1.,0,.071)
    for y in (.16,.81):box((0,y,0),(1.05,.043,1.048),3)
    group('GateWood')
    timber((-.5,.0,0),(.5,0,0),1,1,0,.09)
    group('GateLintel')
    stone((0,0,0),(.997,1,1),6,.072)
    for open_gate in (False,True):
        group('Barred' if not open_gate else 'GateRails')
        n=3 if open_gate else 7
        for j in range(n):
            x=(j+.5)/n-.5
            timber((x,.025,0),(x,.99+U(-.012,.012),0),.065 if open_gate else .135,.078,j%2)
        for side in [-1,1]:
            for y in [.23,.76]:
                timber((-.5,y,.061*side),(.5,y,.061*side),.073,.052,0)
                for x in [-.36,.36]:
                    rod((x,y,.081*side),(x,y,.109*side),.022,3,6)
            timber((-.405,.25,.061*side),(.406,.743,.061*side),.055,.046,1)
    group('DripCap')
    for j in range(3):
        stone(((j-1)/3,.06,0),(.325,.134,.185),[6,4,6][j],.014)
    group('BlueBeam')
    box((0,.0,0),(.997,.114,.075),8)
    for j in range(5):
        box(((j-2)/5,.0,.04),(.192,.091,.022),10 if j%2 else 11)

def make(pack="town", project="Kula-ja-muurid", target=folder):
    objects={}
    for name,(vs,fs,uv) in parts.items():
        if not fs:continue
        me=bpy.data.meshes.new(name)
        me.from_pydata(vs,[],fs);me.update()
        lay=me.uv_layers.new(name='Atlas')
        lay.data.foreach_set('uv',np.asarray(uv,dtype=np.float32).reshape(-1))
        me.materials.append(mat)
        ob=bpy.data.objects.new(name,me);sc.collection.objects.link(ob)
        objects[name]=ob
    bpy.ops.export_scene.gltf(filepath=str(target/(pack+'.glb')),export_format='GLB',export_materials='NONE',export_texcoords=True,export_normals=True,export_yup=True,export_cameras=False,export_lights=False)
    if '--' in sys.argv and len(sys.argv)>sys.argv.index('--')+1 and '--timber-forts' not in sys.argv:
        dest=Path(sys.argv[sys.argv.index('--')+1]).resolve();dest.mkdir(exist_ok=True,parents=True)
        layout={}
        for name,ob in objects.items():
            tag=name[:-1].removesuffix('Far')
            if tag not in layout:layout[tag]=len(layout)
            j=layout[tag]
            ob.location=((j%4-1.5)*12, -(j//4)*11,0)
            if 'Far' in name:ob.hide_set(True);ob.hide_render=True
            ob['Construction stage']=int(name[-1])+1
            ob['Model']=tag
        sc.unit_settings.system='METRIC'
        sc.view_settings.view_transform='Standard'
        from mathutils import Euler
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                view=area.spaces.active
                view.shading.color_type='TEXTURE';view.shading.show_cavity=True
                view.overlay.show_overlays=False
                view.region_3d.view_rotation=Euler((1.04,0.,.20)).to_quaternion()
                view.region_3d.view_distance=46 if pack=='town' else 24
                view.region_3d.view_location=(0,-11,2) if pack=='town' else (0,0,.4)
        bpy.ops.wm.save_as_mainfile(filepath=str(dest/(project+'.blend')),compress=True)
    print('EARLY_TOWN',len(objects),sum(len(f)-2 for a,fs,b in parts.values() for f in fs))
if __name__=='__main__' and '--timber-forts' in sys.argv:
    target=folder.parents[1]/'town_life'
    target.mkdir(exist_ok=True,parents=True)
    for far in [False,True]:
        watch(True)
        watch(False)
        wall('LogsTall',4.3)
    make('timber_forts',target=target)
elif __name__=='__main__':
    for far in [False,True]:
        watch(True)
        watch(False)
        wall('LogsHedge',0)
        wall('Logs',2.4)
        wall('LogsTall',4.3)
        wall('Curtain',3.8)
        wall('Rampart',6.4)
        gatemodel('WoodGate',3.1,True)
        gatemodel('HighGate',4.3,True)
        gatemodel('StoneGate',3.8,False)
        stone_tower()
        jetty()
        sites()
        map_parts()
        boundaries()
    make()
