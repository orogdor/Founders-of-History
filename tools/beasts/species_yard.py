"""Poultry."""
import numpy as np
from sculpt import Beast
from pieces import *
from paint import *

def hen(cock=False):
    s=dict(near=5200,mid=1500,far=300,cell=.0040,soft=.018,fur=.011,shells=6,iris=[.62,.28,.05]);k=1.12 if cock else 1.
    s["eye"]=dict(r=.0052*k,out=[1,.05,.2],look=[1,.05,.2]);s["_eye"]=np.array([.0135,.372,.108])*k
    s["move"]=dict(type="bird")
    def build(s):
        b=Beast("hen");P=lambda *p:[q*k for q in p]
        b.bone("root",None,[0,0,0]);b.bone("body","root",P(0,.205,-.01));b.bone("neck1","body",P(0,.245,.060));b.bone("neck2","neck1",P(0,.305,.085));b.bone("head","neck2",P(0,.352,.092),P(0,.358,.150));b.bone("jaw","head",P(0,.358,.112))
        b.bone("tail1","body",P(0,.235,-.095))
        for sd,x in (("l",1),("r",-1)):
            b.bone("wing_"+sd,"body",P(.058*x,.235,.035));b.bone("wing2_"+sd,"wing_"+sd,P(.070*x,.205,-.030))
            b.bone("thigh_"+sd,"body",P(.038*x,.175,-.005));b.bone("shin_"+sd,"thigh_"+sd,P(.042*x,.120,.022));b.bone("foot_"+sd,"shin_"+sd,P(.040*x,.070,-.022));b.bone("toe_"+sd,"foot_"+sd,P(.040*x,.008,.005))
        R=lambda rows:[P(*r) for r in rows]
        b.loft(R([[0,.262,-.125,.016,.016,.020],[0,.235,-.095,.040,.034,.044],[0,.210,-.045,.066,.050,.068],[0,.205,.015,.072,.056,.070],[0,.215,.060,.056,.052,.058],[0,.232,.085,.036,.036,.040]]),"body",.02*k,up="axial")
        b.loft(R([[0,.225,.050,.044,.044,.046],[0,.270,.078,.031,.032,.034],[0,.320,.090,.021,.022,.023],[0,.352,.095,.0175,.018,.0185]]),[(0,"body"),(.25,"neck1"),(.7,"neck2"),(1,"head")],.02*k,up="axial",tag="neck")
        b.loft(R([[0,.362,.090,.0150,.0150,.0150],[0,.366,.108,.0145,.0145,.0145],[0,.363,.122,.0095,.0095,.0095]]),"head",.008*k,up="axial",tag="head")
        # folded wing, a leaf on the side
        b.loft(R([[.060,.232,.050,.010,.022,.022],[.071,.220,.010,.012,.036,.036],[.069,.212,-.045,.011,.036,.030],[.052,.214,-.095,.008,.022,.016],[.034,.224,-.125,.005,.008,.007]]),[(0,"wing_l"),(.45,"wing_l"),(.7,"wing2_l"),(1,"wing2_l")],.005*k,up=(0,1,0),tag="wing",mirror=True)
        b.loft(R([[.036,.180,.000,.026,.032,.032],[.041,.140,.014,.018,.021,.020],[.042,.112,.012,.011,.012,.012],[.041,.086,-.008,.0065,.007,.007]]),[(0,"body"),(.2,"thigh_l"),(.62,"thigh_l"),(.85,"shin_l"),(1,"shin_l")],.012*k,up=(0,0,1),tag="thigh",mirror=True)
        b.ball(P(.0118,.366,.108),[.004*k,.007*k,.008*k],"head",.004*k,"brow",mirror=True);return b
    s["build"]=build
    def coat(v,n,i):
        v=v/k
        if cock:
            c=flat(v,[.050,.040,.035]);gold=[.62,.26,.055];c=mix(c,gold,ramp(v[:,1]+v[:,2]*.6,.262,.30));c=mix(c,[.36,.085,.025],bump(v[:,1],.235,.022)*(np.abs(v[:,0])>.045));c=mix(c,[.03,.075,.060],(np.abs(v[:,0])>.045)*bump(v[:,1],.198,.014));c=mix(c,gold,ramp(v[:,1],.235,.25)*ramp(-v[:,2],.02,.08)*.8)
        else:
            c=flat(v,[.33,.165,.070]);c=mix(c,[.44,.25,.115],ramp(v[:,1],.27,.32));c=mix(c,[.50,.33,.18],ramp(-v[:,1],-.19,-.15));sc=np.sin(v[:,2]*230+3*np.sin(v[:,1]*190));c=mix(c,[.12,.060,.032],ramp(sc,.2,.8)*.55*ramp(-v[:,1],-.29,-.25));c=mix(c,[.16,.08,.04],bump(v[:,1],.285,.014)*.5)
        c=mix(c,[.52,.050,.035],ramp(v[:,1],.352,.358)*ramp(v[:,2],.098,.104));return c*mottle(v,.14,70.)[:,None]
    s["coat"]=coat;s["length"]=lambda v,n,i:np.clip(.75-.55*ramp(v[:,1]/k,.335,.355)+.5*bump(v[:,1]/k,.17,.03),0,1);s["skin"]=lambda v,n,i:ramp(v[:,1]/k,.352,.358)*ramp(v[:,2]/k,.098,.104)
    def extra(m,b,s,near):
        P=lambda *p:[q*k for q in p];horn=[.60,.42,.16]
        tube(m,[P(0,.366,.118)+[.0062*k],P(0,.363,.132)+[.0048*k],P(0,.354,.146)+[.0008]],horn,HORN,"head",8 if near else 5,rings=6 if near else 3);tube(m,[P(0,.359,.116)+[.0050*k],P(0,.355,.130)+[.0034*k],P(0,.352,.139)+[.0006]],horn,HORN,"jaw",7 if near else 4,rings=5 if near else 3)
        g=1.7 if cock else .9;red=[.50,.030,.022]
        q=Beast("comb");q.loft([[0,.376*k,.120*k,.0024,.005*g*k,.006],[0,.380*k,.106*k,.0026,.009*g*k,.008],[0,.380*k,.090*k,.0026,.010*g*k,.008],[0,.376*k,.074*k,.0020,.006*g*k,.004]],"head",.002,(.002,.002),up="axial")
        for z in (.116,.106,.096,.086,.077):q.ball([0,(.380+.0075*g)*k,z*k],[.0022*k,.0080*g*k,.0036*k],"head",.002)
        solid(m,q,.0018 if near else .004,420 if near else 60,lambda v,n:np.outer(np.ones(len(v)),red),SKIN,"head")
        q=Beast("wattle")
        for x in (1,-1):q.ball([.006*x*k,(.350-.006*g)*k,.112*k],[.0026*k,.0095*g*k,.0058*k],"head",.001)
        solid(m,q,.0018 if near else .004,200 if near else 40,lambda v,n:np.outer(np.ones(len(v)),red),SKIN,"jaw")
        leg=[.56,.38,.13]
        for x,sd in ((1,"l"),(-1,"r")):
            sd_=6 if near else 4;tube(m,[P(.041*x,.098,.002)+[.0062*k],P(.040*x,.070,-.022)+[.0052*k]],leg,HORN,"shin_"+sd,sd_,rings=3);tube(m,[P(.040*x,.072,-.022)+[.0054*k],P(.040*x,.036,-.010)+[.0044*k],P(.040*x,.008,.003)+[.0052*k]],leg,HORN,"foot_"+sd,sd_,rings=5)
            for a,l in ((-.45,.036),(0,.044),(.45,.036),(np.pi,.020)):
                d=np.array([np.sin(a)*x,0,np.cos(a)]);o=np.array([.040*x,.007,.004]);tube(m,[[*(o*k),.0044*k],[*((o+d*l*.6+[0,-.0015,0])*k),.0034*k],[*((o+d*l+[0,-.004,0])*k),.0010*k]],leg,HORN,"toe_"+sd,sd_-1,rings=5 if near else 3)
        dark=[.028,.050,.042] if cock else [.13,.065,.035];n=16 if cock else 13
        # tail feathers: broad blades in a fan; the cock's arch over
        for t in range(2 if near else 1):
            u=np.linspace(-1,1,n);at=np.stack([u*.016,.245-.004*np.abs(u)+t*.006,-.108+0*u],1)*k;out=np.stack([u*.55,1.15-.25*np.abs(u)-t*.25,-.80+0*u],1);fall=np.stack([u*.35,(-1.1 if cock else .5)-0*u,-1.2+0*u],1)
            locks(m,at,out,fall,(.235 if cock else .125)*k*(1-.12*t),(.024 if cock else .030)*k*(1 if near else 1.5),dark if t==0 else np.array(dark)*1.5,lambda i,p:(["tail1"],[np.ones(len(i))]),seed=3+t,spread=.05,normal=np.stack([np.sign(u+.01),0*u+.2,0*u],1),steps=6 if near else 4,taper=.30,stiff=.55 if cock else .35,lift=0.)
        if near:   # flight feathers along the wing
            for x,sd in ((1,"l"),(-1,"r")):
                n=9;u=np.linspace(0,1,n);at=np.stack([x*(.070-.012*u),.205+.010*u,.005-.060*u],1)*k
                locks(m,at,np.stack([x*.10+0*u,-.05+0*u,-1+0*u],1),np.stack([-x*.12+0*u,.12+0*u,-1+0*u],1),.085*k,.020*k,[.20,.095,.045] if not cock else [.035,.05,.045],lambda i,p:(["wing2_"+sd],[np.ones(len(i))]),seed=8,spread=.03,normal=np.tile([x,.1,0],(n,1)),taper=.35,lift=.002)
            if cock:
                n=60;rng=np.random.default_rng(5);a=rng.uniform(-2.6,2.6,n);u=rng.random(n);at=np.stack([np.sin(a)*(.021+.022*(1-u)),.255+.075*u,.080-.0*u-np.cos(a)*(.020+.022*(1-u))],1)*k
                locks(m,at,np.stack([np.sin(a),0*a-.6,-np.cos(a)],1),np.stack([np.sin(a)*.3,0*a-1,-np.cos(a)*.35],1),.060*k,.010*k,[.66,.30,.06],lambda i,p:(["neck1","neck2"],[1-u[i],u[i]]),seed=9,spread=.12,normal=np.stack([np.sin(a),0*a+.1,-np.cos(a)],1),lift=.003)
    s["extra"]=extra;return s

def cock():return hen(True)
