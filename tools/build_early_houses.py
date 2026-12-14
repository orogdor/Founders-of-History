"""Blender -b --factory-startup --python tools/build_early_houses.py -- [output dir for the .blend]
Reusable full-size pieces. +X right, +Y up, +Z toward the street after glTF conversion.
The atlas stores pigment in RGB and local relief in A. No images or add-ons needed.
"""
import bpy, sys, math, random, os
import numpy as np
from pathlib import Path
from mathutils import Vector as V
from math import sin,cos,pi,tau
rng=random.Random(92173)
U=rng.uniform
base=Path(__file__).resolve().parents[1]
folder=base/'assets/domestic/early'
folder.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
N=256
y,x=np.mgrid[0:N,0:N].astype(float)/N
R=np.random.default_rng(413)
def wave(w,h):
    grid=R.uniform(-1,1,(h+1,w+1))
    u=x*w;v=y*h;a=u.astype(int);b=v.astype(int)
    i=u-a;j=v-b
    i=i*i*(3.-2.*i);j=j*j*(3.-2.*j)
    return (grid[b,a]*(1-i)+grid[b,a+1]*i)*(1-j)+(grid[b+1,a]*(1-i)+grid[b+1,a+1]*i)*j
def color(code):
    return np.array(list(bytes.fromhex(code)),float)/255
def paint(code):
    return np.broadcast_to(color(code),(N,N,3)).copy()
def tile(k):
    c=paint(['845232','b27b46','d4a960','b48645','caa574','786452','c7ab8c','b37446','a54429','245356','edce94','6f4025','8b4329','a25d33','758143','504130'][k])
    f=wave(6,5)*.11+wave(14,15)*.086+wave(38,33)*.07+wave(99,80)*.08
    grain=R.normal(0,.044,(N,N))
    v=f+grain
    if k in [0,1,11]:
        a=x*26+wave(6,4)*.43+wave(18,3)*.16+np.sin(15*y)*.18
        a+=np.arctan2(y-.54,(x-.42)*2)*.24*np.exp(-((x-.42)**2+(y-.54)**2)*14)
        v+=wave(76,4)*.22+wave(18,3)*.15-np.power(np.abs(np.sin(a*3.14159)),14)*.21
        v-=.35*((np.abs(np.cos(a*2.7))>.993)&(wave(31,2)>.12))
    if k in (2,3):
        a=(x*48+wave(9,3)*.48+wave(23,3)*.12)
        v+=np.sin(a*6.28)*.14+wave(87,3)*.26+wave(33,6)*.17
        v-=.32*np.clip((a%1-.72)*5,0,1)
    if k in (5,6,15):
        v+=wave(5,5)*.1+wave(31,28)*.11+wave(119,109)*.12
        v-=.17*(np.abs(wave(6,9)+f*.26)<.045)
    if k==4:
        v+=wave(84,4)*.18+np.sin(44*x+2*np.sin(21*y))*.067
    if k in [8,9,10,12]:
        # Fired red, deep green, linen and ochre. Hand-painted running waves and woven hems.
        u=x+.005*wave(6,3);w=y+.005*wave(8,3)
        ink=paint('ecca91' if k!=10 else '87412b')
        seam=abs(w-.5)
        edge=(seam>.36)&(seam<.414)
        if k==8:
            r=np.hypot((u%0.5-.25)*2,w-.5)
            t=np.arctan2(w-.5,(u%0.5-.25)*2)
            band=(r<.322)&((r+.032*t)% .202 <.062)
            edge|=(abs(w-.5-.249*np.cos(u*4*pi))<.035)&(r>.295)
        elif k==9:
            band=np.abs(abs((u*2)%1-.5)*1.17-.295-w+.50)<.075
            edge|=(np.hypot(((u*4)%1-.5)*1.1,w-.5)<.088)
        else:
            band=(abs(seam-abs(u-.5)*.68)<.034)|(abs(seam-abs(u-.5)*.42)<.024)
        c[(band|edge)&(v>-.27)]=ink[(band|edge)&(v>-.27)]
        v+=np.sin(y*440)*.047+np.sin(x*375)*.032
    if k==13:
        c[abs(y-.62)<.072]=color('53251e');c[abs(abs(y-.62)-.11)<.017]=color('f7ce8c')
        v+=np.sin(y*326)*.03
    if k==14:
        v+=.2*np.sin(np.abs(x-.5)*11+y*32)
    return np.dstack((np.clip(c*(1+v[:,:,None]),0,1),np.clip(.54+.84*v,.04,.96)))
a=np.vstack([np.hstack([tile(row*4+i) for i in range(4)]) for row in range(4)])
# Save exact sRGB bytes with straight, independent alpha (Godot height).
import zlib,struct
def png_chunk(tag,b):
    return struct.pack('>I',len(b))+tag+b+struct.pack('>I',zlib.crc32(tag+b)&0xffffffff)
rows=b''.join(b'\0'+p.tobytes() for p in (a[::-1]*255+.5).astype('uint8'))
atlas=folder/'craft.png'
atlas.write_bytes(b'\x89PNG\r\n\x1a\n'+png_chunk(b'IHDR',struct.pack('>IIBBBBB',4*N,4*N,8,6,0,0,0))+png_chunk(b'IDAT',zlib.compress(rows,7))+png_chunk(b'IEND',b''))
im=bpy.data.images.load(str(atlas));im.alpha_mode='CHANNEL_PACKED';im.pack()
mat=bpy.data.materials.new('Fired pigments • plant fibres');mat.use_nodes=True
nodes=mat.node_tree.nodes;links=mat.node_tree.links
tex=nodes.new('ShaderNodeTexImage');tex.image=im;tex.location=(-620,180)
bs=nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.84
links.new(tex.outputs['Color'],bs.inputs['Base Color'])
bump=nodes.new('ShaderNodeBump');bump.inputs['Distance'].default_value=.012;bump.inputs['Strength'].default_value=.54;bump.location=(-295,-160)
links.new(tex.outputs['Alpha'],bump.inputs['Height']);links.new(bump.outputs['Normal'],bs.inputs['Normal'])
parts={}
def start(name):
    global verts,faces,uvs
    verts,faces,uvs=[],[],[]
    parts[name]=(verts,faces,uvs)
X=V((1,0,0));Y=V((0,1,0));Z=V((0,0,1))
def face(points,k,out,uv=None):
    points=list(map(V,points))
    if uv is None:uv=[(0,0),(1,0),(1,1),(0,1)][:len(points)]
    if (points[1]-points[0]).cross(points[2]-points[0]).dot(out)<0:points.reverse();uv=uv[::-1]
    faces.append(tuple(range(len(verts),len(verts)+len(points))))
    verts.extend([(p.x,-p.z,p.y) for p in points])
    uvs.extend([((k%4+.036+.928*u)*.25,(k//4+.036+.928*v)*.25)for u,v in uv])
def box(p,size,k):
    p=V(p);axes=[a*d*.5 for a,d in zip((X,Y,Z),size)]
    for i in range(3):
        u,v=[a for j,a in enumerate(axes) if i!=j]
        for s in (-1,1):
            o=axes[i]*s;h=p+o
            face([h-u-v,h+u-v,h+u+v,h-u+v],k,o)
def rod(p,q,r,k,n=7,tip=.94,wobble=.03):
    p=V(p);q=V(q);d=(q-p).normalized()
    u=d.cross(Y if abs(d.y)<.8 else Z).normalized();v=d.cross(u)
    rings=[]
    for ctr,s in [(p,1),(q,tip)]:
        rings.append([ctr+(u*cos(tau*j/n)+v*sin(tau*j/n))*r*s*U(1-wobble,1+wobble) for j in range(n)])
    A,B=rings
    for i in range(n):
        j=(i+1)%n
        t=(i%3)*.23
        face([A[i],A[j],B[j],B[i]],k,A[i]+A[j]-p*2,[(t,0),(t+.3,0),(t+.3,1),(t,1)])
    for a,d in [(A,-d),(B,d)]:
        face(a,k,d,[(.5+.46*cos(tau*j/n),.5+.46*sin(tau*j/n)) for j in range(n)])
def ring(p,r,thick,k,n=9):
    p=V(p);h=Y*thick/2
    pts=[p+r*(X*sin(tau*i/n)+Z*cos(tau*i/n)) for i in range(n)]
    for i,a in enumerate(pts):
        b=pts[(i+1)%n];face([a-h,b-h,b+h,a+h],k,a-p)
def rock(x,y,z,w,h,d,k):
    p=V((x,y,z))
    edges=[V((w*u,0,d*v)) for u,v in [(-.5,-.34),(-.32,-.5),(.38,-.5),(.5,-.28),(.49,.29),(.34,.48),(-.37,.5),(-.5,.34)]]
    layers=[[p+e*U(c-.07,c+.07)+Y*(h*(f+U(-.07,.07)))for e in edges]for c,f in [(.92,-.5),(1,.23),(.78,.5)]]
    for A,B in zip(layers,layers[1:]):
        for i in range(8):
            j=(i+1)%8
            face([A[i],A[j],B[j],B[i]],k,edges[i])
    face(layers[-1],k,Y,[(e.x/w+.5,e.z/d+.5)for e in edges])
for i in range(3):
    start('Plinth'+str(i))
    for j in range(3):rock((j-1)/3,.085,0,.33,.182,.238,[5,6,5][(i+j)%3])
    for j in range(2):rock((j-.5)/2,.23,0,.495,.154,.212,5 if i!=j else 6)
start('Foot')
rock(0,.065,0,.98,.134,.348,6)
start('FramePole')
rod((0,0,0),(0,1,0),.059,0)
start('Binding')
for i in range(4):ring((0,(i-1.5)*.026,0),.09+.004*sin(i*1.6),.024,4,10)
start('BoundPost')
rod((0,0,0),(.012,1,0),.079,0,10,.88,.07)
for i in (0,1):
    ring((.007,.14+i*.68,0),.082,.031,4)
start('ReedLip')
for i in range(11):
    b=V((i/11-.46,U(-.086,.024),U(-.005,.046)))
    d=V((U(-.028,.028),U(.75,1.),-.06))
    face([b-X*.062,b+X*.063,b+d+X*.051,b+d-X*.051],2+i%2,Z)
    for h in range(2):
        c=b+X*U(-.05,.05)+Z*.018
        face([c-X*.012,c+X*.011,c-Y*U(.046,.22)+X*.012],2+i%2,Z)
start('Canopy')
for j in range(9):
    h=.5-j/9;l=h-1/9-.003
    def roof(u,t):
        return V((u,-.112*t-.055*sin(pi*t)+.024*cos(tau*u),t))
    for i in range(4):
        face([roof(l,i/4),roof(h,i/4),roof(h,(i+1)/4),roof(l,(i+1)/4)],2+j%2,Y)
    a=roof(l,1);b=roof(h,1)
    face([a,b,b-Y*U(.09,.145),a-Y*.114],3,Z)
for x0 in (-.43,.43):
    rod((x0,-.045,0),(x0,-.192,1.04),.048,0)
    rod((x0,-.52,.04),(x0,-.135,.69),.035,0)
rod((-.54,-.205,.945),(.54,-.205,.945),.041,11)
for i,k in enumerate([8,9,10,12]):
    start('Paint'+str(i));box((0,0,0),(1,.185,.032),k)
    for j in (-1,1):box((0,j*.103,-.002),(1,.022,.035),0)
for i,k in enumerate([8,9,10,12]):
    start('Banner'+str(i))
    def fabric(u,t):
        return V(((u-.5)*(.96+.035*sin(t*3)), -t+max(0,t-.65)*abs(u-.5)*.84, .034*sin(u*tau*2+.6*t)+.06*t*t))
    for j in range(10):
        for l in range(5):
            uv=[(j/10,l/5),((j+1)/10,l/5),((j+1)/10,(l+1)/5),(j/10,(l+1)/5)]
            face([fabric(*q)for q in uv],k,Z,uv)
        b=fabric((j+.5)/10,1)
        rod(b,b+V((.02,U(-.098,-.045),.01)),.013,4,4,.65)
    rod((-.59,.025,0),(.59,.025,0),.034,0)
start('BonePendant')
for j in range(7):
    x0=(j-3)*.131;ny=-.13-.19*cos(x0*pi)
    rod((x0,0,.01),(x0,ny,0),.009,11,4)
    rod((x0,ny,.01),(x0+.025,ny-.105,.027),.031,6 if j%2 else 4,6,.18)
start('ReedCord');rod((-.51,0,0),(.51,0,0),.018,4,6,1.)
start('Lintel')
rod((-.5,0,0),(.5,0,0),.08,11,9,1.)
for x0 in [-.392,.392]:
    for j in range(3):
        q=x0+(j-1)*.025;rod((q-.01,0,0),(q+.01,0,0),.09,4,9,1.)
start('Vessel')
shape=[(.098,.0),(.145,.065),(.192,.24),(.183,.35),(.084,.425),(.082,.47),(.106,.48),(.103,.51),(.072,.511),(.065,.392),(.13,.25)]
for l in range(len(shape)-1):
    for j in range(14):
        def pot(t,h):
            r,v=shape[h];return V((sin(t*tau/14)*r,v,cos(t*tau/14)*r))
        a,b,c,d=pot(j,l),pot(j+1,l),pot(j+1,l+1),pot(j,l+1)
        face([a,b,c,d],13 if l<8 else 15,(b-a).cross(d-a),[(j/14,shape[l][1]*1.92),((j+1)/14,shape[l][1]*1.92),((j+1)/14,shape[l+1][1]*1.92),(j/14,shape[l+1][1]*1.92)])
rod((0,.20,0),(0,.254,0),.14,15,12)
for side in [-1,1]:
    def handle(t):return V((side*(.097+.081*sin(t*pi)+.067*t),.438-.114*t,0))
    for j in range(5):rod(handle(j/5),handle((j+1)/5),.016,13,5)
start('Herbs')
for i in range(9):
    u=V((sin(i*2.39),0,cos(i*2.39)))
    p=u*U(.02,.096);b=p+u*U(.04,.137)+Y*U(.18,.44)
    rod(p,b,.007,14,4,.48)
    for j in range(5):
        d=(u+Y*U(.06,1.3)+u.cross(Y)*(-1)**j).normalized()
        a=p.lerp(b,(j+1)/6);e=a+d*.101;w=Y.cross(d).normalized()*.03
        face([a,a.lerp(e,.4)+w+Y*.018,e,a.lerp(e,.4)-w+Y*.018],14,Y)
start('Bower')
for j in range(8):
    a=V(((j-3.5)*.138,0,0));b=a+V((U(-.065,.07),U(-.45,-.21),U(.05,.085)))
    rod(a,b,.006,0,4)
    for k in range(8):
        p=a.lerp(b,U(.38,1.))
        d=V((U(-.065,.065),U(-.15,-.082),U(-.065,.05)));edge=d.cross(Z).normalized()*.026
        face([p,p+.36*d+edge,p+d,p+.36*d-edge],14 if j%3 else 3,Z)
objects={}
for name,(vs,fs,uv) in parts.items():
    me=bpy.data.meshes.new(name)
    me.from_pydata(vs,[],fs);me.update()
    lay=me.uv_layers.new(name='Atlas')
    lay.data.foreach_set('uv',np.array(uv,dtype=np.float32).reshape(-1))
    me.materials.append(mat)
    ob=bpy.data.objects.new(name,me);sc.collection.objects.link(ob)
    objects[name]=ob
bpy.ops.export_scene.gltf(filepath=str(folder/'early_parts.glb'),export_format='GLB',export_materials='NONE',export_texcoords=True,export_normals=True,export_yup=True,export_cameras=False,export_lights=False)
if '--' in sys.argv and len(sys.argv)>sys.argv.index('--')+1:
    dest=Path(sys.argv[sys.argv.index('--')+1]).resolve();dest.mkdir(exist_ok=True,parents=True)
    for i,ob in enumerate(objects.values()):
        ob.location=((i%5-2)*1.44,0,(4-i//5)*1.57)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=11
            area.spaces.active.region_3d.view_location=(0,0,3.2)
            area.spaces.active.shading.color_type='TEXTURE'
    bpy.ops.wm.save_as_mainfile(filepath=str(dest/'Kivi-Pronks-Moodulid.blend'),compress=True)
print('EARLY_KIT_OK',len(objects))
