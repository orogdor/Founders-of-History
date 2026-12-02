"""Five deterministic game variants from visually reviewed HF source meshes."""
import numpy as np, math

def source_key(kind,version):
    if kind in {'harpy','stone_golem'}:return f'{kind}_{version}'
    if kind=='wolf' and version in (2,3,5):return f'{kind}_{version}'
    if kind=='unicorn' and version==3:return 'unicorn_3'
    return kind+'_1'

def apply(meshes,kind,version):
    from mathutils import Vector
    if version==1 and kind!='bog_beast':return
    pts=[o.matrix_world@v.co for o in meshes for v in o.data.vertices]
    lo=Vector([min(p[i] for p in pts) for i in range(3)]);hi=Vector([max(p[i] for p in pts) for i in range(3)])
    h=hi.z-lo.z;mid=(lo+hi)*.5
    width=[1,.94,1.10,1.04,.98][version-1];head=[1,1.06,.94,1.10,.96][version-1]
    for obj in meshes:
        for v in obj.data.vertices:
            p=v.co;z=(p.z-lo.z)/h
            if kind in {'dragon','griffin','wolf','unicorn'}:
                p.x=mid.x+(p.x-mid.x)*width
                p.y=mid.y+(p.y-mid.y)*[1,1.05,.96,1.08,.98][version-1]
                p.z=lo.z+(p.z-lo.z)*(1+(head-1)*max(0,(z-.65)/.35))
            else:
                influence=max(0,min(1,(z-.70)/.16))
                p.x=mid.x+(p.x-mid.x)*width*(1+(head-1)*influence)
                p.y=mid.y+(p.y-mid.y)*(1+(head-1)*influence)
                p.z=lo.z+h*(z+math.sin(z*math.pi)*[0,.015,-.012,.025,-.02][version-1])
        obj.data.update()
    if kind in {'harpy','stone_golem'}:return
    palettes={
        'orc':[(.45,.49,.25),(.44,.49,.38),(.26,.35,.17),(.61,.55,.29),(.64,.69,.49)],
        'goblin':[(.45,.54,.27),(.65,.48,.22),(.40,.47,.40),(.25,.39,.19),(.62,.64,.40)],
        'troll':[(.5,.51,.47),(.52,.42,.29),(.36,.44,.49),(.62,.53,.39),(.31,.34,.36)],
        'dragon':[(.60,.23,.12),(.18,.37,.22),(.26,.25,.23),(.67,.54,.34),(.24,.34,.43)],
        'bog_beast':[(.38,.44,.23),(.48,.37,.22),(.32,.43,.36),(.47,.37,.18),(.32,.37,.40)],
        'forest_spirit':[(.36,.27,.15),(.66,.65,.56),(.38,.20,.12),(.59,.53,.42),(.26,.28,.19)],
        'wolf':[(.51,.49,.44),(.78,.76,.66),(.31,.33,.34),(.52,.35,.24),(.55,.58,.59)],
        'unicorn':[(.8,.78,.67),(.60,.62,.62),(.53,.32,.18),(.67,.57,.39),(.48,.54,.60)],
        'griffin':[(.65,.50,.29),(.35,.25,.19),(.80,.77,.62),(.44,.45,.43),(.63,.39,.23)]}
    target=np.array(palettes[kind][version-1],dtype=np.float32);seen=set()
    for obj in meshes:
      for mat in obj.data.materials:
       if not mat or not mat.use_nodes:continue
       bsdf=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
       if not bsdf or not bsdf.inputs['Base Color'].links:continue
       node=bsdf.inputs['Base Color'].links[0].from_node
       if node.type!='TEX_IMAGE' or not node.image or node.image.name in seen:continue
       image=node.image;seen.add(image.name)
       pixels=np.empty(len(image.pixels),dtype=np.float32);image.pixels.foreach_get(pixels)
       rgba=pixels.reshape((-1,4));rgb=rgba[:,:3];r,g,b=rgb.T
       light=rgb@np.array([.2126,.7152,.0722]);maximum=rgb.max(axis=1)
       if kind=='bog_beast':mask=(g>r*1.10)&(g>b*1.2)&(maximum>.12)
       elif kind in {'orc','goblin'}:mask=(g>r*.82)&(g>b*1.15)&(maximum>.12)
       elif kind=='troll':mask=(rgb.max(axis=1)-rgb.min(axis=1)<maximum*.38)&(maximum>.12)
       elif kind=='dragon':mask=(r>g*1.08)&(r>b*1.15)&(maximum>.1)
       elif kind=='forest_spirit':mask=(r>g*.95)&(maximum>.1)
       else:mask=maximum>.13
       tint=target/max(.01,float(target@np.array([.2126,.7152,.0722])))
       value=[1,.91,1.05,.95,1.06][version-1]
       graded=np.clip(light[:,None]*tint*value,0,1)
       blend=.80 if kind not in {'wolf','unicorn','griffin'} else .55
       rgb[mask]=rgb[mask]*(1-blend)+graded[mask]*blend
       if kind=='forest_spirit' and version==3:
        leaves=(g>r*1.1)&(g>b*1.2);rgb[leaves]=np.clip(light[leaves,None]*np.array([1.7,.75,.22]),0,1)
       image.pixels.foreach_set(pixels);image.update();image.pack()
