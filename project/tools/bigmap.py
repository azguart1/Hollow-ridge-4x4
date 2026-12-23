"""Builds the base ground of the big map, 6 km x 6 km: terrain and water only, no roads, no rocks, no jobs.
Run:  python3 tools/bigmap.py [maps/bigcountry]      Needs numpy, scipy, numba, pillow. Gives the same map every time (to within 3 cm).
How it works: the river, lakes and regions are laid out by hand (PLAN below). Then water really runs over the land and cuts
valleys that all lead to the river or a lake (bigmap_core.evolve). Then each region gets its own look: canyons, granite, dunes, swamp.
Last come natural benches between the regions, so a road can be drawn to each of them. x is east, z is south, all in metres.
Needs about 3 GB of memory and 5 minutes."""
import numpy as np, json, os, sys, time, zlib
from scipy import ndimage as nd
from PIL import Image
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bigmap_core as C
OUT=sys.argv[1] if len(sys.argv)>1 else 'maps/bigcountry'
N=3072; S=2.0; HALF=(N-1)*S/2; T0=time.time()
def say(*a):
    import resource; print('%5.0f s %4.1f GB '%(time.time()-T0,resource.getrusage(resource.RUSAGE_SELF).ru_maxrss/1e6),*a,flush=True)

# ---------------------------------------------------------------- PLAN
LAKES={ # name: middle, half size, water level, how deep
 'Granite Lake':((-1480,-1610),(330,190),286.,9.),
 'Mirror Lake':((-2080,-330),(230,140),204.,7.),
 'Big Lake':((-250,2860),(1650,560),18.,16.)}
RIVER=[(-1270,-1450,286),(-1080,-1250,268),(-900,-1080,226),(-700,-960,178),(-560,-760,140),(-380,-600,112),(-170,-470,101),(-60,-220,96.5),(-130,0,94),(40,240,91),(20,470,88.5),(290,620,86),(640,560,83),
 (860,330,80),(1130,200,77),(1260,430,74),(1500,560,71),(1690,330,68),(1620,60,65.5),(1900,-90,62.5),(2160,120,59),(2060,420,55.5),(2230,680,51.5),(2110,960,47),(2200,1230,42.5),(1990,1450,38),(1660,1500,33.5),(1360,1690,28.5),
 (1010,1690,24),(760,1910,21.2),(520,1960,19.8),(330,2190,18.4),(180,2420,18)]
CREEKS={ # smaller water that joins a lake or the river
 'North Fork':[(2350,-2540,356),(1700,-2640,349),(1000,-2520,342),(300,-2590,334),(-450,-2520,325),(-1000,-2330,312),(-1330,-1990,295),(-1420,-1770,286)],
 'Cedar Creek':[(-2720,-900,282),(-2560,-640,236),(-2280,-420,205),(-2080,-330,204),(-1850,-270,202),(-1500,-90,164),(-1180,-130,136),(-820,40,109),(-450,-60,96.5),(-130,0,94)],
 'Hollow Creek':[(-2720,820,196),(-2480,1040,146),(-2120,1180,106),(-1850,1480,76),(-1480,1600,55),(-1260,1900,35),(-1130,2180,21),(-1080,2420,18)],
 'Gravel Bar Creek':[(-1560,560,146),(-1190,640,112),(-900,860,82),(-560,900,64),(-480,1230,49),(-180,1380,38),(-230,1720,28),(40,1940,21),(-60,2250,18.3),(-90,2430,18)],
 'Dry Wash':[(2700,-900,150),(2560,-560,118),(2700,-180,92),(2560,180,74),(2450,480,60),(2230,680,51.5)],
 'Quarry Run':[(645,1100,57),(760,1230,52),(830,1450,38),(1010,1690,24)]}
WET={'Dry Wash':False,'Quarry Run':False}      # no water in these
TOWN=(-470,170); STRIP=((330,-640),(470,300)); QUARRY=(640,1010)
PASSES=(-330,760,1850)      # x of the low saddles in the North Ridge
REGIONS=[ # what stands on the map: name, middle, one line about it
 ('Home Valley',(-90,-640),'Flat grass on both sides of the river. Room for a town and an airstrip.'),
 ('Granite High Country',(-1720,-1900),'Bare granite slabs, domes and ledges around a mountain lake.'),
 ('North Ridge',(700,-2020),'High bare peaks with snow. Three passes lead over it.'),
 ('High Meadows',(650,-2590),'Grass valley behind the ridge, along the North Fork.'),
 ('Timber Hills',(-1900,-520),'Big forest hills with long ridges and benches. Logging land.'),
 ('The Hollows',(-2060,1420),'Tight steep ridges with narrow creek bottoms between them.'),
 ('Gravel Bar Creek',(-420,1300),'Low hills and a wide shallow creek with gravel bars.'),
 ('Red Rock Canyons',(1560,260),'Slickrock domes, fins and a deep river canyon.'),
 ('Rattlesnake Mesa',(2250,-900),'High desert plateau with cliffs and dry washes.'),
 ('Sand Hills',(2270,2080),'Dunes up to 30 m high.'),
 ('Blackwater Swamp',(720,2230),'Flat wet woods, islands and shallow water.'),
 ('Quarry Bowl',QUARRY,'A gravel bowl with steps, open to the south.'),
]
ax=np.arange(N,dtype=np.float32)*S-HALF; X,Z=np.meshgrid(ax,ax,copy=False); X.flags.writeable=Z.flags.writeable=False
def grid(step): a=np.arange(0,N,step,dtype=np.float32)*S-HALF+(step-1)*S/2; return np.meshgrid(a,a)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def curve(P,step):
    """A smooth line through the points, one point every `step` metres."""
    P=np.array(P,float); k=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]
    from scipy.interpolate import PchipInterpolator, CubicSpline
    t=np.arange(0,k[-1]+step*.5,step); kc=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T)**.5)]
    xy=CubicSpline(kc,P[:,:2])(np.interp(t,k,kc)); y=PchipInterpolator(k,P[:,2])(t); xy=np.asarray(xy)
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(xy,axis=0).T))]; q=np.arange(0,s[-1],step); return np.c_[np.interp(q,s,xy[:,0]),np.interp(q,s,xy[:,1]),np.interp(q,s,y)]
def wiggle(P,amp,size,seed):
    d=np.gradient(P[:,:2],axis=0); d/=np.hypot(*d.T)[:,None]+1e-9; s=np.arange(len(P))*np.hypot(*(P[1,:2]-P[0,:2]))
    w=C.fbm(s[None].astype('f4'),np.full((1,len(P)),3.7,'f4'),size,3,seed)[0]*amp*np.minimum(1,np.minimum(np.arange(len(P)),np.arange(len(P))[::-1])/12)
    Q=P.copy(); Q[:,0]-=d[:,1]*w; Q[:,1]+=d[:,0]*w; return Q
river=wiggle(curve(RIVER,6),34,260,5); creeks={k:wiggle(curve(v,6),26,190,60+i) for i,(k,v) in enumerate(CREEKS.items())}

def regions(X,Z):
    """How much each region counts at every spot, 0 to 1. The borders are bent so nothing runs straight."""
    wx=X+C.fbm(X,Z,900,3,101)*240+C.fbm(X,Z,300,4,103)*110; wz=Z+C.fbm(X,Z,900,3,102)*240+C.fbm(X,Z,300,4,104)*110
    def blob(x,z,rx,rz,soft=.35,ang=0.): c,s=np.cos(ang),np.sin(ang); a=(wx-x)*c+(wz-z)*s; b=-(wx-x)*s+(wz-z)*c; return ss(1+soft,1-soft,(np.abs(a/rx)**2.6+np.abs(b/rz)**2.6)**(1/2.6))
    R={}
    R['valley']=blob(60,-60,640,830,.3)
    R['meadow']=blob(700,-2580,1900,190,.45)
    R['granite']=blob(-1750,-1850,1000,680,.28)*(1-R['meadow'])
    R['desert']=np.maximum(blob(1700,120,980,980,.2),blob(2300,-760,900,560,.22))*(1-R['valley'])
    R['dunes']=blob(2280,2120,620,560,.22)
    R['swamp']=np.maximum(blob(740,2080,640,330,.3),blob(330,2330,360,240,.3))
    R['timber']=blob(-2050,-380,1150,830,.25)*(1-R['valley'])
    R['hollows']=blob(-2100,1450,1000,900,.22)
    R['creek']=blob(-420,1350,760,850,.3)*(1-R['valley'])*(1-R['hollows'])*(1-R['swamp'])
    ridge=np.exp(-((wz-(-2050-150*np.sin(wx/900)))/330)**2)*ss(-1050,-500,wx); R['alpine']=ridge*(1-R['meadow'])*(1-R['desert']*.8)
    for p in PASSES: R['alpine']=R['alpine']*(1-.62*np.exp(-((X-p)/150)**2))
    return R,wx,wz
def wall(X,Z):
    """The rim that closes the map: 1 at the edge, 0 from about 260 m inside. None where the Big Lake lies."""
    n=C.fbm(X,Z,900,3,120)*230+C.fbm(X,Z,260,2,121)*50; e=np.minimum(np.minimum(HALF-np.abs(X),Z+HALF),1e9); s=HALF-Z; lake=ss(1500,1150,np.abs(X+250)); d=np.minimum(e,s+lake*900)+n*ss(0,240,np.minimum(e,s)); return ss(300,20,d)
def lake_mask(X,Z,grow=1.):
    out={}
    for i,(k,((x,z),(rx,rz),lv,dp)) in enumerate(LAKES.items()):
        w=C.fbm(X,Z,rx*.9,4,140+i); a=.32 if k!='Big Lake' else .26; out[k]=1-np.hypot((X-x)/(rx*grow),(Z-z)/(rz*grow))+w*a
    return out      # above 0 is water, about 1 in the middle

def bend(U,V):
    """The water works on a bent sheet, so valleys never line up with the grid. This gives the true place of each cell."""
    e=ss(0,420,np.minimum(np.minimum(HALF-np.abs(U),HALF-np.abs(V)),1e9)); U=np.asarray(U,'f4'); V=np.asarray(V,'f4')
    return U+e*(C.fbm(U,V,760,2,201)*150+C.fbm(U,V,230,2,203)*40),V+e*(C.fbm(U,V,760,2,202)*150+C.fbm(U,V,230,2,204)*40)
def unbend(x,z):
    u=np.array(x,'f4')[None]; v=np.array(z,'f4')[None]; x,z=u.copy(),v.copy()
    for _ in range(40): a,b=bend(u,v); u=u-(a-x)*.7; v=v-(b-z)*.7
    return u[0],v[0]
def straight(H,x,z,dx):
    g0=-HALF+(dx/S-1)*S/2; p,q=x[::8,::8],z[::8,::8]; u=p.copy(); v=q.copy(); n=len(x); k=np.arange(n)/8.
    for _ in range(25): a,b=bend(u,v); u-=(a-p)*.75; v-=(b-q)*.75
    H=nd.spline_filter(H,order=3).astype('f4'); out=np.empty((n,n),'f4'); du=(u-p).astype('f4'); dv=(v-q).astype('f4')      # only the shift is read between the coarse points
    for r in range(0,n,256): i=slice(r,min(r+256,n)); I,J=np.meshgrid(k[i],k,indexing='ij'); a=nd.map_coordinates(du,[I,J],order=1,mode='nearest'); b=nd.map_coordinates(dv,[I,J],order=1,mode='nearest'); out[i]=nd.map_coordinates(H,[(z[i]+b-g0)/dx,(x[i]+a-g0)/dx],order=3,mode='nearest',prefilter=False)
    return out
# ---------------------------------------------------------------- the big shapes: water cuts the land
def params(X,Z):
    R,wx,wz=regions(X,Z); one=np.ones_like(X)
    tab={ # rise a step over cutting power (steeper), cutting power, steepest slope, start height above the plan's low ground
     'valley':(.45,1.,.14),'meadow':(1.4,1.,.22),'granite':(17,.5,.85),'desert':(4,1.2,2.6),'dunes':(.8,1,.25),'swamp':(.10,1.,.08),'timber':(21,1.,.46),'hollows':(23,1.,.62),'creek':(7,1.,.33),'alpine':(125,1.,.86)}
    w=sum(R.values())+.12; UK=.12*12*one; K=.12*one; Sc=.12*.5*one
    for k,(u,c,s) in tab.items(): UK+=R[k]*u; K+=R[k]*c; Sc+=R[k]*s
    UK/=w; K/=w; Sc/=w; W=wall(X,Z); UK=UK+W*15; Sc=Sc*(1-W)+W*1.25
    Sc=Sc*(1+C.fbm(X,Z,170,3,130)*.35); UK=UK*np.exp(C.fbm(X,Z,520,4,131)*.9); K=K*np.exp(C.fbm(X,Z,260,3,134)*.7)*(1-.8*np.exp(-(np.hypot(X-QUARRY[0],Z-QUARRY[1])/330)**2))
    return UK.astype('f4'),K.astype('f4'),Sc.astype('f4'),R
def basemap(step):
    """Cells with a fixed height: river, creeks, lakes."""
    x,z=grid(step); n=len(x); g0=x[0,0]; x,z=bend(x,z); base=np.zeros((n,n),np.uint8); lv=np.zeros((n,n),np.float32); dx=S*step
    for P in [*creeks.values(),river]:
        Q=curve_dense(P,dx*.3); Q[:,0],Q[:,1]=unbend(Q[:,0],Q[:,1]); j=np.clip(np.round((Q[:,0]-g0)/dx).astype(int),0,n-1); i=np.clip(np.round((Q[:,1]-g0)/dx).astype(int),0,n-1); base[i,j]=1; lv[i,j]=Q[:,2]
    for k,m in lake_mask(x,z).items(): base[m>0]=1; lv[m>0]=LAKES[k][2]
    return x,z,base,lv,dx
def curve_dense(P,step):
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(P[:,:2],axis=0).T))]; t=np.arange(0,s[-1]+step,step); return np.stack([np.interp(t,s,P[:,i]) for i in range(3)],1)
def macro(X,Z,R,lvl):
    """Where the land starts before the water works on it."""
    W=wall(X,Z); H=lvl+16; r=R['valley']*5+R['swamp']*2+R['meadow']*14+R['dunes']*6+R['desert']*26+R['alpine']*150+R['granite']*85+R['timber']*95+R['hollows']*85+R['creek']*42+W*70+12
    a=X+C.fbm(X,Z,600,3,151)*160; b=Z+C.fbm(X,Z,600,3,152)*160
    H+=R['desert']*(120-lvl*.62)+R['alpine']*190+R['granite']*60+R['timber']*50+R['hollows']*40+R['creek']*14+W*120
    H+=np.exp(-(np.hypot(X-QUARRY[0]+20,Z-QUARRY[1]+30)/330)**2)*62
    return H+r*(C.fbm(a,b,820,8,150,False,.52)*1.15+C.fbm(a,b,560,7,153,True,.5)*.45)
def lowland(x,z,base,lv):      # a smooth floor through all water levels
    k=base>0; w=k.astype('f4'); v=lv*w; o=np.zeros_like(lv); t=np.full_like(lv,1e-9)
    for sg in (6,14,30,60,110): a=nd.gaussian_filter(w,sg,mode='nearest'); b=nd.gaussian_filter(v,sg,mode='nearest'); q=a**2*1e3/sg**.5; o+=b/np.maximum(a,1e-12)*q; t+=q
    return o/t
def shapes():
    x,z,base,lv,dx=basemap(8)
    UK,K,Sc,R=params(x,z); H=macro(x,z,R,lowland(x,z,base,lv)).astype('f4'); H[base>0]=lv[base>0]
    KD=.05
    H=C.evolve(H,base,UK*K*KD,K*KD,Sc,dx,70,1,.02,np.full_like(H,.5),1,2500.); say('16 m',H.max())
    for step,n,df in ((4,24,.5),(2,9,.5)):
        x,z,base,lv,dx=basemap(step); UK,K,Sc,R=params(x,z); r=len(x)/len(H); H=nd.zoom(H,r,order=3,mode='nearest',grid_mode=True)+C.fbm(x,z,90,3,160+step)*1.2*np.clip(UK/20,.1,1); H=H.astype('f4'); H[base>0]=lv[base>0]
        H=C.evolve(H,base,UK*K*KD,K*KD,Sc,dx,n,step*7,.01,np.full_like(H,df),4//step,1200.); say(dx,'m',H.max())
    x,z=grid(1); return straight(H,x,z,dx)

# ---------------------------------------------------------------- each region gets its own look
def cells(x,z): return int(np.clip(round((z+HALF)/S),0,N-1)),int(np.clip(round((x+HALF)/S),0,N-1))
def looks(H,R,Dr,lvl):
    """In strips, to save memory."""
    g=lambda A,k:nd.gaussian_filter(A,k); sl=g(C.slope(H,S),4); base=g(H,30); low=g(H,12); out=np.empty_like(H); more=[{},{}]
    for r in range(0,N,256):
        i=slice(r,r+256); o=look_strip(H[i],{k:v[i].astype('f4') for k,v in R.items()},Dr[i],lvl[i],sl[i],base[i],low[i],X[i],Z[i]); out[i]=o[0]
        for d,q in zip(more,o[1:]):
            for k,v in q.items(): d.setdefault(k,np.empty((N,N),'f2'))[i]=v
    return out,*more
def look_strip(H,R,Dr,lvl,sl,base,low,X,Z):
    """Canyon steps, fins, granite, dunes, swamp and quarry. R = regions, Dr = metres to the river, lvl = its water level."""
    # -- red rock: hard and soft layers make cliffs and benches; on top stand fins and domes
    d=ss(.35,.8,R['desert']); dip=C.fbm(X,Z,1500,2,300)*20+C.fbm(X,Z,70,3,302)*3.2; e=H+dip; rr=np.random.default_rng(12); xs=[0.]; ys=[0.]
    while ys[-1]<520:      # a stack of layers: soft ones make slopes and shelves, hard ones make cliffs. No two are the same
        soft=rr.uniform(9,30); cliff=rr.choice([4,7,11,17,26],p=[.22,.26,.24,.18,.10]); xs+=[xs[-1]+soft*1.0+cliff*.80,xs[-1]+soft+cliff]; ys+=[ys[-1]+soft,ys[-1]+soft+cliff]
    hard=ss(-.35,.25,C.fbm(X,Z,330,3,301)); L=np.interp(e,xs,ys).astype('f4')-dip
    H=H+(L-H)*(d*ss(.12,.36,sl)*(.25+.75*hard))
    flat=d*ss(.34,.16,sl)*ss(40,110,Dr)
    c,s=np.cos(.62),np.sin(.62); u=X*c+Z*s; v=-X*s+Z*c; w=C.fbm(X,Z,300,2,310)*30
    n=C.fbm((u+w)*.16,(v+w*.6),46,2,311,False,.35); fin=np.clip(1-(np.abs(n)*1.9)**1.7,0,1)**.6; where=ss(-.12,.12,C.fbm(X,Z,620,2,312))
    H=H+flat*where*fin*(10+7*C.fbm(X,Z,240,2,313))
    n=np.abs(C.fbm(X,Z,95,2,314,False,.35)); dome=1-np.clip(1-n*1.9,0,1)**2.2; H=H+flat*(1-where)*(dome-.4)*ss(-.3,.2,C.fbm(X,Z,500,2,315))*8
    H=H+d*C.fbm(X,Z,14,2,316)*.16; rock=dict(fin=(flat*where*fin).astype('f4'),dome=(flat*(1-where)*dome).astype('f4'))
    # -- granite: round slabs in two sizes with ledges where the rock has split
    g=ss(.3,.75,R['granite']); n=np.abs(C.fbm(X+C.fbm(X,Z,200,2,320)*40,Z,190,2,321,False,.4)); H=H+g*((1-np.clip(1-n*1.8,0,1)**2.2)*30-17); n=np.abs(C.fbm(X,Z,62,2,322,False,.35)); H=H+g*((1-np.clip(1-n*1.9,0,1)**2.2)*6.5-3.6)
    w=C.fbm(X,Z,120,4,323)*26; a=(X*.83+Z*.55+w)/31.; step=ss(.42,.58,a-np.floor(a))-(a-np.floor(a)); a2=(-X*.5+Z*.86-w)/43.; step2=ss(.44,.56,a2-np.floor(a2))-(a2-np.floor(a2)); H=H+g*(step*1.5*ss(-.1,.3,C.fbm(X,Z,130,2,324))+step2*1.9*ss(-.05,.35,C.fbm(X,Z,150,2,325)))
    # -- dunes: long gentle side to the west, steep side to the east, as the wind makes them
    q=ss(.25,.85,R['dunes'])*ss(45,130,Dr); th=.28; u=X*np.cos(th)+Z*np.sin(th); v=-X*np.sin(th)+Z*np.cos(th); u=u+C.fbm(u*.8,v*.6,430,3,330)*130+C.fbm(u,v,150,2,334)*22; W=140.; f=u/W; k=np.floor(f); f=f-k
    A=(.10+1.35*ss(-.45,.45,C.fbm(k*977.+u*.02,v,240,2,331)))*(.6+.6*ss(-.4,.4,C.fbm(X,Z,700,1,332))); t=np.where(f<.70,.5-.5*np.cos(np.pi*(f/.70)**1.15),1-ss(0,1,(f-.70)/.30)*.35-np.clip((f-.70)/.30,0,1)*.65)
    H=H*(1-q)+q*(base+t*A*20+C.fbm(u*1.6,v*.5,34,2,333)*.45)
    # -- swamp: almost flat, humps and pools around the water level
    w=ss(.3,.75,R['swamp'])*ss(12,40,Dr); m=C.fbm(X,Z,120,3,340)*1.5+C.fbm(X,Z,26,2,341)*.35+.42; H=H*(1-w)+w*(lvl+m+np.clip(low-lvl-4,0,30)*.5)
    # -- quarry: steps cut in a bowl, one side open, a slope left for the trucks
    x,z=QUARRY; a=np.arctan2(Z-z,X-x); r=np.hypot(X-x,(Z-z)*1.12)+C.fbm(X,Z,110,3,350)*20; fl=60.; k=np.clip((r-105)/15.,0,12); b=np.floor(k); wall_=fl+(b+ss(.55,.95,k-b))*8.5; ramp=fl+np.clip(r-95,0,400)*.15; south=np.exp(-((a-np.pi*.52)/.42)**2); north=np.exp(-(((a+2.1+np.pi)%(2*np.pi)-np.pi)/.33)**2)
    k=wall_*(1-north)+ramp*north; k=k*(1-south)+(fl-.5-np.clip(r-60,0,400)*.03)*south; k=np.where(r<100,fl+C.fbm(X,Z,36,2,351).clip(.15,1)*4.5-.6-south*.4,k); inside=ss(235,180,r); H=H*(1-inside)+np.minimum(H*(1-south)+np.minimum(H,k+2)*south,k)*inside+0
    return H,rock,dict(q=q,quarry=inside)
def flat(H,a,b,half,blend,rise=0.):
    """A level place along the line a-b."""
    D,T,_=C.near_line(np.array([a,b],float),N,-HALF,S,half+blend+4); m=D<half; A=np.c_[X[m],Z[m],np.ones(m.sum())]; q=np.linalg.lstsq(A,H[m],rcond=None)[0]; g=np.hypot(q[0],q[1])
    if g>.012: q[0]*=.012/g; q[1]*=.012/g; q[2]=np.mean(H[m]-q[0]*X[m]-q[1]*Z[m])
    w=ss(half+blend,half,D); return H*(1-w)+(q[0]*X+q[1]*Z+q[2]+rise)*w
# ---------------------------------------------------------------- the river and what crosses it
def curv(P,k=6):
    d=np.gradient(P[:,:2],axis=0); a=np.unwrap(np.arctan2(d[:,1],d[:,0])); a=nd.gaussian_filter1d(a,k); return np.gradient(a)
def water_shape(name,P,H):
    """Width, depth and fords along one river or creek. Points are 6 m apart. Shallow riffles follow deep pools, about six widths apart."""
    n=len(P); s=np.arange(n)*6.; big=name=='River'; wide=(8.5+4.5*s/s[-1]+C.fbm(s[None].astype('f4'),np.zeros((1,n),'f4'),180,2,400)[0]*1.6) if big else (2.2+2.6*(s/s[-1])**.7)*(1.5 if name=='Gravel Bar Creek' else 1.)
    lvl=P[:,2]; fall=np.gradient(lvl)/-6.; gap=130. if big else 60.; ph=s/gap*2*np.pi+C.fbm(s[None].astype('f4'),np.ones((1,n),'f4'),500,2,401)[0]*3; pool=.5+.5*np.cos(ph)
    deep=(.38+1.5*pool**1.4) if big else (.22+.55*pool**1.4); deep=deep*np.clip(1.15-fall*3,.5,1); soft=np.zeros(n)
    fords=[]
    if name in WET: deep[:]=.3; return dict(name=name,P=P,wide=wide,deep=deep,soft=soft+1,fords=[],dry=True,fast=np.zeros(n))
    # a ford every so often: the riffle with the easiest banks
    g=C.slope(nd.gaussian_filter(H,4),S); dirn=np.gradient(P[:,:2],axis=0); dirn/=np.hypot(*dirn.T)[:,None]+1e-9; nor=np.c_[-dirn[:,1],dirn[:,0]]; side=np.zeros(n)
    for q in (-1,1):
        for r in (18,30,44): u=P[:,:2]+nor*q*r; side+=nd.map_coordinates(g,[(u[:,1]+HALF)/S,(u[:,0]+HALF)/S],order=1,mode='nearest')/6
    bad=side*3+pool*.6+np.clip(fall-.03,0,1)*20; step=int((430 if big else 300)/6); k=10
    while k<n-10:
        e=min(k+step,n-8); 
        if e-k<step*.4: break
        i=k+int(np.argmin(bad[k:e])); 
        x,z=P[i,:2]
        if fall[max(i-3,0):i+4].max()<.05 and not any(np.hypot((x-a)/(u+40),(z-c)/(v+40))<1.12 for (a,c),(u,v),_,_ in LAKES.values()):
            if side[i]<.40: fords.append(i)
            w=np.exp(-((np.arange(n)-i)/(4.2 if big else 3.4))**2); w=np.clip(w*1.5,0,1); deep=deep*(1-w)+(.36 if big else .24)*w; soft=np.maximum(soft,w*float(ss(.42,.24,side[i])))
        k=e
    return dict(name=name,P=P,wide=wide,deep=deep,soft=soft,fords=fords,dry=False,fast=np.clip(.55+fall*26-deep*.12,.3,3.2))
def carve(H,w,level):
    """Digs the bed and shapes the banks. Fords get flat gravel on both sides, inside bends get gravel bars, outside bends get a steep bank."""
    P=w['P']; reach=62.; D,T,W=C.near_line(P[:,:2].copy(),N,-HALF,S,reach); m=D<reach; t=T[m]; d=D[m]; f=lambda a:np.interp(t,np.arange(len(P)),a).astype('f4')
    lv,hw,dp,so=f(P[:,2]),f(w['wide']),f(w['deep']),f(w['soft']); c=np.clip(f(curv(P))*W[m]*14,-1,1)      # above 0 on the inside of a bend
    hw=hw*(1+C.fbm(X[m][None],Z[m][None],22,2,410)[0]*.18); r=np.clip(d/hw,0,1); bed=lv-dp*np.clip(1-r**2.4,0,1)*(1-np.clip(c,-.3,.75)*r*.9)+C.fbm(X[m][None],Z[m][None],5,2,411)[0]*.05
    o=np.maximum(d-hw,0); wide_=np.where(c>0,.055,.42)*(1-so)+.05*so; top=lv+.06+o*(wide_)+np.maximum(o-(10+c.clip(0)*16+so*4),0)*(1.1*(1-so)+.07*so)+np.maximum(o-22-so*8,0)*.5*so+np.maximum(o-24,0)**1.5*.3*(1-so)
    h=H[m]; low=lv+.35+np.minimum(o,12)*.03; dry=w['dry']; k=ss(34,0,o); bank=np.maximum(np.minimum(h,top),np.where(h<low,h+(low-h)*k,h)*1.0); bank=np.minimum(bank,np.maximum(top,low)); H[m]=np.where(d<hw,bed,bank)
    if not dry: a=d<hw+1.6; q=level[m]; q[a]=np.maximum(q[a],lv[a]); level[m]=q
    gravel=np.zeros_like(H); gravel[m]=np.where(d<hw+1,1,np.clip(1-(o-3-c.clip(0)*12-so*9)/4,0,1)); say('dug',w['name']); return H,gravel,D
def lakes(H,level):
    sh=np.zeros_like(H)
    for k,((x,z),(rx,rz),lv,dp) in LAKES.items():      # only the part of the map around each lake
        i0,j0=cells(x-rx*1.7-60,z-rz*1.7-60); i1,j1=cells(x+rx*1.7+60,z+rz*1.7+60); q=(slice(i0,i1+1),slice(j0,j1+1)); m=lake_mask(X[q],Z[q])[k]; h=H[q]; w=m>0; h[w]=lv-.05-dp*ss(0,.55,m[w])-np.minimum(m[w]*min(rx,rz),2)*.12; level[q][w]=lv
        o=(nd.distance_transform_edt(~w)*S).astype('f4'); a=~w&(o<45); top=lv+.12+o[a]*.09+np.maximum(o[a]-14,0)**1.4*.25; low=lv+.12+np.minimum(o[a],14)*.05; h[a]=np.maximum(np.minimum(h[a],top),low); sh[q]=np.maximum(sh[q],ss(16,6,o)*(m>-.5))
    return H,level,sh

# ---------------------------------------------------------------- natural benches, so every region can be reached
HUBS={'town':TOWN,'strip n':(330,-560),'strip s':(450,330),'river west':(-240,430),'river south':(180,760),'canyon mouth':(930,560),'granite east':(-1130,-1700),'granite lake':(-1700,-1380),'granite west':(-2250,-1850),'granite north':(-1650,-2350),
 'meadow west':(-500,-2440),'meadow mid':(700,-2470),'meadow east':(2100,-2440),'pass w':(-300,-2070),'pass m':(790,-2195),'pass e':(1790,-2280),'pass foot w':(-150,-1150),'pass foot m':(750,-1150),'pass foot e':(1500,-1330),
 'timber north':(-1900,-950),'timber lake':(-1800,-420),'timber west':(-2620,-120),'timber south':(-1650,150),'timber east':(-1000,-250),'hollows north':(-2350,850),'hollows creek':(-1950,1330),'hollows west':(-2650,1650),'hollows south':(-1750,2120),'hollows mouth':(-1250,1780),
 'creek north':(-750,760),'creek mid':(-330,1300),'beach':(-500,2220),'creek mouth':(60,2060),'swamp north':(820,1780),'swamp east':(1150,2150),'swamp mid':(620,2130),'quarry':QUARRY,'quarry rim':(420,1180),'wash':(1500,1390),'dunes west':(1660,1900),'dunes north':(2350,1580),'dunes south':(2050,2620),
 'canyon floor':(1530,640),'desert west':(1180,-250),'desert mid':(1700,-350),'desert south':(1600,1000),'mesa':(2280,-1080),'dry wash':(2560,-330),'desert east':(2560,820)}
LINKS=['town>river west','town>strip n','strip n>strip s','river west>river south','strip s>canyon mouth','river south>quarry rim','quarry rim>quarry','town>timber east','timber east>timber lake','timber lake>timber north','timber lake>timber west','timber west>timber south','timber south>town','timber north>granite lake','granite lake>granite west','granite lake>granite east','granite west>granite north','granite north>meadow west',
 'meadow west>meadow mid','meadow mid>meadow east','strip n>pass foot w','pass foot w>pass w','pass w>meadow west','strip n>pass foot m','pass foot m>pass m','pass m>meadow mid','pass foot m>pass foot e','pass foot e>pass e','pass e>meadow east','pass foot w>granite east','pass foot e>mesa','pass foot e>desert west','desert west>strip s','desert west>desert mid','desert mid>mesa','desert mid>canyon floor','canyon floor>canyon mouth','mesa>dry wash','dry wash>desert east','desert east>dunes north','canyon mouth>desert south','desert south>canyon floor','desert south>wash',
 'wash>dunes west','dunes west>dunes north','dunes west>dunes south','wash>swamp north','swamp north>quarry','swamp north>swamp mid','swamp mid>creek mouth','swamp mid>swamp east','swamp east>dunes west','creek mouth>beach','creek mouth>creek mid','creek mid>creek north','creek north>town','creek mid>quarry rim','timber south>hollows north','hollows north>hollows creek','hollows creek>hollows west','hollows creek>hollows mouth','hollows mouth>creek north','hollows west>hollows south','hollows south>hollows mouth','hollows mouth>beach','hollows south>beach']
def P_dir(P,i): d=P[min(i+2,len(P)-1),:2]-P[max(i-2,0),:2]; return d/np.hypot(*d)
def benches(H,level,waters):
    """Finds the easiest way between the regions and gives it a gentle shelf along the slope, as old slides and rock layers do. Not a road: wide, uneven, no edges."""
    q=4; dx=S*q; n=N//q; h=nd.gaussian_filter(H,3)[1::q,1::q].astype('f4'); lv=level[1::q,1::q]; g=C.slope(h,dx); cost=1+np.maximum(g-.22,0)*3.2; wet=nd.binary_dilation((lv>-900),iterations=1); side=ss(44,12,nd.distance_transform_edt(~wet)*dx); cost+=side*5; cost[wet]+=600
    for w in waters:
        for i in w['fords']: x,z=w['P'][i,:2]; a,b=int((z+HALF)/dx),int((x+HALF)/dx); y,x=np.ogrid[-6:7,-6:7]; q_=cost[a-6:a+7,b-6:b+7]; t=P_dir(w['P'],i); m=np.abs(x*t[0]+y*t[1])<2.1; q_[m]=np.minimum(q_[m],1.6)
    e=np.minimum(np.arange(n),np.arange(n)[::-1])*dx; e=np.minimum(e[:,None],e[None]); cost+=ss(230,120,e)*20; cell=lambda p:int((p[1]+HALF)/dx)*n+int((p[0]+HALF)/dx); near=lambda p:cell(p); out=[]; used=np.zeros((n,n),bool); cost=cost.astype('f4')
    for l in sorted(LINKS,key=lambda l:'>pass ' not in l and 'pass ' not in l.split('>')[0][:5]):      # the passes first, so they go straight over the ridge
        a,b=l.split('>'); use=cost; px=[HUBS[k][0] for k in(a,b) if k in('pass w','pass m','pass e')]
        if px: use=cost+(20*ss(520,700,np.abs(np.arange(n)*dx-HALF+S-px[0])))[None].astype('f4')
        R=C.plan(h,use,dx,cell(HUBS[a]),cell(HUBS[b]),.15 if 'pass ' in l else .115)
        if len(R)<3: say('NO WAY',l); continue
        i,j=R//n,R%n; P=np.c_[j*dx-HALF+S,i*dx-HALF+S].astype(float)
        for r in range(max(1,len(R)-1)): pass
        cost[i,j]=np.minimum(cost[i,j],np.where(wet[i,j],cost[i,j],.55))      # later ones like to join
        P=np.c_[nd.gaussian_filter1d(P,1.6,axis=0,mode='nearest')]; P[0]=HUBS[a]; P[-1]=HUBS[b]; k=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.arange(0,k[-1],6.); P=np.c_[np.interp(t,k,P[:,0]),np.interp(t,k,P[:,1])]; out.append((l,P))
    return shelf(H,[(l,P) for l,P in out],level)
def shelf(H,out,level,again=False):
    """Heights along the ways, worked out together so they agree where they meet, then the shelf itself. `again` is after the water was dug: that stays as it is."""
    q=4; dx=S*q; n=N//q
    G=nd.gaussian_filter(H,3); lines=[]
    for l,P in out:
        at=lambda A:nd.map_coordinates(A,[(P[:,1]+HALF)/S,(P[:,0]+HALF)/S],order=1); y=nd.gaussian_filter1d(at(G),5,mode='nearest'); L=nd.map_coordinates(level,[(P[:,1]+HALF)/S,(P[:,0]+HALF)/S],order=0); y=np.where(L>-900,(np.minimum(at(H),L-.2) if again else L+.3),y); lines.append([l,P,y,np.where(L>-900,y,np.nan)])
    def even(y,pin,lim=.14*6):      # pin: where the water sets the height
        k=~np.isnan(pin); y=y.copy()
        for _ in range(900):
            y[k]=pin[k]
            d=np.diff(y); e=np.clip(d,-lim,lim)-d
            if np.abs(e).max()<.01: break
            y[1:]+=e*.5; y[:-1]-=e*.5
        return y
    for _ in range(3):
        for a in lines: a[2]=nd.gaussian_filter1d(even(a[2],a[3]),2,mode='nearest')
        sum_=np.zeros((n,n)); cnt=np.zeros((n,n)); 
        for l,P,y,_ in lines: i=((P[:,1]+HALF)/dx).astype(int); j=((P[:,0]+HALF)/dx).astype(int); np.add.at(sum_,(i,j),y); np.add.at(cnt,(i,j),1)
        A=nd.gaussian_filter(sum_,1.2)/np.maximum(nd.gaussian_filter(cnt,1.2),1e-6)
        for a in lines: y=a[2]; a[2]=nd.map_coordinates(A,[(a[1][:,1]+HALF)/dx-.5,(a[1][:,0]+HALF)/dx-.5],order=1)
    for a in lines: a[2]=even(a[2],a[3])
    num=np.zeros_like(H); den=np.full_like(H,1e-9); most=np.zeros_like(H); wob=C.fbm(X,Z,120,2,420)
    for l,P,y,_ in lines:
        D,T,W=C.near_line(P,N,-HALF,S,64.); m=D<64; half=7.5+wob[m]*3.5; k=1/(1+(D[m]/5)**4); v=np.interp(T[m],np.arange(len(y)),y).astype('f4'); num[m]+=v*k; den[m]+=k; w=ss(half+30,half,D[m])*1.; most[m]=np.maximum(most[m],w)
    num/=den; del den
    if again: most*=ss(0,7,nd.distance_transform_edt(level<-900).astype('f4')*S)
    m=most>0; w=most[m]; H[m]=H[m]*(1-w)+(num[m]+C.fbm(X[m][None],Z[m][None],17,2,421)[0]*.12)*w; say('benches',len(lines),'km %.1f'%(sum(len(P) for _,P,*_ in lines)*6/1000),'steepest %.3f'%max(np.abs(np.diff(y)).max()/6 for _,_,y,_ in lines)); return H,[(l,P,y) for l,P,y,_ in lines],most

# ---------------------------------------------------------------- hill climbs of a known angle
def climbs(H,keep,R):
    """Looks for slopes that already have about the right angle and makes each of them even from foot to top."""
    G=nd.gaussian_filter(H,5); gz,gx=np.gradient(G,S); g=np.hypot(gx,gz); rng=np.random.default_rng(77); out=[]
    spots=[(20,(-300,1500),'Easy Hill'),(23,(-900,-600),'Cow Path Face'),(26,(-1500,350),'Clearcut Face'),(28,(-700,1200),'Goat Hill'),(30,(-1500,1900),'Mule Kick'),(32,(1350,1050),'Red Ramp'),(34,(-2300,1750),'The Widowmaker'),(36,(-250,-1450),'Avalanche Chute'),(38,(1100,-900),'Heartbreak Ridge'),(40,(500,-1650),'The Wall'),(25,(2350,1250),'Sand Ladder'),(30,(-2350,150),'Skid Row')]
    for deg,(x0,z0),nm in spots:
        t=np.tan(np.radians(deg)); best=None
        for _ in range(9000):
            x,z=x0+rng.normal(0,260),z0+rng.normal(0,260); i,j=cells(x,z)
            if not(150<i<N-150 and 150<j<N-150) or g[i,j]<t*.6: continue
            d=np.array([gx[i,j],gz[i,j]])/g[i,j]; s=np.arange(-45,46,3.); p=np.array([x,z])+s[:,None]*d; a=np.clip(((p+HALF)/S).astype(int),0,N-1); h=G[a[:,1],a[:,0]]; L=90.
            if any(np.hypot(x-o['at'][0],z-o['at'][1])<260 for o in out) or keep[a[4:-4,1],a[4:-4,0]].max()>.12: continue
            rise=(h[-1]-h[0])/L; line=h[0]+(s-s[0])*rise; nor=np.array([-d[1],d[0]]); side=0
            for w in (-14,14): b=np.clip(((p+nor*w+HALF)/S).astype(int),0,N-1); side+=np.abs(G[b[:,1],b[:,0]]-h).mean()
            ends=[]
            for w in (-62,62): b=np.clip(((np.array([x,z])+d*w+HALF)/S).astype(int),0,N-1); ends.append(g[b[1],b[0]])
            sc=abs(rise-t)*90+np.abs(h-line).mean()*2+side*1.2+max(ends)*12+np.hypot(x-x0,z-z0)*.01
            if best is None or sc<best[0]: best=(sc,x,z,d,h.mean())
        if best is None: say('no place for',nm); continue
        _,x,z,d,mid=best; half=min(52,34/np.sin(np.radians(deg))*.8); u=(X-x)*d[0]+(Z-z)*d[1]; v=np.abs(-(X-x)*d[1]+(Z-z)*d[0]); y=mid+np.clip(u,-half,half)*t; w=ss(26,11,v)*ss(half+24,half+3,np.abs(u)); m=w>0; H[m]=H[m]*(1-w[m])+(y[m]+C.fbm(X[m][None],Z[m][None],9,2,430)[0]*.09)*w[m]
        out.append(dict(name=nm,deg=deg,at=[round(float(x),1),round(float(z),1)],foot=[round(float(x-d[0]*half),1),round(float(z-d[1]*half),1)],top=[round(float(x+d[0]*half),1),round(float(z+d[1]*half),1)],length=round(2*half/np.cos(np.radians(deg)))))
    return H,out
def angle(H,c):
    a,b=np.array(c['foot']),np.array(c['top']); t=np.linspace(.12,.88,60)[:,None]; p=a+(b-a)*t; h=nd.map_coordinates(H,[(p[:,1]+HALF)/S,(p[:,0]+HALF)/S],order=1); return float(np.degrees(np.arctan(np.polyfit(np.linspace(.12,.88,60)*np.hypot(*(b-a)),h,1)[0])))
def rim(H): return np.vstack([rim_strip(H[r:r+512],X[r:r+512],Z[r:r+512]) for r in range(0,N,512)])
def rim_strip(H,X,Z):
    """The last metres to the edge become cliffs nobody can climb, or deep water."""
    e=np.minimum(np.minimum(HALF-np.abs(X),Z+HALF),HALF-Z); q=np.where((np.abs(X+250)<1900)&(Z>2200),lake_mask(X,Z)['Big Lake'],-9); lake=q>0; near=ss(-.004,0,q); w=C.fbm(X,Z,320,4,440)*46+20; k=ss(80,14,e+w*ss(0,50,e))*(1-near); b=np.floor(k*3)/3+ss(.35,.75,k*3-np.floor(k*3))/3; return np.where(lake,np.minimum(H,LAKES['Big Lake'][2]+1-6*ss(75,35,e)),H+b*88+k*18)

# ---------------------------------------------------------------- all together
SURF=['grass','forest floor','rock','dirt','sand','snow','swamp','red rock','gravel']
def keep(name,f):
    """With BIGMAP_TMP=FOLDER each half is kept there, so a run that was cut short goes on where it was."""
    import pickle; d=os.environ.get('BIGMAP_TMP'); p=d and os.path.join(d,name+'.pkl')
    if p and os.path.exists(p): return pickle.load(open(p,'rb'))
    v=f()
    if p: pickle.dump(v,open(p+'.new','wb'),4); os.replace(p+'.new',p)
    return v
def parts():
    """The regions for the whole map, in half size numbers and strip by strip: memory is short."""
    out={}
    for r in range(0,N,384):
        i=slice(r,r+384)
        for k,v in regions(X[i],Z[i])[0].items(): out.setdefault(k,np.empty((N,N),'f2'))[i]=v
    return out
def soft(H,R):
    say('shapes',H.max())
    D,T,_=C.near_line(river[:,:2].copy(),N,-HALF,S,700.); lvl=np.interp(T,np.arange(len(river)),river[:,2]).astype('f4'); far=ss(20,110,D); D=np.minimum(D,2000); lvl=(lvl*(1-far)+nd.gaussian_filter(lvl,28)*far).astype('f4')
    soil=(1-np.clip(R['granite']+R['desert']*.8+R['dunes']+R['swamp'],0,1))*.9+.05; H=C.droplets(H,soil.astype('f4'),700000,5,S); H=C.slide(H,np.where(R['alpine']>.4,1.15,.95).astype('f4')+R['desert']*3+wall(X,Z)*2,S,3); say('rain')
    # the valley floor: river terraces, almost level near the water
    v=ss(.35,.8,R['valley']); H=nd.gaussian_filter(H,6)*v+H*(1-v); k=v*ss(430,210,D); H=H*(1-k)+k*(lvl+2.2+np.minimum(D,420)*.012+C.fbm(X,Z,240,3,360)*1.3+ss(60,120,D)*1.6)
    k=ss(.3,.75,R['meadow'])*.6; H=H*(1-k)+nd.gaussian_filter(H,14)*k
    # ridge tops get round and wide enough to drive, creeks in the hills get a flat bottom
    k=np.clip(R['timber']+R['hollows']+R['creek'],0,1); G=nd.gaussian_filter(H,9); o=np.maximum(H-G-.6,0); H=H-k*o*.75; del G,o,k
    for nm,w0,w1 in (('Hollow Creek',24,105),('Cedar Creek',24,110),('Gravel Bar Creek',48,160)):
        P=creeks[nm]; D2,T2,_=C.near_line(P[:,:2].copy(),N,-HALF,S,190.); m=D2<190; y=np.interp(T2[m],np.arange(len(P)),P[:,2]).astype('f4')+1.1+D2[m]*.028+C.fbm(X[m][None],Z[m][None],90,2,361)[0]*.5; a=ss(w1,w0,D2[m]+C.fbm(X[m][None],Z[m][None],160,2,362)[0]*30)**1.5; H[m]=H[m]*(1-a)+np.minimum(H[m],y)*a
    for p in PASSES: e=np.exp(-((X-p+C.fbm(X,Z,300,2,365)*60)/150)**2); H=H-e*np.maximum(H-392,0)*.72      # the low saddles in the North Ridge
    return H.astype('f4'),D.astype('f4'),lvl.astype('f4')
def dressed(H,R,D,lvl):
    H,rock,mk=looks(H,R,D,lvl); G=nd.gaussian_filter(H,24)-2; k=ss(.3,.7,R['granite'].astype('f4')); H=np.where(H<G,H+(G-H)*k*.62,H).astype('f4'); say('looks'); return H,rock,mk
def ground():
    R=parts(); H,D,lvl=keep('soft',lambda:soft(keep('shapes',shapes),R)); H,rock,mk=keep('looks',lambda:dressed(H,R,D,lvl))
    H=flat(H,(TOWN[0]-170,TOWN[1]-30),(TOWN[0]+150,TOWN[1]+40),130,110); H=flat(H,*STRIP,48,60)
    H=(H+C.fbm(X,Z,11,3,370)*.13*(1-R['desert']*.6)).astype('f4')
    level=np.full_like(H,-999.); waters=[water_shape(k,P,H) for k,P in creeks.items()]+[water_shape('River',river,H)]; names=[*creeks,'River']
    for n,P in [*creeks.items(),('River',river)]:      # benches should know where water is
        D2,T2,_=C.near_line(P[:,:2].copy(),N,-HALF,S,40.); a=D2<(13 if n=='River' else 6); level[a]=-999 if n in WET else np.interp(T2[a],np.arange(len(P)),P[:,2])
    for k,m in lake_mask(X,Z).items(): level[m>0]=LAKES[k][2]
    H,lines,bench=benches(H,level,waters); return dict(H=H.astype('f4'),R=R,D=D.astype('f4'),lvl=lvl,rock=rock,mk=mk,lines=lines,bench=bench.astype('f2'),waters=waters,names=names)
def build():
    g=keep('ground',ground); H,R,D,lvl,rock,mk,lines,bench,waters,names=(g[k] for k in('H','R','D','lvl','rock','mk','lines','bench','waters','names')); level=np.full_like(H,-999.)
    wetish=np.zeros((N,N),bool)
    for P in [*creeks.values(),river]: wetish|=C.near_line(P[:,:2].copy(),N,-HALF,S,40.)[0]<40
    townish=ss(300,200,np.hypot(X-TOWN[0],Z-TOWN[1])); say('fords')
    H,hills=climbs(H,np.maximum(np.maximum(bench,wetish),townish),R); H=H.astype('f4'); say('climbs',len(hills))
    level[:]=-999; gravel=np.zeros_like(H)
    for w in waters:      # where a bench crosses there is always a ford with easy banks
        if w['dry']: continue
        big=w['name']=='River'; d=np.full(len(w['P']),1e9)
        for _,P,_ in lines: d=np.minimum(d,np.hypot(w['P'][:,None,0]-P[None,:,0],w['P'][:,None,1]-P[None,:,1]).min(1))
        k=ss(26,9,d); w['soft']=np.maximum(w['soft'],k); w['deep']=w['deep']*(1-k)+np.minimum(w['deep'],.36 if big else .24)*k
        for i in np.where(d<4)[0]:
            if all(abs(i-j)>14 for j in w['fords']): w['fords'].append(int(i))
    for w in waters: H,g,_=carve(H,w,level); np.maximum(gravel,g,out=gravel)
    H,level,shore=lakes(H,level); say('lakes'); H,lines,bench=shelf(H,[(l,P) for l,P,_ in lines],level,True); H=rim(H.astype('f4')).astype('f4'); say('water dug')
    sw=(R['swamp']>.45)&(level<-900)&(D>14); pool=sw&(H<lvl-.05); level[pool]=lvl[pool]
    # hollows that hold no water get filled; big deep ones on the granite become ponds
    wet=level>-900; seep=wet.astype('u1'); F,_=C.flood(H,seep,.002); dep=np.where(wet,0,F-H); lab,n=nd.label(dep>1.2); ponds=[]
    if n:
        ar=np.bincount(lab.ravel())[1:]*S*S; where_=nd.find_objects(lab)
        for i in np.where(ar>500)[0]:
            sl=where_[i]; m=lab[sl]==i+1; y=float(F[sl][m].min())
            if R['granite'][sl][m].mean()>.4 and dep[sl][m].max()>1.6 and bench[sl][m].max()<.3 and len(ponds)<16:
                full=(H[sl]<y-.35)&m; level[sl][full]=y-.35; ponds.append([round(float(X[sl][m].mean())),round(float(Z[sl][m].mean())),round(y-.35,2)])
    wet=level>-900; F,_=C.flood(H,wet.astype('u1'),.002); f=np.where(wet,0,F-H); say('filled %.2f%% of the land, most %.1f m'%((f>.05).mean()*100,f.max()),'ponds',len(ponds)); H=np.where(wet,H,F).astype('f4')
    H=np.round(H*64)/64
    return dict(H=H.astype('f4'),level=level,R=R,D=D,lvl=lvl,rock=rock,mk=mk,lines=lines,bench=bench,waters=waters,names=names,hills=hills,gravel=gravel,shore=shore,ponds=ponds)
def surface(b):
    H=b['H']; g2=nd.gaussian_filter(C.slope(H,S),2.5); cv=nd.gaussian_filter(H,10)-H; gz=np.gradient(nd.gaussian_filter(H,4),S,axis=0); D2,_,_=C.near_line(np.array(STRIP,float),N,-HALF,S,160.); clear=ss(70,110,D2); out=[]
    for c in b['hills']: D2,_,_=C.near_line(np.array([c['foot'],c['top']],float),N,-HALF,S,60.); clear*=ss(17,30,D2)
    for r in range(0,N,512):
        i=slice(r,r+512); q={k:(b[k][i] if k!='R' else {a:v[i] for a,v in b['R'].items()}) for k in ('H','level','R','D','lvl','gravel','shore')}; q['rock']={k:v[i] for k,v in b['rock'].items()}; q['mk']={k:v[i] for k,v in b['mk'].items()}; out.append(surface_strip(q,g2[i],cv[i],gz[i],clear[i],X[i],Z[i]))
    return np.vstack([o[0] for o in out]),np.vstack([o[1] for o in out])
def surface_strip(b,g2,cv,gz,clear,X,Z):
    H,level,R=b['H'],b['level'],b['R']; n1=C.fbm(X,Z,60,4,500); n2=C.fbm(X,Z,210,4,501); wet=level>-900; rim_=wall(X,Z)
    # where trees like to stand
    t=.08+np.clip(1-sum(R.values()),0,1)*.55+R['timber']*1.0+R['hollows']*.95+R['creek']*.62+R['swamp']*.55+R['alpine']*.55+R['granite']*.22+R['meadow']*.16-R['desert']*.12-R['dunes']*.12+rim_*.4*(1-R['desert'])*(1-R['dunes'])
    cutover=ss(.30,.36,C.fbm(X,Z,330,2,503)+n1*.05)*(R['timber']>.4); t=t*(1-cutover*.85); t=np.clip(t+n2*.55*(1-np.abs(np.clip(t,0,1)*2-1)*.5)+n1*.15,0,1)*ss(.95,.62,g2)*ss(405,330,H+n1*30)*(1-R['valley']*.55)*(1-ss(.1,.5,b['rock']['fin']+b['rock']['dome']*.0))
    river_=ss(75,40,b['D'])*ss(12,24,b['D'])*(1-R['desert']*.7); t=np.maximum(t,river_*ss(-.1,.35,n2)*.55*(R['valley']+R['creek']+R['swamp']+R['desert']*.4).clip(0,1)); t*=(1-ss(.2,.8,b['gravel']))*(1-b['shore'])
    e=ss(330,240,np.hypot((X-TOWN[0]),(Z-TOWN[1])*1.3)); t*=(1-e)*clear
    t[wet]=0; t*=1-ss(.4,.9,b['mk']['quarry'])
    s=np.zeros(H.shape,'u1'); s[t>.42]=1; s[(g2>.42)&(n1>.38)&(t<.6)]=3
    s[(g2+n1*.16>.80)]=2; al=R['alpine']+rim_*(H>330); s[(al>.35)&(H+n1*40+g2*60>395)]=2; s[(R['granite']>.35)&(g2*1.4+n1*.5-cv*.10+n2*.25>.12)]=2
    d=ss(.35,.65,R['desert']+n1*.10)>.5; s[d]=3; s[d&(n2+R['dunes']>.08)]=4; s[d&((g2>.24+n1*.06)|(b['rock']['fin']>.12)|(b['rock']['dome']>.62))]=7
    dn=R['dunes']+n1*.12>.38; s[dn&(g2<1.3)]=4; s[(R['swamp']+n1*.1>.5)&(H<b['lvl']+2.6)]=6
    sn=(H+n1*28-g2*18-(gz*30).clip(-25,25)>468)&(g2<1.05); s[sn]=5
    s[b['gravel']>.45]=8; s[(b['shore']>.5)&(H<LAKES['Big Lake'][2]+3)&(X>-2500)]=4; s[(b['shore']>.5)&(H>100)]=8; s[b['mk']['quarry']>.5]=8; s[(b['mk']['quarry']>.5)&(g2>.7)]=2
    s[(s==0)&(R['valley']<.4)&(n1>.42)&(t<.3)]=3; t[(s==7)|(s==5)|(s==8)]=0; t[(s==2)]*=.35; t[s==4]*=.15; return s,np.clip(t,0,1).astype('f4')

# ---------------------------------------------------------------- write it down and prove it
def save(b,surf,trees):
    import bigmap_look as K
    H=b['H']; n2=N//2; sf=np.dstack([surf,(trees*255).astype('u1'),np.zeros_like(surf)])
    L=b['level'].reshape(n2,2,n2,2).max((1,3)); L=np.where(L<-900,-999,np.round(L*64)/64); L=np.where(L<-900,nd.maximum_filter(L,3),L).astype('f4')      # one cell past the shore, so no edge shows a gap
    flow=np.full((n2,n2,3),128,'u1'); flow[...,2]=0
    for w in b['waters']:      # which way it runs and how fast
        if w['dry']: continue
        P=w['P']; g=np.gradient(P[:,:2],axis=0); g/=np.hypot(*g.T)[:,None]+1e-9; D,T,_=C.near_line(P[:,:2]-np.array([-HALF+1,-HALF+1]),n2,0.,2*S,26.); a=(D<26)&(L>-900); t=T[a]; k=np.arange(len(P)); f=lambda v:np.interp(t,k,v); fade=ss(1.6,.5,D[a]/f(w['wide'])); lake=np.zeros(a.sum())
        for (x,z),(rx,rz),_,_ in LAKES.values(): j,i=np.nonzero(a)[1],np.nonzero(a)[0]; lake=np.maximum(lake,ss(1.05,.9,np.hypot((i*0+j*2*S-HALF+1-x)/rx,(i*2*S-HALF+1-z)/rz)))
        flow[a]=np.c_[f(g[:,0])*127+128,f(g[:,1])*127+128,f(w['fast'])*80*(.3+.7*fade)*(1-lake)].clip(0,255).astype('u1')
    P=lambda w:[[round(float(x),1),round(float(y),2),round(float(z),1),round(float(h),1),round(float(v),2),round(float(dd),2)] for (x,z,y),h,v,dd in list(zip(w['P'],w['wide'],w['fast'],w['deep']))[::2]]
    fords=[dict(water=w['name'],at=[round(float(v),1) for v in w['P'][i,:2]],deep=round(float(w['deep'][i]),2)) for w in b['waters'] for i in w['fords']]
    for f in fords: i,j=cells(*f['at']); f['deep']=round(float((b['level'][i-4:i+5,j-4:j+5]-H[i-4:i+5,j-4:j+5])[b['level'][i-4:i+5,j-4:j+5]>-900].max()),2) if (b['level'][i-4:i+5,j-4:j+5]>-900).any() else 0
    for c in b['hills']: c['deg_measured']=round(angle(H,c),1)
    lab={'Big Lake':(-250,2720),'Mirror Lake':(-2080,-330),'Granite Lake':(-1480,-1610)}
    m=dict(about='The base ground of the big map. Made by tools/bigmap.py',id=os.path.basename(OUT.rstrip('/')),name='Big Country',cells=N,step=S,water_cells=n2,surfaces=SURF,town=list(TOWN),airstrip=[list(a) for a in STRIP],start=[TOWN[0]+60,TOWN[1]],
      regions=[dict(name=n,at=list(p),about=t) for n,p,t in REGIONS],lakes=[dict(name=k,level=v[2],label=list(lab[k])) for k,v in LAKES.items()],climbs=b['hills'],fords=fords,ponds=b['ponds'],water=[dict(name=w['name'],pts=P(w)) for w in b['waters'] if not w['dry']],
      easy=[dict(link=l,pts=[[round(float(a)),round(float(c))] for a,c in P_[::4]]) for l,P_,_ in b['lines']],hubs={k:list(v) for k,v in HUBS.items()})
    K.save(OUT,m,H,sf,L,flow); pic=K.shaded(H,surf,trees,b['level']); Image.fromarray(pic).save(OUT+'/map.jpg',quality=86); K.overview(pic,m,OUT+'/overview.jpg'); say('saved')
def check(folder):
    """Can roads be drawn to every region? Counts ground gentler than 12 degrees and follows it from the town, through water only where it is shallow."""
    import bigmap_look as K
    m,H,W,s=K.load(folder); L=W.repeat(2,0).repeat(2,1); wet=L>H; deep=np.where(wet,L-H,0); g=C.slope(nd.uniform_filter(H,3),S); t=np.tan(np.radians(12)); ok=(g<t)&(deep<.6); e=np.zeros_like(ok); e[8:-8,8:-8]=True; ok&=e; c=cells(*m['town']); R=C.spread(ok.astype('u1'),H,S,c[0]*N+c[1],.30)>0
    r=dict(gentle=float(((g<t)&~wet).mean()),gentle_reached=float((R&~wet).sum()/max(1,(ok&~wet).sum())),reached_of_map=float(R.mean())); print('Ground gentler than 12 degrees: %.1f%% of the map. Of that, %.1f%% hangs together with the town (%.1f sq km).'%(r['gentle']*100,r['gentle_reached']*100,(R&~wet).sum()*S*S/1e6))
    miss=[]
    for k,p in m['hubs'].items():
        i,j=cells(*p); near=R[max(i-12,0):i+13,max(j-12,0):j+13].any()
        if not near: miss.append(k)
    print('Places that must be reached: %d of %d.'%(len(m['hubs'])-len(miss),len(m['hubs'])),'Missing: '+', '.join(miss) if miss else 'All good.'); r['missing']=miss
    reg,_,_=regions(X[::4,::4],Z[::4,::4])
    for k,v in reg.items(): a=v>.6; print('  %-8s %5.2f sq km  gentle and connected %4.0f%%   heights %3.0f to %3.0f m   middle slope %2.0f deg   steeper than 35 deg %2.0f%%'%(k,a.sum()*64/1e6,(R[::4,::4]&a).sum()/a.sum()*100,*np.percentile(H[::4,::4][a],[1,99]),np.degrees(np.arctan(np.median(g[::4,::4][a]))),(g[::4,::4][a]>.7).mean()*100))
    # is the edge closed? a built truck climbs about 40 degrees
    ok=(C.slope(H,S)<np.tan(np.radians(42)))&(deep<1.6); q=C.spread(ok.astype('u1'),H,S,c[0]*N+c[1],.95)>0; k=8; edge=np.r_[q[k],q[-k-1],q[:,k],q[:,-k-1]]; print('Spots on the edge a truck could reach: %d of %d'%(edge.sum(),edge.size)); r['edge']=int(edge.sum())
    F,_=C.flood(H,wet.astype('u1'),0.); d=np.where(wet,0,F-H); print('Hollows without water deeper than 0.3 m: %d cells, deepest %.2f m'%((d>.3).sum(),d.max())); lap=np.abs(H-nd.median_filter(H,3)); print('Spikes: biggest step away from the 8 cells around: %.1f m, over 3 m: %d cells'%(lap.max(),(lap>3).sum())); return r
if __name__=='__main__':
    if os.environ.get('BIGMAP_CHECK')!='1': b=build(); say('built'); q=surface(b); say('surface'); save(b,*q); del b,q
    check(OUT)
