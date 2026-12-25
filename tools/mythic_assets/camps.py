"""python3 tools/mythic_assets/camps.py assets/mythic/village [names]
Dwellings and camp furniture of orcs, goblins and trolls (camps_orc.py, camps_goblin.py, camps_troll.py)."""
import sys,os,traceback,importlib,zlib
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from campkit import Camp
if __name__=="__main__":
    out=sys.argv[1];os.makedirs(out,exist_ok=True);tot=0
    for kind in ("orc","goblin","troll"):
        if not os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)),"camps_%s.py"%kind)):continue
        for name,f in importlib.import_module("camps_"+kind).LIST.items():
            if sys.argv[2:] and not any(q in name for q in sys.argv[2:]):continue
            try:a=Camp(name,zlib.crc32(name.encode())%9973);f(a);n=a.save(out);m=a.save_far(out,kind);s=os.path.getsize(f"{out}/{name}.glb")+os.path.getsize(f"{out}/{name}_far.glb");tot+=s;print(name,n,m,s//1024,"KB",[(q,sum(len(p["f"]) for p in b.parts)) for q,b in a.sets.items() if b.parts],flush=True)
            except Exception:print("FAILED",name);traceback.print_exc(limit=-3)
    print("total",tot//1024,"KB")
