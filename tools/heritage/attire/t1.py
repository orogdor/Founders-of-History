import sys,time;sys.path.insert(0,'.')
from loft import *
from drape import drape
t=time.time();s=Shape('male');s.hz=.0;print('shape',time.time()-t);t=time.time()
pc=Piece(s,'tunic')
p=torso(s,pc,.56,ease=.016,neck=(.095,.085,.075),belt=1.08,flare=.20,nf=13,amp=.03,seed=3)
y=p['P'][...,1];p['pin']=np.clip(np.maximum(smooth(1.20,1.30,y),np.exp(-((y-1.08)/.012)**2)*1.0),0,1);p['pin'][p['pin']<.05]=0
for sd in 'lr':
    q=sleeve(s,pc,sd,.98,ease=.016,cuff=.007,flare=.004,seed=5);q['pin']=np.zeros(q['P'].shape[:2]);q['pin'][:]=1-smooth(.02,.10,abs(q['P'][...,0])-s.sx);q['pin'][q['pin']<.05]=0;q['pin'][-3:]=1
print('loft',time.time()-t);t=time.time()
b=s.b
save(b,'/tmp/a0.glb',[pc.mesh()])
drape(s,pc);print('sim',time.time()-t)
save(b,'/tmp/a1.glb',[pc.mesh()])
print(sum(len(q['f']) for q in pc.parts))
