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
    HALF={'pebbles':5,'garden':0,'ledge':2.6,'ledges':7,'gully':5,'squeeze':3.5,'jumble':6,'log':1.6,'poles':3.8}; notes=[]; total={}
    for t in SD:
        mix=O['mix'][str(t.stars)]; k=int(R.integers(0,len(mix))); s=14.0; got=[]
        while s<t.len-16:
            nm=mix[k%len(mix)]; k+=1
            if nm in('garden','pebbles') and got and got[-1][0]==nm: continue      # never the same thing twice in a row
            L=O['garden']['length'][t.stars]*R.uniform(.8,1.2); half=L/2+.6 if nm in('garden','pebbles') else HALF[nm]; best=None
            for q in np.arange(s+half,min(s+half+O['every'][t.stars],t.len-13-half),1.5):
                if not clear(t,q,half): continue
                g=max(abs(t.grade(q+e)) for e in (-half,0,half)); b=t.bend(q)
                if b>.9 or (nm in('garden','pebbles') and g>.42) or (g>O['too_steep'] and nm in('ledge','ledges','jumble','squeeze','gully','log')): continue
                c=g*1.2+b*.7+(q-s)*.012+R.uniform(0,.15)
                if best is None or c<best[0]: best=(c,q,g)
            if best is None:
                if k%4==0: s+=8
                continue
            _,q,g=best; ease=float(np.clip(1.12-g*1.1,.4,1.0))      # the steeper it is, the smaller the rocks
            if nm in('garden','pebbles'): garden(t,q,L,ease)
            else: dict(ledge=ledge,ledges=ledges,gully=gully,squeeze=squeeze,jumble=jumble,log=log,poles=poles)[nm](t,q,ease)
            got.append([nm,round(q,1)]); s=q+half+O['every'][t.stars]*R.uniform(.25,.6); total[nm]=total.get(nm,0)+1
        for q in np.arange(8,t.len-8,3.0):      # stones along the edges, where the hill was cut
            w=R.choice([-1,1]); 
            if R.random()<.16+.05*t.stars and mt.query(t.at(q))[0]>7: wall(t,q,w,.7,1.62)
        notes.append(dict(name=t.name,things=got))
    json.dump(notes,open('/tmp/side_things.json','w')); print('side trails:',total)
def axis(e): x,y,z,w=e['rot']; v=np.array([2*(x*z+w*y),1-2*(x*x+y*y)]); l=np.hypot(*v); return v/l if l>1e-6 else np.array([0,1.])
