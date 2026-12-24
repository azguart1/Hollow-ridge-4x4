"""Shapes the mud, the creek and the fords into the map that worldgen.py made. What goes where is in data/wet.json.
Run:  python3 tools/wetgen.py [folder with the untouched map files]     (worldgen.py runs it at the end)
Only the ground, the ground colours, the creek, the grass and the map picture change. Trees, rocks, landmarks, crates and
where trails run stay exactly as they were; the check at the end proves it."""
import numpy as np, json, sys, os
from pack_map import heights
from scipy import ndimage as nd
from PIL import Image
N=1024; S=2.0; HALF=(N-1)*S/2
src=sys.argv[1] if len(sys.argv)>1 else 'data'
W=json.load(open(src+'/world.json'))
if 'fords' in W: sys.exit('These map files already have their mud and fords. Point this at untouched ones from worldgen.py.')
M=json.load(open('data/wet.json'))['map']; LAKE=W['water']; FULL=M['mud_full']
H0=heights(src+'/height.bin').astype(float); H=H0.copy()
SP=np.array(Image.open(src+'/splat.png')).astype(float)/255
ax=np.arange(N)*S-HALF; Z,X=np.meshgrid(ax,ax,indexing='ij')
def hat(A,x,z): return nd.map_coordinates(A,[np.atleast_1d((np.asarray(z,float)+HALF)/S),np.atleast_1d((np.asarray(x,float)+HALF)/S)],order=1,mode='nearest')
sm=lambda t: np.clip(t,0,1)**2*(3-2*np.clip(t,0,1))
def noise(cells,seed):
    r=np.random.default_rng(seed); g=r.standard_normal((cells+4,cells+4)); c=np.linspace(1,cells+1,N); a,b=np.meshgrid(c,c,indexing='ij'); return nd.map_coordinates(g,[a,b],order=3)
class Line:
    """A path over the ground: for any point, how far along it is (s) and how far to the side (d, + is right)."""
    def __init__(s,P,step=1.0):
        P=np.array(P,float); l=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.arange(0,l[-1]+step*.5,step); s.knots=l
        Q=np.stack([np.interp(t,l,P[:,i]) for i in (0,1)],1)
        if len(Q)>12:
            k=nd.gaussian_filter1d(Q,3.0/step,axis=0,mode='nearest'); k[0],k[-1]=Q[0],Q[-1]; Q=k
        s.P=Q; s.s=np.r_[0,np.cumsum(np.hypot(*np.diff(Q,axis=0).T))]; s.len=s.s[-1]
    def near(s,reach):
        """Cells within reach: (index, s, d)."""
        lo=s.P.min(0)-reach; hi=s.P.max(0)+reach; ok=np.where((X>lo[0])&(X<hi[0])&(Z>lo[1])&(Z<hi[1])); p=np.c_[X[ok],Z[ok]]
        a=s.P[:-1]; b=s.P[1:]-a; L2=(b**2).sum(1); best=np.full(len(p),1e9); S_=np.zeros(len(p)); D=np.zeros(len(p))
        for k in range(len(a)):
            r=p-a[k]; t=(r@b[k])/L2[k]; tc=np.clip(t,0,1); q=r-tc[:,None]*b[k]; d=np.hypot(q[:,0],q[:,1]); m=d<best
            best[m]=d[m]; S_[m]=s.s[k]+tc[m]*np.sqrt(L2[k]); D[m]=np.where(b[k,0]*r[m,1]-b[k,1]*r[m,0]>=0,d[m],-d[m])
        k=best<reach; return (ok[0][k],ok[1][k]),S_[k],D[k]
    def at(s,v): return np.stack([np.interp(v,s.s,s.P[:,i]) for i in (0,1)],-1)
def trail_line(t,a,b): return Line([(p[0],p[2]) for p in W['trails'][t]['pts'][a:b+1]])
def line_of(q): return trail_line(q['trail'],q['from'],q['to']) if 'trail' in q else Line(q['points'])
# ---------- the creek: how high the water stands, how wide and how deep, all along it
old=np.array(W['creek']); C=Line(old[:int(M['creek']['end'])+1][:,[0,2]]); n=len(C.s); g=np.gradient(C.P,axis=0); g/=np.hypot(*g.T)[:,None]; side=np.c_[-g[:,1],g[:,0]]
idx=lambda k: float(np.interp(k,np.arange(len(C.knots)),C.knots))*C.len/C.knots[-1]
low=np.min([hat(H0,*(C.P+side*o).T) for o in (-4.5,-2.5,0,2.5,4.5)],axis=0)-.4      # sit below both banks, never above one
lv=np.minimum(np.interp(C.s,C.knots*C.len/C.knots[-1],old[:len(C.knots),1]),low); lv=np.minimum.accumulate(lv); wide=np.full(n,M['creek']['half_width']); deep=np.full(n,M['creek']['depth']); bank=np.full(n,1.1)
for f in M['fords']:
    s0=idx(f['at']); f['s0']=s0; r=C.s-s0; k=[(a,np.interp(s0+a,C.s,lv) if b is None else b) for a,b in f['level']]; m=(r>=k[0][0])&(r<=k[-1][0]); lv[m]=np.interp(r[m],*zip(*k))
    q=f['depth']; w=sm((r-q[0][0]+6)/6)*sm((q[-1][0]+6-r)/6); wide=wide*(1-w)+f['half_width']*w; bank=bank*(1-w)+f['bank']*w; m=(r>=q[0][0])&(r<=q[-1][0]); deep[m]=np.interp(r[m],*zip(*q))
e=sm((C.s-C.len+55)/45); wide=wide*(1-e)+8.5*e
lv=np.maximum(np.minimum.accumulate(lv),LAKE); lv=np.maximum(np.minimum.accumulate(nd.gaussian_filter1d(lv,2.0,mode='nearest')),LAKE); deep=nd.gaussian_filter1d(deep,1.0,mode='nearest')
blur=nd.gaussian_filter(H,1.3); cells,s,d=C.near(24); k=sm((18-np.abs(d))/8)*sm(np.minimum(s,C.len-s)/20); H[cells]=H[cells]*(1-k)+blur[cells]*k      # the old carving left steps in the banks
cells,s,d=C.near(34); a=np.abs(d); L=np.interp(s,C.s,lv); w=np.interp(s,C.s,wide); D=np.interp(s,C.s,deep); bk=np.interp(s,C.s,bank); h=H[cells]; out=a-w
bed=L-D*np.clip(1-(a/w)**2,0,1)**.55
lb=L+np.minimum(np.minimum(out*.3,.55),.55-(out-2.6)*1.0); ub=L+.12+np.clip(out,0,None)*bk
cut=np.where(out<0,bed,np.clip(h,lb,np.maximum(ub,lb))); far=sm((10.5-out)/4.5); cut=np.where(out>0,h*(1-far)+cut*far,cut)      # trees stand further off, so the ground there stays
end=sm((C.len-s)/14); cut=np.where(L<=LAKE+.02,np.minimum(cut,np.where(out<0,bed,h)),cut); cut=np.where((s>=C.len-.01)|(s<=.01),h,cut)      # past either end nothing changes
H[cells]=h*(1-end)+cut*end
inwater=np.zeros((N,N)); inwater[cells]=out
inwater[inwater==0]=99
# ---------- lines through the fords: down to the water, across, and out again
taken=np.zeros((N,N)); fords=[]
for f in M['fords']:
    rec=dict(name=f['name'],lines=[])
    for q in sorted(f['lines'],key=lambda q:q['name']):      # deep first, so the easy line has the last word
        ln=line_of(q); p=ln.P; sc=np.array([[*v] for v in p]); 
        dd=np.hypot(p[:,None,0]-C.P[None,:,0],p[:,None,1]-C.P[None,:,1]); j=dd.argmin(1); off=dd.min(1)-wide[j]; wet=np.where(off<0)[0]; i0,i1=wet[0],wet[-1]
        ed=np.where(ln.s<ln.s[i0],ln.s[i0]-ln.s,np.where(ln.s>ln.s[i1],ln.s-ln.s[i1],0)); Lw=np.where(np.arange(len(p))<(i0+i1)/2,lv[j[i0]],lv[j[i1]]); o=hat(H0,*p.T)
        y=np.clip(o,Lw+np.minimum(.05+.13*ed,np.minimum(.75,.75-(ed-7)*q['slope'])),Lw+.05+ed*q['slope']); y=nd.gaussian_filter1d(y,1.5,mode='nearest')
        cl,ls,ld=ln.near(q['half']+7); bl=4.5 if 'trail' in q else 3.2; k=sm((q['half']+bl-np.abs(ld))/bl)*sm(np.minimum(ls,ln.len-ls)/6+.02)*(inwater[cl]>-.3); k*=np.where(np.abs(ld)>q['half'],1-taken[cl],1); taken[cl]=np.maximum(taken[cl],sm((q['half']+1.5-np.abs(ld))/1.5)*(q['name']=='deep')); H[cl]=H[cl]*(1-k)+np.interp(ls,ln.s,y)*k
        P=[]
        for e_ in (ln.s[i0]-1.0,ln.s[i1]+1.0):
            c=ln.at(e_); t=ln.at(e_+.5)-ln.at(e_-.5); t/=np.hypot(*t); P+= [[round(float(c[0]-t[1]*u*(q['half']+.5)),2),round(float(c[1]+t[0]*u*(q['half']+.5)),2)] for u in (-1,1)]
        mid=ln.at((ln.s[i0]+ln.s[i1])/2); a0=ln.at(max(ln.s[i0]-11,0)); a1=ln.at(min(ln.s[i1]+11,ln.len)); kk=int(np.hypot(C.P[:,0]-mid[0],C.P[:,1]-mid[1]).argmin())
        rec['lines'].append(dict(name=q['name'],posts=P,start=[round(float(v),2) for v in a0],mid=[round(float(v),2) for v in mid],end=[round(float(v),2) for v in a1],path=[[round(float(v),1) for v in z] for z in p[::4]]))
        if 'trail' not in q:      # a faint track so people can see that somebody drives here
            t=np.clip((q['half']*.8-np.abs(ld))/2.4+.3,0,1)*sm(np.minimum(ls,ln.len-ls)/5)*.8; SP[...,0][cl]=np.maximum(SP[...,0][cl],t)
    fords.append(rec)
q=M['flats']; ln=Line(q['points']); cl,ls,ld=ln.near(q['half']+q['near']); k=sm((q['half']+9-np.abs(ld))/9)*sm(np.minimum(ls,ln.len-ls)/8+.02)
H[cl]=H[cl]*(1-k)+np.minimum(np.maximum(H[cl],q['top']),np.maximum(H0[cl],q['top']))*k
fords.append(dict(name=q['name'],lines=[dict(name='shallow',posts=[[round(float(v),2) for v in ln.at(ln.len*t)+np.array([-(ln.at(ln.len*t+1)-ln.at(ln.len*t-1))[1],(ln.at(ln.len*t+1)-ln.at(ln.len*t-1))[0]])*.5*u*(q['half']+.4)] for t in (.22,.5,.78) for u in (-1,1)],start=[round(float(v),2) for v in ln.at(3)],mid=[round(float(v),2) for v in ln.at(ln.len/2)],end=[round(float(v),2) for v in ln.at(ln.len-3)],path=[[round(float(v),1) for v in z] for z in ln.P[::4]])]))
# trees and loose rocks keep the ground they stand on
Tr=np.fromfile(src+'/trees.bin','<f4').reshape(-1,5); R=np.fromfile(src+'/rocks.bin','<f4').reshape(-1,4); stay=np.zeros((N,N))
for x,z,r in [(t[0],t[2],1.2) for t in Tr]+[(t[0],t[2],.8+t[3]*.7) for t in R if t[3]>.4]:
    if hat(np.abs(H-H0),x,z)[0]<.01: continue
    b=(slice(max(0,int((z+HALF)/S)-4),int((z+HALF)/S)+6),slice(max(0,int((x+HALF)/S)-4),int((x+HALF)/S)+6)); stay[b]=np.maximum(stay[b],1-sm((np.hypot(X[b]-x,Z[b]-z)-r-1.2)/2.6))
H=H*(1-stay)+H0*stay; lvl=np.full((N,N),1e9); lvl[cells]=np.where(out<-.3,L-.22,1e9); H=np.minimum(H,np.where(stay>0,lvl,1e9))      # rocks in the creek stand in the water, they do not dam it
# ---------- mud: a soft layer on hard ground. The hard ground goes down by as much as the mud is deep, so the top stays level
mud=np.zeros((N,N)); rough=noise(150,7)*.16+noise(420,8)*.1; names=[]
for q in M['mud']:
    ln=line_of(q); cl,ls,ld=ln.near(q['half']+abs(q.get('side',0))+6); a=np.abs(ld-q.get('side',0))+noise(300,9)[cl]*.45; rag=np.minimum(ls,ln.len-ls)+noise(300,12)[cl]*1.3; edge=1.6 if not q.get('deep') else 2.4
    k=sm((q['half']+edge*.5-a)/edge)*sm(rag/4.5) if 'trail' in q else sm((q['half']+edge*.5-a)/edge)*(1 if not q.get('deep') and q['half']>6 else sm(np.minimum(ls,ln.len-ls)/3+.35))
    v=q['depth']*k*np.clip(1+rough[cl]*(1.3 if not q.get('deep') else .5),.45,1.35); mud[cl]=np.maximum(mud[cl],v); names.append(dict(name=q['name'],depth=q['depth'],deep=bool(q.get('deep')),mid=[round(float(v),1) for v in ln.at(ln.len/2)]))
mud=np.where(inwater<1.0,0,mud)*(1-stay); mud=np.where(H-mud<LAKE+.05,np.clip(H-LAKE-.05,0,mud),mud)
mud=np.round(np.clip(mud/FULL,0,1)*255)/255; mud[mud<.02]=0
oldmud=SP[...,1].copy(); H+=oldmud*.28*(inwater>1); H-=mud*FULL
touched=np.abs(H-H0)>1e-6; H=np.where(touched,H,H0)
SP[...,1]=mud
# ---------- everything that stands on the ground
G=np.fromfile(src+'/grass.bin','<f4').reshape(-1,4)
dH=H-H0; Rb=R[(R[:,3]>.4)]; at=lambda P: hat(dH,P[:,0],P[:,-1] if P.shape[1]==2 else P[:,2])
gd=at(G); wetg=(hat(np.where(inwater<.4,1.,0.),G[:,0],G[:,2])>.3)|(hat(mud,G[:,0],G[:,2])>.06)|(hat(H,G[:,0],G[:,2])<LAKE+.1); G2=G.copy(); G2[:,1]+=gd.astype('f4'); G2=G2[~wetg]
for t in W['trails']:
    for p in t['pts']: p[1]=round(float(hat(H.astype('<f4').astype(float),p[0],p[2])[0]),2) if abs(float(hat(dH,p[0],p[2])[0]))>.004 else p[1]
fall=np.clip(-np.gradient(lv,C.s),0,1); flow=np.clip(1.25+fall*5.0,.7,2.7); flow[lv<=LAKE+.02]=.5
keep=np.r_[np.arange(0,n,2),n-1] if (n-1)%2 else np.arange(0,n,2)
W['creek']=[[round(float(v),2) for v in (C.P[i,0],lv[i],C.P[i,1],wide[i],flow[i])] for i in keep]; W['fords']=fords; W['mud']=names; W['mud_full']=FULL; mb=nd.maximum_filter(mud,3)>0; W['mud_blocks']=[[int(bx),int(bz)] for bz in range(N//8) for bx in range(N//8) if mb[bz*8:bz*8+9,bx*8:bx*8+9].any()]; print('mud blocks of 16 m:',len(W['mud_blocks']))
def report(nm,v): print('%-12s %5d checked, ground under them moved by at most %.3f m, %d by more than 5 cm'%(nm,len(v),np.abs(v).max() if len(v) else 0,(np.abs(v)>.05).sum()))
print('cells changed: %d of %d (%.2f%%), most up %.2f, most down %.2f'%(touched.sum(),N*N,touched.mean()*100,dH.max(),dH.min()))
report('trees',at(Tr)); report('rocks',at(Rb)); report('trail rocks',at(R[R[:,3]<=.4])); report('landmarks',at(np.array([l['pos'] for l in W['landmarks']]))); report('crates',at(np.array(W['crates']))); report('camp',at(np.array([W['camp']])))
b=at(Tr); print('trees over 5 cm:',[(round(float(t[0])),round(float(t[2])),round(float(v),2)) for t,v in zip(Tr,b) if abs(v)>.05][:20]); b=at(R); print('rocks over 5 cm:',[(round(float(t[0])),round(float(t[2])),round(float(t[3]),1),round(float(v),2)) for t,v in zip(R,b) if abs(v)>.05])
wb=C.P; print('creek: biggest step between neighbours %.2f m, from %.1f to %.1f, water above a bank: %d places'%(np.abs(np.diff(lv)).max(),lv[0],lv[-1],sum((hat(H,*(C.P+side*(wide+2.4)[:,None]*u).T)<lv-.02).sum() for u in (-1,1))),[int(i) for u in (-1,1) for i in np.where(hat(H,*(C.P+side*(wide+2.4)[:,None]*u).T)<lv-.02)[0]])
for f in fords:
    for q in f['lines']:
        p=np.array(q['path']); y=hat(H,*p.T); j=np.hypot(p[:,None,0]-C.P[None,:,0],p[:,None,1]-C.P[None,:,1]).argmin(1); inn=np.hypot(*(p-C.P[j]).T)<wide[j]+1; lvl=np.where(inn,lv[j],LAKE); dep=np.clip(lvl-y,0,9); print('  %-18s %-8s deepest %.2f m, steepest %.2f'%(f['name'],q['name'],dep.max(),np.abs(np.diff(y)/4).max()))
print('mud: %.0f m2 in all, %.0f m2 deeper than 0.4 m, grass tufts %d -> %d'%((mud>0).sum()*4,(mud*FULL>.4).sum()*4,len(G),len(G2)))
H.astype('<f4').tofile('data/height.bin'); Image.fromarray((SP*255).round().clip(0,255).astype('u1')).save('data/splat.png'); G2.astype('<f4').tofile('data/grass.bin'); json.dump(W,open('data/world.json','w'))
# ---------- the map picture: the same picture, with the creek, the mud and the lake painted on
mp=np.array(Image.open(src+'/map.png').convert('RGB')).astype(float); ow=np.abs(mp-np.array([70,120,150])).sum(2)<4
base=mp.copy(); hole=ow&(H0>LAKE); ix=nd.distance_transform_edt(hole,return_distances=False,return_indices=True); base=np.where(hole[...,None],mp[ix[0],ix[1]],mp)
k=np.clip((SP[...,0]-.45)*4,0,1)*(dH!=0); base=base*(1-k[...,None])+np.array([222,196,140])*k[...,None]
k=np.clip(mud*4,0,1)[...,None]; base=base*(1-k)+np.array([112,76,44])*(1-mud[...,None]*.45)*k
base[(inwater<0)|(H<LAKE)]=[70,120,150]
Image.fromarray(base.clip(0,255).astype('u1')).save('data/map.png')
