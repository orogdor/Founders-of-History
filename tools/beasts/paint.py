import numpy as np
def ramp(x,a,b):
    t=np.clip((np.asarray(x)-a)/(b-a),0,1);return t*t*(3-2*t)
def bump(x,c,w):return np.exp(-((np.asarray(x)-c)/w)**2)
def flat(v,c):return np.tile(np.asarray(c,float),(len(v),1))
def mix(c,d,w):
    w=np.clip(np.asarray(w),0,1)[:,None];return c*(1-w)+np.asarray(d,float)*w
_rng=np.random.default_rng(11);_k=_rng.normal(0,1,(24,3));_p=_rng.uniform(0,6.28,24)
def noise(v,f,first=0,count=8):
    s=0
    for i in range(first,first+count):s=s+np.sin((v@_k[i])*f+_p[i])
    return s/np.sqrt(count)/1.2
def mottle(v,amount,f):return 1+amount*noise(v,f)+amount*.5*noise(v,f*2.7,8)
def neck_bones(b,at):
    """neck chain weights for points of the mane"""
    y=np.array([b.bones[k]["at"] for k in ("chest","neck1","neck2","head")]);d=y[3]-y[0];d/=np.linalg.norm(d)
    s=(at-y[0])@d;k=(y-y[0])@d
    w1=np.clip((s-k[1]*.4)/(k[2]*.6),0,1);w2=np.clip((s-(k[1]+k[2])*.5)/max(1e-6,k[2]-k[1]*.6),0,1);w3=np.clip((s-(k[2]*.35+k[3]*.65))/max(1e-6,(k[3]-k[2])*.35),0,1)
    return [("chest",1-w1),("neck1",w1*(1-w2)),("neck2",w1*w2*(1-w3)),("head",w1*w2*w3)]
def pick(table,i):return [a for a,_ in table],[np.asarray(w)[i] for _,w in table]
