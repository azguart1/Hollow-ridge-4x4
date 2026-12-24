"""The 25 new rocks and 10 new logs: python3 tools/stones.py [name ...]      writes data/stones.json (names given: only prints those)
Every one is a pile of convex pieces, and the same pieces are drawn and hit, so what you see is what you drive on. Written in metres at its usual size, the ground at y 0,
then saved with half its width as 1, like the shapes of data/rock_shapes.json. Map tools: `import stones; stones.shapes()` gives [{id, verts, hull}] in the order the game numbers them, after the first 11."""
import numpy as np, json, sys, os
from scipy.spatial import ConvexHull, HalfspaceIntersection
from scipy.optimize import linprog
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT=ROOT+'/data/stones.json'
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def turn(yaw=0,pitch=0,roll=0):      # degrees around y, x, z
    y,p,r=np.radians([yaw,pitch,roll]); c,s=np.cos,np.sin
    return np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]])@np.array([[1,0,0],[0,c(p),-s(p)],[0,s(p),c(p)]])@np.array([[c(r),-s(r),0],[s(r),c(r),0],[0,0,1]])

# ---------- one convex piece: planes [n, d] with n.x <= d, and which of them are worn edges
class Piece:
    def __init__(s,planes,tone=.5,cover=0.0,smooth=38,draw=True,solid=True,group=None): s.p=np.array(planes,float); s.edge=np.zeros(len(s.p),bool); s.tone=tone; s.cover=cover; s.smooth=smooth; s.draw=draw; s.solid=solid; s.group=group; s.v=None; s.solve()
    def solve(s):
        n=s.p[:,:3]; r=linprog([0,0,0,-1],A_ub=np.c_[n,np.ones(len(n))],b_ub=s.p[:,3],bounds=[(None,None)]*3+[(0,None)])
        if r.status!=0 or r.x[3]<1e-4: raise ValueError('nothing left of a piece')
        h=HalfspaceIntersection(np.c_[n,-s.p[:,3]],r.x[:3]).intersections; h=h[np.isfinite(h).all(1)]; keep=[]
        for q in h:
            if not any(np.abs(q-k).sum()<2e-4 for k in keep): keep.append(q)
        s.v=np.array(keep); s.on=[np.where(np.abs(s.v@a[:3]-a[3])<4e-4)[0] for a in s.p]; ok=[k for k in range(len(s.p)) if len(s.on[k])>2]; s.p=s.p[ok]; s.edge=s.edge[ok]; s.on=[s.on[k] for k in ok]; return s
    def cut(s,n,d,edge=False): n=unit(n); s.p=np.r_[s.p,[[*n,d]]]; s.edge=np.r_[s.edge,edge]; return s.solve()
    def through(s,n,at,edge=False): n=unit(n); return s.cut(n,n@np.array(at,float),edge)
    def move(s,x=0,y=0,z=0,M=np.eye(3)): s.p[:,:3]=s.p[:,:3]@M.T; s.p[:,3]+=s.p[:,:3]@np.array([x,y,z]); return s.solve()
    def chip(s,r,many,deep):      # corners knocked off
        for _ in range(many):
            v=s.v[r.integers(len(s.v))]; c=s.v.mean(0); n=unit(unit(v-c)+r.normal(0,.35,3)); far=(s.v@n).max(); s.cut(n,far-min(r.uniform(.5,1.2)*deep,(far-c@n)*.45),False)
        return s
    def worn(s,w,r=None,least=34,up=-9.0):      # flat bevels along the sharp edges
        r=r or np.random.default_rng(1); add=[]
        for a in range(len(s.p)):
            for b in range(a+1,len(s.p)):
                both=np.intersect1d(s.on[a],s.on[b])
                if len(both)<2 or s.p[a,:3]@s.p[b,:3]>np.cos(np.radians(least)): continue
                q=s.v[both]; long=np.linalg.norm(q.max(0)-q.min(0))
                if long<w*2.2 or s.p[a,1]+s.p[b,1]<up: continue      # too short to see, or on its underside
                n=unit(s.p[a,:3]+s.p[b,:3]+r.normal(0,.12,3)); far=(s.v[both]@n).max(); add.append([*n,far-w*r.uniform(.45,1.3)])
        s.p=np.r_[s.p,np.array(add).reshape(-1,4)]; s.edge=np.r_[s.edge,np.ones(len(add),bool)]; return s.solve()
    def coat(s,thick,low,w,cover=1):      # snow on top of it: its upper half again, a little higher and drawn in, so it hangs over softly
        t=s.v[s.v[:,1]>low]; c=hull(np.r_[t*[.9,1,.9]+[0,thick,0],t*[1.03,1,1.03]-[0,thick*.5,0]],cover=cover,smooth=80); return c.worn(w,r_(3),30,.1)
    def inside(s,q,eps=0.0): return (s.p[:,:3]@q.T<=s.p[:,3:4]+eps).all(0)
    def copy(s): c=Piece.__new__(Piece); c.__dict__.update({k:(v.copy() if isinstance(v,np.ndarray) else v) for k,v in s.__dict__.items()}); return c
def hull(pts,**k): h=ConvexHull(np.array(pts,float)); e=h.equations[np.unique(np.round(h.equations,7),axis=0,return_index=True)[1]]; return Piece(np.c_[e[:,:3],-e[:,3]],**k)
def box(x,y,z,hx,hy,hz,yaw=0,pitch=0,roll=0,jit=.0,r=None,**k):
    p=[]
    for a,h in enumerate((hx,hy,hz)):
        for w in (1,-1): n=np.zeros(3); n[a]=w; n=unit(n+(r.normal(0,jit,3) if r is not None else 0)); p.append([*n,h])
    return Piece(p,**k).move(x,y,z,turn(yaw,pitch,roll))
def prism(n,rx,rz,y0,y1,r,slope=.1,jit=.12,**k):      # many sided, leaning in toward the top
    p=[[0,-1,0,-y0]]; b=r.uniform(0,6.28)
    for i in range(n): a=b+6.283*(i+r.uniform(-jit,jit)*2)/n; m=unit([np.cos(a)/rx,slope/min(rx,rz),np.sin(a)/rz]); p.append([*m,r.uniform(.9,1.02)/np.linalg.norm([np.cos(a)/rx,slope/min(rx,rz),np.sin(a)/rz])+m[1]*y0])
    p.append([0,1,0,y1]); return Piece(p,**k)
def ball(n):      # even directions
    i=np.arange(n)+.5; a=np.arccos(1-2*i/n); b=np.pi*(1+5**.5)*i; return np.c_[np.sin(a)*np.cos(b),np.cos(a),np.sin(a)*np.sin(b)]
def boulder(rx,ry,rz,n,r,near=.8,**k):      # a lump with n flat faces
    S=np.array([rx,ry,rz]); p=[]
    for q in ball(n)@turn(r.uniform(0,360)).T+r.normal(0,.16,(n,3)): q=unit(q); m=q/S; p.append([*unit(m),r.uniform(near,1)/np.linalg.norm(m)])
    return Piece(p,**k)
def pebble(rx,ry,rz,n,r,bump=.05,power=2.0,**k):      # water worn: points on a soft egg
    q=ball(n)@turn(r.uniform(0,360),12).T; q/=(np.abs(q)**power).sum(1,keepdims=True)**(1/power); f=r.normal(0,1,(4,3))*1.6; b=1+bump*np.sin(q@f.T+r.uniform(0,6,4)).sum(1)/2; k.setdefault('smooth',75); return hull(q*b[:,None]*[rx,ry,rz],**k)
def stick(pts,rad,n=5,cover=0.0,solid=False,**k):      # a rod along points, one piece for each part
    out=[]; pts=np.array(pts,float); rad=np.broadcast_to(rad,len(pts))
    for a,b,ra,rb in zip(pts[:-1],pts[1:],rad[:-1],rad[1:]):
        w=unit(b-a); x=unit(np.cross(w,[0,1,0] if abs(w[1])<.9 else [1,0,0])); y=np.cross(x,w); c=[[np.cos(t)*x+np.sin(t)*y] for t in np.arange(n)*6.2832/n]; out.append(hull(np.r_[[a+q[0]*ra for q in c],[b+q[0]*rb for q in c]],cover=cover,solid=solid,smooth=70,**k))
    return out

# ---------- from pieces to a mesh
R40=ball(56)
def mesh(ps,most=0,ao=True,cover_up=True):      # most: how many triangles may be spent on finer shade
    tri=[]; ps=[p for p in ps if p.draw]
    for i,p in enumerate(ps):
        for f in range(len(p.p)):
            n=p.p[f,:3]; v=p.v[p.on[f]]; c=v.mean(0); x=unit(v[0]-c); y=np.cross(n,x); v=v[np.argsort(np.arctan2((v-c)@y,(v-c)@x))]
            if any(o is not p and o.solid and o.inside(np.r_[v,[c]]+n*.002).all() for o in ps): continue      # nobody can see it
            area=.5*np.linalg.norm(sum(np.cross(v[k]-v[0],v[k+1]-v[0]) for k in range(1,len(v)-1)))
            # ears off the widest corners, so there are no needles
            ix=list(range(len(v)))
            while len(ix)>3:
                q=[min(np.linalg.norm(np.cross(unit(v[ix[k]]-v[ix[k-1]]),unit(v[ix[(k+1)%len(ix)]]-v[ix[k]]))),1)/(.05+np.linalg.norm(v[ix[(k+1)%len(ix)]]-v[ix[k-1]])) for k in range(len(ix))]; k=int(np.argmax(q)); tri.append([v[ix[k-1]],v[ix[k]],v[ix[(k+1)%len(ix)]],i,f,area]); ix.pop(k)
            tri.append([v[ix[0]],v[ix[1]],v[ix[2]],i,f,area])
    key=lambda q:(round(q[0],3),round(q[1],3),round(q[2],3))
    while len(tri)<most:      # split the longest edge, on both sides of it
        e={}
        for k,t in enumerate(tri):
            for a in range(3):
                u,w=key(t[a]),key(t[(a+1)%3])
                if max(t[a][1],t[(a+1)%3][1])>-.02: e.setdefault((min(u,w),max(u,w),t[3]),[]).append((k,a))
        L=max(e,key=lambda q:sum((q[0][j]-q[1][j])**2 for j in range(3)))
        if np.linalg.norm(np.subtract(L[0],L[1]))<.22: break
        new=[]; gone=set()
        for k,a in e[L]: t=tri[k]; m=(t[a]+t[(a+1)%3])/2; o=t[(a+2)%3]; new+=[[t[a],m,o,*t[3:]],[m,t[(a+1)%3],o,*t[3:]]]; gone.add(k)
        tri=[t for k,t in enumerate(tri) if k not in gone]+new
    at={}
    for t in tri:
        p=ps[t[3]]
        for a in range(3): at.setdefault((key(t[a]),p.group or t[3]),{})[(t[3],t[4])]=(p.p[t[4],:3],t[5])
    V=[];N=[];C=[];I=[]; seen={}
    for t in tri:
        p=ps[t[3]]; n=p.p[t[4],:3]
        for a in range(3):
            s=sum(m*w for m,w in at[(key(t[a]),p.group or t[3])].values() if m@n>np.cos(np.radians(p.smooth))); s=unit(s); e=float(p.edge[t[4]]); k=(key(t[a]),tuple(np.round(s,2)),e,t[3])
            if k not in seen: seen[k]=len(V); V.append(t[a]); N.append(s); C.append([e,1.0,p.cover,p.tone])
            I.append(seen[k])
    V=np.array(V);N=np.array(N);C=np.array(C)
    if ao:      # how much sky each point sees, up to 0.7 m away
        for k in range(len(V)):
            d=R40[R40@N[k]>.08]; w=d@N[k]; q=(V[k]+N[k]*.012)[None,None]+d[:,None]*np.array([.03,.08,.16,.3,.5,.75])[None,:,None]; f=q.reshape(-1,3); hit=np.zeros(len(f),bool)
            for p in ps:
                if p.solid: hit|=p.inside(f,-.001)
            hit=hit.reshape(q.shape[:2]); full=hit.any(1)*(1-.55*hit.argmax(1)/5); g=(q[...,1]<0).any(1)*.6*(V[k][1]>-.05); C[k,1]=1-(np.maximum(full,g)*w).sum()/w.sum()
    I=np.array(I).reshape(-1,3); return V,N,C,I[:,[0,2,1]]      # the game wants them the other way round
def solids(ps): return [p.v for p in ps if p.solid]

# ---------- the rocks. Each: look, how it is worn, a function that gives its pieces
ROCKS=[]; r_=np.random.default_rng
def rock(look,most=260,**k): return lambda f: ROCKS.append(dict(id=f.__name__,look=look,make=f,most=most,**k)) or f

@rock('creek_tan',300)
def river_boulder():
    r=r_(4); return [pebble(.98,.5,.82,74,r,.05,2.3).move(0,.26,0,turn(20,4,-5)),pebble(.24,.17,.2,26,r,.05).move(.98,.05,.5),pebble(.17,.12,.15,22,r,.05).move(-.72,.03,.74)]
@rock('granite',330)
def flat_slab():
    r=r_(11); a=prism(7,1.45,1.05,-.16,.3,r,.1).cut((.05,1,.03),.29).cut((-.12,1,-.1),.315).chip(r,4,.12).worn(.045,r)
    b=prism(5,.5,.34,-.1,.1,r,.15).move(1.28,.02,.72,turn(20,0,-7)).worn(.03,r); return [a,b]
@rock('sandstone',360)
def ledge_block():
    r=r_(3); out=[]
    for k,(y0,y1,z,hx) in enumerate([(-.25,.24,1.25,1.32),(-.2,.5,.42,1.28),(-.2,.78,-.42,1.16)]):
        b=box(0,(y0+y1)/2,(z-1.25)/2,hx,(y1-y0)/2,(z+1.25)/2,yaw=r.uniform(-4,4),jit=.03,r=r,tone=.3+.25*k); b.chip(r,3,.1).worn(.04,r); out.append(b)
    out.append(box(.95,.06,1.36,.24,.12,.17,25,5,8,.06,r,tone=.7).worn(.03,r)); return out
@rock('granite',330)
def split_boulder():
    r=r_(19); a=boulder(1.02,.64,.95,22,r,.86,smooth=50); L=a.copy().through((1,.10,.22),(-.05,0,0)).worn(.05,r).move(-.05,.17,0,turn(0,0,5)); R=a.copy().through((-1,-.10,-.22),(.05,0,0)).worn(.05,r).move(.05,.15,.05,turn(0,0,-6)); R.tone=.42
    return [L,R,box(-.02,-.03,.12,.2,.17,.5,12,0,0,.08,r,tone=.3).worn(.03,r)]
@rock('forest',250)
def leaning_slab():
    r=r_(8); s=box(0,0,0,.95,.14,1.35,jit=.035,r=r,tone=.55).through((1,0,.8),(.72,0,1.05)).through((-.7,.1,-1),(-.6,0,-1.12)).through((-1,0,.35),(-.86,0,.6)).chip(r,3,.14).worn(.035,r,34,.1).move(0,.4,0,turn(6,20,3)); b=boulder(.86,.42,.5,14,r,.84,tone=.35).worn(.03,r).move(.05,.1,-.72); return [s,b,boulder(.62,.3,.5,11,r,.84,tone=.4).worn(.03,r).move(-.05,-.02,.05)]
@rock('granite',300)
def pyramid():
    r=r_(5); p=[[0,-1,0,.25]]
    for a,s,d in [(20,.98,.80),(108,.9,.82),(196,1.05,.78),(286,.86,.86)]: a=np.radians(a); p.append([*unit([np.cos(a),s,np.sin(a)]),d*.78])
    b=Piece(p); b.cut((.2,1,.1),.86).cut((.75,.5,.8),.60).cut((-.9,.62,.35),.62).chip(r,6,.13).worn(.03,r); return [b,boulder(.26,.2,.22,11,r,tone=.4).worn(.02,r).move(.95,.06,.75)]
@rock('granite',330)
def whaleback():
    r=r_(21); a=pebble(.9,.56,2.1,110,r,.04,2.2); a.cut((0,-1,0),.25).move(0,.06,0); return [a]
@rock('red',360)
def mushroom_rock():
    r=r_(9); return [prism(8,.64,.58,-.3,.3,r,.35,tone=.3,smooth=55).worn(.05,r,20),prism(8,.43,.41,.2,1.4,r,-.03,tone=.6,smooth=55),prism(9,.6,.56,1.24,1.56,r,-.95,tone=.25,smooth=50),prism(9,1.06,.98,1.5,1.95,r,.42,tone=.7,smooth=50).cut((.14,1,.05),1.88).worn(.09,r)]
@rock('sandstone',390)
def layered_sandstone():
    r=r_(14); out=[]; y=-.22; W=[(1.42,1.2,.36),(1.28,1.1,.13),(1.3,.98,.17),(1.02,.9,.12),(.98,.74,.17)]
    for k,(a,b,h) in enumerate(W): out.append(prism(7,a,b,y,y+h,r,.05,.2,tone=[.35,.75,.25,.85,.45][k]).worn(.028,r,34,.3).move(r.uniform(-.06,.06),0,-.07*k)); y+=h-.004
    return out
@rock('granite_dark',380)
def jagged_granite():
    r=r_(27); out=[]
    for x,z,hx,hz,h,lean,yaw in [(0,0,.42,.36,1.05,-14,10),(-.5,.18,.34,.3,.72,-24,40),(.48,.1,.36,.3,.6,20,-20),(.12,.55,.38,.28,.42,8,70),(-.15,-.45,.4,.28,.66,-6,-50)]: out.append(prism(5,hx,hz,-.3,h,r,.28,.2,tone=r.uniform(.25,.75)).cut((r.uniform(-.9,.9),1,r.uniform(-.7,.7)),h*.86).worn(.03,r).move(x,0,z,turn(yaw,0,lean)))
    return out
@rock('slate',390)
def slate_pile():
    r=r_(6); out=[]
    for x,y,z,hx,hz,yaw,pi,ro in [(0,.02,0,1.0,.75,10,3,-4),(.35,.13,-.25,.85,.6,55,-7,3),(-.4,.14,.2,.7,.55,-25,8,8),(.1,.24,.05,.72,.52,80,4,-9),(-.15,.33,-.18,.6,.44,20,-9,6),(.62,.07,.62,.5,.36,-40,14,-16),(-.85,.05,-.35,.45,.34,15,-10,20),(.12,.42,-.06,.42,.34,-15,7,3),(-.55,.06,.82,.4,.28,70,16,4)]:
        b=box(0,0,0,hx,r.uniform(.045,.07),hz,jit=.02,r=r,tone=r.uniform(.15,.9)); m=b.v
        for _ in range(2): a=r.uniform(0,6.28); n=np.array([np.cos(a),0,np.sin(a)]); b.cut(n,(m@n).max()*r.uniform(.68,.85))
        out.append(b.worn(.016,r,60,.3).move(x,y,z,turn(yaw,pi,ro)))
    return out
@rock('basalt',400)
def basalt_columns():
    r=r_(2); out=[]; R=.3; k=0
    for (i,j,h) in [(0,0,.62),(1,0,.46),(-1,0,.78),(0,1,.4),(-1,1,.55),(1,-1,.7),(0,-1,.92),(2,-1,.34),(-2,1,.42),(-1,2,.24)]:
        x=R*1.74*(i+j*.5); z=R*1.51*j; p=[[0,-1,0,.3],[*unit((r.uniform(-.06,.06),1,r.uniform(-.06,.06))),h]]+[[np.cos(a),0,np.sin(a),R*.868] for a in np.radians(30+60*np.arange(6)-30)]; b=Piece(p,tone=r.uniform(.2,.85)); n0=len(b.p); q=b.worn(.028,r,65); b=Piece(p,tone=b.tone)      # only the top edges are worn
        for e in q.p[q.edge]:
            if e[1]>.4: b.cut(e[:3],e[3],True)
        out.append(b.move(x,0,z))
    return out
@rock('mossy',340)
def mossy_boulder():
    r=r_(33); a=boulder(1.0,.74,.88,17,r,.85,smooth=48); a.worn(.07,r,42).move(0,.38,0); return [a,boulder(.36,.3,.32,11,r,.84,tone=.4,smooth=48).worn(.04,r,45).move(.92,.12,.5),boulder(.26,.2,.24,9,r,.84,tone=.6,smooth=48).worn(.03,r,45).move(-.86,.06,.62)]
@rock('snowy',350)
def snow_capped():
    r=r_(17); a=boulder(1.0,.72,.86,14,r,.9).cut((.1,1,.12),.52); top=a.coat(.12,.14,.07).move(0,.36,0); a.worn(.05,r,38).move(0,.36,0); return [a,top,pebble(.55,.14,.34,34,r,.05,cover=1).move(.35,.02,.86),boulder(.3,.24,.26,11,r).worn(.03,r).move(-.95,.1,.5)]
@rock('granite',290)
def buried_egg():
    r=r_(12); return [pebble(1.12,.78,.92,92,r,.02,2.05).move(0,-.16,0,turn(0,5,8))]
@rock('red',330)
def v_notch():
    r=r_(41); out=[]
    for w in (1,-1):
        b=prism(6,.85,1.12,-.25,.86,r,.12,.12,tone=.4 if w>0 else .6); b.move(w*1.0,0,-.06*w).through((-w,1.05,0),(w*.3,.12,0)).chip(r,3,.14).worn(.05,r); out.append(b)
    out.append(box(0,-.02,0,.5,.14,1.0,4,0,0,.03,r,tone=.8).worn(.03,r)); return out
@rock('red',360)
def table_rock():
    r=r_(23); a=prism(8,1.5,1.35,-.25,.56,r,.16,.15,tone=.55); a.through((0,1,.47),(0,.1,1.32)).chip(r,3,.12).worn(.05,r); return [a,prism(8,1.32,1.18,.4,.66,r,.1,.15,tone=.3).through((0,1,.47),(0,.665,.17)).worn(.04,r),prism(5,.34,.28,-.1,.16,r,.2,tone=.7).move(-1.3,0,.95).worn(.03,r)]
@rock('limestone',300)
def talus_block():
    r=r_(29); a=box(0,.34,0,.8,.45,.62,28,16,-13,.09,r).cut((.6,1,.35),.72).chip(r,6,.16).worn(.035,r); return [a,box(-.8,.06,.48,.3,.17,.24,60,10,20,.1,r,tone=.35).chip(r,2,.05).worn(.02,r),box(.75,.03,.62,.2,.12,.16,10,20,0,.1,r,tone=.7).worn(.02,r)]
@rock('red',350)
def balanced_rock():
    r=r_(16); return [prism(7,.74,.7,-.3,.34,r,.5,tone=.3,smooth=50).worn(.05,r),prism(7,.38,.36,.28,.62,r,.1,tone=.7,smooth=50).worn(.04,r),boulder(.98,.72,.86,17,r,.86,tone=.45,smooth=50).cut((0,-1,0),.6).worn(.07,r).move(.06,1.2,0,turn(0,3,-5))]
@rock('wet',380)
def creek_stones():
    r=r_(7); return [pebble(.62,.24,.5,44,r,.05,2.4,tone=a).move(x,y,z,M=turn(yaw,p,q))if 0 else pebble(rx,ry,rz,n,r,.05,2.3,tone=a).move(x,y,z,turn(yaw,p,q)) for x,y,z,rx,ry,rz,n,yaw,p,q,a in [(-.3,.05,.1,.66,.27,.5,46,20,4,-3,.3),(.62,.06,-.2,.52,.25,.42,38,-30,-4,6,.6),(.35,.0,.6,.42,.2,.34,30,60,3,4,.8),(-.75,.0,-.5,.4,.19,.33,28,10,0,-5,.5),(.05,.02,-.72,.36,.18,.3,26,80,5,0,.2),(-.75,-.01,.78,.26,.13,.2,20,0,0,0,.7)]]
@rock('quarry',400)
def quarry_block():
    r=r_(1); out=[box(0,.17,-.05,1.05,.46,.62,jit=.012,r=r,tone=.5).chip(r,2,.1).worn(.025,r)]; out.append(box(0,.36,.6,.97,.25,.035,solid=True,draw=False))
    for k in range(7): out.append(box(-.84+k*.28,.35+r.uniform(-.015,.015),.59,.112,.25+r.uniform(-.03,.02),.05,tone=.75,solid=False).worn(.022,r,80,.5))
    out.append(box(1.12,.0,.62,.22,.16,.2,30,12,5,.05,r,tone=.4).worn(.02,r)); return out
@rock('concrete',390)
def concrete_chunk():
    r=r_(13); a=box(0,.22,0,1.05,.17,.7,8,5,-9,tone=.55); a.through((1,.3,.35),(.75,.3,.2)).through((.75,-.4,-.6),(.62,.3,-.4)).through((-.35,.25,1),(0,.2,.56)).worn(.014,r); b=box(.98,.06,.3,.42,.16,.34,-24,-10,20,tone=.45).through((-1,.2,.3),(.72,.1,.3)).worn(.014,r); out=[a,b]
    for z,l,up in [(-.3,.42,.2),(-.08,.55,.02),(.14,.36,.3)]: x=.66-z*.35; out+=stick([(x-.1,.33+z*.02,z),(x+l*.45,.36+up*.25,z+.03),(x+l*.8,.34+up,z+.08)],.014,5,1.0)
    return out
@rock('basalt',360)
def boulder_nest():
    r=r_(38); return [boulder(.6,.62,.56,11,r,.85,tone=.35).worn(.05,r,48).move(-.72,.28,.28),boulder(.62,.54,.6,11,r,.85,tone=.6).worn(.05,r,48).move(.66,.24,.36),boulder(.7,.56,.52,11,r,.85,tone=.5).worn(.05,r,48).move(.02,.3,-.62),boulder(.4,.3,.36,10,r,.85,tone=.75).move(-.02,.06,.14)]
@rock('limestone',360)
def undercut_ledge():
    r=r_(44); return [box(0,.12,-.12,1.3,.34,.72,jit=.03,r=r,tone=.25).worn(.03,r),box(.02,.42,.0,1.42,.13,.98,3,1,2,.03,r,tone=.7).chip(r,4,.12).worn(.04,r),box(-.05,.62,-.3,1.1,.1,.6,-5,-3,-2,.04,r,tone=.45).chip(r,2,.08).worn(.03,r),box(.7,.02,1.05,.26,.13,.2,20,10,6,.08,r,tone=.5).worn(.02,r)]
@rock('red',400)
def kettle_rock():
    r=r_(10); out=[prism(9,.95,.9,-.25,.1,r,.05,tone=.35,smooth=60)]; n=12; R=[r.uniform(1.18,1.42) for _ in range(n)]; H=[r.uniform(.27,.36) for _ in range(n)]; T=[r.uniform(.94,1.02) for _ in range(n)]
    for k in range(n):
        q=[]
        for j in (k,(k+1)%n): a=6.2832*j/n; d=np.array([np.cos(a),0,np.sin(a)*.94]); up=np.array([0,1,0]); q+=[d*.58+up*.02,d*.58+up*.1,d*.78+up*H[j]*.86,d*T[j]+up*H[j],d*(R[j]-.08)+up*H[j]*.45,d*R[j]-up*.2]
        out.append(hull(q,tone=.5,smooth=62,group='ring'))
    return out

# ---------- the logs: along z, top is y. r and l are the usual radius and length
LOGS=[]; SIDES=14
def log(r,l,most=0,**k): return lambda f: LOGS.append(dict(id=f.__name__,look=f.__name__,make=f,r=r,l=l,**k)) or f
class Wood:      # skins with smooth sides, and the solid pieces under them
    def __init__(s,seed): s.r=r_(seed); s.V=[];s.N=[];s.C=[];s.U=[];s.W=[];s.I=[]; s.solid=[]
    def add(s,v,c,u=(0,0),w=(0,0)): s.V.append(np.array(v,float)); s.N.append(np.zeros(3)); s.C.append(c); s.U.append(u); s.W.append(w); return len(s.V)-1
    def tri(s,a,b,c):
        f=np.cross(s.V[b]-s.V[a],s.V[c]-s.V[a])
        for k in (a,b,c): s.N[k]=s.N[k]+f
        s.I.append((a,c,b))
    def flat(s,vs,c,w=None,u=None):      # one flat face, [bare, moss, shade, end]
        k=[s.add(v,c,u[i] if u else (0,0),w[i] if w else (0,0)) for i,v in enumerate(vs)]
        for i in range(1,len(k)-1): s.tri(k[0],k[i],k[i+1])
    def rings(s,L,rad,n,bend=.0,rough=.03,sides=SIDES,zs=None,oval=1.0,turns=0.0):
        z=np.array(zs) if zs is not None else np.linspace(-L/2,L/2,n+1); f=s.r.uniform(0,6.28,5); out=[]
        for q in z:
            a=np.arange(sides)*6.28318/sides+turns*q; t=q/L+.5; b=1+rough*(np.sin(a*3+f[0]+q*.7)+.6*np.sin(a*5+f[1]-q*1.9)+.5*np.sin(q*3+a*2+f[2])); R=rad(t) if callable(rad) else rad
            out.append(np.c_[np.cos(a)*b*R+bend*(np.sin(q*2.6/L*2+f[3])-np.sin(f[3])),np.sin(a)*b*R*oval+bend*.3*(np.sin(q*2+f[4])-np.sin(f[4])),np.full(sides,q)])
        return out
    def skin(s,G,col,around=2,flip=False,skip=lambda k,j:False):      # col(p, up, k, j) -> [bare, moss, shade, end]
        n=len(G[0]); ix=[]
        for k,g in enumerate(G):
            c=g.mean(0); row=[]
            for j in range(n+1): p=g[j%n]; up=(p-c)[1]/(np.linalg.norm(p-c)+1e-9); row.append(s.add(p,col(p,up,k,j%n),(j/n*around,p[2]/1.1),((p-c)[0]*2,p[2])))
            ix.append(row)
        for k in range(len(G)-1):
            for j in range(n):
                if skip(k,j): continue
                a,b,c,d=ix[k][j],ix[k][j+1],ix[k+1][j],ix[k+1][j+1]
                if flip: s.tri(a,c,b); s.tri(b,c,d)
                else: s.tri(a,b,c); s.tri(b,d,c)
        for row in ix: m=s.N[row[0]]+s.N[row[-1]]; s.N[row[0]]=s.N[row[-1]]=m
    def drums(s,G):
        for a,b in zip(G[:-1],G[1:]): s.solid.append(np.r_[a,b])
    def end(s,g,way,kind='cut',bark=.07,shade=.98,deep=.3,moss=0.0,col=None):
        c=g.mean(0); R=np.linalg.norm(g-c,axis=1).mean(); n=len(g); w=lambda p:tuple(((p-c)/R)[:2]); o=lambda a,b,d:(a,b,d) if way>0 else (a,d,b)
        if kind=='cut':      # a rim of bark, then the rings, a little proud of it
            i=c+(g-c)*(1-bark)+[0,0,way*.012]; m=c+[0,0,way*.016]; rim=[0,0,.62,0]; k=[s.add(p,[1,moss,shade,1],w=w(p)) for p in i]; e=s.add(m,[1,moss,shade,1])
            for j in range(n):
                q=(j+1)%n; s.tri(*o(k[j],k[q],e)); a=[s.add(p,rim,(x,0)) for p,x in ((g[j],0),(g[q],.12),(i[q],.12),(i[j],0))]; s.tri(*o(a[0],a[1],a[2])); s.tri(*o(a[0],a[2],a[3]))
        else:      # torn: a crown of splinters
            tip=[c+(p-c)*s.r.uniform(.5,.92)+[0,0,way*(deep*s.r.uniform(.35,1.1) if j%2 else deep*.12)] for j,p in enumerate(g)]; m=c+[0,0,way*deep*.1]
            for j in range(n):
                q=(j+1)%n
                for T in ((g[j],g[q],tip[j]),(g[q],tip[q],tip[j]),(tip[j],tip[q],m)):
                    k=[s.add(p,[1,moss,shade*(.62 if p is m else 1),0],w=((p-c)[0]*2+(p-c)[1],p[2])) for p in T]; s.tri(*o(*k))
            s.solid.append(np.r_[g,[c+(p-c)*.75 for p in tip]])
    def arm(s,pts,rad,n=6,col=(0,0,.9,0),tip=(1,0,.95,1),solid=True,around=1):
        pts=np.array(pts,float); G=[]
        for k,p in enumerate(pts):
            w=unit(pts[min(k+1,len(pts)-1)]-pts[max(k-1,0)]); x=unit(np.cross(w,[0,1,0] if abs(w[1])<.9 else [1,0,0])); y=np.cross(w,x); G.append(np.array([p+(np.cos(a)*x+np.sin(a)*y)*rad[k] for a in np.arange(n)*6.28318/n]))
        ix=[[s.add(q,list(col),(j/n*around,k*.5)) for j,q in enumerate(np.r_[g,g[:1]])] for k,g in enumerate(G)]
        for k in range(len(G)-1):
            for j in range(n): a,b,c,d=ix[k][j],ix[k][j+1],ix[k+1][j],ix[k+1][j+1]; s.tri(a,b,c); s.tri(b,d,c)
        for row in ix: m=s.N[row[0]]+s.N[row[-1]]; s.N[row[0]]=s.N[row[-1]]=m
        if tip is not None and rad[-1]>.015:
            g=G[-1]; c=g.mean(0); k=[s.add(q,list(tip),w=(np.cos(a),np.sin(a))) for q,a in zip(g,np.arange(n)*1.05)]; e=s.add(c,list(tip))
            for j in range(n): s.tri(k[j],k[(j+1)%n],e)
        if solid: s.drums(G)
    def stub(s,z,ang,R,long,w,lean=.35,tip=(1,0,.95,1),col=(0,0,.88,0)):
        a=np.radians(ang); d=np.array([np.cos(a),np.sin(a),0]); o=unit(d+[0,0,lean]); p=d*R*.75+[0,0,z]; s.arm([p,p+o*(long*.45+R*.25),p+o*(long+R*.25)],[w*1.6,w,w*.82],5,col,tip)
    def done(s):
        V=np.array(s.V); N=np.array(s.N); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-12; return dict(V=V,N=N,C=np.array(s.C,float),U=np.array(s.U,float),W=np.array(s.W,float),I=np.array(s.I),solid=s.solid)
def shade(up,lo=.6): return lo+(1-lo)*min(max((up+1)*.75,0),1)
mos=lambda up,a: a*min(max(up*.8+.45,0),1)

@log(.27,4.6)
def fresh_cut():
    w=Wood(3); G=w.rings(4.6,lambda t:.28*(1.0-.12*t),5,.03,.025); w.skin(G,lambda p,u,k,j:[0,0,shade(u),0]); w.drums(G); w.end(G[0],-1); w.end(G[-1],1)
    for z,a in ((-1.2,65),(.9,140),(1.6,20)): w.stub(z,a,.25,.02,.05,.1)      # branches sawn off flush
    return w
@log(.3,4.2)
def mossy_rotten():
    w=Wood(8); G=w.rings(4.2,lambda t:.31*(1.0-.1*t)*(1-.12*(abs(t-.62)<.12)),7,.09,.05,oval=.84); w.skin(G,lambda p,u,k,j:[.95 if (k*3+j*5)%11<2 and 0<u<.8 else 0,mos(u,1.0),shade(u,.5),0]); w.drums(G); w.end(G[0],-1,'torn',deep=.22,moss=.35,shade=.7); w.end(G[-1],1,'torn',deep=.4,moss=.25,shade=.75)
    for z,a,q in ((-.9,8,.13),(-.72,-6,.1),(-1.05,-14,.09),(.7,172,.12),(.95,186,.09)):      # shelf mushrooms
        a=np.radians(a); d=np.array([np.cos(a),np.sin(a),0]); c=d*.2+[0,0,z]; e=[c+d*q*np.sin(t)+np.array([0,0,1])*q*1.1*np.cos(t) for t in np.linspace(0,np.pi,6)]; up=np.array([0,.035,0]); w.flat((e if np.cos(a)<0 else e[::-1])[::1] if False else ([x+up for x in e][::1] if np.cos(a)>0 else [x+up for x in e][::-1]),[1,0,1.25,0]); w.flat([x-up*.3 for x in e][::-1] if np.cos(a)>0 else [x-up*.3 for x in e],[1,0,.6,0])
        for i in range(5): f=[e[i]+up,e[i+1]+up,e[i+1]-up*.3,e[i]-up*.3]; w.flat(f[::-1] if np.cos(a)>0 else f,[1,0,1.1,0])
    return w
@log(.27,4.4)
def burnt():
    w=Wood(5); G=w.rings(4.4,lambda t:.29*(1-.05*t) if t<.62 else .29*(.97-1.15*(t-.62)),7,.04,.06); w.skin(G,lambda p,u,k,j:[0,0,shade(u,.7)*(1.0 if k<6 else .85),0]); w.drums(G); w.end(G[0],-1,'torn',deep=.18,shade=.4); w.end(G[-1],1,'torn',deep=.3,shade=.3)
    for z,a,l in ((-1.4,80,.16),(-.3,150,.2),(.5,35,.14)): w.stub(z,a,.27,l,.045,.3,(0,0,.7,0),(0,0,.8,0))
    return w
@log(.2,5.2)
def silver_birch():
    w=Wood(11); G=w.rings(5.2,lambda t:.21*(1-.2*t),6,.07,.02); w.skin(G,lambda p,u,k,j:[0,0,shade(u,.72),0],2); w.drums(G); w.end(G[0],-1); w.end(G[-1],1,'torn',deep=.35)
    p=G[4].mean(0); w.arm([p+[.02,.05,-.1],p+[.3,.18,.42],p+[.52,.3,1.0]],[.12,.09,.07],8,(0,0,.95,0))      # it forks
    for z,a in ((-1.5,70),(-.2,125)):      # bark that curls off
        d=lambda q,R,h: np.array([np.cos(np.radians(q))*R,np.sin(np.radians(q))*R,h]); f=[(a,.205),(a+22,.225),(a+36,.243)]
        for (q0,r0),(q1,r1) in zip(f[:-1],f[1:]): v=[d(q0,r0,z),d(q1,r1,z+.02),d(q1,r1,z+.3),d(q0,r0,z+.33)]; w.flat(v,[1,0,1.15,0]); w.flat(v[::-1],[0,0,.95,0],u=[(.1,0),(.3,0),(.3,.3),(.1,.3)])
    return w
@log(.24,4.8)
def driftwood():
    w=Wood(14); G=w.rings(4.8,lambda t:.25*(1.35-1.6*t if t<.2 else 1.03-.42*(t-.2)),6,.16,.07,12,oval=.92,turns=.35); w.skin(G,lambda p,u,k,j:[0,0,shade(u,.7),0],2); w.drums(G)
    for i,(a,l) in enumerate(((20,.5),(75,.4),(140,.55),(205,.3),(290,.35))): a=np.radians(a); d=np.array([np.cos(a),np.sin(a),0]); c=G[0].mean(0); w.arm([c+d*.2+[0,0,.2],c+d*.36+[0,0,-.06],c+d*(.3+l*.5)+[0,0,-l*.6]],[.13,.085,.03],6,(0,0,.9,0),(0,0,.9,0),l>.35)
    w.end(G[0],-1,'torn',deep=.14,shade=.75); w.end(G[-1],1,'torn',deep=.25)
    w.stub(.4,65,.2,.22,.045,.7,(0,0,1,0),(0,0,.95,0)); w.stub(1.3,130,.17,.16,.035,.7,(0,0,1,0),(0,0,.95,0)); return w
@log(.22,5.0)
def branch_stubs():
    w=Wood(17); G=w.rings(5.0,lambda t:.24*(1-.28*t),5,.04,.03); w.skin(G,lambda p,u,k,j:[0,0,shade(u),0]); w.drums(G); w.end(G[0],-1); w.end(G[-1],1,'torn',deep=.3)
    for k in range(9): z=-1.9+k*.46; R=.24*(1-.28*(z/5+.5)); w.stub(z,[70,150,25,110,190,-10,85,40,135,5,170,60,100][k],R,[.26,.18,.3,.14,.24,.2,.33,.16,.28,.2,.22,.3,.18][k],.032-.0008*k,.5)
    return w
@log(.35,4.0)
def hollow():
    w=Wood(20); G=w.rings(4.0,lambda t:.37*(1-.08*t),4,.03,.05,12); H=[c+(g-c)*.7 for g in G for c in [g.mean(0)]]
    w.skin(G,lambda p,u,k,j:[0,mos(u,.55),shade(u),0],3); w.skin(H,lambda p,u,k,j:[1,0,.5 if k in(0,4) else .2,0],2,True)
    for g,h,way in ((G[0],H[0],-1),(G[-1],H[-1],1)):
        c=g.mean(0)
        for j in range(12): q=(j+1)%12; f=[g[j],g[q],h[q],h[j]]; w.flat(f if way>0 else f[::-1],[1,0,.92,1],w=[tuple(((p-c)/.37)[:2]) for p in (f if way>0 else f[::-1])])
    for a,b,c,d in zip(G[:-1],G[1:],H[:-1],H[1:]):
        for j in range(0,12,2): i=[j,j+1,(j+2)%12]; w.solid.append(np.r_[a[i],b[i],c[i],d[i]])      # six staves, so it is open inside
    w.stub(.6,75,.34,.14,.06,.4); return w
@log(.34,4.2)
def split_half():
    w=Wood(23); G=w.rings(4.2,lambda t:.35*(1-.08*t),5,.02,.03,16); f=lambda x,z:.045+.022*np.sin(z*3+1)+.012*np.sin(x*17+z*5)
    for g in G: g[:,1]=np.minimum(g[:,1],f(g[:,0],g[:,2]))
    w.skin(G,lambda p,u,k,j:[1 if p[1]>=f(p[0],p[2])-1e-6 and 1<=j<=7 else 0,0,shade(u,.7) if p[1]<0 else 1,0]); w.drums(G)
    for g,way in ((G[0],-1),(G[-1],1)):
        i=[p+[0,0,way*.01] for p in g]; c=np.array([0,0,0]); v=i if way>0 else i[::-1]; w.flat(v,[1,0,.95,1],w=[(p[0]/.35,p[1]/.35) for p in v])
    return w
@log(.6,4.4)
def old_giant():
    w=Wood(29); L=4.4; a,b=-.95,.95; zs=[-2.2,-1.45,a-.07,a,b,b+.07,1.5,2.2]; G=w.rings(L,lambda t:.63*(1-.09*t),7,.0,.035,18,zs)
    for k in (3,4): G[k][:,1]=np.minimum(G[k][:,1],.02+.012*np.sin(G[k][:,0]*9))
    w.skin(G,lambda p,u,k,j:[1 if k in(3,4) and p[1]>0 else 0,mos(u,.55) if k not in(3,4) else 0,shade(u,.55),0],4); w.drums(G); w.end(G[0],-1,bark=.1); w.end(G[-1],1,bark=.1,shade=.9)
    w.stub(-1.75,55,.58,.12,.09,.1); w.stub(1.75,120,.56,.2,.08,.4); return w
@log(.27,4.4)
def root_ball():
    w=Wood(31); L=4.4; G=w.rings(L,lambda t:.28*(1.0-.16*t+.7*max(0,.14-t)/.14),7,.03,.035,zs=[-2.2,-1.9,-1.55,-.7,.2,1.2,2.2]); w.skin(G,lambda p,u,k,j:[0,mos(u,.35),shade(u),0]); w.drums(G); w.end(G[-1],1,'torn',deep=.4)
    c=np.array([0,.0,-2.28]); n=11; a=np.arange(n)*6.28318/n; R=.6+.07*np.sin(a*3+1)+.05*np.sin(a*5); rim=np.c_[np.cos(a)*R,np.sin(a)*R,np.full(n,-2.3)+.05*np.sin(a*4)]; back=np.c_[np.cos(a)*R*.6,np.sin(a)*R*.6,np.full(n,-2.5)]; front=np.c_[np.cos(a)*R*.7,np.sin(a)*R*.7,np.full(n,-2.08)]
    K=[front,rim,back]; soil=lambda p,u,k,j:[0,0,.75+.25*u,-1]; w.skin(K[::-1],soil,3); w.flat(list(back)[::-1],[0,0,.6,-1],u=[(p[0]*1.5,p[1]*1.5) for p in back[::-1]]); w.flat(list(front),[0,0,.6,-1],u=[(p[0]*1.5,p[1]*1.5) for p in front]); w.solid.append(np.r_[front,rim,back])
    for k in range(9):
        q=6.28318*k/9+w.r.uniform(-.2,.2); d=np.array([np.cos(q),np.sin(q),0]); t=np.array([-np.sin(q),np.cos(q),0])*w.r.uniform(-.35,.35); far=w.r.uniform(.72,1.12); b=w.r.uniform(-.35,.1); m=.05+.03*w.r.random(); w.arm([d*.45+[0,0,-2.2],(d+t*.5)*far*.8+[0,0,-2.3+b*.5],(d+t)*far+[0,0,-2.32+b]],[m*1.5,m*1.05,m*.35],5,(0,0,.85,-1),None,True)
    return w

# ---------- out
def flat(a,k): return [int(x) for x in np.round(np.asarray(a,float).ravel()*k)]
def pack(m,W=1.0): V,N,C,I=m; return dict(v=flat(V/W,1000),n=flat(N,100),c=flat(np.clip(C,0,1),255),i=flat(I,1))
def make_rock(d):
    ps=d['make'](); m=mesh(ps,d['most']); far=mesh([p for p in ps if p.solid and p.draw] and [strip(p) for p in ps if p.solid and p.draw],0); W=max(np.abs(m[0][:,[0,2]]).max(),.01); y=np.concatenate(solids(ps))[:,1]
    return dict(id=d['id'],look=d['look'],size=round(float(W),3),deep=round(float(-y.min()/(y.max()-y.min())),3),high=round(float(y.max()),3),near=pack(m,W),far=pack(far,W),hulls=[flat(h/W,1000) for h in solids(ps)]),len(m[3]),len(far[3]),len(solids(ps))
def strip(p): q=p.copy(); keep=~q.edge; q.p=q.p[keep]; q.edge=q.edge[keep]; return q.solve()      # from far away nobody sees worn edges
def make_log(d):
    m=d['make']().done(); C=m['C'].copy(); C[:,3]=(C[:,3]+1)/2; C[:,2]=C[:,2]/1.25
    return dict(id=d['id'],look=d['look'],r=d['r'],l=d['l'],near=dict(**pack((m['V'],m['N'],C,m['I'])),u=flat(m['U'],1000),w=flat(m['W'],1000)),hulls=[flat(h,1000) for h in m['solid']]),len(m['I']),0,len(m['solid'])
def shapes():
    out=[]
    for s in json.load(open(OUT))['rocks']: v=np.array(s['near']['v'],float).reshape(-1,3)/1000; out.append(dict(id=s['id'],verts=v,hull=np.concatenate([np.array(h,float).reshape(-1,3)/1000 for h in s['hulls']]),size=s['size'],deep=s['deep']))
    return out
if __name__=='__main__':
    want=sys.argv[1:]; data=dict(about='Made by tools/stones.py. Do not edit by hand.',rocks=[],logs=[])
    for lst,f,k in ((ROCKS,make_rock,'rocks'),(LOGS,make_log,'logs')):
        for d in lst:
            if want and d['id'] not in want: continue
            o,n,far,h=f(d); data[k].append(o); print('%-18s %3d triangles, %3d far, %2d pieces  %s'%(d['id'],n,far,h,('half width %.2f, %.2f high, %.0f%% in the ground'%(o['size'],o['high'],o['deep']*100)) if k=='rocks' else ''))
    if not want: json.dump(data,open(OUT,'w'),separators=(',',':')); print(os.path.getsize(OUT)//1024,'KB')
