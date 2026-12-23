"""Rocks, ledges, tight gaps and logs on the side trails. tools/obstacles.py runs this at its end and lends it all its helpers. Numbers: 'obstacles' in data/side.json."""
import numpy as np, json
def put(G):
    H,ID,fixed,rocks,W,mud,Trail,TR=G['H'],G['ID'],G['fixed'],G['rocks'],G['W'],G['mud'],G['Trail'],G['TR']
    R=np.random.default_rng(1234); G['R']=R; rock=G['rock']; O=json.load(open('data/side.json'))['obstacles']; from scipy.spatial import cKDTree
    class Side(Trail):
        def __init__(t,i,p): P=np.array(p['pts']); t.i=i; t.P=P[:,[0,2]]; t.y=P[:,1]; t.stars=int(p['stars']); t.name=p['name']; t.s=np.r_[0,np.cumsum(np.hypot(*np.diff(t.P,axis=0).T))]; t.len=t.s[-1]; t.kind=p['kind']; t.mud=p['mud']
        def grade(t,s,r=3.0): return (float(H(*t.at(s+r)))-float(H(*t.at(s-r))))/(2*r)
    SD=[Side(i,p) for i,p in enumerate(W.get('paths',[]))]
    if not SD: return
    line=np.vstack([[[*t.at(q),t.i,q] for q in np.arange(0,t.len,.5)] for t in SD]); tree=cKDTree(line[:,:2]); mt=cKDTree(np.vstack([[t.at(q) for q in np.arange(0,t.len,1.)] for t in TR])); tt=G['tt']
    # what was put down for the looks of the main trails must not block a side trail
    def bad(x,z,r): return tree.query((x,z))[0]<r and mt.query((x,z))[0]>5.0
    k0=len(rocks),len(fixed); rocks[:]=[r for r in rocks if not bad(r[1],r[3],max(r[8],r[10])*.8+1.3)]
    fixed[:]=[e for e in fixed if not any(bad(e['pos'][0]+v[0]*q,e['pos'][2]+v[1]*q,1.6) for v in [axis(e)] for q in np.linspace(-e['length']/2,e['length']/2,9))]; print('moved aside for side trails: %d rocks, %d logs'%(k0[0]-len(rocks),k0[1]-len(fixed)))
    def clear(t,s,half):      # room for it: away from both ends, other trails, mud and bends
        if s-half<13 or s+half>t.len-13: return False
        if any(z_[0]=='tirepit' and abs(s-z_[1])<z_[2]/2+9+half for z_ in W['paths'][t.i].get('pits',[])): return False
        for q in np.arange(s-half,s+half+.1,2.0):
            x,z=t.at(q)
            if mud(x,z)>.03 or mt.query((x,z))[0]<9: return False
            for j in tree.query_ball_point((x,z),7.5):
                if int(line[j,2])!=t.i or abs(line[j,3]-q)>22: return False
        return True
    def off(t,x,z,wide): return tree.query((x,z))[0]>=wide*.86+1.42      # does it leave the way free?
    def wall(t,s,w,tall=1.0,close=1.55):
        wide=R.uniform(.55,1.15); x,z=t.spot(s,w*(close+wide*.92))
        if not off(t,x,z,wide) or len(tt.query_ball_point((x,z),wide*.7+.2)): return
        rock(R.choice(['boulder_a','boulder_b','boulder_c','block_a','block_b','shard']),x,z,wide*R.uniform(.65,1.1)*tall,wide,deep=.4,tilt=.2)
    def pebbles(t,s,f,k): garden(t,s,f,k)
    def garden(t,s,L,k):
        n=t.stars; L=L/2; lo,hi=O['garden']['low'][n],O['garden']['high'][n]; hard=R.choice([-1,1]); swap=R.uniform(-L/2,L/2) if n>2 else 99
        for q in np.arange(-L,L+.1,.95):
            for u in np.arange(-1.75,1.8,.86):
                if R.random()>.74+.05*n: continue
                q2=q+R.uniform(-.35,.35); u2=u+R.uniform(-.3,.3); side=hard*(1 if q2<swap else -1); a=np.clip((u2*side+.35)/1.0,0,1); fade=np.clip((L+.7-abs(q2))/2.4,.4,1); h=(lo*(1-a)+hi*a)*fade*k*R.uniform(.7,1.08)      # one side is always kinder, and on hard trails it changes over halfway
                wide=np.clip(h*R.uniform(1.3,2.2)+.13,.22,.75); x,z=t.spot(s+q2,u2); rock(R.choice(['boulder_a','boulder_b','boulder_c','egg','block_a','slab_a','slab_b','wedge']),x,z,max(h,.04),wide)
        for q in np.arange(-L,L+.1,1.9):
            for w in (-1,1):
                if R.random()<.3+.13*n: wall(t,s+q+R.uniform(-.5,.5),w)
    def ledge(t,s,k,high=None):
        h=(high or O['ledge'][t.stars])*k; w=t.way(s); yaw=np.arctan2(-w[1],w[0])+np.pi/2; hard=R.choice([-1,1])
        for u in (-1.35,-.02,1.33): e=.72 if u*hard<-.5 else 1.0; x,z=t.spot(s+R.uniform(-.12,.12),u); rock(R.choice(['block_a','slab_a','slab_b']),x,z,h*e*R.uniform(.92,1.03),.72,yaw=yaw+R.uniform(-.09,.09),long=R.uniform(.9,1.2),deep=.42,tilt=.03,flat=.35)
        for v in (-1,1): wall(t,s+R.uniform(-.4,.4),v,1.1,1.75)
        up=1 if t.grade(s)>=0 else -1
        for _ in range(3): x,z=t.spot(s-up*R.uniform(1.3,2.0),R.uniform(-1.4,1.4)); w2=R.uniform(.14,.26); rock('boulder_a',x,z,w2*.4,w2)
    def ledges(t,s,k): [ledge(t,s+q,k,O['ledge'][t.stars]*e) for q,e in ((-4.6,.6),(0,.8),(4.6,1.0))]
    def gully(t,s,k):      # a V of sloping rock: a wheel on each side
        h=O['gully'][t.stars]*k
        for q in np.arange(-4,4.1,1.15):
            f=np.clip((4.9-abs(q))/2.2,.35,1)
            for w in (-1,1): x,z=t.spot(s+q+R.uniform(-.25,.25),w*R.uniform(1.15,1.45)); rock(R.choice(['egg','boulder_b','slab_b','wedge']),x,z,h*f*R.uniform(.75,1.05),R.uniform(.55,.78)); wall(t,s+q,w,.9,1.95)
            if R.random()<.5: x,z=t.spot(s+q,R.uniform(-.4,.4)); rock('boulder_a',x,z,min(.1,h*.3),R.uniform(.18,.3))
    def squeeze(t,s,k):      # two boulders with just enough room, or two trees made of stone
        g=O['gap'][t.stars]/2
        for w in (-1,1):
            wide=R.uniform(.8,1.2); x,z=t.spot(s+R.uniform(-.3,.3),w*(g+wide*1.02)); rock(R.choice(['boulder_a','boulder_b','block_b','shard']),x,z,R.uniform(1.0,1.9),wide,deep=.36,tilt=.12)
            for q in (-2.4,2.3):
                if R.random()<.7: wall(t,s+q,w,.7,1.9)
        for _ in range(4+t.stars): x,z=t.spot(s+R.uniform(-3,3),R.uniform(-1.2,1.2)); w2=R.uniform(.16,.32); rock(R.choice(['boulder_a','egg','slab_a']),x,z,R.uniform(.04,.05+.04*t.stars)*k,w2)
    def jumble(t,s,k):      # a few big ones right in the way: pick a line
        for q,u in ((-4.2,.75),(-1.6,-.8),(1.1,.7),(3.8,-.65)):
            u*=R.choice([1,1,1,.4]); wide=R.uniform(.62,.85); x,z=t.spot(s+q,u); rock(R.choice(['egg','boulder_a','boulder_b','slab_b']),x,z,O['garden']['high'][t.stars]*1.12*k*R.uniform(.85,1.05),wide,deep=.45)
        for q in (-4,-1.5,1.5,4):
            for w in (-1,1): wall(t,s+q,w,1.0,1.7)
        for _ in range(12): x,z=t.spot(s+R.uniform(-5.4,5.4),R.uniform(-1.5,1.5)); w2=R.uniform(.18,.34); rock(R.choice(['boulder_a','egg','block_a']),x,z,R.uniform(.05,.12)*k,w2)
    lay,across,LOOKS=G['lay'],G['across'],G['LOOKS']
    def log(t,s,k):
        for _ in range(12):
            L=R.uniform(4.2,6.0); look,moss=LOOKS[R.integers(0,len(LOOKS))]; yaw=across(t,s)+R.uniform(-.22,.22)+np.pi*R.integers(0,2)
            if G['tree_free'](t.spot(s,0),yaw,L,.5) and lay(t.spot(s,R.uniform(-.4,.4)),yaw,L,O['log'][t.stars]*R.uniform(.9,1.05),.2,look=str(look),moss=moss,ends=[str(R.choice(['root','broken','cut'])),'broken'],stubs=2): return True
    def poles(t,s,k):
        for q in np.arange(-3,3.1,.68): lay(t.spot(s+q,R.uniform(-.15,.15)),across(t,s+q)+R.uniform(-.05,.05),R.uniform(3.2,3.9),R.uniform(.09,.13),.34,look=str(R.choice(['pine','dead','birch'])),moss=.4,bend=.02,stubs=0,ends=['cut','cut'])
    # ---------- soft tires, and the pits that sidegen.py dug
    import json as _j; TT=_j.load(open('data/obstacle_types.json'))['tires']; tires=G['tires']=[]; quat,about,unit=G['quat'],G['about'],G['unit']; FULL=W['mud_full']
    def tire(kind,x,y,z,M): tires.append([kind]+[round(float(v),3) for v in (x,y,z)]+[round(float(v),4) for v in quat(M)])
    def frame(t,s,tilt=0.0):      # x across the trail, y up, z along it
        w=t.way(s); z=np.array([w[0],0,w[1]]); x=np.cross([0,1,0],z); M=np.c_[x,[0,1,0],z]; return M@about([0,1,0],R.uniform(-tilt,tilt))@about([0,0,1],R.uniform(-tilt,tilt)*.7)
    def tires_(t,s,k):      # rows of big tires standing half in the ground
        n=t.stars; hi=[0,.22,.34,.5,.64][n]*max(k,.7); kind='tractor' if n<4 else 'loader'; T_=TT[kind]; rows=[0,3,4,5,5][n]
        for r in range(rows):
            q=s+(r-(rows-1)/2)*(1.55+.1*n); off=(r%2)*.42
            for m in (-1,0,1,2):
                u=(m-.5)*(T_['width']+.38)+off-.2
                if abs(u)>1.75: continue
                x,z=t.spot(q+R.uniform(-.12,.12),u); kd='mudder' if R.random()<.25 and n<4 else kind; tire(kd,x,float(H(x,z))+hi*R.uniform(.82,1.08)-TT[kd]['radius'],z,frame(t,q,.12))
        for w in (-1,1): wall(t,s+w*rows*.8,w,.8,2.1)
    def level(t,s,L): a,b=t.at(s-L/2-2.4),t.at(s+L/2+2.4); return lambda q: float(np.interp(q,[s-L/2-2.4,s+L/2+2.4],[H(*a),H(*b)]))
    def beam(c,y,yaw,length,radius,tilt=0.0,look=None):
        v=np.array([np.sin(yaw),np.cos(yaw)]); z=unit([v[0],tilt,v[1]]); x=unit(np.cross([0,1,0],z)); M=np.c_[x,np.cross(z,x),z]; fixed.append(dict(pos=[round(float(q),3) for q in (c[0],y,c[1])],rot=[round(float(q),4) for q in quat(M)],length=round(float(length),2),radius=round(float(radius),3),seed=int(R.integers(1,9999)),taper=.95,bend=.02,look=str(look or R.choice(['old','dead','pine'])),moss=.3,stubs=0,ends=['cut','cut']))
    def logtrap(t,s,L,dp):      # logs lying across in deep mud: a wheel drops between them and has to climb out again
        n=t.stars; top=level(t,s,L); gap=[0,0,1.25,1.42,1.6][n]; m=int(L/gap)+1
        for r in range(m):
            q=s+(r-(m-1)/2)*gap+R.uniform(-.1,.1); rad=float(np.clip((dp+[0,0,.02,.07,.13][n]*R.uniform(.3,1.4))/2,.17,.36)); y=top(q)-dp+rad+max(0,dp-2*rad)*.6; beam(t.spot(q,R.uniform(-.12,.12)),y,across(t,q)+R.uniform(-.13,.13)*(1+.4*n),R.uniform(3.7,4.3),rad,R.uniform(-.03,.03))
        for q in (-L/2-.45,L/2+.45): beam(t.spot(s+q,0),top(s+q)+.0,across(t,s+q),4.3,.15)      # the edge of the pit
    def bridge(t,s,L,dp):      # two rails of logs over the mud. Stay on them
        n=t.stars; top=level(t,s,L); w=t.way(s); yaw=np.arctan2(w[0],w[1]); wide=3 if n<4 else 2; rad=.17; run=L+1.9; tilt=(top(s+run/2)-top(s-run/2))/run
        for side in (-1,1):
            for m in range(wide): c=t.at(s)+np.array([-w[1],w[0]])*(side*.88+(m-(wide-1)/2)*rad*2.02); beam(c,top(s)+.13-rad+(m%2)*.015,yaw+np.pi*(m%2),run*R.uniform(.97,1.0),rad*R.uniform(.96,1.03),tilt*(1 if m%2==0 else -1))
        for q in (-L*.27,L*.27): beam(t.spot(s+q,0),top(s+q)-.36,across(t,s+q),3.4,.15)      # what they rest on
    loose=G['loose']=[]
    def tirepit(t,s,L,dp):      # a hole boxed in by logs with loose tires thrown in. They roll, tip and get under the belly. The far end is the gentle way out
        n=t.stars; w=t.way(s); yaw=np.arctan2(w[0],w[1]); nrm=np.array([-w[1],w[0]]); c0=t.at(s); bed=min(float(H(*(c0+w*e))) for e in np.arange(-L*.3,L*.31,1.0)); rad=.2
        for side in (-1,1):      # the walls
            for lv in range(int(np.ceil((dp+.25)/(rad*1.75)))+1):
                for half in (-1,1): beam(c0+nrm*side*(2.55+lv*.07)+w*half*(L/4+.9),bed+.08+rad+lv*rad*1.78,yaw+R.uniform(-.015,.015)+np.pi*(lv%2),L/2+1.7,rad*R.uniform(.92,1.05))
        for q in (-L/2-4.5,L/2+5.6): beam(c0+w*q,float(H(*(c0+w*q)))-.12,yaw+np.pi/2,4.6,.17)      # the edges
        for q in (-L/2-1.0,-L/2-2.8): beam(c0+w*q,float(H(*(c0+w*q)))-.12,yaw+np.pi/2,4.3,.16)      # a step half way down the steep end: something to climb on
        for q in (L/2+1.2,L/2+3.4): beam(c0+w*q,float(H(*(c0+w*q)))-.125,yaw+np.pi/2,4.3,.15)
        done=[]; many=[0,0,17,24,32][n]
        for _ in range(4000):
            if len(done)>=many: break
            q=R.uniform(-L/2+.7,L/2-.7); u=R.uniform(-1.6,1.6); kd=str(R.choice(['tractor','mudder','car','loader'],p=[.46,.28,.12,.14] if n>2 else [.38,.42,.2,0])); T_=TT[kd]; lay_=sum(1 for o in done if np.hypot(q-o[0],u-o[1])<(o[2]+T_['radius'])*.8)
            if lay_>2 or abs(u)+T_['radius']>2.2: continue
            stand=R.random()<.2; y=bed+[0,0,.1,.13,.16][n]+lay_*.5+(T_['radius'] if stand else T_['width']/2); M=frame(t,s+q,1.2)@(about([0,0,1],R.uniform(-.2,.2)) if stand else about([0,0,1],np.pi/2+R.uniform(-.15,.15))); x,z=c0+w*q+nrm*u
            loose.append([kd]+[round(float(v),3) for v in (x,y,z)]+[round(float(v),4) for v in quat(M)]); done.append((q,u,T_['radius']))
    def twister(t,s,k):      # heaps left and right in turn, half a wheelbase apart: one wheel up, one wheel down
        h=[0,.16,.28,.42,.56][t.stars]*max(k,.65)
        for r,q in enumerate(np.arange(-4.4,4.5,1.47)):
            u=(1 if r%2 else -1)*.92; x,z=t.spot(s+q,u); g=float(H(x,z)); rad=min(h*.62,.3); yaw=across(t,s+q)+R.uniform(-.08,.08)
            for e in ((-rad*1.02,0),(rad*1.02,0)): c=t.spot(s+q+e[0],u); beam(c,g+h*.42-rad*.1,yaw,1.6,rad,look='old')
            if h>.3: beam((x,z),g+h-rad*.8,yaw,1.5,rad*.8,look='dead')
    PITS=dict(logtrap=logtrap,bridge=bridge,tirepit=tirepit)
    if 'yard' in W:
        Y=W['yard']; way=np.array(Y['way']); sd=np.array(Y['side']); c0=np.array([Y['pos'][0],Y['pos'][2]]); G['TR']; 
        for k,kind in enumerate(Y['lanes']):
            m0=c0+sd*(k-(len(Y['lanes'])-1)/2)*Y['apart']; pts=[[float(q[0]),float(H(*q)),float(q[1])] for q in (m0+way*e for e in np.arange(-Y['long']/2-4,Y['long']/2+4.1,2.0))]; t=Side(-1,dict(pts=pts,stars=3,name='lane',kind='lane',mud=[])); mid=t.len/2
            if kind in PITS: PITS[kind](t,mid,10.0,json.load(open('data/side.json'))['map']['pits']['drop'][3] if kind=='tirepit' else .5)
            else: dict(tires=tires_,twister=twister)[kind](t,mid,1.0)
        hw,hl=Y['half']; rad=float(np.hypot(hw,hl))*.8; s0=c0-way*(hl+1.5)+sd*(hw*.0+2.0); face=-way; G['places'].append(dict(name=Y['name'],pos=[round(c0[0],1),round(float(H(*c0)),1),round(c0[1],1)],about='Five lanes: tires, a tire pit, a log trap, a log bridge and a frame twister. Practise here.',radius=round(rad,1),sign=[round(float(s0[0]),1),round(float(s0[1]),1),round(float(np.arctan2(face[0],face[1])),2)]))
    HALF={'pebbles':5,'garden':0,'ledge':2.6,'ledges':7,'gully':5,'squeeze':3.5,'jumble':6,'log':1.6,'poles':3.8,'tires':4.6,'twister':5.4}; notes=[]; total={}
    for t in SD:
        mix=O['mix'][str(t.stars)]; k=int(R.integers(0,len(mix))); s=14.0; got=[]
        for q in W['paths'][t.i].get('pits',[]): PITS[q[0]](t,q[1],q[2],q[3]); total[q[0]]=total.get(q[0],0)+1
        while s<t.len-16:
            nm=mix[k%len(mix)]; k+=1
            if nm in('garden','pebbles') and got and got[-1][0]==nm: continue      # never the same thing twice in a row
            L=O['garden']['length'][t.stars]*R.uniform(.8,1.2); half=L/2+.6 if nm in('garden','pebbles') else HALF[nm]; best=None
            for q in np.arange(s+half,min(s+half+O['every'][t.stars],t.len-13-half),1.5):
                if not clear(t,q,half): continue
                g=max(abs(t.grade(q+e)) for e in (-half,0,half)); b=t.bend(q)
                if b>.9 or (nm in('garden','pebbles') and g>.42) or (g>O['too_steep'] and nm in('ledge','ledges','jumble','squeeze','gully','log','tires','twister')): continue
                c=g*1.2+b*.7+(q-s)*.012+R.uniform(0,.15)
                if best is None or c<best[0]: best=(c,q,g)
            if best is None:
                if k%4==0: s+=8
                continue
            _,q,g=best; ease=float(np.clip(1.12-g*1.1,.4,1.0))      # the steeper it is, the smaller the rocks
            if nm in('garden','pebbles'): garden(t,q,L,ease)
            else: dict(ledge=ledge,ledges=ledges,gully=gully,squeeze=squeeze,jumble=jumble,log=log,poles=poles,tires=tires_,twister=twister)[nm](t,q,ease)
            got.append([nm,round(q,1)]); s=q+half+O['every'][t.stars]*R.uniform(.25,.6); total[nm]=total.get(nm,0)+1
        for q in np.arange(8,t.len-8,3.0):      # stones along the edges, where the hill was cut
            w=R.choice([-1,1]); 
            if any(z_[0]=='tirepit' and abs(q-z_[1])<z_[2]/2+9 for z_ in W['paths'][t.i].get('pits',[])): continue
            if R.random()<.16+.05*t.stars and mt.query(t.at(q))[0]>7: wall(t,q,w,.7,1.62)
        notes.append(dict(name=t.name,things=got+[[q[0],q[1]] for q in W['paths'][t.i].get('pits',[])]))
    json.dump(notes,open('/tmp/side_things.json','w')); print('side trails:',total,len(tires),'soft tires',len(loose),'loose tires')
def axis(e): x,y,z,w=e['rot']; v=np.array([2*(x*z+w*y),1-2*(x*x+y*y)]); l=np.hypot(*v); return v/l if l>1e-6 else np.array([0,1.])
