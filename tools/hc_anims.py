"""Kannab mängu liigutusteegi (assets/people/animations/<man|woman>.glb, Quaternius UAL klipid)
HumanCreatori Quaterniuse keha luustikule.

Kasutus: python3 tools/hc_anims.py .
Tulemus: assets/people/hc/animations/hc_male.glb, hc_female.glb
(sama sõlmepuu nagu assets/people/hc/base/base_<sugu>.glb, et Godoti radade nimed klapiksid).

Ülekanne: iga luu maailmapöörde muutus allika puhkeasendi suhtes (D) kantakse sihtluule,
mille puhkeasend on enne pööratud allika puhkeasendi suunda (C): G = D * C * G_puhke.
"""
import os, sys, json, struct, copy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from ual_lib import Source, load_glb, q_to_m_batch, m_to_q_batch

PROJECT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
FINGERS = ("index", "middle", "ring", "pinky", "thumb")


class Target(Source):
    def __init__(self, path):
        self.g, self.bin = load_glb(path)
        self.g.setdefault("animations", [])
        g = self.g
        self.parent = {}
        for i, n in enumerate(g["nodes"]):
            for c in n.get("children", []): self.parent[c] = i
        self.names = [n.get("name", str(i)) for i, n in enumerate(g["nodes"])]
        self.index = {n: i for i, n in enumerate(self.names)}
        order, seen = [], set()
        def visit(i):
            if i in seen: return
            if i in self.parent: visit(self.parent[i])
            seen.add(i); order.append(i)
        for i in range(len(g["nodes"])): visit(i)
        self.order = order
        self.rest_t = np.array([n.get("translation", [0, 0, 0]) for n in g["nodes"]], float)
        self.rest_r = np.array([n.get("rotation", [0, 0, 0, 1]) for n in g["nodes"]], float)
        self.rest_s = np.array([n.get("scale", [1, 1, 1]) for n in g["nodes"]], float)
        self.anims = {}


def key(n):
    return n.lower()


def primary_child(b):
    b = b.lower()
    chain = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01", "neck_01": "head"}
    if b in chain: return chain[b]
    side = b[-2:]
    for a, c in (("clavicle", "upperarm"), ("upperarm", "lowerarm"), ("lowerarm", "hand"), ("hand", "middle_01"),
                 ("thigh", "calf"), ("calf", "foot"), ("foot", "ball")):
        if b.startswith(a): return c + side
    for f in FINGERS:
        if b.startswith(f + "_"):
            k = int(b.split("_")[1]); return f"{f}_{k + 1:02d}" + side
    return None


def secondary(b):
    b = b.lower()
    if any(b.startswith(f + "_") for f in FINGERS) or b.startswith("hand"): return "palm"
    if b.startswith(("clavicle", "upperarm", "lowerarm", "thigh", "calf")): return "fwd"
    return "side"


def frame(p, s):
    p = p / np.linalg.norm(p)
    s = s - p * np.dot(s, p); n = np.linalg.norm(s)
    if n < 1e-6:
        s = np.array([0, 0, 1.0]) - p * p[2]; n = np.linalg.norm(s)
    s = s / n
    return np.stack([p, s, np.cross(p, s)], 1)


def run(src_path, tgt_path, out_path):
    S = Source(src_path); T = Target(tgt_path)
    Sr, Sp = S.globals(S.rest_t[None], S.rest_r[None]); Sr, Sp = Sr[0], Sp[0]
    Tr, Tp = T.globals(T.rest_t[None], T.rest_r[None]); Tr, Tp = Tr[0], Tp[0]
    sidx = {key(n): i for n, i in S.index.items()}
    tidx = {key(n): i for n, i in T.index.items()}
    joints = [T.names[j] for j in T.g["skins"][0]["joints"]]
    bones = [b for b in joints if key(b) in sidx and "leaf" not in b.lower() and key(b) != "root"]
    # kalibratsioon
    C = {}
    def d(idx, P, b):
        c = primary_child(b)
        if key(b) == "head" or c is None: return np.array([0, 1.0, 0])
        if c not in idx: return None
        return P[idx[c]] - P[idx[key(b)]]
    def palm(idx, P, side):
        return P[idx["index_01" + side]] - P[idx["pinky_01" + side]]
    order = sorted(bones, key=lambda b: T.order.index(tidx[key(b)]))
    for b in order:
        ds, dd = d(sidx, Sp, b), d(tidx, Tp, b)
        if ds is None or dd is None:
            par = T.names[T.parent[tidx[key(b)]]]
            C[b] = C.get(par, np.eye(3)); continue
        kind = secondary(b)
        if kind == "palm":
            side = b[-2:].lower(); ss = palm(sidx, Sp, side); sd = palm(tidx, Tp, side)
        elif kind == "fwd":
            ss = sd = np.array([0, 0, 1.0])
        else:
            ss = sd = np.array([1.0, 0, 0])
        C[b] = frame(ds, ss) @ frame(dd, sd).T
    ratio = Tp[tidx["pelvis"]][1] / Sp[sidx["pelvis"]][1]
    print("puusa kõrguse suhe", round(ratio, 3), "luid", len(bones))
    clips = {}
    for name in S.anims:
        times, Tt, Rr = S.sample(name, 30)
        Gr, Gp = S.globals(Tt, Rr)
        nf = len(times); G = {}
        for b in order:
            i = sidx[key(b)]
            D = Gr[:, i] @ Sr[i].T
            G[b] = D @ (C[b] @ Tr[tidx[key(b)]])[None]
        rots = {}
        for b in order:
            ti = tidx[key(b)]; p = T.parent.get(ti)
            pn = T.names[p] if p is not None else None
            if pn in G: Pg = G[pn]
            else: Pg = np.repeat(Tr[p][None], nf, 0) if p is not None else np.repeat(np.eye(3)[None], nf, 0)
            rots[b] = m_to_q_batch(np.transpose(Pg, (0, 2, 1)) @ G[b])
        ip = sidx["pelvis"]; tp = tidx["pelvis"]
        pos = Tp[tp][None] + (Gp[:, ip] - Sp[ip][None]) * ratio
        pp = T.parent[tp]
        ptrans = (Tr[pp].T @ (pos - Tp[pp][None]).T).T
        ptrans = ptrans / T.rest_s[pp][None] if np.allclose(T.rest_s[pp], T.rest_s[pp][0]) else ptrans
        clips[name] = (times, rots, ptrans)
    write(T, tidx, clips, out_path)


def decimate(times, vals, tol, rot):
    n = len(times); keep = [0]; k = 0
    def err(a, b):
        if b - a <= 1: return 0
        t = (times[a + 1:b] - times[a]) / (times[b] - times[a])
        mid = vals[a][None] * (1 - t[:, None]) + vals[b][None] * t[:, None]
        if rot:
            mid /= np.linalg.norm(mid, axis=1, keepdims=True)
            dd = np.abs(np.sum(mid * vals[a + 1:b], 1)); return np.max(2 * np.arccos(np.clip(dd, -1, 1)))
        return np.max(np.linalg.norm(mid - vals[a + 1:b], axis=1))
    j = 2
    while j < n:
        if err(k, j) > tol: keep.append(j - 1); k = j - 1
        j += 1
    keep.append(n - 1); keep = sorted(set(keep))
    return times[keep], vals[keep]


def compact(g, binb):
    """Ainult luustik, silmade väike võrk (ilma materjalita) ja animatsioonid: pildid ja keha andmed välja."""
    g["images"] = []; g["textures"] = []; g["materials"] = []; g.pop("samplers", None)
    used_meshes = {n["mesh"] for n in g["nodes"] if "mesh" in n}
    used = []
    def take(i):
        if i not in used: used.append(i)
    for mi, m in enumerate(g["meshes"]):
        if mi not in used_meshes: m["primitives"] = []; continue
        for pr in m["primitives"]:
            pr.pop("material", None); pr.pop("targets", None)
            for k in pr["attributes"]: take(pr["attributes"][k])
            if "indices" in pr: take(pr["indices"])
    for sk in g["skins"]:
        if "inverseBindMatrices" in sk: take(sk["inverseBindMatrices"])
    for a in g["animations"]:
        for sm in a["samplers"]: take(sm["input"]); take(sm["output"])
    remap = {}; acc = []; views = []; out = bytearray()
    for i in used:
        a = dict(g["accessors"][i]); v = g["bufferViews"][a["bufferView"]]
        while len(out) % 4: out.append(0)
        off = len(out); out.extend(binb[v.get("byteOffset", 0): v.get("byteOffset", 0) + v["byteLength"]])
        nv = {k: v[k] for k in v if k not in ("byteOffset", "buffer")}; nv["buffer"] = 0; nv["byteOffset"] = off
        views.append(nv); a["bufferView"] = len(views) - 1
        acc.append(a); remap[i] = len(acc) - 1
    for m in g["meshes"]:
        for pr in m["primitives"]:
            pr["attributes"] = {k: remap[v] for k, v in pr["attributes"].items()}
            if "indices" in pr: pr["indices"] = remap[pr["indices"]]
    for sk in g["skins"]:
        if "inverseBindMatrices" in sk: sk["inverseBindMatrices"] = remap[sk["inverseBindMatrices"]]
    for a in g["animations"]:
        for sm in a["samplers"]: sm["input"] = remap[sm["input"]]; sm["output"] = remap[sm["output"]]
    keep = [mi for mi, m in enumerate(g["meshes"]) if m["primitives"]]
    mm = {o: n for n, o in enumerate(keep)}
    g["meshes"] = [g["meshes"][i] for i in keep]
    for n in g["nodes"]:
        if "mesh" in n: n["mesh"] = mm[n["mesh"]]
    g["accessors"] = acc; g["bufferViews"] = views
    while len(out) % 4: out.append(0)
    return g, out


def write(T, tidx, clips, path):
    g = copy.deepcopy(T.g); binb = bytearray(T.bin)
    # keha võrk ära (luustiku jaoks jääb väike silmade võrk)
    arm = g["nodes"][T.index["Armature"]]
    drop = {T.index[n] for n in ("Body", "Eyebrows") if n in T.index}
    arm["children"] = [c for c in arm["children"] if c not in drop]
    for i in drop: g["nodes"][i].pop("mesh", None); g["nodes"][i].pop("skin", None)
    def acc(arr, typ, minmax=False):
        arr = np.ascontiguousarray(arr, np.float32)
        while len(binb) % 4: binb.append(0)
        off = len(binb); binb.extend(arr.tobytes())
        g["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": arr.nbytes})
        a = {"bufferView": len(g["bufferViews"]) - 1, "componentType": 5126, "count": len(arr), "type": typ}
        if minmax: a["min"] = [float(arr.min())]; a["max"] = [float(arr.max())]
        g["accessors"].append(a); return len(g["accessors"]) - 1
    anims = []
    for name, (times, rots, ptrans) in clips.items():
        samplers, channels = [], []
        for b, q in rots.items():
            t, v = decimate(times, q, 0.004, True)
            samplers.append({"input": acc(t[:, None], "SCALAR", True), "output": acc(v, "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": tidx[key(b)], "path": "rotation"}})
        t, v = decimate(times, ptrans, 0.001, False)
        samplers.append({"input": acc(t[:, None], "SCALAR", True), "output": acc(v, "VEC3"), "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": tidx["pelvis"], "path": "translation"}})
        anims.append({"name": name, "samplers": samplers, "channels": channels})
    g["animations"] = anims
    g, binb = compact(g, binb)
    g["buffers"] = [{"byteLength": len(binb)}]
    g.setdefault("asset", {})["extras"] = {"generated": "tools/hc_anims.py", "source": "Quaternius Universal Animation Library 1 & 2 (CC0)"}
    js = json.dumps(g, separators=(",", ":")).encode()
    while len(js) % 4: js += b" "
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binb))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(binb), 0x004E4942) + bytes(binb)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(out)
    print(path, len(clips), "klippi", len(out) // 1024, "kB")


if __name__ == "__main__":
    A = f"{PROJECT}/assets/people/animations"; H = f"{PROJECT}/assets/people/hc"
    run(f"{A}/man.glb", f"{H}/base/base_male.glb", f"{H}/animations/hc_male.glb")
    run(f"{A}/woman.glb", f"{H}/base/base_female.glb", f"{H}/animations/hc_female.glb")
