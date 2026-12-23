"""The fast parts of tools/bigmap.py: noise, water finding its way down, erosion, slope checks. All numba."""
import numpy as np, numba as nb
from numba import njit, prange

@njit
def _grad(ix,iz,seed,dx,dz):
    h=(ix*374761393+iz*668265263+seed*974634777)&0xffffffff; h=((h^(h>>13))*1274126177)&0xffffffff; h^=h>>16
    a=h*(6.283185307179586/4294967296.0); return np.cos(a)*dx+np.sin(a)*dz
@njit
def perlin(x,z,seed):
    fx=np.floor(x); fz=np.floor(z); ix=int(fx); iz=int(fz); x-=fx; z-=fz
    u=x*x*x*(x*(x*6-15)+10); v=z*z*z*(z*(z*6-15)+10)
    a=_grad(ix,iz,seed,x,z); b=_grad(ix+1,iz,seed,x-1,z); c=_grad(ix,iz+1,seed,x,z-1); d=_grad(ix+1,iz+1,seed,x-1,z-1)
    return (a+(b-a)*u+((c+(d-c)*u)-(a+(b-a)*u))*v)*1.5
@njit(parallel=True)
def fbm(X,Z,size,octs,seed,ridge=False,pers=0.5):
    """Smooth noise about -1..1. size = metres of the biggest bumps. X, Z = where (already bent if wanted)."""
    out=np.empty(X.shape,np.float32)
    for i in prange(X.shape[0]):
        for j in range(X.shape[1]):
            f=1.0/size; a=1.0; t=0.0; s=0.0
            for o in range(octs):
                v=perlin(X[i,j]*f+o*17.3,Z[i,j]*f-o*9.1,seed+o*31)
                if ridge: v=1.0-2.0*abs(v)
                s+=v*a; t+=a; a*=pers; f*=2.03
            out[i,j]=s/t
    return out

DX=np.array([1,1,0,-1,-1,-1,0,1]); DZ=np.array([0,1,1,1,0,-1,-1,-1]); DL=np.array([1,2**.5,1,2**.5,1,2**.5,1,2**.5])

@njit
def _push(hk,hv,n,k,v):
    i=n; hk[i]=k; hv[i]=v
    while i>0:
        p=(i-1)>>1
        if hk[p]<=hk[i]: break
        hk[p],hk[i]=hk[i],hk[p]; hv[p],hv[i]=hv[i],hv[p]; i=p
    return n+1
@njit
def _pop(hk,hv,n):
    k=hk[0]; v=hv[0]; n-=1; hk[0]=hk[n]; hv[0]=hv[n]; i=0
    while True:
        l=2*i+1
        if l>=n: break
        if l+1<n and hk[l+1]<hk[l]: l+=1
        if hk[i]<=hk[l]: break
        hk[l],hk[i]=hk[i],hk[l]; hv[l],hv[i]=hv[i],hv[l]; i=l
    return k,v,n
@njit
def flood(H,base,eps):
    """Fills every hollow so that all water reaches a base cell (river, lake). Returns the filled ground and the order from the outlets up."""
    n=H.shape[0]; m=H.shape[1]; F=H.copy(); done=np.zeros((n,m),np.uint8); order=np.empty(n*m,np.int64); c=0
    hk=np.empty(n*m+8,np.float32); hv=np.empty(n*m+8,np.int64); q=0
    for i in range(n):
        for j in range(m):
            if base[i,j]: q=_push(hk,hv,q,H[i,j],i*m+j); done[i,j]=1
    while q>0:
        k,v,q=_pop(hk,hv,q); order[c]=v; c+=1; i=v//m; j=v%m
        for d in range(8):
            a=i+DZ[d]; b=j+DX[d]
            if a<0 or b<0 or a>=n or b>=m or done[a,b]: continue
            done[a,b]=1
            if F[a,b]<k+eps: F[a,b]=k+eps*(.3+1.4*np.random.random())
            q=_push(hk,hv,q,F[a,b],a*m+b)
    return F,order[:c]
@njit
def receivers(F,base,order,seed,jitter):
    """Where each cell sends its water. Finds the true downhill direction and then picks one of the two neighbours beside it by chance,
    so over many steps water runs in every direction and not only in the eight of the grid."""
    np.random.seed(seed); n=F.shape[0]; m=F.shape[1]; R=np.empty(n*m,np.int64); L=np.empty(n*m,np.float32)
    for v in order:
        i=v//m; j=v%m; R[v]=v; L[v]=1.0
        if base[i,j]: continue
        best=0.0; h=F[i,j]; pick=-1
        for d in range(8):      # the eight triangles around the cell: a straight and a slanted neighbour
            c=d if d%2==0 else (d+1)%8; e=(d+1)%8 if d%2==0 else d      # c straight, e slanted
            a1=i+DZ[c]; b1=j+DX[c]; a2=i+DZ[e]; b2=j+DX[e]
            if a1<0 or b1<0 or a1>=n or b1>=m or a2<0 or b2<0 or a2>=n or b2>=m: continue
            s1=h-F[a1,b1]; s2=F[a1,b1]-F[a2,b2]; r=1.0+jitter*(np.random.random()-.5)
            if s2<=0: s=s1; t=0.0
            elif s1<=s2: s=(h-F[a2,b2])/2**.5; t=1.0
            else: s=(s1*s1+s2*s2)**.5; t=np.arctan2(s2,s1)/0.7853981633974483
            s*=r
            if s>best: best=s; pick=e if np.random.random()<t else c
        if pick>=0 and F[i+DZ[pick],j+DX[pick]]<h: R[v]=(i+DZ[pick])*m+j+DX[pick]; L[v]=DL[pick]; continue
        best=0.0
        for d in range(8):
            a=i+DZ[d]; b=j+DX[d]
            if a<0 or b<0 or a>=n or b>=m: continue
            s=(h-F[a,b])/DL[d]
            if s>best: best=s; R[v]=a*m+b; L[v]=DL[d]
    return R,L
@njit
def evolve(H,base,U,K,Sc,dx,steps,seed,eps,diff,soft=1,start=0.):
    """Rivers cut in, the land rises, slopes steeper than Sc slide down. One step solves everything from the outlets up, so big steps are safe.
    U metres of rise a step, K cutting power a step, Sc steepest slope, diff soil creep (done `soft` times), start = how much land it takes before there is a stream."""
    n=H.shape[0]; m=H.shape[1]; A=np.empty(n*m,np.float64)
    for s in range(steps):
        F,order=flood(H,base,eps); R,L=receivers(F,base,order,seed+s,0.4)
        A[:]=dx*dx
        for k in range(len(order)-1,-1,-1):
            v=order[k]
            if R[v]!=v: A[R[v]]+=A[v]
        for v in order:
            i=v//m; j=v%m
            if base[i,j]: continue
            r=R[v]; hr=F[r//m,r%m]; f=K[i,j]*max(A[v]-start,0.)**.5/(L[v]*dx); h=F[i,j]+U[i,j]; h=(h+f*hr)/(1+f) if h>hr else h
            # steepest slope, measured from both sides at once, so cones come out round and not eight sided
            p=min(F[i,max(j-1,0)] if j>0 else 1e9,F[i,j+1] if j<m-1 else 1e9); q=min(F[max(i-1,0),j] if i>0 else 1e9,F[i+1,j] if i<n-1 else 1e9); t=Sc[i,j]*dx
            if abs(p-q)<t: top=(p+q+(2*t*t-(p-q)*(p-q))**.5)*.5
            else: top=min(p,q)+t
            F[i,j]=top if h>top else h
        for t in range(soft):
            for i in range(n):
                for j in range(m):
                    if base[i,j]: H[i,j]=F[i,j]; continue
                    a=F[max(i-1,0),j]+F[min(i+1,n-1),j]+F[i,max(j-1,0)]+F[i,min(j+1,m-1)]; b=F[max(i-1,0),max(j-1,0)]+F[min(i+1,n-1),max(j-1,0)]+F[max(i-1,0),min(j+1,m-1)]+F[min(i+1,n-1),min(j+1,m-1)]
                    H[i,j]=F[i,j]+((4*a+b)/20-F[i,j])*diff[i,j]
            if t<soft-1: F[:]=H
    return H
@njit
def area(H,base,dx,seed=1):
    F,order=flood(H,base,1e-4); R,L=receivers(F,base,order,seed,0.3); A=np.full(H.size,dx*dx)
    for k in range(len(order)-1,-1,-1):
        v=order[k]
        if R[v]!=v: A[R[v]]+=A[v]
    return A.reshape(H.shape),R,F
@njit
def droplets(H,hard,n,seed,dx,life=70,carry=3.0,cut=.25,drop=.25):
    """Rain drops that run downhill, dig where they are fast and leave soil where they slow down. hard = 0 (rock, stays) to 1 (soil)."""
    np.random.seed(seed); N=H.shape[0]; M=H.shape[1]; G=H/dx
    for _ in range(n):
        x=np.random.random()*(M-3)+1; z=np.random.random()*(N-3)+1
        if hard[int(z),int(x)]<np.random.random(): continue
        vx=0.0; vz=0.0; sp=1.0; w=1.0; sed=0.0
        for k in range(life):
            ix=int(x); iz=int(z); u=x-ix; v=z-iz
            a=G[iz,ix]; b=G[iz,ix+1]; c=G[iz+1,ix]; d=G[iz+1,ix+1]
            gx=(b-a)*(1-v)+(d-c)*v; gz=(c-a)*(1-u)+(d-b)*u; h=a*(1-u)*(1-v)+b*u*(1-v)+c*(1-u)*v+d*u*v
            vx=vx*.3-gx*.7; vz=vz*.3-gz*.7; l=(vx*vx+vz*vz)**.5
            if l<1e-6: break
            vx/=l; vz/=l; x2=x+vx; z2=z+vz
            if x2<1 or z2<1 or x2>=M-2 or z2>=N-2: break
            jx=int(x2); jz=int(z2); p=x2-jx; q=z2-jz; h2=G[jz,jx]*(1-p)*(1-q)+G[jz,jx+1]*p*(1-q)+G[jz+1,jx]*(1-p)*q+G[jz+1,jx+1]*p*q; dh=h2-h
            cap=max(-dh,.004)*sp*w*carry
            if dh>0 or sed>cap: t=min(dh,sed) if dh>0 else (sed-cap)*drop; sed-=t
            else: t=-min((cap-sed)*cut*hard[iz,ix],-dh*.6); sed-=t
            if t>0: G[iz,ix]+=t*(1-u)*(1-v); G[iz,ix+1]+=t*u*(1-v); G[iz+1,ix]+=t*(1-u)*v; G[iz+1,ix+1]+=t*u*v
            else:      # dig a little wider than one cell, so no knife cuts
                for e in range(-1,3):
                    for f in range(-1,3):
                        if 0<=iz+e<N and 0<=ix+f<M:
                            r=((e-v)**2+(f-u)**2)**.5
                            if r<1.8: G[iz+e,ix+f]+=t*(1.8-r)/5.6
            sp=min((max(sp*sp-dh*4,0.0))**.5,4.0); w*=.985; x=x2; z=z2
    return G*dx
@njit
def slide(H,top,dx,rounds,rate=.5):
    """Loose ground steeper than `top` slides down to its neighbours."""
    n=H.shape[0]; m=H.shape[1]
    for r in range(rounds):
        for ii in range(1,n-1):
            i=ii if r%2==0 else n-1-ii
            for j in range(1,m-1):
                for d in range(8):
                    a=i+DZ[d]; b=j+DX[d]; e=H[i,j]-H[a,b]-top[i,j]*DL[d]*dx
                    if e>0: H[i,j]-=e*rate*.25; H[a,b]+=e*rate*.25
    return H
@njit(parallel=True)
def slope(H,dx):
    n=H.shape[0]; m=H.shape[1]; G=np.empty(H.shape,np.float32)
    for i in prange(n):
        for j in range(m):
            a=H[i,min(j+1,m-1)]-H[i,max(j-1,0)]; b=H[min(i+1,n-1),j]-H[max(i-1,0),j]; G[i,j]=(a*a+b*b)**.5/(2*dx)
    return G
@njit
def near_line(P,n,x0,dx,reach):
    """For every cell near a line: how far it is, how far along the line (in points, with fraction) and on which side."""
    D=np.full((n,n),1e9,np.float32); T=np.zeros((n,n),np.float32); W=np.zeros((n,n),np.int8)
    for k in range(len(P)-1):
        ax,az,bx,bz=P[k,0],P[k,1],P[k+1,0],P[k+1,1]; ux=bx-ax; uz=bz-az; l=ux*ux+uz*uz
        if l<1e-9: continue
        for i in range(max(0,int((min(az,bz)-reach-x0)/dx)),min(n-1,int((max(az,bz)+reach-x0)/dx)+1)+1):
            for j in range(max(0,int((min(ax,bx)-reach-x0)/dx)),min(n-1,int((max(ax,bx)+reach-x0)/dx)+1)+1):
                x=x0+j*dx-ax; z=x0+i*dx-az; t=min(1.0,max(0.0,(x*ux+z*uz)/l)); d=((x-ux*t)**2+(z-uz*t)**2)**.5
                if d<D[i,j]: D[i,j]=d; T[i,j]=k+t; W[i,j]=1 if ux*z-uz*x>0 else -1
    return D,T,W
@njit
def spread(ok,H,dx,start,climb):
    """Everything that can be reached from start over cells that are ok, never climbing more than `climb` from cell to cell."""
    n=ok.shape[0]; m=ok.shape[1]; R=np.zeros((n,m),np.uint8); st=np.empty(n*m,np.int64); q=1; st[0]=start; R[start//m,start%m]=1
    while q>0:
        q-=1; v=st[q]; i=v//m; j=v%m
        for d in range(8):
            a=i+DZ[d]; b=j+DX[d]
            if a<0 or b<0 or a>=n or b>=m or R[a,b] or not ok[a,b]: continue
            if abs(H[a,b]-H[i,j])>climb*DL[d]*dx: continue
            R[a,b]=1; st[q]=a*m+b; q+=1
    return R
MV=np.array([(1,0),(2,1),(1,1),(1,2),(0,1),(-1,2),(-1,1),(-2,1),(-1,0),(-2,-1),(-1,-1),(-1,-2),(0,-1),(1,-2),(1,-1),(2,-1)])
@njit
def plan(H,cost,dx,s,g,grade):
    """Cheapest way for a road from s to g (cell numbers), knows its direction so bends stay wide. grade = rise over run it likes to stay under."""
    n=H.shape[0]; D=np.full((n*n,16),1e18,np.float32); prev=np.full((n*n,16),-1,np.int32); cap=n*n*20
    hk=np.empty(cap,np.float32); hv=np.empty(cap,np.int64); q=0
    for d in range(16): D[s,d]=0; q=_push(hk,hv,q,0.0,s*16+d)
    end=-1
    while q>0:
        k,v,q=_pop(hk,hv,q); c=v//16; d=v%16
        if k>D[c,d]: continue
        if c==g: end=v; break
        i=c//n; j=c%n
        for t in (-1,0,1):
            e=(d+t)%16; a=i+MV[e,1]; b=j+MV[e,0]
            if a<3 or b<3 or a>=n-3 or b>=n-3: continue
            l=(MV[e,0]**2+MV[e,1]**2)**.5*dx; gr=abs(H[a,b]-H[i,j])/l
            w=k+l*(cost[a,b]+(gr/grade)**2*1.2+(40*(gr/grade-1) if gr>grade else 0))+(dx*.6 if t else 0)
            if w<D[a*n+b,e] and q<cap-2: D[a*n+b,e]=w; prev[a*n+b,e]=v; q=_push(hk,hv,q,w,(a*n+b)*16+e)
    out=[np.int64(-1)]
    while end>=0: out.append(end//16); end=prev[end//16,end%16]
    return np.array(out[:0:-1])
