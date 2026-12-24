"""Rocks and downed logs: makes the rock shapes and puts everything on the map.
Run from the project folder: python3 tools/obstacles.py      (add --shapes to only remake the shapes)
Reads data/obstacle_types.json, height.bin and world.json. Writes data/rock_shapes.json and data/obstacles.json.
It never changes the terrain, so run it again whenever the terrain changed."""
import numpy as np, json, sys
from pack_map import heights
from scipy.spatial import ConvexHull
T=json.load(open('data/obstacle_types.json'))

# ---------- rock shapes: a ball cut by planes, with rounded edges. The formula keeps them convex, so what you see is what you hit
def ico(n):
    p=(1+5**.5)/2; V=[(-1,p,0),(1,p,0),(-1,-p,0),(1,-p,0),(0,-1,p),(0,1,p),(0,-1,-p),(0,1,-p),(p,0,-1),(p,0,1),(-p,0,-1),(-p,0,1)]; V=[np.array(v)/np.hypot(1,p) for v in V]
    F=[(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),(3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
    for _ in range(n):
        m={}; G=[]
        def mid(a,b):
            k=(min(a,b),max(a,b))
            if k not in m: q=V[a]+V[b]; V.append(q/np.linalg.norm(q)); m[k]=len(V)-1
            return m[k]
        for a,b,c in F: x,y,z=mid(a,b),mid(b,c),mid(c,a); G+=[(a,x,z),(b,y,x),(c,z,y),(x,y,z)]
        F=G
    return np.array(V),np.array(F)
DIRS,TRIS=ico(3); FAR=ico(2)[1]      # the first 162 points are the coarse ball, for rocks far away
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def shape(d):
    r=np.random.default_rng(d['seed']); s=np.array(d['size'],float); pl=[]      # planes in a space where the rock is about 1 in size
    if d.get('box'):
        n=d.get('sides',4)
        for k in range(n): a=2*np.pi*(k+r.uniform(-.13,.13))/n+.3*(n!=4); pl.append((unit((np.cos(a),r.uniform(-.02,.16),np.sin(a))),r.uniform(.9,1.0)))
        pl+=[(unit((r.uniform(-.03,.03),1,r.uniform(-.03,.03)+d.get('slope',0))),1.0 if not d.get('slope') else .72),(np.array([0,-1.,0]),1.0)]
    for _ in range(d['cuts']): pl.append((unit((r.uniform(-1,1),r.uniform(-.55,1),r.uniform(-1,1))),r.uniform(*d['cut'])))
    N=np.array([p[0] for p in pl]); D=np.array([p[1] for p in pl]); p=d['round']
    u=DIRS/s; L=np.linalg.norm(u,axis=1); g=np.clip(u@N.T,0,None)/D; ball=L*(.72 if d.get('box') else 1.0)
    G=np.c_[g,ball]; soft=(G**p).sum(1)**(1/p); V=DIRS/soft[:,None]
    q=np.sort(G,axis=1); edge=np.clip(1-(q[:,-1]-q[:,-2])/q[:,-1]*7,0,1)      # 1 on edges and corners, where rock gets scuffed
    # few points for the collision shape: keep adding the one that sticks out most
    keep=[int(i) for i in {V[:,k].argmin() for k in range(3)}|{V[:,k].argmax() for k in range(3)}]
    while len(keep)<64:
        H=ConvexHull(V[keep],qhull_options='QJ'); out=(V@H.equations[:,:3].T+H.equations[:,3]).max(1); i=int(out.argmax())
        if out[i]<.012 or i in keep: break
        keep.append(i)
    return dict(id=d['id'],verts=V,edge=edge,hull=V[keep],planes=ConvexHull(V[keep],qhull_options='QJ').equations)
SH=[shape(d) for d in T['rocks']]
json.dump(dict(tris=[int(x) for x in TRIS.ravel()],far=[int(x) for x in FAR.ravel()],shapes=[dict(id=s['id'],verts=[int(round(x*1000)) for x in s['verts'].ravel()],edge=[int(e*99) for e in s['edge']],hull=[int(round(x*1000)) for x in s['hull'].ravel()]) for s in SH]),open('data/rock_shapes.json','w'),separators=(',',':'))
for s in SH: print('%-10s %d hull points, top %.2f'%(s['id'],len(s['hull']),s['verts'][:,1].max()))
if '--shapes' in sys.argv: sys.exit()

# ---------- the map
N=1024; S=2.0; HALF=(N-1)*S/2; W=json.load(open('data/world.json')); HM=heights('data/height.bin'); WATER=W['water']
from PIL import Image
MUD=np.asarray(Image.open('data/splat.png').convert('RGB'))[...,1]/255.
def H(x,z):
    x=np.clip((np.asarray(x,float)+HALF)/S,0,N-1.001); z=np.clip((np.asarray(z,float)+HALF)/S,0,N-1.001); i=x.astype(int); j=z.astype(int); a=x-i; b=z-j
    return (HM[j,i]*(1-a)+HM[j,i+1]*a)*(1-b)+(HM[j+1,i]*(1-a)+HM[j+1,i+1]*a)*b
def up_at(x,z,r=.8): v=np.array([H(x-r,z)-H(x+r,z),2*r,H(x,z-r)-H(x,z+r)]); return v/np.linalg.norm(v)
def mud(x,z): return MUD[int(np.clip(round((z+HALF)/S),0,N-1)),int(np.clip(round((x+HALF)/S),0,N-1))]
trees=np.fromfile('data/trees.bin','<f4').reshape(-1,5)
from scipy.spatial import cKDTree
tt=cKDTree(trees[:,[0,2]]); creek=cKDTree(np.array(W['creek'])[:,[0,2]]); CK=np.array(W['creek'])
def dry(x,z): d,i=creek.query((x,z)); return H(x,z)>WATER+1.0 and not (d<9 and H(x,z)<CK[i,1]+1.0)
R=np.random.default_rng(77)
rocks=[]; fixed=[]; spots=[]; places=[]; clear=[]; gardens=[]
ID={s['id']:k for k,s in enumerate(SH)}
# turning: 3x3 matrices with x right, y up
def about(ax,a): ax=unit(ax); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def lean(n): c=np.cross([0,1,0],n); s=np.linalg.norm(c); return np.eye(3) if s<1e-6 else about(c,np.arctan2(s,n[1]))
def quat(M):
    w=np.sqrt(max(0,1+M[0,0]+M[1,1]+M[2,2]))/2; x=np.sqrt(max(0,1+M[0,0]-M[1,1]-M[2,2]))/2; y=np.sqrt(max(0,1-M[0,0]+M[1,1]-M[2,2]))/2; z=np.sqrt(max(0,1-M[0,0]-M[1,1]+M[2,2]))/2
    return [np.copysign(x,M[2,1]-M[1,2]),np.copysign(y,M[0,2]-M[2,0]),np.copysign(z,M[1,0]-M[0,1]),w]
def rock(kind,x,z,high,wide,yaw=None,deep=.5,tilt=.12,flat=0.0,long=None,turn=None):
    """One rock, its top `high` above the ground, `wide` half across, with `deep` of its height in the ground. flat 0 lies along the slope, 1 lies level."""
    k=ID[kind]; s=SH[k]; yaw=R.uniform(0,2*np.pi) if yaw is None else yaw; n=unit(up_at(x,z,max(wide,.8))*(1-flat)+np.array([0,1,0])*flat); M=lean(n)@about([0,1,0],yaw)@about([R.uniform(-1,1),0,R.uniform(-1,1.0)],R.uniform(-tilt,tilt) if tilt else 0)
    if turn is not None: M=turn
    ext=s['verts'].max(0)-s['verts'].min(0); sx=wide/(ext[0]/2)*R.uniform(.93,1.07); sz=(long or wide)/(ext[2]/2)*R.uniform(.93,1.07); g=float(H(x,z)); sy=high/(1-deep)/ext[1]; low=SH[k]['verts'][:,1]<.15*s['verts'][:,1].max()
    for _ in range(12):
        v=(s['verts']*[sx,sy,sz])@M.T; y=g+(high-(v@n).max())/n[1]; p=v+[x,y,z]; gap=(p[low][:,1]-H(p[low][:,0],p[low][:,2]))       # its widest part must be in the ground all around, or it would look like it floats
        rim=p[low]; r2=np.hypot(v[low][:,0],v[low][:,2]); edge=r2>.75*r2.max(); over=(rim[edge][:,1]-H(rim[edge][:,0],rim[edge][:,2])).max() if edge.any() else 0
        if over<.03: break
        sy*=1.12 if turn is None else 1.06
    y-=max(0,(p[:,1]-H(p[:,0],p[:,2])).min()+.08)      # always a little in the ground
    rocks.append([k]+[round(float(q),3) for q in (x,y,z)]+[round(float(q),4) for q in quat(M)]+[round(float(q),3) for q in (sx,sy,sz)]); return p
def tree_near(x,z,r): return len(tt.query_ball_point((x,z),r))>0

class Trail:
    def __init__(t,i):
        P=np.array(W['trails'][i]['pts']); t.i=i; t.P=P[:,[0,2]]; t.stars=int(W['trails'][i]['stars']); t.name=W['trails'][i]['name']; t.s=np.r_[0,np.cumsum(np.hypot(*np.diff(t.P,axis=0).T))]; t.len=t.s[-1]
    def at(t,s): return np.array([np.interp(s,t.s,t.P[:,0]),np.interp(s,t.s,t.P[:,1])])
    def way(t,s): v=t.at(s+2.5)-t.at(s-2.5); return v/np.linalg.norm(v)
    def spot(t,s,u): v=t.way(s); return t.at(s)+np.array([-v[1],v[0]])*u      # u is metres to the right of the middle, seen along the trail
    def bend(t,s): a,b=t.way(s-6),t.way(s+6); return abs(np.arctan2(a[0]*b[1]-a[1]*b[0],a@b))
TR=[Trail(i) for i in range(len(W['trails']))]
allp=np.vstack([np.c_[t.P,np.full(len(t.P),t.i),t.s] for t in TR]); at=cKDTree(allp[:,:2]); LM=np.array([[l['pos'][0],l['pos'][2]] for l in W['landmarks']])
dense=cKDTree(np.vstack([[t.at(q) for q in np.arange(0,t.len,1.0)] for t in TR]))
def blocks(x,z,wide): return dense.query((x,z))[0]<wide*.85+1.45      # a boulder here would leave no way past, as on the inside of a tight bend
def gates(n): return list(range(30,n-14,27))+[n-5]      # the same as main.gates_of
def free(t,s,half):
    """Can something `half` long stand at s on this trail? Not at the start, a checkpoint, a crossing, in mud or in water."""
    if s-half<62 or s+half>t.len-26: return False
    if any(abs(t.s[g]-s)<half+7 for g in gates(len(t.P))): return False
    for q in np.arange(s-half,s+half+.1,3):
        x,z=t.at(q)
        if not dry(x,z) or mud(x,z)>.12 or np.hypot(x-W['camp'][0],z-W['camp'][2])<55 or np.hypot(*(LM-[x,z]).T).min()<16: return False
        for j in at.query_ball_point((x,z),10.5):
            o=TR[int(allp[j,2])]
            if o is t:
                if abs(allp[j,3]-q)>32: return False
            elif (o.stars,o.i)<(t.stars,t.i) or allp[j,3]<62 or allp[j,3]>o.len-26 or any(abs(o.s[g]-allp[j,3])<10 for g in gates(len(o.P))): return False      # where trails share the ground, the easiest one decides what lies there
    return True

# ---------- things on trails
def rand(p): return R.uniform(*p)
def walls(t,s,chance,side=None):
    for w in ((-1,1) if side is None else (side,)):
        if R.random()>chance: continue
        wide=R.uniform(.75,1.5); x,z=t.spot(s,w*(4.0+wide*.75)); 
        if tree_near(x,z,wide*.8+.3) or blocks(x,z,wide): continue
        rock(R.choice(['boulder_a','boulder_b','boulder_c','block_a','block_b','shard']),x,z,wide*R.uniform(.7,1.15),wide,deep=.38,tilt=.2)
        for _ in range(R.integers(1,4)):      # smaller ones that fell off it
            a=R.uniform(0,6.28); q=wide*R.uniform(1.0,1.5); w2=R.uniform(.18,.42); rock(R.choice(['boulder_a','boulder_b','egg','block_a']),x+np.cos(a)*q,z+np.sin(a)*q,w2*R.uniform(.5,.9),w2,tilt=.3)
def garden(t,s,f):
    L=f['length']/2; hard=R.choice([-1,1]); wob=R.uniform(-.5,.5); a=[]
    for q in np.arange(-L,L+.1,1.22):
        for u in np.arange(-3.4,3.5,1.18):
            if R.random()>f['fill']: continue
            q2=q+R.uniform(-.42,.42); u2=u+R.uniform(-.4,.4); k=np.clip((u2*hard-.35-wob*np.sin(q2*.35))/1.1,0,1); fade=np.clip((L+.8-abs(q2))/2.6,.45,1)      # smaller at both ends
            h=((1-k)*rand(f['easy'])+k*rand(f['hard']))*fade*R.uniform(.8,1.05)
            if k<.4 and R.random()<.22: continue      # gaps on the easy side
            wide=np.clip(h*R.uniform(1.35,2.3)+.14,.26,.95); x,z=t.spot(s+q2,u2); rock(R.choice(['boulder_a','boulder_b','boulder_c','egg','block_a','block_b','slab_a','slab_b','wedge'],p=[.17,.17,.1,.1,.12,.08,.1,.1,.06]),x,z,h,wide)
    for q in np.arange(-L,L+.1,3.4): walls(t,s+q+R.uniform(-.8,.8),f['walls'])
    gardens.append(dict(trail=t.i,start=round(s-L,1),end=round(s+L,1),stars=t.stars,easy=int(-hard)))
def steps(t,s,f):
    hard=R.choice([-1,1]); n=f['count']; up=1 if H(*t.at(s+6))>=H(*t.at(s-6)) else -1; v=t.way(s)
    for r in range(n):
        c=s+(r-(n-1)/2)*f['gap']; u=-3.6; m=r%2
        while u<3.5:
            wide=R.uniform(.72,1.05); mid=u+wide; k=np.clip((mid*hard-.1)/1.5,0,1); h=((1-k)*f['easy']+k*f['hard'])*R.uniform(.88,1.05); x,z=t.spot(c+R.uniform(-.2,.2),mid); w=t.way(c); yaw=np.arctan2(-w[1],w[0])+np.pi/2+R.uniform(-.13,.13)
            rock(R.choice(['block_a','slab_a','slab_b','block_b']),x,z,h,wide*1.06,yaw=yaw,long=R.uniform(.85,1.15),deep=.42,tilt=.05,flat=.35); u+=wide*2
        walls(t,c,.7)
        for _ in range(4): x,z=t.spot(c-up*R.uniform(1.0,1.7),R.uniform(-3.3,3.3)); w2=R.uniform(.15,.3); rock('boulder_a',x,z,w2*.4,w2)
    gardens.append(dict(trail=t.i,start=round(s-n*2.2,1),end=round(s+n*2.2,1),stars=t.stars,easy=int(-hard)))
def squeeze(t,s,f):      # big boulders leave one gap to steer through; on one side they are low enough to put a wheel on
    side=R.choice([-1,1]); mid=side*-.5; g=f['gate']/2
    for q,k in((-3.6,side),(0,-side),(3.4,side)):
        for w in (-1,1):
            wide=R.uniform(.95,1.25); tall=.42 if w==k else R.uniform(.95,1.4); x,z=t.spot(s+q+R.uniform(-.4,.4),mid*(1 if q==0 else -.3)+w*(g+wide*.86)); 
            if w==k or not blocks(x,z,wide): rock(R.choice(['boulder_a','boulder_b','block_b'] if w!=k else ['egg','boulder_b','slab_b']),x,z,tall,wide,deep=.4)
            x,z=t.spot(s+q,w*(g+2.9)); wide=R.uniform(.7,1.0)
            if not tree_near(x,z,wide*.8+.3) and not blocks(x,z,wide): rock('boulder_c',x,z,wide*.9,wide,deep=.4)
    for _ in range(12): x,z=t.spot(s+R.uniform(-5.5,5.5),R.uniform(-1.4,1.4)); w2=R.uniform(.22,.4); rock(R.choice(['boulder_a','egg','slab_a']),x,z,rand(f['easy']),w2)
    gardens.append(dict(trail=t.i,start=round(s-5.5,1),end=round(s+5.5,1),stars=t.stars,easy=0))
def lay(c,yaw,length,radius,sink,**d):
    """A fixed log with its middle at c, along yaw, sunk a share of its thickness into the ground. None where the ground is too bumpy for it."""
    v=np.array([np.sin(yaw),np.cos(yaw)]); q=np.linspace(-length/2,length/2,25); g=H(c[0]+v[0]*q,c[1]+v[1]*q); m,b=np.polyfit(q,g,1); off=g-(m*q+b); lift=np.quantile(-off,.8)      # no more than a fifth of it hangs in the air
    if np.ptp(off)>radius*2.2+.25: return None
    mid=np.abs(q)<2.6; y=b+radius*(1-2*sink)-max(0,lift-.03); y+=np.clip((b+off[mid]+m*0).max()-(y+radius*.35),0,.16); z=unit([v[0],m,v[1]]); x=unit(np.cross([0,1,0],z)); M=np.c_[x,np.cross(z,x),z]
    e=dict(pos=[round(float(k),3) for k in (c[0],y,c[1])],rot=[round(float(k),4) for k in quat(M)],length=round(float(length),2),radius=round(float(radius),3),seed=int(R.integers(1,9999)),taper=.84,bend=.05,look='pine',moss=.6,stubs=3,ends=['cut','broken']); e.update(d); fixed.append(e); return e
def tree_free(c,yaw,length,r): v=np.array([np.sin(yaw),np.cos(yaw)]); return not any(tree_near(*(np.array(c)+v*q),r) for q in np.linspace(-length/2,length/2,12))
def across(t,s): v=t.way(s); return np.arctan2(-v[1],v[0])      # the direction that crosses the trail, left to right
LOOKS=[('pine',.4),('pine',.7),('dead',.2),('old',.85),('birch',.05),('dead',.4),('pine',.55),('old',.7)]
def log(t,s,f):
    for _ in range(30):
        L=R.uniform(7.6,10.0); yaw=across(t,s)+R.uniform(-.28,.28)+np.pi*R.integers(0,2); c=t.spot(s,R.uniform(-.5,.5)+(0 if L>8.5 else 0)); rad=rand(f['radius'])
        if not tree_free(c,yaw,L,rad+.45): continue
        look,moss=LOOKS[R.integers(0,len(LOOKS))]; d=dict(look=look,moss=moss,ends=[R.choice(['root','cut','broken'],p=[.5,.25,.25]),R.choice(['cut','broken'])]); 
        if f.get('notch'): m=R.uniform(-.9,.9); d['notch']=[round(m-1.45,2),round(m+1.45,2),f['notch']]
        if lay(c,yaw,L,rad,f['sink'],**d): return
def poles(t,s,f):
    for k in range(f['count']): q=s+(k-(f['count']-1)/2)*f['gap']; lay(t.spot(q,R.uniform(-.3,.3)),across(t,q)+R.uniform(-.06,.06)+np.pi*R.integers(0,2),R.uniform(6.2,7.4),rand(f['radius']),.32,look=str(R.choice(['pine','dead','birch'])),moss=.4,bend=.02,stubs=1,ends=['cut','cut'],taper=.92)
def jam(t,s,f):      # two logs across, and one on top that comes down to the ground on the easy side
    side=R.choice([-1,1])
    for q in (-.75,.7): lay(t.spot(s+q,R.uniform(-.4,.4)),across(t,s)+R.uniform(-.12,.12),R.uniform(7,8.6),rand(f['radius']),.2,look=str(R.choice(['pine','old','dead'])),ends=['broken','cut'])
    r=.17; a=t.spot(s-1.8,side*3.6); b=t.spot(s+1.9,side*.9); d=b-a; e=lay((a+b)/2,np.arctan2(d[0],d[1]),4.4,r,.1,look='dead',moss=.3,stubs=4,ends=['broken','broken'])
    if e: e['pos'][1]=round(e['pos'][1]+.24,3)
def loose(t,s,f):
    x,z=t.at(s); spots.append(dict(trail=t.i,pos=[round(float(x),2),round(float(z),2)],yaw=round(float(across(t,s)),3),types=f['types'],chance=f['chance'],spin=.35,slide=1.1))
DO=dict(garden=garden,steps=steps,squeeze=squeeze,log=log,poles=poles,jam=jam,loose=loose); LEN=dict(garden=lambda f:f['length']/2+1,steps=lambda f:f['count']*2.2+1,squeeze=lambda f:6.5,log=lambda f:1.5,poles=lambda f:3,jam=lambda f:3,loose=lambda f:1.5)
if __name__=='__main__':
    for t in TR:
        rec=T['trails'].get(t.name) or T['trails'][str(t.stars)]; s=66.0; k=0; got=[]
        while s<t.len-30 and rec['mix']:
            name=rec['mix'][k%len(rec['mix'])]; f=T['features'][name]; half=LEN[f['do']](f); best=None
            for q in np.arange(s+half,s+half+rec['every']*.8,2.0):      # the straightest free spot in the next stretch
                if not free(t,q,half) or t.bend(q)>.75: continue
                c=t.bend(q)*3+abs(H(*t.spot(q,3))-H(*t.spot(q,-3)))*.8+(q-s)*.004
                if best is None or c<best[0]: best=(c,q)
            if best is None: s+=8; continue
            DO[f['do']](t,best[1],f); got.append(name); s=max(best[1]+half+5,s+rec['every']); k+=1
        print('%-15s %2d things  %s'%(t.name,len(got),' '.join(got)))

    # ---------- playgrounds, away from the trails
    hz=lambda x,z:H(x,z)
    def find(p):
        best=None; r=p['radius']; a=np.linspace(0,2*np.pi,17)[:-1]; ring=np.array([[np.cos(q)*k,np.sin(q)*k] for k in (r*.35,r*.7,r) for q in a])
        for x in np.arange(p['near'][0]-p['reach'],p['near'][0]+p['reach'],8.0):
            for z in np.arange(p['near'][1]-p['reach'],p['near'][1]+p['reach'],8.0):
                if max(abs(x),abs(z))>880: continue
                if 'at' in p and (abs(x-p['at'][0])>.6 or abs(z-p['at'][1])>.6): continue      # it stands here already, and stays here
                d,j=at.query((x,z))
                if d<r+12 or d>r+75 or np.hypot(x-W['camp'][0],z-W['camp'][2])<r+60 or np.hypot(*(LM-[x,z]).T).min()<r+22 or any(np.hypot(x-q['pos'][0],z-q['pos'][2])<120 for q in places): continue
                g=H(x+ring[:,0],z+ring[:,1]); A=np.c_[ring,np.ones(len(ring))]; c,*_=np.linalg.lstsq(A,g,rcond=None); slope=np.hypot(c[0],c[1]); rough=np.abs(g-A@c).max()
                if not p['slope'][0]<=slope<=p['slope'][1] or not dry(x,z) or g.min()<WATER+1.5: continue
                if creek.query((x,z))[0]<r+6: continue
                b=allp[j,:2]; line=np.linspace(0,1,30)[:,None]; q=b+(np.array([x,z])-b)*line; way=np.abs(np.diff(H(q[:,0],q[:,1])))/(d/29); 
                if way.max()>.45: continue
                cost=rough+way.max()*2+len(tt.query_ball_point((x,z),r))*.02+d*.006+np.hypot(x-p['near'][0],z-p['near'][1])*.004
                if best is None or cost<best[0]: best=(cost,x,z,slope,c,b)
        return best
    def boulders(x,z,r0,r1,n,high,wide,kinds,keep=None):
        done=[]; 
        for _ in range(n*30):
            a=R.uniform(0,2*np.pi); q=np.sqrt(R.uniform(r0*r0,r1*r1)); w=rand(wide); px,pz=x+np.cos(a)*q,z+np.sin(a)*q
            if keep and keep(px,pz,w): continue
            if any(np.hypot(px-o[0],pz-o[1])<w+o[2] for o in done): continue
            rock(R.choice(kinds),px,pz,rand(high)*min(1,w/.6),w,deep=.42,tilt=.25); done.append((px,pz,w))
            if len(done)>=n: break
    for p in T['playgrounds']:
        f=find(p)
        if f is None: print(p['name'],'found no room'); continue
        _,x,z,slope,c,b=f; r=p['radius']; toward=np.arctan2(b[1]-z,b[0]-x); clear.append([round(x,1),round(z,1),r+3])
        P=lambda q,a: (x+np.cos(toward+a)*q,z+np.sin(toward+a)*q)
        if p['do']=='table':
            top_=2.3; hy=float(H(x,z)); rock('table',x,z,top_,5.2,deep=.3,tilt=0,flat=1.0,yaw=.4)
            # the easy way: a long slab leaning on the side
            def ramp(a,run,high,half):
                q0=4.3+run/2; cx,cz=P(q0,a); inn=np.array([-np.cos(toward+a),-np.sin(toward+a)]); ox,oz=P(4.3+run,a); y0=float(H(ox,oz))-.12; y1=hy+high; g=np.arctan2(y1-y0,run); k=ID['slab_a']; s=SH[k]; ext=np.ptp(s['verts'],axis=0); sx,sy,sz=half/(ext[0]/2),.45/(ext[1]/2),(np.hypot(run,y1-y0)/2+.35)/(ext[2]/2)
                zz=np.array([inn[0]*np.cos(g),np.sin(g),inn[1]*np.cos(g)]); xx=unit(np.cross([0,1,0],zz)); M=np.c_[xx,np.cross(zz,xx),zz]; mid=np.array([cx,(y0+y1)/2,cz])-M[:,1]*s['verts'][:,1].max()*sy
                rocks.append([k]+[round(float(q),3) for q in mid]+[round(float(q),4) for q in quat(M)]+[round(float(q),3) for q in (sx,sy,sz)])
                for u in (-1,1):      # rocks that prop it up
                    for v in (.3,.62,.9): px=cx+inn[0]*run*(v-.5)-inn[1]*u*(half*.8); pz=cz+inn[1]*run*(v-.5)+inn[0]*u*(half*.8); hh=y0+(y1-y0)*v-float(H(px,pz))-.25; rock('boulder_b',px,pz,max(hh,.2),R.uniform(.7,1.0),deep=.3)
            ramp(.35,7.6,2.25,2.1)
            # the middle way: tall steps, each a truck long
            for k,hh in enumerate((.5,1.0,1.5,1.95)): px,pz=P(5.6+ (3-k)*2.55,2.5+ (3-k)*.07); rock('table',px,pz,hh,1.9,deep=.35,tilt=.03,flat=.9)
            # the hard way: a heap of boulders against the wall
            for k in range(34): a=-1.6+R.uniform(-.5,.5); q=R.uniform(5.0,10.5); hh=np.clip(2.35-(q-5.0)*.42,.25,2.2)*R.uniform(.75,1.0); px,pz=P(q,a); rock(R.choice(['boulder_a','boulder_b','block_a','block_b']),px,pz,hh,R.uniform(.7,1.15),deep=.3,tilt=.2)
            def keep(px,pz,w): 
                a=(np.arctan2(pz-z,px-x)-toward+np.pi)%(2*np.pi)-np.pi; q=np.hypot(px-x,pz-z); return abs(a-.35)*q<3.4+w or (abs(a-2.6)*q<3.4+w)
            boulders(x,z,8.5,r-1,60,(.25,.8),(.35,1.1),['boulder_a','boulder_b','boulder_c','egg','block_a','shard'],keep)
        elif p['do']=='marbles':
            done=[]
            for big in ((1.9,2.7),(1.2,1.8),(.75,1.1)):      # the big ones first, with room for a truck between them
                for _ in range(1500):
                    a=R.uniform(0,2*np.pi); q=np.sqrt(R.random())*(r-2); w=rand(big); px,pz=x+np.cos(a)*q,z+np.sin(a)*q
                    if any(np.hypot(px-o[0],pz-o[1])<w+o[2]+(2.5 if big[0]>1 else 1.9) for o in done): continue
                    rock(R.choice(['egg','boulder_c','egg','boulder_a']),px,pz,w*R.uniform(.85,1.2),w,deep=.3,tilt=.3); done.append((px,pz,w))
                    for _ in range(R.integers(1,4)): a2=R.uniform(0,6.28); w2=R.uniform(.22,.5); rock(R.choice(['egg','boulder_c','boulder_b']),px+np.cos(a2)*(w+w2*.7),pz+np.sin(a2)*(w+w2*.7),w2*R.uniform(.45,.9),w2,tilt=.3)
            for _ in range(60): a=R.uniform(0,6.28); q=np.sqrt(R.random())*r; w2=R.uniform(.2,.45); rock(R.choice(['egg','slab_a','boulder_b']),x+np.cos(a)*q,z+np.sin(a)*q,w2*R.uniform(.2,.45),w2,tilt=.2)
        elif p['do']=='stairs':
            v=unit([c[0],c[1]]); side=np.array([-v[1],v[0]]); yaw=np.arctan2(-v[1],v[0])+np.pi/2; hs=(.25,.3,.36,.42,.48,.55,.62)
            for k,hh in enumerate(hs):
                q=(k-3)*4.7; u=-5.6
                while u<5.4:
                    w=R.uniform(.9,1.3); m=u+w; e=np.clip((m+1.4)/2.4,0,1); h2=hh*(.55+.45*e)*R.uniform(.93,1.04); px,pz=np.array([x,z])+v*(q+R.uniform(-.2,.2))+side*m; rock(R.choice(['block_a','slab_b','slab_a']),px,pz,h2,w*1.05,yaw=yaw+R.uniform(-.1,.1),long=R.uniform(1.9,2.2),deep=.42,tilt=.03,flat=.12); u+=2*w
                for u in (-7.0,6.9): px,pz=np.array([x,z])+v*q+side*(u+R.uniform(-.5,.5)); rock(R.choice(['boulder_a','block_b','shard']),px,pz,R.uniform(.9,1.6),R.uniform(1.0,1.5),deep=.36,tilt=.2)
            px,pz=np.array([x,z])+v*18.0; rock('table',px,pz,.5,3.4,deep=.4,tilt=0,flat=.8)
        elif p['do']=='windfall':
            base=R.uniform(0,np.pi); cnt=0
            for _ in range(200):
                a=R.uniform(0,2*np.pi); q=np.sqrt(R.random())*(r-5); px,pz=x+np.cos(a)*q,z+np.sin(a)*q
                if any(np.hypot(px-o['pos'][0],pz-o['pos'][2])<3.0 for o in fixed[-cnt:] if cnt): continue
                rad=R.uniform(.16,.36); look,moss=LOOKS[R.integers(0,len(LOOKS))]
                if lay((px,pz),base+R.normal(0,.32)+np.pi*(R.random()<.25),R.uniform(7,13),rad,.16,look=look,moss=moss,stubs=int(R.integers(3,8)),bend=.12,ends=[str(R.choice(['root','broken'],p=[.7,.3])),'broken']): cnt+=1
                if cnt>=17: break
            for k in range(7): a=k*.9+R.uniform(-.3,.3); px,pz=P(R.uniform(4,r-3),a); spots.append(dict(trail=-1,pos=[round(px,2),round(pz,2)],yaw=round(float(base+1.2+R.uniform(-.4,.4)),3),types=['mid','heavy','small','birch','pole'],chance=.8,spin=.8,slide=1.0))
        top={}
        if p['do']=='table': e=P(15.5,.35); top=dict(top=[round(float(x),2),round(hy+top_,2),round(float(z),2)],easy=[round(float(e[0]),2),round(float(e[1]),2)])      # the flat top, and where the easy way up begins
        sx,sz=P(r+1.5,.12); d=np.array([b[0]-sx,b[1]-sz]); places.append(dict(name=p['name'],pos=[round(x,1),round(float(H(x,z)),1),round(z,1)],about=p['about'],radius=r,**top,sign=[round(sx,1),round(sz,1),round(float(np.arctan2(d[0],d[1])),2)])); print('%-18s at %d %d, slope %.2f, %d m from a trail'%(p['name'],x,z,slope,np.hypot(*(b-[x,z]))))
    # fallen trees beside the trails, only to look at
    for t in TR:
        for s in np.arange(90,t.len-40,150):
            for _ in range(14):
                q=s+R.uniform(-55,55); w=R.choice([-1,1]); L=R.uniform(7,12); u=w*(5.6+R.uniform(0,2.5)); yaw=across(t,q)+np.pi/2+R.uniform(-.5,.5)+np.pi*R.integers(0,2); c=t.spot(q,u); rad=R.uniform(.2,.34)
                if not dry(*c) or not tree_free(c,yaw,L,rad+.4): continue
                v=np.array([np.sin(yaw),np.cos(yaw)]); 
                if any(at.query(c+v*k)[0]<4.6 for k in np.linspace(-L/2,L/2,8)) or np.hypot(c[0]-W['camp'][0],c[1]-W['camp'][2])<60: continue
                look,moss=LOOKS[R.integers(0,len(LOOKS))]
                if lay(c,yaw,L,rad,.2,look=look,moss=moss,stubs=6,bend=.1,ends=[str(R.choice(['root','broken'],p=[.75,.25])),'broken']): break
    sys.path.insert(0,'tools'); import sideobs; sideobs.put(globals())      # the side trails, if the map has any
    for e in fixed: e['ends']=[str(k) for k in e['ends']]
    json.dump(dict(about='Made by tools/obstacles.py. Rocks: shape number, place, turn, size.',rocks=rocks,fixed=fixed,spots=spots,places=places,clear=clear,gardens=gardens,tires=globals().get('tires',[]),loose=globals().get('loose',[])),open('data/obstacles.json','w'),separators=(',',':'))
    print(len(rocks),'rocks',len(fixed),'fixed logs',len(spots),'loose log places')
