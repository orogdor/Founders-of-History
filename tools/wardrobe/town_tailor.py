"""Build the town hats and shoulder garments in Blender 4.3. Run at project root:
blender -b --factory-startup --python-exit-code 1 --python tools/wardrobe/town_tailor.py
Add -- /path/to/collection.blend to keep the editable models.
Uses the project's NumPy/SciPy wardrobe tools, and the original CC0 HC bind matrices.
"""
from copy import deepcopy
from math import cos, sin, tau
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit import GLB, PEOPLE, TYPES, write_glb

DEST = PEOPLE / 'hc' / 'tailor' / 'town'
NAMES = ['hide_roll', 'woven_dome', 'turned_cap', 'bycocket', 'slashed_bonnet', 'boater', 'watch_cap']
PANELS = 32


class Hat:
    # Pattern dimensions in metres from the crown. Forward is +Z in the game.
    def __init__(self, sex):
        self.top, self.rx, self.rz, self.cz = ((1.810, .101, .120, -.004) if sex == 'male'
                                               else (1.767, .096, .117, -.009))
        self.verts, self.tris, self.tones = [], [], []

    def point(self, x, h, z, tone):
        self.verts.append((x, -(z + self.cz), self.top + h))
        self.tones.append(tone)
        return len(self.verts)-1

    def rows(self, rows, closed=True):
        for a,b in zip(rows, rows[1:]):
            for i in range(len(a) if closed else len(a)-1):
                j=(i+1)%len(a)
                self.tris += [(a[i],a[j],b[i]),(b[i],a[j],b[j])]

    def turn(self, profile, tone=0., deform=None, cap=False, segments=PANELS):
        rows=[]
        for r,h in profile:
            ring=[]
            for j in range(segments):
                a=tau*j/segments
                x,y,z = deform(a,r,h) if deform else (self.rx*sin(a)*r,h,self.rz*cos(a)*r)
                ring.append(self.point(x,y,z,tone))
            rows.append(ring)
        self.rows(rows)
        if cap:
            last=rows[-1]
            mid=np.mean([self.verts[i] for i in last],axis=0)
            center=self.point(mid[0],mid[2]-self.top,-mid[1]-self.cz,tone)
            self.tris.extend((i,last[(j+1)%segments],center) for j,i in enumerate(last))

    def bead(self,x,h,z,r,tone=1.):
        def place(a,rad,height):
            return x+sin(a)*rad,height,z+cos(a)*rad
        self.turn([(r*.33,h-r*.92),(r,h),(r*.65,h+r*.76)],tone,place,True,10)

    def shape(self, period):
        def nape(a,r,h):
            # Leave the brow clear. A deeper back covers the hairline.
            s=min(1.,max(0.,-h/.070))
            return self.rx*r*sin(a),h-.022*s*(1.-cos(a)),self.rz*r*cos(a)
        if period==0:
            # Hand-laced hide and an irregular turned fur roll.
            def pelt(a,r,h):
                t=r*(1.+.026*cos(8*a)+.019*sin(5*a))
                x,y,z=nape(a,t,h)
                return x,y+.004*sin(6*a)*r,z
            self.turn([(1.,-.071),(1.075,-.036),(.94,-.008),(.65,.012),(.27,.019)],0.,pelt,True)
            self.turn([(1.,-.070),(1.13,-.077),(1.18,-.061),(1.17,-.043),(1.04,-.030)],.47,pelt)
            for i in [-1,0,1]:
                a=.7+i*.14
                self.bead(self.rx*1.16*sin(a),-.061,self.rz*1.16*cos(a),.0075)
        elif period==1:
            # Pieced round cap with a separate tablet-woven band.
            def stitched(a,r,h):
                return nape(a,r*(1.+.018*cos(8*a)),h)
            self.turn([(1.,-.070),(1.055,-.046),(1.01,-.015),(.84,.006),(.56,.022),(.19,.031)],0.,stitched,True)
            self.turn([(1.,-.069),(1.08,-.070),(1.095,-.050),(1.06,-.045)],.46,nape)
            self.bead(0,.034,0,.012,.50)
        elif period==2:
            # Bent wool cap. Offset the tip gradually so the edge stays seated.
            def bend(a,r,h):
                b=max(0.,(h+.038)/.164)
                x,y,z=nape(a,r,h)
                return x-.032*b*b,y-.038*b**3,z+.094*b*b
            self.turn([(1.,-.077),(1.04,-.048),(.99,-.004),(.82,.028),(.64,.060),
                       (.455,.085),(.34,.107),(.17,.123)],0.,bend,True,24)
            self.turn([(1.,-.072),(1.07,-.074),(1.105,-.039),(1.034,-.037)],.49,nape)
        elif period==3:
            # A pointed brim with the sides and back turned up.
            def brim(a,r,h):
                f=max(0.,cos(a))
                x,y,z=nape(a,r,h)
                return x, y+max(0.,r-1.)*(.133-.137*f**4),z+.087*max(0.,r-1.)*f**5
            self.turn([(1.,-.068),(1.07,-.035),(.99,-.003),(.72,.035),(.25,.057)],0.,nape,True)
            self.turn([(.96,-.065),(1.20,-.075),(1.43,-.058),(1.44,-.051),
                       (1.38,-.045),(1.19,-.064),(1.04,-.058)],.48,brim)
            self.bead(.132,-.016,.070,.012)
        elif period==4:
            # Gathered cloth, asymmetric brim and a small cluster of pearls.
            def slouch(a,r,h):
                x,y,z=nape(a,r*(1.+.048*cos(10*a)),h)
                s=min(1.,max(0.,(h+.066)/.065))
                return x-.039*s,y+.019*sin(a)*s,z-.018*s
            self.turn([(1.,-.060),(1.27,-.040),(1.45,-.023),(1.40,.007),
                       (1.02,.024),(.30,.031)],0.,slouch,True,40)
            self.turn([(.99,-.073),(1.07,-.073),(1.085,-.052),(1.,-.045)],.45,nape)
            for i in [-1,0,1]:
                self.bead(.056+i*.011,-.065+i*.004,.110-i*.007,.0085 if not i else .0062)
        elif period==5:
            # Straw boater. The crease and silk ribbon follow the oval brim.
            def brim(a,r,h):
                return self.rx*r*sin(a),h+.006*cos(2*a),self.rz*cos(a)*(1.+.79*(r-1.))
            self.turn([(1.,-.059),(1.78,-.063),(1.795,-.056),(1.045,-.050),
                       (1.008,.044),(.98,.052),(.83,.053)],0.,brim,True)
            self.turn([(1.067,-.051),(1.062,-.017)],.48,brim)
        elif period==6:
            # Ribbed knit with a folded cuff and a crown seam.
            def knit(a,r,h):
                x,y,z=nape(a,r*(1.+.022*cos(a*8)),h)
                bend=max(0.,(h+.025)/.1)
                return x,y,z-.05*bend*bend
            self.turn([(1.03,-.08),(1.065,-.047),(1.068,-.015),(.98,.027),
                       (.68,.057),(.25,.071)],0.,knit,True)
            self.turn([(1.,-.077),(1.127,-.078),(1.14,-.035),(1.072,-.029)],.44,nape)

    def object(self, name):
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts,[],self.tris)
        assert not mesh.validate(), name
        mesh.update()
        for f in mesh.polygons:
            f.use_smooth=True
            f.material_index=min(2,round(self.tones[f.vertices[0]]*2))
        ob=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(ob)
        for material in materials:
            mesh.materials.append(material)
        return ob



WRAPS = ['pelt_collar', 'woven_shawl', 'pin_mantle', 'dagged_cape', 'ruff', 'kerchief', 'knit_scarf']


class Wrap(Hat):
    """Pattern in shoulder space, in metres above the neck joint."""
    def __init__(self, sex):
        super().__init__(sex)
        self.top = 1.52 if sex == 'male' else 1.485
        self.span = 1.0 if sex == 'male' else .865
        self.cz = -.022

    def loft(self, profile, tone=0., folds=0., count=14, wave=0., tilt=0., dag=0., start=0., end=tau, segments=48):
        """Each section runs from the neck out over the shoulders.
        Section: half width, depth in front, depth at nape, vertical
        offset on shoulder, on chest and at back, weight of folds.
        """
        rows=[]
        closed=end-start>=tau
        for width,front,back,hs,hf,hb,gain in profile:
            ring=[]
            for j in range(segments+int(not closed)):
                a=start+(end-start)*j/segments
                lateral,axial=sin(a),cos(a)
                ripple=sin(count*a+.54)+.33*cos((count+3)*a)
                depth=(front if axial>0 else back)+folds*gain*ripple
                x=lateral*(width+folds*gain*ripple)*self.span
                z=depth*axial
                height=hf if axial>0 else hb
                # High at the armhole, low on chest and shoulder blade.
                y=hs+(height-hs)*abs(axial)**2.7
                y+=gain*(tilt*lateral+wave*ripple-dag*max(0.,cos(16*a))**.45)
                # The upper arm sits behind the chest centre in the HC bind
                # pose. Roll the side over the sleeve before letting it fall.
                z-=.040*lateral*lateral
                if width>.155:
                    coverage=min(1.,max(0.,(abs(lateral)-.29)*1.8))
                    coverage=coverage*coverage*(3.-2.*coverage)
                    clearance=(.086 if self.span==1. else .055)
                    clearance-=.029*max(0.,(width-.155)/.14)
                    clearance-=max(0.,abs(z+.032)-.075)*.36
                    y+=max(0.,clearance-y)*coverage
                if width>.19 and axial<0.:
                    # Follow the back down, rather than flaring like a tent.
                    z+=max(0.,-y-.12)*.17*axial**2
                ring.append(self.point(x,y,z,tone))
            rows.append(ring)
        self.rows(rows[::-1],closed)

    def collar(self, tone, n, ridge, width, depth, high):
        self.loft([(.084,.102,.093,.028,.002,.033,0.),
                   (.088,.104,.097,high,high-.029,high+.006,.28),
                   (width,depth,depth,high-.003,high-.052,high-.015,.64),
                   (width+.009,depth+.005,depth+.004,high-.022,high-.065,high-.037,1.)],
                  tone,ridge,n,.003)

    def scarf_end(self, x, height, z, width, length, slant, stripes=False):
        rows=[]
        for t in (0.,.20,.42,.55,.72,.84,.88,.92,1.):
            row=[]
            for j in range(9):
                f=j/4.-1.
                y=height-t*length-.012*f*t
                front=z+min(.068,t*length*.68)-max(0.,t*length-.16)*.34
                ripple=.004*cos(f*8.+t*2.)
                tone=.48 if stripes and t in [.84,.88] else (.97 if stripes and t==.92 else 0.)
                row.append(self.point(x+f*width+slant*t,y,front+ripple-.011*f*f,tone))
            rows.append(row)
        self.rows(rows[::-1],False)

    def shape(self, period):
        base=(.093,.102,.104,.055,.013,.046,0.)
        over=(.180,.152,.164,.073,-.049,.011,.26)
        fall=(.250,.201,.192,.055,-.140,-.087,.60)
        if period==0:
            # Short mottled hide with a shaggy, uneven edge.
            self.loft([base,over,fall,
                       (.286,.204,.198,.020,-.188,-.190,.89),
                       (.288,.210,.206,-.004,-.22,-.227,1.)],
                      0.,.008,13,.013,.031,.013)
            self.collar(.45,11,.007,.164,.15,.077)
            for x in (-.032,.032):
                self.bead(x,-.097,.178,.011)
        elif period==1:
            # One folded woven rectangle, higher on the fastened shoulder.
            self.loft([base,over,fall,(.271,.209,.191,.011,-.187,-.202,1.)],
                      0.,.004,10,.005,-.038)
            self.loft([(.266,.209,.192,.023,-.163,-.181,.86),
                       (.273,.212,.196,.010,-.190,-.207,1.)],
                      .49,.004,10,.005,-.038)
            self.loft([(.106,.111,.111,.061,.019,.053,.0),
                       (.177,.152,.156,.054,-.057,.017,.19)],.45,.003,10)
            self.bead(-.101,-.032,.119,.019)
        elif period==2:
            # Open asymmetrical wool mantle, pinned off the centre line.
            self.loft([base,over,fall,(.278,.221,.208,.011,-.267,-.265,1.)],
                      0.,.008,11,.005,.021,0.,.37,tau+.12)
            self.loft([(.272,.217,.207,.022,-.243,-.241,.92),
                       (.281,.222,.210,.009,-.270,-.268,1.)],
                      .44,.008,11,.005,.021,0.,.37,tau+.12)
            self.collar(.42,10,.003,.151,.144,.069)
            self.bead(.049,-.077,.163,.023)
            self.bead(.048,-.077,.181,.009,.42)
        elif period==3:
            # A short scalloped shoulder cape with a rolled neck.
            self.loft([base,over,fall,(.267,.209,.190,.034,-.185,-.197,.76),
                       (.284,.213,.197,.025,-.199,-.214,1.)],
                      0.,.006,16,.003,0.,.018,segments=96)
            self.loft([(.279,.214,.199,.027,-.190,-.202,.86),
                       (.286,.217,.202,.019,-.202,-.218,1.)],
                      .46,.006,16,.003,0.,.021,segments=96)
            self.collar(.42,10,.004,.147,.157,.075)
            for i in range(3):
                self.bead(0.,-.098-i*.043,.18+i*.016,.009)
        elif period==4:
            # Set linen ruff. Pleats alternate on the inner and outer edges.
            def ruff(a,r,h):
                wave=sin(a*22)
                height=h+wave*.013*r/.167-.034*cos(a)
                return r*sin(a),height,r*cos(a)*.924
            self.turn([(.091,.030),(.122,.017),(.166,.024),(.169,.042),
                       (.149,.050),(.093,.066)],0.,ruff,segments=110)
            self.turn([(.166,.025),(.171,.030),(.171,.038),(.169,.041)],
                      .39,ruff,segments=110)
        elif period==5:
            # Small folded neckerchief with two separate ends.
            self.collar(0.,7,.005,.135,.139,.064)
            self.scarf_end(.012,-.024,.133,.037,.166,.026)
            self.scarf_end(-.017,-.024,.139,.023,.131,-.016)
            self.bead(.0,-.021,.151,.031,.45)
        else:
            self.collar(.46,9,.006,.136,.146,.080)
            self.collar(0.,12,.003,.170,.172,.051)
            self.scarf_end(.059,-.014,.154,.046,.342,.006,True)
            self.scarf_end(-.067,-.019,.156,.048,.236,.021,True)

    def skin(self, pos, reference, names):
        # Transfer the four strongest influences smoothly from the fitted
        # shirt. Averaging the neighbours avoids cracks between pleats.
        from scipy.spatial import cKDTree
        dist,idx=cKDTree(reference['POSITION']).query(pos,k=6)
        weights=reference['WEIGHTS_0'][idx]
        weights=weights/weights.sum(2,keepdims=True)
        weights=weights/np.maximum(.003,dist[:,:,None])**2
        total=np.zeros((len(pos),len(names)))
        np.add.at(total,(np.arange(len(pos))[:,None,None],reference['JOINTS_0'][idx]),weights)
        total/=total.sum(1,keepdims=True)
        # Keep the collar anchored to the chest when the head turns.
        neck=names.index('neck_01')
        chest=names.index('spine_03')
        total[:,chest]+=total[:,neck]*.67
        total[:,neck]*=.33
        joints=total.argsort(axis=1)[:,-4:][:,::-1]
        weights=np.take_along_axis(total,joints,axis=1)
        return joints,weights/weights.sum(1,keepdims=True)


def export(hc,ob,tones,skin_weights=None):
    # Keep one surface per garment and the exact joint order of the game's base.
    # This avoids a second animation rig or a per-frame attachment script.
    doc=deepcopy(hc.doc)
    for k in ('meshes','materials','bufferViews','accessors'):doc[k]=[]
    for k in ('images','textures','samplers','animations'):doc.pop(k,None)
    blob=bytearray()
    def add(values,kind,component=5126):
        arr=np.ascontiguousarray(values,dtype=TYPES[component])
        blob.extend(b'\0'*(-len(blob)%4))
        view=len(doc['bufferViews'])
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(blob),byteLength=arr.nbytes))
        blob.extend(arr.tobytes())
        a=dict(bufferView=view,componentType=component,type=kind,count=len(arr))
        if kind=='VEC3':a.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
        doc['accessors'].append(a)
        return len(doc['accessors'])-1
    skin=doc['skins'][0]
    skin['inverseBindMatrices']=add(hc.array(skin['inverseBindMatrices']),'MAT4')
    root=doc['nodes'][doc['scenes'][0]['nodes'][0]]
    root['children']=[i for i in root['children'] if 'mesh' not in doc['nodes'][i]]
    for node in doc['nodes']:
        node.pop('mesh',None)
        node.pop('skin',None)
    def game(v):return (v.x,v.z,-v.y)
    pos=np.array([game(v.co) for v in ob.data.vertices])
    normal=np.array([game(v.normal) for v in ob.data.vertices])
    triangles=np.array([tuple(f.vertices) for f in ob.data.polygons])
    assert np.isfinite(pos).all() and np.linalg.norm(normal,axis=1).min()>.99
    joints=np.zeros((len(pos),4),dtype='u2')
    joints[:,0]=hc.bind()[0].index('head')
    weights=np.zeros((len(pos),4))
    weights[:,0]=1.
    if skin_weights is not None:joints,weights=skin_weights(pos)
    uv=pos[:,[0,1]]*[1.,-1.]
    y=pos[:,1]
    h=(y-min(y))/np.ptp(y)
    edge=.067*np.minimum(h*3.,1.)
    colour=np.column_stack((edge/.25,tones,normal[:,2]*.5+.5,h))
    attr={'POSITION':add(pos,'VEC3'),'NORMAL':add(normal,'VEC3'),'TEXCOORD_0':add(uv,'VEC2'),
          'TEXCOORD_1':add(np.column_stack((edge,uv[:,0]+uv[:,1])),'VEC2'),
          'COLOR_0':add(colour,'VEC4'),'JOINTS_0':add(joints,'VEC4',5123),'WEIGHTS_0':add(weights,'VEC4')}
    prim=dict(attributes=attr,indices=add(triangles.ravel(),'SCALAR',5123),material=0)
    doc['materials']=[dict(name='Cloth',doubleSided=True)]
    doc['meshes']=[dict(name=ob.name,primitives=[prim])]
    root['children'].append(len(doc['nodes']))
    doc['nodes'].append(dict(name=ob.name,mesh=0,skin=0))
    blob.extend(b'\0'*(-len(blob)%4))
    doc['buffers']=[dict(byteLength=len(blob))]
    write_glb(DEST/(ob.name+'.glb'), doc,blob)
    print(ob.name,len(pos),'vertices',len(triangles),'triangles')


if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials=[]
    for label, colour in [('Crown',(.14,.28,.31,1)),('Turnback',(.35,.09,.04,1)),('Clasps',(.84,.54,.15,1))]:
        mat=bpy.data.materials.new(label)
        mat.diffuse_color=colour
        materials.append(mat)
    DEST.mkdir(exist_ok=True,parents=True)
    for row,sex in enumerate(['male','female']):
        hc=GLB(PEOPLE/('hc/base/base_'+sex+'.glb'))
        for age,name in enumerate(NAMES):
            hat=Hat(sex)
            hat.shape(age)
            ob=hat.object('town_'+name+'_'+sex)
            export(hc,ob,hat.tones)
            ob.location=(age*.48,row*.50,0)
        reference=GLB(PEOPLE/'hc/tailor/fitted'/('med_wool_'+('cote_' if sex=='male' else 'kirtle_')+sex+'.glb'))
        assert hc.bind()[0]==reference.bind()[0]
        template=next(reference.parts())[1]
        for age,name in enumerate(WRAPS):
            wrap=Wrap(sex)
            wrap.shape(age)
            ob=wrap.object('town_'+name+'_'+sex)
            export(hc,ob,wrap.tones,lambda pos:wrap.skin(pos,template,hc.bind()[0]))
            ob.location=(age*.72,row*.72+1.4,0)
    if '--' in sys.argv:bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index('--')+1])
