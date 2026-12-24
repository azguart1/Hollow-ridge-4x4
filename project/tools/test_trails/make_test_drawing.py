"""Makes TEST_ONLY_drawing.json: sample trails for trying tools/bigtrails.py. They are NOT the owner's trails and must never go into maps/.
Run:  python3 tools/test_trails/make_test_drawing.py"""
import numpy as np, json, os, sys
R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0,R+'/tools'); import bigmap_core as C, bigmap_look as K
m,H,W,s=K.load(R+'/maps/bigcountry'); half=(m['cells']-1); D=H[::4,::4].astype('f4').copy(); n=len(D); L=W[::2,::2]; wet=(L>D+.1); road=np.vstack([np.array(l['points']) for l in json.load(open(R+'/maps/bigcountry_roads/main_roads.json'))['lines']])
c=lambda p:(int(round((p[1]+half)/8)),int(round((p[0]+half)/8))); lines=[]; notes=[]; crossings=[]
def way(a,b,grade,dry=True):      # like a person who looks at the height lines
    i,j=c(a),c(b); q=C.plan(D,(np.where(wet,30. if dry else 0.,0)+1).astype('f4'),8.0,i[0]*n+i[1],j[0]*n+j[1],grade); P=np.c_[(q%n)*8.-half,(q//n)*8.-half]; P[0]=a; P[-1]=b; return P[np.r_[np.arange(0,len(P)-1,3),len(P)-1]]
def add(i,kind,name,P,who='TEST A',say=()):
    P=[[round(float(x),1),round(float(z),1)] for x,z in P]; lines.append(dict(id=i,kind=kind,name=name,points=P,who=who[-1]*8,by=who)); l=np.r_[0,np.cumsum(np.hypot(*np.diff(np.array(P),axis=0).T))]
    for f,t in say: notes.append(dict(text=t,x=round(float(np.interp(f*l[-1],l,[p[0] for p in P])),1)+3,z=round(float(np.interp(f*l[-1],l,[p[1] for p in P])),1)-2,who=who[-1]*8,by=who))
at=lambda x,z: tuple(road[np.hypot(*(road-[x,z]).T).argmin()])
add('test01','trail','Test Granite',way(at(-1600,-1700),(-1900,-2050),.3),say=[(.3,'Rock garden here'),(.55,'big ledge'),(.8,'Big rocks to climb here')])
cl={q['name']:q for q in m['climbs']}; q=cl['The Widowmaker']; a,b=np.array(q['foot']),np.array(q['top']); add('test02','climb','',[a-(b-a)*.2,a,(a+b)/2,b,b+(b-a)*.15])
add('test03','trail','Test Swamp',way(at(900,2050),(500,2330),.3),who='TEST B',say=[(.2,'Deep mud here'),(.4,'mud hole with water'),(.62,'log bridge over mud'),(.8,'Logs across here')])
add('test04','trail','',way(at(1500,500),(1750,120),.32),say=[(.25,'Keep this part easy'),(.7,'tight squeeze then a rock staircase')])
add('test05','trail','Test Timber',way(at(-1800,-600),(-2150,-300),.3),say=[(.3,'3 big logs'),(.6,'log wall')])
P=way(at(-250,-700),(150,-420),.2); g=np.random.default_rng(1); l=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.arange(0,l[-1],5.); add('test06','trail','Test Driven In',np.c_[np.interp(t,l,P[:,0]),np.interp(t,l,P[:,1])]+g.normal(0,.5,(len(t),2)),say=[(.5,'Tire pit here')]); mid=P[len(P)//3]
add('test07','trail','',[mid+[-150,120],mid+[-60,70],mid,mid+[70,-60],mid+[160,-90]],who='TEST B')
add('test08','trail','Test River',way(at(-150,520),(180,480),.3,False),say=[(.95,'ask Joe about this')])
q=cl['The Wall']; a,b=np.array(q['foot']),np.array(q['top']); add('test09','climb','Test Wall',[a-(b-a)*.25,a,(a+b)/2,b,b+(b-a)*.15],say=[(.55,'rock garden')])
add('test10','trail','',[(640,1010),(600,1050),(540,1075),(480,1060),(430,1020)],who='TEST B',say=[(.35,'make this extreme'),(.6,'Tire pit here')])
q=cl['Avalanche Chute']; a,b=np.array(q['foot']),np.array(q['top']); add('test11','trail','Test Too Steep',[a,a+(b-a)*.5,b,b+(b-a)*.4])
f=m['fords'][28]['at']; add('test12','trail','',way((f[0]-120,f[1]+60),(f[0]+140,f[1]-40),.3,False),say=[(.5,'Water crossing here')])
add('test14','trail','Test Mud Easy',way(at(-60,-500),(-330,-330),.2),say=[(.3,'Deep mud here'),(.55,'Water crossing here'),(.8,'mud hole')])
add('test15','trail','Test Mud Hard',way(at(250,-300),(20,-130),.2),who='TEST B',say=[(.03,'hard'),(.3,'Deep mud here'),(.55,'puddle'),(.8,'Water crossing here')])
add('test16','trail','Test Mud Extreme',way(at(430,100),(250,60),.2),say=[(.03,'make this extreme'),(.3,'Deep mud here'),(.6,'mud hole')])
notes.append(dict(text='Rock garden here',x=-1000,z=1000)); add('test13','trail','Test Short',[(-200,-900),(-190,-885)])
json.dump(dict(format='hollow_ridge_roads',version=1,map='bigcountry_roads',lines=lines,crossings=crossings,places=[],notes=notes),open(os.path.dirname(os.path.abspath(__file__))+'/TEST_ONLY_drawing.json','w'),indent=0); print(len(lines),'test trails')
