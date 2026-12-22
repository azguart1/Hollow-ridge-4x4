"""Builds the map: heights, trails, forests, rocks, textures, map picture. Run: python3 tools/worldgen.py"""
import numpy as np, json, heapq
from scipy import ndimage as nd
from PIL import Image, ImageDraw
rng=np.random.default_rng(41)
N=1024; S=2.0; HALF=(N-1)*S/2
def fbm(n,base,octs,seed,ridge=False,pers=.5):
    r=np.random.default_rng(seed); out=np.zeros((n,n)); a=1;t=0
    for o in range(octs):
        f=base*2**o
        g=r.standard_normal((f+4,f+4)); c=np.linspace(1,f+1,n)
        yy,xx=np.meshgrid(c,c,indexing='ij'); v=nd.map_coordinates(g,[yy,xx],order=3)
        if ridge: v=1-np.abs(v)*1.1
        out+=v*a;t+=a;a*=pers
        if f*2>n: break
    return out/t
ax=np.linspace(-HALF,HALF,N); Z,X=np.meshgrid(ax,ax,indexing='ij')   # row=z, col=x
W=fbm(N,4,3,3)*90; W2=fbm(N,4,3,4)*90; Xw=X+W; Zw=Z+W2
d=np.hypot(Xw*0.95,Zw-60)
ring=np.clip((d-230)/640,0,1); ring=ring*ring*(3-2*ring)
H=14+ring*150+ring*fbm(N,5,6,11,ridge=True,pers=.4)*150+fbm(N,10,5,12)*9*(0.35+ring)
def peak(x,z,h,r): 
    q=np.hypot(X+W*.5-x,Z+W2*.5-z)/r; return h*np.exp(-q*q*1.6)
H+=peak(-430,-560,190,330)+peak(560,-420,95,260)+peak(520,520,70,240)+peak(-620,380,80,260)
H+=fbm(N,40,4,13)*2.2*(0.3+ring)
# lake
WATER=12.0
ld=np.hypot((X-40+W*.35)/185,(Z-95+W2*.35)/125); H-=np.clip(1.25-ld,0,1.25)**1.2*17
H=np.maximum(H,3)
# edge wall
e=np.maximum(np.abs(X),np.abs(Z)); H+=np.clip((e-930)/90,0,1)**2*120
H=nd.gaussian_filter(H,1.8)
def idx(x,z): return (z+HALF)/S,(x+HALF)/S
def hat(x,z,A=None):
    A=H if A is None else A
    r,c=idx(np.asarray(x,float),np.asarray(z,float)); return nd.map_coordinates(A,[np.atleast_1d(r),np.atleast_1d(c)],order=1,mode='nearest')
# creek carved from the west hills to the lake
def smooth(P,k=9,n=2):
    P=np.array(P,float)
    for _ in range(n):
        Q=np.pad(P,((k,k),(0,0)),mode='edge'); K=np.ones(2*k+1)/(2*k+1)
        P2=np.stack([np.convolve(Q[:,i],K,'valid') for i in range(P.shape[1])],1); P2[0],P2[-1]=P[0],P[-1]; P=P2
    return P
def resample(P,step):
    P=np.array(P,float); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]; t=np.arange(0,s[-1],step)
    return np.stack([np.interp(t,s,P[:,i]) for i in range(P.shape[1])],1)
Q4=4; 
def route(a,b,grade,avoidwater=True):
    C=H[::Q4,::Q4]; n=C.shape[0]; st=S*Q4
    f=lambda p:(int(round((p[1]+HALF)/st)),int(round((p[0]+HALF)/st))); s,g=f(a),f(b)
    D=np.full((n,n),1e18); D[s]=0; prev={}; pq=[(0,s)]
    nb=[(i,j) for i in range(-2,3) for j in range(-2,3) if (i,j)!=(0,0) and not(abs(i)==2 and abs(j)==2) and not(abs(i)==2 and j==0) and not(i==0 and abs(j)==2)]
    while pq:
        v,u=heapq.heappop(pq)
        if u==g: break
        k,cu=v,C[u]; 
        if D[u]+1e-9<v-0 and False: continue
        for i,j in nb:
            q=(u[0]+i,u[1]+j)
            if not(2<=q[0]<n-2 and 2<=q[1]<n-2): continue
            L=np.hypot(i,j)*st; gr=abs(C[q]-cu)/L
            c=L*(1+ (gr/grade)**2*2 + (60*(gr/grade-1) if gr>grade else 0))
            if avoidwater and C[q]<WATER+1.0: c*=12
            if D[u]+c<D[q]-1e-9: D[q]=D[u]+c; prev[q]=u; heapq.heappush(pq,(D[q],q))
    P=[g]
    while P[-1]!=s: P.append(prev[P[-1]])
    return [(c*st-HALF,r*st-HALF) for r,c in P[::-1]]

# Trail planner that knows which way the truck is pointing, so corners have a real turning radius.
import numba as nb
MV=np.array([(1,0),(2,1),(1,1),(1,2),(0,1),(-1,2),(-1,1),(-2,1),(-1,0),(-2,-1),(-1,-1),(-1,-2),(0,-1),(1,-2),(1,-1),(2,-1)])
@nb.njit
def _plan(C,used,sx,sy,sd,gx,gy,st,grade,wet,MV):
    n=C.shape[0]; D=np.full((n,n,16),1e18); prev=np.full((n,n,16),-1)
    pq=[(0.0,sx,sy,d) for d in range(16) if sd<0 or min((d-sd)%16,(sd-d)%16)<=1]
    for _,x,y,d in pq: D[y,x,d]=0
    heapq.heapify(pq)
    while pq:
        v,x,y,d=heapq.heappop(pq)
        if v>D[y,x,d]: continue
        if abs(x-gx)<=1 and abs(y-gy)<=1:
            out=[(x,y,d)]
            while prev[y,x,d]>=0:
                k=prev[y,x,d]; d2=k%16; x2=(k//16)%n; y2=(k//16)//n; x,y,d=x2,y2,d2; out.append((x,y,d))
            return out
        for t in (-1,0,1):
            e=(d+t)%16; X=x+MV[e,0]; Y=y+MV[e,1]
            if X<4 or Y<4 or X>=n-4 or Y>=n-4: continue
            L=(MV[e,0]**2+MV[e,1]**2)**.5*st; g=abs(C[Y,X]-C[y,x])/L
            c=L*(1+(g/grade)**2*1.5+(25*(g/grade-1) if g>grade else 0))+(5 if t else 0)
            # stay off steep cross slopes, water and trails already cut nearby
            gxs=(C[Y,X+1]-C[Y,X-1])/(2*st); gys=(C[Y+1,X]-C[Y-1,X])/(2*st); c+=L*max(0.0,(gxs*gxs+gys*gys)**.5-.45)*5
            if C[Y,X]<wet: c+=L*12
            c+=L*used[Y,X]*3
            if v+c<D[Y,X,e]: D[Y,X,e]=v+c; prev[Y,X,e]=((y*n+x)*16+d); heapq.heappush(pq,(v+c,X,Y,e))
    return [(sx,sy,0)]
def plan(wp,grade):
    C=nd.gaussian_filter(H,2.5)[::Q4,::Q4]; st=S*Q4; n=C.shape[0]; c2=lambda p:(int(round((p[0]+HALF)/st)),int(round((p[1]+HALF)/st)))
    out=[]; sd=-1; x,y=c2(wp[0]); used=np.zeros((n,n))
    for b in wp[1:]:
        gx,gy=c2(b); seg=_plan(C,used,x,y,sd,gx,gy,st,grade,WATER+1.2,MV)[::-1]
        assert len(seg)>1,(wp[0],b)
        for q in seg[:-3]: used[max(0,q[1]-2):q[1]+3,max(0,q[0]-2):q[0]+3]=1
        out+=seg[(1 if out else 0):]; x,y,sd=seg[-1]
    return [(X*st-HALF,Y*st-HALF) for X,Y,_ in out]
creek=smooth(resample(route((-640,30),(-110,95),.3,False),4),7)
yy,xx=idx(creek[:,0],creek[:,1])
def distfield(P):
    m=np.ones((N,N),bool); lab=np.full((N,N),0)
    Pf=resample(P[:,:3] if P.shape[1]>2 else P,1.0); r,c=idx(Pf[:,0],Pf[:,1]); r=np.clip(np.round(r).astype(int),0,N-1);c=np.clip(np.round(c).astype(int),0,N-1)
    m[r,c]=False; lab[r,c]=np.arange(len(Pf)); dd,(ir,ic)=nd.distance_transform_edt(m,return_indices=True)
    return dd*S,Pf[lab[ir,ic]]
cy=np.minimum.accumulate(hat(creek[:,0],creek[:,1])-2.2); cy=np.maximum(cy,WATER-1.2)
dc,near=distfield(np.c_[creek,cy]); w=np.clip(1-(dc-5)/16,0,1); w=w*w*(3-2*w); H=H*(1-w)+np.minimum(H,near[...,2]+np.maximum(dc-4,0)*.12)*w
creekpts=np.c_[creek,cy+.45]
CAMP=(30,-120)
# flat camp
dcamp=np.hypot(X-CAMP[0],Z-CAMP[1]); hc=max(float(hat(*CAMP)[0]),WATER+3.5); w=np.clip(1-(dcamp-26)/45,0,1); w=w*w*(3-2*w); H=H*(1-w)+hc*w
defs=[ # name, stars, grade, bump, waypoints
 ("Lakeshore Loop",1,.16,.05,[CAMP,(215,-60),(275,110),(60,318),(-285,110),(-60,-115),CAMP]),
 ("Timber Run",2,.20,.10,[CAMP,(170,-260),(330,-160),(470,30),(400,210),(250,300)]),
 ("Muddy Creek",2,.20,.10,[(-60,-115),(-230,-60),(-330,70),(-430,-40),(-560,60),(-480,220)]),
 ("Boulder Alley",3,.24,.10,[(250,300),(330,430),(470,410),(590,560),(640,700)]),
 ("Ridge Line",3,.20,.07,[(330,-160),(470,-300),(600,-385),(720,-300),(690,-80),(480,40)]),
 ("Summit Climb",4,.27,.10,[(-60,-115),(-190,-300),(-330,-400),(-530,-440),(-440,-555)]),
]
trails=[]; tmask=np.zeros((N,N)); mud=np.zeros((N,N))
for k,(name,stars,grade,bump,wp) in enumerate(defs):
    R=plan(wp,grade)
    P=resample(smooth(resample(R,4),4,2),4); y=hat(P[:,0],P[:,1]).copy()
    y=np.convolve(np.pad(y,12,mode='edge'),np.ones(25)/25,'valid')
    lim=grade*1.05*4
    for _ in range(60):
        dy=np.diff(y); ex=np.clip(dy,-lim,lim)-dy; y[1:]+=ex*.5; y[:-1]-=ex*.5
    # existing trails keep their height where they meet
    ex=nd.map_coordinates(tmask,[*idx(P[:,0],P[:,1])],order=1); cur=hat(P[:,0],P[:,1]); y=np.where(ex>.6,cur,y); y=np.convolve(np.pad(y,3,mode='edge'),np.ones(7)/7,'valid')
    y=np.where((y<WATER+.5)&(k!=2),WATER+.5,y)
    dd,near=distfield(np.c_[P,y]); hw=3.6 if stars<3 else 3.0
    w=np.clip(1-(dd-hw-1.2)/16,0,1); w=w*w*(3-2*w); H=H*(1-w)+near[...,2]*w
    b=fbm(N,170,2,50+k)*bump*2.2; H+=b*np.clip(1-dd/9,0,1)
    tmask=np.maximum(tmask,np.clip(1-(dd-hw*.75)/3.2,0,1))
    if name in("Timber Run","Muddy Creek"):
        m=fbm(N,26,2,70+k); mm=np.clip((m-.35)*3,0,1)*np.clip(1-(dd-3)/3,0,1); mud=np.maximum(mud,mm)
    trails.append(dict(name=name,stars=stars,pts=P))
    print(name,'len',int(len(P)*4),'climb',int(np.clip(np.diff(y),0,None).sum()),'maxgrade %.2f'%np.abs(np.diff(y)/4).max())
for tr in trails:
    P=tr['pts']; y=hat(P[:,0],P[:,1]); y=np.convolve(np.pad(y,4,mode='edge'),np.ones(9)/9,'valid')
    for _ in range(200):
        dy=np.diff(y); lim=[0,.16,.2,.25,.32][tr['stars']]*4; ex=np.clip(dy,-lim,lim)-dy; y[1:]+=ex*.5; y[:-1]-=ex*.5
    dd,near=distfield(np.c_[P,y]); w=np.clip(1-(dd-3.4)/6,0,1); w=w*w*(3-2*w); rough=H-nd.gaussian_filter(H,2.2); H=H*(1-w)+(near[...,2]+rough.clip(-.25,.25)*.6)*w
H-=mud*.28
H[dcamp<18]=hc
H=H.astype('<f4'); H.tofile('data/height.bin')
gy,gx=np.gradient(H,S); slope=np.hypot(gx,gy)
snow=np.clip((H+fbm(N,30,3,90)*14-235)/45,0,1)*np.clip(1.25-slope,0,1)
Image.fromarray(np.dstack([tmask,mud,snow]).clip(0,1).__mul__(255).astype('u1')).save('data/splat.png')
# forests
def scatter(n,seed): r=np.random.default_rng(seed); return r.uniform(-HALF+30,HALF-30,(n,2)),r
dens=np.clip(fbm(N,12,3,21)*.95+.62,0,1); 
def at(A,p): return nd.map_coordinates(A,[*idx(p[:,0],p[:,1])],order=1)
tdist=nd.distance_transform_edt(tmask<.3)*S
P,r=scatter(90000,31); ok=(r.random(len(P))<at(dens,P))&(at(slope,P)<.75)&(at(H,P)>WATER+1.6)&(at(H,P)<255+r.normal(0,14,len(P)))&(at(tdist,P)>4.2)&(at(dcamp,P)>38)&(at(dc,P)>8)
P=P[ok]
# thin out trees standing inside each other
from scipy.spatial import cKDTree
keep=np.ones(len(P),bool); t=cKDTree(P)
for i,j in t.query_pairs(3.0): 
    if keep[i] and keep[j]: keep[j]=False
P=P[keep]; kind=(at(fbm(N,8,2,22),P)+r.normal(0,.35,len(P))[:0].sum()>.35).astype(float) if len(P)==len(keep) else (at(fbm(N,8,2,22),P)>.35).astype(float)
kind=np.where(at(H,P)>130,0,kind)
np.c_[P[:,0],at(H,P)-.25,P[:,1],r.uniform(.75,1.45,len(P))[:len(P)],kind].astype('<f4').tofile('data/trees.bin'); print('trees',len(P))
# rocks: loose ones everywhere on rough ground, and crawling rocks on the hard trails
P,r=scatter(5200,33); ok=(r.random(len(P))<np.clip(at(slope,P)*1.3,.05,.8))&(at(H,P)>WATER-1)&(at(tdist,P)>5)&(at(dcamp,P)>40); P=P[ok]; s=r.gamma(2.2,.55,len(P)).clip(.35,4.5)
rk=[np.c_[P[:,0],at(H,P)-s*.25,P[:,1],s]]
for tr in trails:
    Q=tr['pts']; a={"Boulder Alley":(.5,.28,.55),"Summit Climb":(.14,.2,.38),"Ridge Line":(.09,.18,.34),"Muddy Creek":(.08,.18,.32)}.get(tr['name'])
    if not a: continue
    for i in range(12,len(Q)-6):
        for _ in range(2):
            if r.random()<a[0]:
                off=r.uniform(-3.6,3.6,2); q=Q[i]+off; sz=r.uniform(a[1],a[2]); 
                if min(np.hypot(*(Q[12]-q)),np.hypot(*(Q[0]-q)))<14: continue
                rk.append([[q[0],float(hat(*q)[0])-sz*.55,q[1],sz]])
R=np.vstack(rk).astype('<f4'); R.tofile('data/rocks.bin'); print('rocks',len(R))
P,r=scatter(330000,35); ok=(at(slope,P)<.55)&(at(H,P)>WATER+.5)&(at(H,P)<215)&(at(tmask,P)<.25)&(at(dcamp,P)>30)&(r.random(len(P))<.35+.65*at(dens,P)); P=P[ok]
np.c_[P[:,0],at(H,P)-.03,P[:,1],r.uniform(.6,1.35,len(P))].astype('<f4').tofile('data/grass.bin'); print('grass',len(P))
# landmarks: flat-ish spots near a target place
def spot(x,z,rad=60,high=False):
    m=np.hypot(X-x,Z-z)<rad; sc=slope*1.0+(tmask>.1)*5+(H<WATER+1.5)*5-(H/60 if high else 0); sc=np.where(m,sc,99); i=np.unravel_index(sc.argmin(),sc.shape); return [float(X[i]),float(H[i]),float(Z[i])]
lm=[("Old Trapper's Cabin","cabin",(-310,300)),("Fire Lookout","tower",(560,-440)),("Eagle Peak Summit","flag",(-430,-572)),("Copper King Mine","mine",(660,640)),("Lost Bush Plane","plane",(-700,-120)),
("Radio Mast","mast",(-610,420)),("Settler's Wagon","wagon",(420,-620)),("Standing Stones","stones",(120,560)),("Grandfather Pine","bigtree",(-180,-650)),("Fishing Dock","dock",(150,215)),("Hunter's Camp","tents",(740,150)),("Collapsed Sawmill","mill",(-120,700))]
land=[dict(name=n,kind=k,pos=spot(*p,rad=(18 if k=='flag' else 45),high=k in('tower','mast','flag'))) for n,k,p in lm]
# dock sits on the shore
ang=np.linspace(0,2*np.pi,400); best=None
for a in ang:
    for q in np.arange(40,260,2):
        x,z=40+np.cos(a)*q,95+np.sin(a)*q
        if hat(x,z)[0]>WATER+.3:
            dd=np.hypot(x-150,z-215); best=min(best or (1e9,),(dd,x,z,a)); break
_,x,z,a=best; land[9]['pos']=[x,WATER+.6,z]; land[9]['rot']=float(-a+np.pi/2)
P,r=scatter(4000,37); ok=(at(slope,P)<.38)&(at(H,P)>WATER+2)&(at(H,P)<300)&(at(tdist,P)>35)&(at(dcamp,P)>120); P=P[ok]; ch=[P[0]]
for p in P[1:]:
    if min(np.hypot(*(p-q)) for q in ch)>230: ch.append(p)
    if len(ch)==30: break
crates=[[float(p[0]),float(hat(*p)[0]),float(p[1])] for p in ch]; print('crates',len(crates))
json.dump(dict(water=WATER,camp=[CAMP[0],float(hc),CAMP[1]],trails=[dict(name=t['name'],stars=t['stars'],pts=[[round(float(a),2),round(float(hat(a,b)[0]),2),round(float(b),2)] for a,b in t['pts']]) for t in trails],landmarks=land,crates=crates,creek=[[round(float(v),2) for v in p] for p in creekpts[:,[0,2,1]]]),open('data/world.json','w'))
# map picture
sh=np.clip(.62+(gx*-.5+gy*-.5)*.75,.25,1.25); col=np.zeros((N,N,3)); g=np.array([92,118,66]);f=np.array([58,86,50]);rck=np.array([128,120,106]);sn=np.array([232,236,240])
dn=nd.gaussian_filter(dens,3)[...,None]; col=g*(1-dn)+f*dn; q=np.clip((slope-.55)*2.5,0,1)[...,None]; col=col*(1-q)+rck*q; col=col*(1-snow[...,None])+sn*snow[...,None]; col=col*sh[...,None]
c=((H/20)%1<.045)[...,None]; col=np.where(c,col*.82,col); w=(H<WATER)|(dc<4); col[w]=[70,120,150]; col=np.where((tmask>.55)[...,None],[222,196,140],col)
Image.fromarray(col.clip(0,255).astype('u1')).save('data/map.png'); print('H',H.min(),H.max(),'drivable share',(slope<.55).mean())
import subprocess,sys; subprocess.run([sys.executable,'tools/wetgen.py'],check=True)      # mud, creek and fords, from data/wet.json
