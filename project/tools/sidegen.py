"""Cuts the side trails into the map that worldgen.py and wetgen.py made. Numbers and names are in data/side.json.
Run:  python3 tools/sidegen.py FOLDER     FOLDER holds the map files from before the side trails (git show v0.11 has them)
Then: python3 tools/obstacles.py          (always, it puts the rocks and logs on them)
Main trails, creek, fords, lake, camp, landmarks and playgrounds keep their ground. The check at the end proves it."""
import numpy as np, json, sys, heapq, numba as nb
from pack_map import heights
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from PIL import Image
N=1024; S=2.0; HALF=(N-1)*S/2; src=sys.argv[1] if len(sys.argv)>1 else 'data'
W=json.load(open(src+'/world.json')); A=json.load(open('data/side.json'))['map']; OB=json.load(open(src+'/obstacles.json'))
if 'paths' in W: sys.exit('These map files already have side trails. Point this at the ones from before.')
H0=heights(src+'/height.bin').astype(float); H=H0.copy(); SP=np.array(Image.open(src+'/splat.png').convert('RGB')).astype(float)/255; LAKE=W['water']; FULL=W['mud_full']; TREAD=A['tread']; GR=A['grade']
R=np.random.default_rng(A['seed']); ax=np.arange(N)*S-HALF; Z,X=np.meshgrid(ax,ax,indexing='ij')
def hat(F,x,z): return nd.map_coordinates(F,[np.atleast_1d((np.asarray(z,float)+HALF)/S),np.atleast_1d((np.asarray(x,float)+HALF)/S)],order=1,mode='nearest')
sm=lambda t: np.clip(t,0,1)**2*(3-2*np.clip(t,0,1))
def noise(cells,seed): r=np.random.default_rng(seed); g=r.standard_normal((cells+4,cells+4)); c=np.linspace(1,cells+1,N); a,b=np.meshgrid(c,c,indexing='ij'); return nd.map_coordinates(g,[a,b],order=3)
def resample(P,step): P=np.asarray(P,float); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]; t=np.linspace(0,s[-1],max(3,int(round(s[-1]/step))+1)); return np.stack([np.interp(t,s,P[:,i]) for i in range(P.shape[1])],1)
def gates(n): return list(range(30,n-14,27))+[n-5]
# ---------- where side trails may not touch the ground
main=[np.array(t['pts'])[:,[0,2]] for t in W['trails']]; mainp=np.vstack([resample(p,1.0) for p in main]); mt=cKDTree(mainp)
cells=np.c_[X.ravel(),Z.ravel()]; dmain=mt.query(cells,distance_upper_bound=60)[0].clip(0,60).reshape(N,N)
CK=np.array(W['creek'])[:,[0,2]]; dcreek=cKDTree(CK).query(cells,distance_upper_bound=60)[0].clip(0,60).reshape(N,N)
spots=[(l['pos'][0],l['pos'][2],15) for l in W['landmarks']]+[(W['camp'][0],W['camp'][2],52)]+[(p['pos'][0],p['pos'][2],p['radius']+9) for p in OB['places']]
fd=[p for f in W['fords'] for q in f['lines'] for p in q.get('path',[])]
if fd: spots+=[(p[0],p[1],9) for p in fd]
dspot=np.full((N,N),99.)
for x,z,r in spots: dspot=np.minimum(dspot,np.hypot(X-x,Z-z)-r)
hold=np.minimum.reduce([sm((dmain-3.0)/1.7),sm((dcreek-9)/5),sm((dspot)/4),sm((H0-LAKE-.9)/.8),sm((985-np.maximum(np.abs(X),np.abs(Z)))/10)])      # 0 keeps the ground
hold=np.where(SP[...,1]>.03,0,hold); hold=np.minimum(hold,1)
# ---------- finding a way: 4 m steps in 16 directions, so every bend has a real turning radius
MV=np.array([(1,0),(2,1),(1,1),(1,2),(0,1),(-1,2),(-1,1),(-2,1),(-1,0),(-2,-1),(-1,-1),(-1,-2),(0,-1),(1,-2),(1,-1),(2,-1)]); st=4.0; n=N//2
@nb.njit
def _plan(C,cost,sx,sy,sd,gx,gy,st,grade,far,MV,wig):
    n=C.shape[0]; D=np.full((n,n,16),1e18); prev=np.full((n,n,16),-1); pq=[(0.0,sx,sy,d) for d in range(16) if sd<0 or min((d-sd)%16,(sd-d)%16)<=1]
    for _,x,y,d in pq: D[y,x,d]=0
    heapq.heapify(pq)
    while pq:
        v,x,y,d=heapq.heappop(pq)
        if v>D[y,x,d]: continue
        if v>far: break
        if abs(x-gx)<=1 and abs(y-gy)<=1:
            out=[(x,y,d)]
            while prev[y,x,d]>=0: k=prev[y,x,d]; d=k%16; x=(k//16)%n; y=(k//16)//n; out.append((x,y,d))
            return out
        for t in (-1,0,1):
            e=(d+t)%16; a=x+MV[e,0]; b=y+MV[e,1]
            if a<4 or b<4 or a>=n-4 or b>=n-4: continue
            q=(MV[e,0]**2+MV[e,1]**2)**.5; L=q*st; g=abs(C[b,a]-C[y,x])/L; ux=MV[e,0]/q; uy=MV[e,1]/q
            gxs=(C[b,a+1]-C[b,a-1])/(2*st); gys=(C[b+1,a]-C[b-1,a])/(2*st); cross=abs(gxs*uy-gys*ux)
            c=L*(1+.25*(g/grade)**2+(30*(g/grade-1) if g>grade else 0.0)+max(0.0,cross-.42)*4+cost[b,a]*(1+wig[b,a]))+(1.5 if t else 0.0)
            if v+c<D[b,a,e]: D[b,a,e]=v+c; prev[b,a,e]=((y*n+x)*16+d); heapq.heappush(pq,(v+c,a,b,e))
    return [(sx,sy,0)]
C4=nd.gaussian_filter(H0,1.4)[::2,::2]; block=(np.where(dcreek<12,40.,0)+np.where(dspot<3,40.,0)+np.where(H0<LAKE+1.6,40.,0)+np.where(SP[...,1]>.03,25.,0)+np.where(np.maximum(np.abs(X),np.abs(Z))>905,40.,0))[::2,::2]
used=np.where(dmain<15,3.5*(1-dmain/22),0)[::2,::2].copy(); wig=(noise(190,5)[::2,::2]*.8).clip(-.6,2.0); free=np.ones((n,n))*.25
c2=lambda p:(int(round((p[0]+HALF)/st)),int(round((p[1]+HALF)/st)))
def plan(way,grade):
    out=[]; sd=-1; x,y=c2(way[0]); cost=used+block+free; mine=np.zeros((n,n))
    for b in way[1:]:
        gx,gy=c2(b); seg=_plan(C4,cost+mine,x,y,sd,gx,gy,st,grade,np.hypot(gx-x,gy-y)*st*6+300,MV,wig)[::-1]
        if len(seg)<4: return None
        for q in seg[:-5]: mine[max(0,q[1]-3):q[1]+4,max(0,q[0]-3):q[0]+4]=5
        out+=seg[(1 if out else 0):]; x,y,sd=seg[-1]
    P=np.array([(a*st-HALF,b*st-HALF) for a,b,_ in out],float); P[0]=way[0]; P[-1]=way[-1]
    P=resample(P,2.0); Q=nd.gaussian_filter1d(P,1.7,axis=0,mode='nearest'); Q[0],Q[-1]=P[0],P[-1]; Q=nd.gaussian_filter1d(Q,.8,axis=0,mode='nearest'); Q[0],Q[-1]=P[0],P[-1]; Q=resample(Q,2.0)
    m=len(Q); t=np.gradient(Q,axis=0); t/=np.hypot(*t.T)[:,None]; w=nd.gaussian_filter1d(np.random.default_rng(int(abs(way[0][0]*7+way[-1][1]*13))).standard_normal(m+40),4.2)[20:-20]; w*=(1.7 if len(way)>2 else .8)/max(w.std(),1e-6); w=np.clip(w,-3.4,3.4)      # wander a little: nobody drives a ruler line through the woods
    turn=np.abs(np.gradient(np.unwrap(np.arctan2(t[:,1],t[:,0]))))/2.0; w*=np.clip(1-nd.gaussian_filter1d(turn,3)*14,0,1)*sm(np.minimum(np.arange(m),m-1-np.arange(m))/9); return resample(Q+np.c_[-t[:,1],t[:,0]]*w[:,None],2.0)
def profile(P,grade):
    raw=hat(H0,*P.T); y=nd.gaussian_filter1d(raw,1.4,mode='nearest'); k=hat(hold,*P.T); step=np.hypot(*np.diff(P,axis=0).T); lim=grade*1.06*step
    for _ in range(400):
        y=np.where(k<.5,raw,y); dy=np.diff(y); ex=np.clip(dy,-lim,lim)-dy
        if np.abs(ex).max()<.004: break
        y[1:]+=ex*.5; y[:-1]-=ex*.5
    return y,raw
def steepest(P,y,run=5): return float(np.abs((y[run:]-y[:-run])/(2.0*run)).max()) if len(y)>run else 0
def cross_of(P):
    t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]; s=np.c_[-t[:,1],t[:,0]]; return np.abs(hat(H0,*(P+s*3).T)-hat(H0,*(P-s*3).T))/6
# ---------- places where one can begin: on the main trails, away from starts, checkpoints and rock gardens
nodes=[]
for i,t in enumerate(W['trails']):
    P=main[i]; s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; g=gates(len(P))
    for k in range(12,len(P)-9,5):
        if s[k]<50 or s[-1]-s[k]<32 or any(abs(s[q]-s[k])<13 for q in g if q<len(P)) or any(G['trail']==i and G['start']-9<s[k]<G['end']+9 for G in OB['gardens']): continue
        if hat(hold,*(P[k]))[0]>.6 or dcreek[int((P[k][1]+HALF)/S),int((P[k][0]+HALF)/S)]<16 or hat(dspot,*P[k])[0]<8 or hat(SP[...,1],*P[k])[0]>.05: continue
        if any(np.hypot(f['pos'][0]-P[k][0],f['pos'][2]-P[k][1])<7 for f in OB['fixed']): continue
        nodes.append((P[k][0],P[k][1],0))
for l in W['landmarks']:
    p=np.array([l['pos'][0],l['pos'][2]]); d=mt.query(p)[0]
    if d<30 or l['kind']=='dock': continue
    b=mainp[mt.query(p)[1]]; v=(b-p)/d
    for a in (0,.8,-.8,1.6,-1.6,2.4,-2.4):
        q=p+19*np.array([v[0]*np.cos(a)-v[1]*np.sin(a),v[0]*np.sin(a)+v[1]*np.cos(a)]); 
        if hat(H0,*q)[0]>LAKE+2 and abs(hat(H0,*q)[0]-l['pos'][1])<8: nodes.append((q[0],q[1],1,l['name'])); break
print(len(nodes),'places to begin,',sum(1 for q in nodes if q[2]==1),'at landmarks')
paths=[]; ways=[]; reached=set()
def take(P,y,stars,kind,ends):
    paths.append(dict(P=P,y=y,stars=stars,kind=kind,ends=ends)); 
    for q in P[4:-4]: a,b=c2(q); used[max(0,b-3):b+4,max(0,a-3):a+4]=np.maximum(used[max(0,b-3):b+4,max(0,a-3):a+4],3.0)
    s=np.arange(len(P))*2.0
    for k in range(20,len(P)-20,14):
        if hat(hold,*P[k])[0]>.9: nodes.append((P[k][0],P[k][1],2))
    ways.append(P); trees_.append(cKDTree(P))
trees_=[]
def dist_all(p): return np.minimum.reduce([mt.query(p)[0]]+[w.query(p)[0] for w in trees_])
def judge(P,grade,lo,hi):
    if P is None: return None
    L=len(P)*2.0
    if not lo<L<hi: return None
    y,raw=profile(P,grade); dig=np.abs(y-raw); k=hat(hold,*P.T); mid=slice(5,-5)
    g=np.abs(np.diff(y))/2.0
    if dig.max()>3.0 or g[2:-2].max()>grade*1.3 or (k[7:-7]<.5).mean()>.12: return None
    if cross_of(P).max()>.95: return None
    d=np.hypot(P[:,None,0]-P[None,:,0],P[:,None,1]-P[None,:,1]); i,j=np.triu_indices(len(P),14)
    if d[i,j].min()<8.5: return None
    near=dist_all(P[8:-8]) if len(P)>20 else np.array([99.]); 
    if (near<8).mean()>.10: return None
    return y,dig,near
stars_loop=[1,2,3,4,3,2,1,3,4,2,3,4,3,2,2,3,4,1,3,2,3,4,2,3,4,2]
ND=lambda: np.array([[q[0],q[1]] for q in nodes])
def add_loops(count,order=stars_loop,inner=0):
    got=0; tries=0
    while got<count and tries<count*14:
        tries+=1; stars=order[got%len(order)]; g=GR[stars]; c=R.uniform(-870,870,(600,2)) if not inner else R.uniform(-inner,inner,(600,2))*[1.15,.9]; d=dist_all(c); h=hat(H0,*c.T); ok=(h>LAKE+3)&(hat(block_full,*c.T)<1)
        want=np.clip(d,0,150)+R.uniform(0,70,600)-np.hypot(*c.T)*(.05 if stars<3 else 0); want[~ok]=-1; V=c[want.argmax()]; Q=ND(); dq=np.hypot(*(Q-V).T); near=np.where((dq<340)&(dq>45))[0]
        if len(near)<2: continue
        best=None
        for _ in range(7):
            a,b=R.choice(near,2,replace=False,p=(p:=np.exp(-dq[near]/110))/p.sum()); u,v=Q[a]-V,Q[b]-V
            if np.hypot(*(Q[a]-Q[b]))<85 or (u@v)/np.hypot(*u)/np.hypot(*v)>.75: continue
            P=plan([tuple(Q[a]),tuple(V),tuple(Q[b])],g); r=judge(P,g,150,760)
            if r is None: continue
            y,dig,nr=r; sc=nr.clip(0,60).mean()*1.0+min(steepest(P,y)/g,1.05)*50-dig.max()*6-abs(len(P)*2-420)*.03+(25 if nodes[b][2]==1 or nodes[a][2]==1 else 0)
            if best is None or sc>best[0]: best=(sc,P,y,a,b)
        if best is None: continue
        _,P,y,a,b=best; to=[nodes[q][3] for q in (a,b) if nodes[q][2]==1]; take(P,y,stars,'loop',to); got+=1
    print(got,'loops in',tries,'tries')
def add_climbs(count):
    got=0; order=[2,3,4,3,4,2,3,4,3,2,4,3,4,3]
    for _ in range(count*4):
        if got>=count: break
        stars=order[got%len(order)]; g=GR[stars]; Q=ND(); h=hat(H0,*Q.T); best=None; T=cKDTree(Q); pr=T.query_pairs(230,output_type='ndarray'); d=np.hypot(*(Q[pr[:,0]]-Q[pr[:,1]]).T); gr=np.abs(h[pr[:,0]]-h[pr[:,1]])/d; ok=np.where((d>75)&(gr>g*.58)&(gr<g*.96))[0]
        if len(ok)==0: got+=0; order[got%len(order)]=max(2,stars-1); continue
        for k in R.choice(ok,min(16,len(ok)),replace=False):
            a,b=pr[k]; P=plan([tuple(Q[a]),tuple(Q[b])],g); r=judge(P,g,75,420)
            if r is None: continue
            y,dig,nr=r; sc=steepest(P,y,8)/g*60+nr.clip(0,40).mean()-dig.max()*8-abs(len(P)*2-180)*.05
            if best is None or sc>best[0]: best=(sc,P,y,a,b)
        if best is None: continue
        _,P,y,a,b=best; take(P,y,stars,'climb',[]); got+=1
    print(got,'hill climbs')
block_full=np.kron(block,np.ones((2,2)))
add_loops(A['near_camp'],[1,2,1,2,1,2,1,3,1,2],430); add_loops(A['loops']//2); add_climbs(A['climbs']//2); add_loops(A['loops']-A['loops']//2); add_climbs(A['climbs']-A['climbs']//2)
# how hard one really is comes from its steepest part, not from what we asked for
for p in paths:
    q=steepest(p['P'],p['y'],6); k=next((i for i in (1,2,3,4) if q<=GR[i]*1.085),4); p['steep']=q; p['stars']=max(k,p['stars']-1)
# ---------- the proving ground: one flat place close to camp with a lane for every kind of trap
Y=A['yard']; hw=len(Y['lanes'])*Y['apart']/2; hl=Y['long']/2+4; best=None; pl=np.vstack([p['P'] for p in paths]); pt_=cKDTree(pl); ga=np.array([(a,b) for a in np.linspace(-hw-2,hw+2,9) for b in np.linspace(-hl-2,hl+2,9)])
for x in np.arange(-420,421,8.):
    for z in np.arange(-420,421,8.):
        q=np.hypot(x-W['camp'][0],z-W['camp'][2]); d=mt.query((x,z))[0]
        if not Y['from_camp'][0]<q<Y['from_camp'][1] or not hl+7<d<hl+34 or pt_.query((x,z))[0]<np.hypot(hw,hl)+5 or hat(dspot,x,z)[0]<22 or hat(dcreek,x,z)[0]<30: continue
        b=mainp[mt.query((x,z))[1]]; v=(np.array([x,z])-b)/d; u=np.array([-v[1],v[0]]); g=hat(H0,x+ga[:,0]*u[0]+ga[:,1]*v[0],z+ga[:,0]*u[1]+ga[:,1]*v[1]); 
        if g.min()<LAKE+2: continue
        w_=np.linspace(0,1,12)[:,None]; way=np.abs(np.diff(hat(H0,*(b+(np.array([x,z])-b)*w_).T))).max()/(d/11); c=np.ptp(g)+way*8+q*.006
        if best is None or c<best[0]: best=(c,x,z,v,u,float(np.median(g)),b)
c,x,z,v,u,hy,b=best; yard=dict(name=Y['name'],pos=[x,hy,z],way=[round(float(k),4) for k in v],side=[round(float(k),4) for k in u],lanes=Y['lanes'],apart=Y['apart'],long=Y['long'],half=[hw,hl],road=[round(float(k),1) for k in b]); print('proving ground at',x,z,'height',round(hy,1),'worst slope %.2f'%c)
ys=(X-x)*u[0]+(Z-z)*u[1]; yl=(X-x)*v[0]+(Z-z)*v[1]; out_=np.hypot(np.clip(np.abs(ys)-hw-1.5,0,None),np.clip(np.abs(yl)-hl-1.5,0,None)); w=(1-sm(out_/9))*hold; H=H*(1-w)+hy*w; inyard=out_<2.5; H1=H.copy()
# ---------- cut them into the ground
deep=np.zeros((N,N)); core=np.full((N,N),99.); names={k:list(v) for k,v in A['names'].items()}; low=noise(430,21)*.045+noise(210,22)*.05
def near_line(P,reach):
    f=resample(P,.5); d,i=cKDTree(f[:,:2]).query(cells,distance_upper_bound=reach); ok=np.where(d<reach)[0]; return np.unravel_index(ok,(N,N)),d[ok],i[ok],f
for p in paths:
    P,y=p['P'],p['y']; c,d,i,f=near_line(np.c_[P,y],14.0); want=f[i,2]; dl=np.abs(want-H[c]); reach=2.2+2.6+np.minimum(dl,3.5)*1.35; w=1-sm((d-2.15)/(reach-2.15)); w*=hold[c]*np.where((core[c]<2.2)&(d<9),sm((core[c]-1.0)/1.4)*0+(core[c]>2.2),1)
    bump=low[c]*[0,.6,.9,1.2,1.2][p['stars']]*np.clip(1-d/4,0,1); H[c]=H[c]*(1-w)+(want+bump)*w; core[c]=np.minimum(core[c],d)
# where trails meet, or where an old bank was in the way, a step can be left. Go over them again and lay those down
for _ in range(3):
    for p in paths:
        P=p['P']; y0=hat(H,*P.T); y=y0.copy(); lim=GR[p['stars']]*1.12*np.hypot(*np.diff(P,axis=0).T); pin=hat(hold,*P.T)<.35
        if (np.abs(np.diff(y))<=lim*1.03).all(): continue
        for _ in range(500):
            dy=np.diff(y); ex=np.clip(dy,-lim,lim)-dy
            if np.abs(ex).max()<.004: break
            y[1:]+=ex*.5; y[:-1]-=ex*.5; y[pin]=y0[pin]
        c,d,i,f=near_line(np.c_[P,y,np.abs(y-y0)],9.0); ch=sm(nd.maximum_filter1d(f[:,3],9)[i]/.06); w=(1-sm((d-2.1)/(2.2+np.minimum(np.abs(f[i,2]-H[c]),3)*1.2)))*hold[c]*ch; H[c]=H[c]*(1-w)+f[i,2]*w
for p in paths: y=hat(H,*p['P'].T); p['wall']=float(np.abs(np.diff(y)).max()/2); p['steep']=steepest(p['P'],y,6)
print('steepest 2 m after cutting:',sorted([(round(p['wall'],2),p['stars']) for p in paths],reverse=True)[:12])
# ---------- mud: in the flat parts and the dips, more of it on some trails than others
mud=np.zeros((N,N)); rag=noise(300,9); 
for q,p in enumerate(paths):
    P=p['P']; y=hat(H,*P.T); s=np.arange(len(P))*2.0; g=np.abs(np.gradient(y,2.0)); g=nd.uniform_filter1d(g,5); dip=nd.gaussian_filter1d(y,9)-y; share=[.0,.16,.22,.16,.10][p['stars']]*(1.9 if q%4==1 else .8 if q%4 else .25); p['mud']=[]
    if p['kind']=='climb' and q%3: continue
    score=dip*2-g*4+R.uniform(0,.25,len(P)); score[:9]=-9; score[-9:]=-9; score[hat(hold,*P.T)<.98]=-9; score[g>.17]=-9; left=share*s[-1]
    while left>6 and score.max()>-3:
        k=int(score.argmax()); L=float(np.clip(R.uniform(9,30),0,left+6)); a,b=max(0,int(k-L/4)),min(len(P)-1,int(k+L/4)); 
        while a<k and score[a]<-5: a+=1
        while b>k and score[b]<-5: b-=1
        if (b-a)*2<6: score[max(0,k-2):k+3]=-9; continue
        dp=A['mud']['deep'][p['stars']]*R.uniform(.75,1.12); seg=P[a:b+1]; c,d,i,f=near_line(seg,6.0); e=np.minimum(i,len(f)-1-i)*.5; v=dp*sm((TREAD+1.6-d+rag[c]*.35)/1.5)*sm(e/3.5+.12)*hold[c]; mud[c]=np.maximum(mud[c],v)
        p['mud'].append([round(a*2.0,1),round(b*2.0,1),round(float(dp),2)]); left-=(b-a)*2; score[max(0,a-16):b+17]=-9
# pits: deep, with a flat bottom and steep ends. What lies in them comes from sideobs.py
PT=A['pits']; RP=np.random.default_rng(99); deepmud=np.zeros((N,N))
def dig(P,dp,half=1.75):
    c,d,i,f=near_line(P,6.0); ln=(len(f)-1)*.5; s=i*.5; f=f[:, :2]; t=(np.c_[X[c],Z[c]]-f[i]); g=np.gradient(f,axis=0)[i]; g/=np.hypot(*g.T)[:,None]; along=(t*g).sum(1); s=s+along; v=dp*sm((half+1.1-d)/1.5)*sm((np.minimum(s,ln-s)+.9)/1.5); deepmud[c]=np.maximum(deepmud[c],v*hold[c]); return v
pools=[]; HOLE=np.zeros((N,N))
def hole(mid,way,L,n):      # a tire pit: flat bottom, one long way out and one short drop, and muddy water standing in it
    dp=PT['drop'][n]; c,d,i,f=near_line(np.array([mid+way*e for e in np.arange(-L/2-7,L/2+7.1,1.0)]),6.0); r=np.c_[X[c],Z[c]]-mid; along=r@way; u=np.abs(r@np.array([-way[1],way[0]])); a=sm((along+L/2+4.4)/4.4)*sm((L/2+5.6-along)/5.6); v=dp*a*sm((4.4-u)/2.2); HOLE[c]=np.maximum(HOLE[c],v*hold[c]); deepmud[c]=np.maximum(deepmud[c],[0,0,.12,.15,.19][n]*sm((3.0-u)/1.2)*sm((L/2+.6-np.abs(along))/1.2)); return dp
total=0
for q,p in enumerate(paths):
    p['pits']=[]; k=str(p['stars'])
    if k not in PT['kinds']: continue
    P=p['P']; y=hat(H,*P.T); g=np.abs(np.gradient(nd.gaussian_filter1d(y,1.0),2.0)); L=PT['long'][p['stars']]; n2=int(np.ceil(L/2/2))+1; bend=np.abs(np.gradient(np.unwrap(np.arctan2(*np.gradient(P,axis=0).T[::-1]))))/2; score=-g*5-bend*8+RP.uniform(0,.4,len(P)); worst=nd.maximum_filter1d(g,2*n2+1); wb=nd.maximum_filter1d(bend,2*n2+1)
    others=np.vstack([o['P'] for o in paths if o is not p]); near=cKDTree(others).query(P)[0]; bad=(worst>PT['flat'])|(wb>.06)|(hat(hold,*P.T)<.99)|(near<11); bad[:11]=bad[-11:]=True; score[bad]=-99; left=max(1,int(round(len(P)*2/PT['apart'])))
    kinds=PT['kinds'][k]
    while left>0 and score.max()>-50:
        j=int(score.argmax()); a,b=max(0,j-n2+1),min(len(P)-1,j+n2-1); mid=P[j]; way=P[b]-P[a]; way/=np.hypot(*way); seg=np.array([mid-way*L/2,mid,mid+way*L/2]); dp=PT['deep'][p['stars']]*RP.uniform(.92,1.0); kind=kinds[(q+len(p['pits']))%len(kinds)]
        if kind=='tirepit': dp=hole(mid,way,L,p['stars']); pools.append([mid,way,L,p['stars']])
        else: dig(np.array([mid+way*e for e in np.arange(-L/2,L/2+.1,1.0)]),dp)
        p['pits'].append([kind,round(j*2.0,1),L,round(float(dp),3)]); left-=1; total+=1; score[max(0,j-30):j+31]=-99
        c,d,i,f=near_line(np.array([mid+way*e for e in np.arange(-L/2-3,L/2+3.1,1.0)]),3.2); mud[c]=0      # no ordinary mud right at its ends
print(total,'pits')
for k,kind in enumerate(yard['lanes']):
    yw,yu=np.array(yard['way']),np.array(yard['side']); m0=np.array([yard['pos'][0],yard['pos'][2]])+yu*(k-(len(yard['lanes'])-1)/2)*yard['apart']
    if kind=='tirepit': hole(m0,yw,10.0,3); pools.append([m0,yw,10.0,3])
    elif kind in('logtrap','bridge'): dig(np.array([m0+yw*e for e in np.arange(-5,5.1,1.0)]),.5)
mud=np.where(HOLE>.15,deepmud,np.maximum(mud,deepmud)); H-=HOLE; mud=np.round(np.clip(mud/FULL,0,1)*255)/255; mud[mud<.02]=0; H-=mud*FULL*(SP[...,1]<.02); SP[...,1]=np.maximum(SP[...,1],mud)
hf=H.astype('<f4').astype(float); dH=np.where(np.abs(H-H0)<1e-6,0,H-H0); top=H+mud*FULL-H0      # what things stand on
# ---------- trees, stones and grass along them
at=lambda F,x,z: hat(F,x,z); L2=np.vstack([resample(p['P'],.5) for p in paths]); lt=cKDTree(L2)
T=np.fromfile(src+'/trees.bin','<f4').reshape(-1,5); d=lt.query(T[:,[0,2]])[0]; room=1.72+.24*T[:,3]; yt=hat(inyard.astype(float),T[:,0],T[:,2])>.1; T2=T[(d>room)&~yt].copy(); T2[:,1]+=at(H-H0,T2[:,0],T2[:,2]).astype('f4')
# more trees close beside them where there is forest already, so it really is tight
tt=cKDTree(T2[:,[0,2]]); new=[]; every=[]
for p in paths:
    P=p['P']; t=np.gradient(P,axis=0); t/=np.hypot(*t.T)[:,None]
    for k in range(6,len(P)-6):
        for u in (-1,1):
            if R.random()>.42: continue
            q=P[k]+np.array([-t[k,1],t[k,0]])*u*R.uniform(2.2,3.6)+t[k]*R.uniform(-1,1); wood=len(tt.query_ball_point(q,16)); 
            if wood<5 or R.random()>wood/16: continue
            z=float(R.uniform(.7,1.25)); h=hat(H,*q)[0]
            if lt.query(q)[0]<1.86+.24*z or hat(dmain,*q)[0]<6 or hat(dspot,*q)[0]<2 or hat(mud,*q)[0]>.02 or h>262 or h<LAKE+1.6 or hat(dcreek,*q)[0]<9: continue
            if every and min(np.hypot(e[0]-q[0],e[1]-q[1]) for e in every[-60:])<2.2: continue
            if tt.query(q)[0]<1.6: continue
            every.append(q); new.append([q[0],h-.25,q[1],z,T2[tt.query(q)[1],4]])
T2=np.vstack([T2,np.array(new,'<f4').reshape(-1,5)]).astype('<f4')
K=np.fromfile(src+'/rocks.bin','<f4').reshape(-1,4); d=lt.query(K[:,[0,2]])[0]; K2=K[(d>1.7+K[:,3]*.8)&~(hat(inyard.astype(float),K[:,0],K[:,2])>.1)].copy(); K2[:,1]+=at(H-H0,K2[:,0],K2[:,2]).astype('f4')
G=np.fromfile(src+'/grass.bin','<f4').reshape(-1,4); d=lt.query(G[:,[0,2]])[0]; keep=((d>1.45)|((d<.28)&(at(mud,G[:,0],G[:,2])<.02)))&~(at(mud,G[:,0],G[:,2])>.06); keep&=~(hat(inyard.astype(float),G[:,0],G[:,2])>.4); G2=G[keep].copy(); G2[:,1]+=at(H-H0,G2[:,0],G2[:,2]).astype('f4')
crates=W['crates']
for c in crates: c[1]+=float(at(H-H0,c[0],c[2])[0])
# ---------- the picture the ground is painted with: how far from the middle of a side trail, 1 m to a pixel
M=2048; mx=(np.arange(M)+.5)/M*N-.5; gx=mx*S-HALF; ZZ,XX=np.meshgrid(gx,gx,indexing='ij'); d=lt.query(np.c_[XX.ravel(),ZZ.ravel()],distance_upper_bound=4.0)[0].clip(0,4).reshape(M,M)
img=np.clip(1-d/4,0,1); img*=sm((cKDTree(mainp).query(np.c_[XX.ravel(),ZZ.ravel()],distance_upper_bound=9)[0].clip(0,9).reshape(M,M)-1.0)/3.0); Image.fromarray((img*255).round().astype('u1')).save('data/paths.png')
# ---------- names and the list for the game
W['pools']=[]
for mid,way,L,n in pools:      # the water stands level, a bit above the mud
    bed=min(float((hat(H,*(mid+way*e))+hat(mud,*(mid+way*e))*FULL)[0]) for e in np.arange(-L*.3,L*.31,1.0)); W['pools'].append(dict(pos=[round(float(mid[0]),2),round(bed+PT['water'][n],3),round(float(mid[1]),2)],way=[round(float(k),4) for k in way],long=round(L+4.5,1),wide=5.6))
out=[]; used_n=set()
paths.sort(key=lambda p:(p['stars'],np.hypot(*(p['P'][len(p['P'])//2]-[W['camp'][0],W['camp'][2]]))))
for p in paths:
    k=str(p['stars']); pool=next(names[j] for j in sorted(names,key=lambda j:abs(int(j)-p['stars'])) if names[j]); nm=pool.pop(0); P=p['P']; y=hat(hf,*P.T)
    out.append(dict(name=nm,stars=p['stars'],kind=p['kind'],to=sorted(set(p['ends'])),steep=round(float(np.degrees(np.arctan(p['steep'])))),mud=p['mud'],pits=p['pits'],pts=[[round(float(a),2),round(float(b),2),round(float(c),2)] for a,b,c in zip(P[:,0],y,P[:,1])]))
W['paths']=out; W['yard']=yard; W['crates']=[[round(float(v),3) for v in c] for c in crates]
gm=SP[...,1]; mb=nd.maximum_filter(gm,3)>0; W['mud_blocks']=[[int(bx),int(bz)] for bz in range(N//8) for bx in range(N//8) if mb[bz*8:bz*8+9,bx*8:bx*8+9].any()]
# ---------- the check
def report(nm,v): print('  %-14s moved at most %.3f m'%(nm,np.abs(v).max()))
report('main trails',at(dH,*mainp.T)); report('creek',at(dH,*CK.T)); report('landmarks',at(dH,np.array([l['pos'][0] for l in W['landmarks']]),np.array([l['pos'][2] for l in W['landmarks']]))); report('camp',at(dH,W['camp'][0],W['camp'][2]))
for p in OB['places']: report(p['name'],dH[np.hypot(X-p['pos'][0],Z-p['pos'][2])<p['radius']])
print('ground changed: %.1f%%, up %.1f, down %.1f  mud blocks %d  trees %d -> %d (%d new)  stones %d -> %d'%((dH!=0).mean()*100,dH.max(),dH.min(),len(W['mud_blocks']),len(T),len(T2),len(new),len(K),len(K2)))
for p in out: print('  %-20s %s %-5s %4d m, steepest %2d deg, mud %d  %s'%(p['name'],'*'*p['stars'],p['kind'],len(p['pts'])*2,p['steep'],len(p['mud']),p['to'] or ''))
print(len(out),'side trails, %.1f km'%(sum(len(p['pts']) for p in out)*2/1000))
H.astype('<f4').tofile('data/height.bin'); Image.fromarray((SP*255).round().clip(0,255).astype('u1')).save('data/splat.png'); T2.tofile('data/trees.bin'); K2.astype('<f4').tofile('data/rocks.bin'); G2.astype('<f4').tofile('data/grass.bin'); json.dump(W,open('data/world.json','w')); Image.open(src+'/map.png').save('data/map.png')
