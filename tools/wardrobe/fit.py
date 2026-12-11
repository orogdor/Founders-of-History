"""Fit project garments to the animated HC bodies and bake their skin-coverage masks.

Run from the project root with Python, NumPy, SciPy and VTK. Source and target glTFs
stay in their own bind poses. Only the finished skin is loaded by the game.
"""
import base64
import json
import os
import struct
import tempfile
from headwear import make as make_headwear
from preserved_textiles import ITEMS as PAINTED
from belts import make as make_belt
from drape import shape, simplify, cut_options, boot_tucks, finish_openings
from copy import deepcopy
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation

PEOPLE = Path("assets/people")
OUT = PEOPLE / "hc/tailor/fitted"
TYPES = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def write_glb(path, document, blob):
    """Replace a complete binary asset atomically, leaving unchanged imports alone."""
    payload = json.dumps(document,separators=(",",":")).encode()
    payload += b" "*((-len(payload))%4)
    content = (struct.pack("<4sIIII",b"glTF",2,28+len(payload)+len(blob),len(payload),0x4e4f534a) +
               payload + struct.pack("<II",len(blob),0x004e4942) + blob)
    if path.exists() and path.read_bytes()==content:
        return
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as file:
            temporary = Path(file.name)
            file.write(content)
        if path.exists():
            os.chmod(temporary,path.stat().st_mode & 0o777)
        os.replace(temporary,path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


class GLB:
    def __init__(self, path):
        data = path.read_bytes()
        length = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20+length])
        self.blob = data[28+length:]

    def array(self, key):
        a = self.doc["accessors"][key]
        v = self.doc["bufferViews"][a["bufferView"]]
        dtype = np.dtype(TYPES[a["componentType"]])
        width = WIDTH[a["type"]]
        start = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.ndarray((a["count"], width), dtype, self.blob, start,
                          (v.get("byteStride", dtype.itemsize*width), dtype.itemsize))

    def parts(self):
        for mesh in self.doc["meshes"]:
            for prim in mesh["primitives"]:
                yield mesh["name"], {k:self.array(i) for k,i in prim["attributes"].items()}, self.array(prim["indices"]).reshape(-1,3)

    def bind(self):
        skin = self.doc["skins"][0]
        names = [self.doc["nodes"][i]["name"].lower() for i in skin["joints"]]
        matrices = self.array(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
        return names, np.linalg.inv(matrices)[:,:3,3]


def unit(vector):
    return vector / np.maximum(np.linalg.norm(vector,axis=-1,keepdims=True),1e-10)


def blend(points, joints, weights, matrices, offsets):
    aligned = np.einsum("nkij,nj->nki",matrices[joints],points)
    return ((aligned+offsets[joints])*weights[:,:,None]).sum(axis=1)


def face_skin(body, part, triangles):
    # A ray from the underside of the chin can reach a shirt even though
    # the chin is above its neckline. A turned head must keep that skin.
    head = body.bind()[0].index("head")
    weights = (part["WEIGHTS_0"] * (part["JOINTS_0"] == head)).sum(axis=1)
    return weights[triangles].max(axis=1) > .10


class Fitter:
    def __init__(self, sex):
        body = "man" if sex=="male" else "woman"
        self.sex, self.body = sex, body
        self.hc = GLB(PEOPLE / f"hc/base/base_{sex}.glb")
        source = GLB(PEOPLE / f"bodies/{body}.glb")
        names, old = source.bind()
        names_hc, target = self.hc.bind()
        self.joint_map = np.array([names_hc.index(n) for n in names],dtype="u2")
        self.rot = np.repeat(np.eye(3)[None],len(old),axis=0)
        # Match the direction and length of limb segments without inheriting
        # Blender bone roll or the different handedness of the finger frames.
        successors = {"pelvis":"spine_01","spine_01":"spine_02","spine_02":"spine_03","spine_03":"neck_01","neck_01":"head"}
        for side in ["l","r"]:
            for chain in [("clavicle","upperarm","lowerarm","hand","middle_01"),("thigh","calf","foot","ball")]:
                successors.update({a+"_"+side:b+"_"+side for a,b in zip(chain,chain[1:])})
        for i,name in enumerate(names):
            if name not in successors:continue
            j = names.index(successors[name])
            a, b = old[j]-old[i], target[self.joint_map[j]]-target[self.joint_map[i]]
            axis = np.cross(unit(a),unit(b))
            angle = np.arctan2(np.linalg.norm(axis),np.dot(unit(a),unit(b)))
            rotate = Rotation.from_rotvec(unit(axis)*angle).as_matrix()
            self.rot[i] = rotate @ (np.eye(3)+(np.linalg.norm(b)/np.linalg.norm(a)-1)*np.outer(unit(a),unit(a)))
        self.offset = target[self.joint_map]-np.einsum("nij,nj->ni",self.rot,old)
        _, hc, faces = next(self.hc.parts())
        self.hc_positions = hc["POSITION"]
        self.centers = hc["POSITION"][faces].mean(axis=1)
        self.face_skin = face_skin(self.hc,hc,faces)
        self.normals = unit(hc["NORMAL"][faces].mean(axis=1))
        # The HC back is deeper than some source coats below the shoulder
        # blades. A sleeve can completely enclose this skin during a pose
        # even when the bind-pose panel sits several centimetres inside it.
        chest = target[names_hc.index("spine_03")]
        self.upper_back = ((abs(self.centers[:,0]) < .27) &
                           (self.centers[:,1] > chest[1]-.14) &
                           (self.centers[:,1] < chest[1]+.085) &
                           (self.centers[:,2] < chest[2]-.045) &
                           (self.normals[:,2] < -.16))
        # Smooth displacement between the two body surfaces. Normals in the
        # search metric keep the front and back of a thin limb separate.
        reference = cKDTree(np.hstack((hc["POSITION"],hc["NORMAL"]*.045)))
        locations, shifts = [], []
        for name,part,_ in source.parts():
            if not name.startswith("body_"):continue
            pos,normal = self.pose(part)
            _,index = reference.query(np.hstack((pos,normal*.045)))
            delta = hc["POSITION"][index]-pos
            # Transfer thickness along the surface normal, preserving the
            # garment's tailored contour and seam locations in the tangent plane.
            shifts.append(normal*np.clip((delta*normal).sum(axis=1),-.075,.075)[:,None])
            locations.append(np.hstack((pos,normal*.035)))
        self.surface = cKDTree(np.concatenate(locations))
        self.shift = np.concatenate(shifts)

    def pose(self, part):
        joints, weights = part["JOINTS_0"], part["WEIGHTS_0"]
        return (blend(part["POSITION"],joints,weights,self.rot,self.offset),
                unit(blend(part["NORMAL"],joints,weights,self.rot,np.zeros_like(self.offset))))

    def fit(self, part):
        pos, normal = self.pose(part)
        dist, index = self.surface.query(np.hstack((pos,normal*.035)),k=16)
        weights = 1/(.012+dist)**2
        pos += (self.shift[index]*weights[:,:,None]).sum(axis=1)/weights.sum(axis=1)[:,None]
        return pos+normal*.004, normal

    def coverage(self, triangles, covers_head=False, covers_torso=False):
        # Test short outward rays from HC skin triangles against the garment.
        # Openings at a collar or sleeve naturally leave the underlying skin.
        tree = cKDTree(triangles.mean(axis=1))
        _,near = tree.query(self.centers,k=min(40,len(triangles)))
        tri = triangles[near]
        a,b = tri[:,:,1]-tri[:,:,0],tri[:,:,2]-tri[:,:,0]
        direction = self.normals[:,None,:]
        cross = np.cross(direction,b)
        det = (a*cross).sum(axis=2)
        inv = np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-9)
        offset = self.centers[:,None,:]-tri[:,:,0]
        u = (offset*cross).sum(axis=2)*inv
        q = np.cross(offset,a)
        v = (direction*q).sum(axis=2)*inv
        t = (b*q).sum(axis=2)*inv
        front = t >= -.025
        if covers_torso:
            # Only the panel on the same side of the chest can cover these
            # triangles. A front opening must not cut through to the back.
            face = unit(np.cross(a,b))
            facing = (face*direction).sum(axis=2)
            front |= self.upper_back[:,None] & (facing > .30) & (t >= -.090)
        hidden = ((abs(det)>1e-9)&(u>=0)&(v>=0)&(u+v<=1)&front&(t<.22)).any(axis=1)
        if not covers_head:hidden &= ~self.face_skin
        keys=np.unique(np.rint(self.centers[hidden]*1000).astype("<i2"),axis=0)
        return base64.b64encode(keys.tobytes()).decode()

    def export(self, item):
        doc = deepcopy(self.hc.doc)
        for key in ["meshes","materials","bufferViews","accessors"]:doc[key]=[]
        for key in ["images","textures","samplers","animations"]:doc.pop(key,None)
        blob=bytearray()
        def add(values,kind,component):
            values=np.ascontiguousarray(values,dtype=TYPES[component])
            blob.extend(b"\0"*((-len(blob))%4))
            view=len(doc["bufferViews"])
            doc["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":values.nbytes})
            blob.extend(values.tobytes())
            a={"bufferView":view,"componentType":component,"type":kind,"count":len(values)}
            if kind=="VEC3":
                a.update(min=values.min(axis=0).tolist(),max=values.max(axis=0).tolist())
            doc["accessors"].append(a)
            return len(doc["accessors"])-1
        skin=doc["skins"][0]
        skin["inverseBindMatrices"]=add(self.hc.array(skin["inverseBindMatrices"]),"MAT4",5126)
        root=doc["nodes"][doc["scenes"][0]["nodes"][0]]
        root["children"]=[i for i in root["children"] if "mesh" not in doc["nodes"][i]]
        for node in doc["nodes"]:
            node.pop("mesh",None);node.pop("skin",None)
        positions=[];normals=[];joints=[];weights=[];shading=[];indices=[];count=0
        paint_uv=[]
        names=self.hc.bind()[0]
        custom=make_headwear(item,self.sex,names.index("head"))
        if item=="med_belt_pouch":
            custom=make_belt(item,self.sex,names)
        elif item=="mil_crossbelts":
            shell=[];coat_faces=[];coat_bones=[];coat_weights=[];offset=0
            for _,part,faces in GLB(PEOPLE / f"clothes/mil_team_coat/{self.body}.glb").parts():
                coat,norm=self.fit(part)
                shell.append(coat+norm*.022)
                coat_faces.append(faces.astype(int)+offset)
                coat_bones.append(self.joint_map[part["JOINTS_0"]])
                coat_weights.append(part["WEIGHTS_0"])
                offset+=len(coat)
            custom=make_belt(item,self.sex,names,tuple(np.concatenate(v) for v in (shell,coat_faces,coat_bones,coat_weights)))
        if custom:
            pos,normal,bind,weight,faces=custom
            positions.append(pos);normals.append(normal);joints.append(bind);weights.append(weight);indices.append(faces)
            shading.append(np.ones(len(pos))*.95)
        else:
            from patterns import SOURCE
            slot=SOURCE["items"][item]["slot"]
            lift={"shirt":0.0,"legs":.002,"feet":.004,"torso":.008,"armor":.012,"cuirass":.018,
                  "outer":.022,"belt":.026,"apron":.030,"jewelry":.031}.get(slot,.004)
            if item=="mil_team_surcoat":lift=.027
            src = GLB(PEOPLE / f"clothes/{item}/{self.body}.glb")
            for _,part,faces in src.parts():
                pos,normal=self.fit(part)
                if item in PAINTED:paint_uv.append(part["TEXCOORD_0"])
                pos=shape(pos,normal,item,slot,self.sex)+normal*lift
                positions.append(pos);normals.append(normal);joints.append(self.joint_map[part["JOINTS_0"]])
                weights.append(part["WEIGHTS_0"]);indices.append(faces.astype(int)+count);count+=len(pos)
                shading.append(part["COLOR_0"][:,0] if "COLOR_0" in part else np.ones(len(pos)))
        pos=np.concatenate(positions);faces=np.concatenate(indices)
        if not custom:
            pos = finish_openings(pos, faces, slot, item)
        # Bake coverage before decimation along the original, finely sampled cut.
        covers_torso = slot in ("shirt","torso","outer","armor","cuirass")
        hide="" if custom else self.coverage(pos[faces],slot=="head",covers_torso)
        options={} if custom else cut_options(pos,item,slot,self.sex)
        cuts={key:{"index":i,"hide":self.coverage((pos+delta)[faces],slot=="head",covers_torso)} for i,(key,delta) in enumerate(options.items())}
        # Fit morphs belong to the footwear, independently of the player's hem choice.
        if not custom:
            options.update(boot_tucks(pos,item))
        nrm=np.concatenate(normals);skin_joints=np.concatenate(joints);skin_weights=np.concatenate(weights)
        ao=np.concatenate(shading)
        if not custom:
            budget={"feet":540,"belt":380,"head":520,"shirt":780,"armor":1040,"cuirass":920,
                    "outer":1160,"torso":1120,"legs":940}.get(slot,790)
            keep,faces=simplify(pos,faces,budget)
            pos,nrm,skin_joints,skin_weights,ao=(v[keep] for v in (pos,nrm,skin_joints,skin_weights,ao))
            options={key:delta[keep] for key,delta in options.items()}
            if paint_uv:paint_uv=np.concatenate(paint_uv)[keep]
        # Distances to actual cut edges drive hems and stitches in the shader.
        _,unique=np.unique(np.rint(pos*100000).astype(int),axis=0,return_inverse=True)
        welded=unique[faces]
        edges,count_edges=np.unique(np.sort(welded[:,[0,1,1,2,2,0]].reshape(-1,2),axis=1),axis=0,return_counts=True)
        ends=np.unique(edges[count_edges==1])
        edge_pos=pos[np.isin(unique,ends)]
        dist=cKDTree(edge_pos).query(pos)[0] if len(edge_pos) else np.full(len(pos),.25)
        uv=pos[:,[0,1]].copy()
        uv[:,1]*=-1  # metre coordinates, consistent with Godot screen-down textile UVs
        colors=np.ones((len(pos),4));colors[:,0]=np.minimum(dist/.25,1)
        colors[:,1]=np.clip(ao,0,1)
        colors[:,2]=np.clip(nrm[:,2]*1.7+.5,0,1)
        colors[:,3]=(pos[:,1]-pos[:,1].min())/max(np.ptp(pos[:,1]),.001)
        attributes={k:add(np.asarray(v),t,c) for k,v,t,c in [
            ("POSITION",pos,"VEC3",5126),("NORMAL",nrm,"VEC3",5126),
            ("TEXCOORD_0",uv,"VEC2",5126),("TEXCOORD_1",paint_uv if item in PAINTED else np.column_stack((dist,uv[:,0]+uv[:,1])),"VEC2",5126),
            ("COLOR_0",colors,"VEC4",5126),("JOINTS_0",skin_joints,"VEC4",5123),("WEIGHTS_0",skin_weights,"VEC4",5126)]}
        prim={"attributes":attributes,"indices":add(faces.ravel(),"SCALAR",5123 if len(pos)<65536 else 5125),"material":0}
        doc["materials"]=[{"name":"Cloth","doubleSided":True}]
        doc["meshes"]=[{"name":item,"primitives":[prim]}]
        if options:
            prim["targets"]=[{"POSITION":add(delta,"VEC3",5126)} for delta in options.values()]
            doc["meshes"][0]["extras"]={"targetNames":list(options)}
            doc["meshes"][0]["weights"]=[0.0]*len(options)
        root["children"].append(len(doc["nodes"]))
        doc["nodes"].append({"name":item,"mesh":0,"skin":0})
        blob.extend(b"\0"*((-len(blob))%4))
        doc["buffers"]=[{"byteLength":len(blob)}]
        filename=f"{item}_{self.sex}.glb"
        write_glb(OUT/filename,doc,blob)
        entry = {"file":"fitted/"+filename,"hide":hide}
        if cuts:
            entry["cuts"] = cuts
        if not custom and slot == "feet":
            entry["tuck"] = "tuck_high" if pos[:,1].max() > .25 else "tuck_low"
        return entry


if __name__=="__main__":
    from patterns import assets
    OUT.mkdir(exist_ok=True,parents=True)
    for sex,items in assets().items():
        fitter=Fitter(sex)
        manifest={item:fitter.export(item) for item in sorted(items)}
        (OUT/f"{sex}.json").write_text(json.dumps(manifest,separators=(",",":"))+"\n")
        print(f"{sex}: {len(manifest)} fitted patterns",flush=True)
