"""Draws trail suggestions on the big map around the owner's own. python3 suggest.py HIS.json OUT.json"""
import sys,json,ctypes,numpy as np,os
from scipy import ndimage as nd
from scipy.spatial import cKDTree
R0='/home/claude/hr/w_next'; sys.path.insert(0,R0+'/tools'); import bigtrails as B, bigmap_roads as RD
A=ctypes.CDLL('/home/claude/hr/drawn/astar.so'); fp=np.ctypeslib.ndpointer('f4',flags='C'); ip=np.ctypeslib.ndpointer('i4',flags='C')
A.route.argtypes=[fp,fp]+[ctypes.c_int]*1+[ctypes.c_float]+[ctypes.c_int]*6+[ctypes.c_float]*4+[ip,ctypes.c_int]
rng=np.random.default_rng(424); m=B.Map(B.MAIN); info=m.info; half=m.half; S=4.0; n=m.n//2
raw=m.H.reshape(n,2,n,2).mean((1,3)); h=nd.gaussian_filter(raw,1.0).astype('f4'); deep=np.maximum(0,m.W-raw); off=-half+1.0      # cell (j,i) is at off+S*i
xy=lambda i:np.c_[off+S*(np.asarray(i)%n),off+S*(np.asarray(i)//n)]
def ix(p): p=np.atleast_2d(p); i=np.clip(np.rint((p-off)/S).astype(int),2,n-3); return i[:,1]*n+i[:,0]
def game(P,kind):      # facts() of the game
    P=np.asarray(P,float); a=[]; k=len(P)
    for i in range(k-1):
        p0,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,k-1)]; q=max(1,int(np.ceil(np.hypot(*(c-b))/6))); t=(np.arange(q)/q)[:,None]; a.append(.5*(2*b+(c-p0)*t+(2*p0-5*b+4*c-d)*t**2+(3*b-p0-3*c+d)*t**3))
    c=np.vstack(a+[P[-1:]]); r=m.h(c[:,0],c[:,1]); s=np.r_[0,np.cumsum(np.hypot(*np.diff(c,axis=0).T))]; w=1 if kind=='climb' else 3; y=np.mean([r[np.clip(np.arange(len(r))+q,0,len(r)-1)] for q in range(-w,w+1)],0); y[0]=r[0]; y[-1]=r[-1]; e=np.arange(len(c)-1); lo=np.maximum(0,e-1); hi=np.minimum(len(c)-1,e+2); g=np.abs(y[hi]-y[lo])/np.maximum(1,s[hi]-s[lo]); wet=np.maximum(0,m.level(c[:,0],c[:,1])-r); return dict(c=c,s=s,g=g,y=y,top=float(g.max()),long=float(s[-1]),wet=float(wet.max()),wets=float((wet>.12).mean()),up=float(np.maximum(0,np.diff(y)).sum()))
his=json.load(open(sys.argv[1])); lines=[l for l in his['lines']]
L=[] ; Lid=[]
def add_line(l):
    P=RD.curve(l['points']); L.append(P); Lid.append(l['id'])
for l in lines: add_line(l)
roads=np.vstack([P for P,i in zip(L,Lid) if i.startswith('main')])
near=lambda P:nd.distance_transform_edt(~np.isin(np.arange(n*n),np.unique(ix(P))).reshape(n,n))*S
droad=near(roads); reg=np.array([[r['at'][0],r['at'][1]] for r in info['regions']]); RN=[r['name'] for r in info['regions']]
region=lambda p:RN[int(np.hypot(*(reg-p).T).argmin())]
tpi=h-nd.uniform_filter(h,51); tpi=tpi/ (np.abs(nd.gaussian_filter(np.abs(tpi),20))+3); surf=m.surf[::2,::2,0]
def noise(size): z=nd.gaussian_filter(rng.standard_normal((n//8+1,n//8+1)),size/32.); z=nd.zoom(z/z.std(),8,order=1)[:n,:n]; return z
NOI=[noise(s) for s in (60,60,110,110,180,180)]
CL=dict(easy=(.09,.19,.25,.40,.2),medium=(.17,.30,.45,.55,.33),difficult=(.33,.48,.9,.75,.5),extreme=(.52,.72,1.6,.95,.8))      # want, most, flat, side, cap of the game's number
LOW=dict(easy=0,medium=.18,difficult=.36,extreme=.54)
QUOTA={'Home Valley':(4,2,1,0),'High Meadows':(3,4,1,0),'Gravel Bar Creek':(2,4,3,2),'Blackwater Swamp':(1,3,2,2),'Sand Hills':(1,2,2,3),'Quarry Bowl':(0,1,2,3),'Timber Hills':(1,3,3,4),'The Hollows':(1,2,3,6),'Granite High Country':(0,1,2,6),'Red Rock Canyons':(0,1,3,5),'Rattlesnake Mesa':(0,1,2,2),'North Ridge':(0,0,0,3)}
CLS=['easy','medium','difficult','extreme']; print({c:sum(q[k] for q in QUOTA.values()) for k,c in enumerate(CLS)})
mx=nd.maximum_filter(h,61); pk=np.flatnonzero((h==mx)&(deep<.05)&(np.arange(n*n).reshape(n,n)%n>30)); pk=xy(pk); pk=pk[np.abs(pk).max(1)<half-140]; pk=pk[droad.ravel()[ix(pk)]>70]
poi=np.array([q['pos'][::2] for q in json.load(open(B.MAIN+'/play.json'))['landmarks']]+[c['top'] for c in info['climbs']]+[[q['x'],q['z']] for q in his['places']],float)
print('peaks',len(pk),'poi',len(poi))
made=[]
def nodes():
    a=[]
    for P,i in zip(L,Lid): a.append(P[8:-4:22] if len(P)>40 else P[::20])
    return np.vstack(a)
allp=np.vstack(L); dall=near(allp)
def try_one(cls,rn):
    global dall
    want,most,flat,side,cap=CL[cls]; N=nodes(); c0=reg[RN.index(rn)]; d=np.hypot(*(N-c0).T); mine=[k for k in np.argsort(d)[:900] if region(N[k])==rn or d[k]<650]
    if not mine: return None
    a=N[rng.choice(mine)]; lo,hi=dict(easy=(350,1100),medium=(400,1400),difficult=(350,1300),extreme=(220,950))[cls]; T=N; end='road'; r=rng.random()
    if r<.33 and len(pk): T=pk; end='top'
    elif r<.45: T=poi; end='place'
    dd=np.hypot(*(T-a).T); ok=np.flatnonzero((dd>lo)&(dd<hi)&(np.abs(T).max(1)<half-100))
    if not len(ok): return None
    w=np.ones(len(ok)); 
    if cls in('difficult','extreme'): ha=h.ravel()[ix(a)[0]]; w=(np.abs(h.ravel()[ix(T[ok])]-ha)/dd[ok]+.03)**1.5
    b=T[rng.choice(ok,p=w/w.sum())]; fl=rng.choice(['ridge','creek','wild','any'],p=[.3,.2,.3,.2]) if rn!='Blackwater Swamp' else 'creek'
    i0,i1=ix(a)[0],ix(b)[0]; pad=90; xs=sorted([i0%n,i1%n]); ys=sorted([i0//n,i1//n]); x0,x1=max(2,xs[0]-pad),min(n-2,xs[1]+pad); y0,y1=max(2,ys[0]-pad),min(n-2,ys[1]+pad); W=(slice(y0,y1),slice(x0,x1))
    k=1+.9*np.clip(NOI[rng.integers(6)][W]*rng.choice([-1,1])+.6,0,3); t=tpi[W]
    if fl=='ridge': k+=1.2*np.clip(1.0-t,0,3)
    if fl=='creek': k+=1.0*np.clip(1.0+t,0,3)
    q=deep[W]; wetok=.62 if fl=='creek' else .45; k=np.where(q>wetok,1e7,k+np.where(q>.1,.2 if fl=='creek' else 2.0,0))
    yy,xx=np.mgrid[y0:y1,x0:x1]; ends=np.minimum(np.hypot(xx-i0%n,yy-i0//n),np.hypot(xx-i1%n,yy-i1//n))*S; k=k+np.where(ends>45,6*np.clip(1-dall[W]/75,0,1)+3*np.clip(1-droad[W]/60,0,1),0); e=np.minimum(np.minimum(xx,n-xx),np.minimum(yy,n-yy))*S; k=np.where(e<70,1e7,k)
    C=np.full(n*n,1e7,'f4').reshape(n,n) if False else BUF; C[W]=k; out=np.zeros(4000,'i4'); g=A.route(h,C,n,S,int(i0),int(i1),x0,y0,x1,y1,want,most,flat,side,out,4000)
    if g<12: return None
    P=xy(out[:g][::-1]); P[0]=a; P[-1]=b; s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; f=np.arange(0,s[-1],4); Q=np.c_[np.interp(f,s,P[:,0]),np.interp(f,s,P[:,1])]; Q=np.vstack([Q,b]); sm=2.6 if cls!='extreme' else 2.0
    Z=np.c_[nd.gaussian_filter1d(Q[:,0],sm,mode='nearest'),nd.gaussian_filter1d(Q[:,1],sm,mode='nearest')]; Z[0]=a; Z[-1]=b; s=np.r_[0,np.cumsum(np.hypot(*np.diff(Z,axis=0).T))]; long=s[-1]
    if long<lo*.9 or long>2600 or long>np.hypot(*(a-b))*3.2: return None
    # as few points as keep the shape, so they are easy to drag
    keep=[0,len(Z)-1]
    while True:
        keep.sort(); K=Z[keep]; c=RD.curve(K); dis,_=cKDTree(c).query(Z)
        if dis.max()<2.2 or len(keep)>90: break
        j=int(dis.argmax()); 
        if j in keep: break
        keep.append(j)
    kind='climb' if cls=='extreme' else 'trail'; pts=[[round(float(x),1),round(float(z),1)] for x,z in Z[keep]]; F=game(pts,kind)
    if not LOW[cls]<=F['top']<=cap or F['wet']>.68: return None
    # sharp turns
    v=np.diff(F['c'],axis=0); an=np.arctan2(v[:,1],v[:,0]); tw=np.abs((np.diff(an)+np.pi)%(2*np.pi)-np.pi); tw2=tw[:-1]+tw[1:] if len(tw)>1 else tw
    if tw2.max()>1.75: return None
    ii=ix(F['c'][4:-4]) if len(F['c'])>12 else ix(F['c']); da=dall.ravel()[ii]; free=float((da>70).mean()); 
    if free<.62: return None
    hard=float((F['g']>LOW[cls]*.8).mean()) if LOW[cls] else .3
    if cls=='extreme' and hard*F['long']<60: return None
    if cls=='difficult' and hard*F['long']<50: return None
    mid=region(np.median(F['c'],0)); 
    if mid!=rn: return None
    room=float(np.clip(da,0,260).mean()/260); sc=room*1.4+free+min(hard*(2.2 if cls=='extreme' else 1.2),1.1)+min(F['long'],1300)/1300*.5+(.35 if end!='road' else 0)+min(F['up'],150)/150*.3+(.2 if fl=='creek' and F['wets']>.05 else 0)
    return sc,dict(kind=kind,points=pts,cls=cls,region=rn,end=end,fl=fl,F=F)
BUF=np.full((n,n),1e7,'f4'); used={r:[0]*4 for r in QUOTA}; order=[(c,r) for c in (3,2,1,0) for r in QUOTA for _ in range(QUOTA[r][c])]; order=[order[k] for k in rng.permutation(len(order))]; miss=[]
def one(c,r,tries,goal):
    global dall,allp
    best=None; got=0
    for t in range(tries):
        o=try_one(CLS[c],r)
        if o: got+=1; best=o if best is None or o[0]>best[0] else best
        if got>=goal: break
    if best is None: return False
    o=best[1]; o['score']=best[0]; o['id']='c%03d%s'%(len(made)+1,'cl'); made.append(o); add_line(o); dall=np.minimum(dall,near(L[-1])); return True
for c,r in order:
    if not one(c,r,130,8): miss.append((c,r))
    print(len(made),len(miss),CLS[c],r,flush=True)
print('missed',miss)
for c,r in miss:      # another place for the same grade
    for r2 in sorted(QUOTA,key=lambda q:np.hypot(*(reg[RN.index(q)]-reg[RN.index(r)]))):
        if one(c,r2,160,8): print(CLS[c],r,'->',r2); break
    else: print('nowhere',c,r)
json.dump([dict(id=o['id'],kind=o['kind'],points=o['points'],cls=o['cls'],region=o['region'],end=o['end'],fl=o['fl'],top=o['F']['top'],long=o['F']['long'],wets=o['F']['wets'],up=o['F']['up'],score=o['score']) for o in made],open(sys.argv[2],'w'))
print(len(made),sum(o['F']['long'] for o in made)/1000,'km')
