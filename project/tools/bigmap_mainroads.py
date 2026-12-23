"""Lays out the main roads of the big map: highways and dirt roads along the natural easy ways found by bigmap.py. The side trails are drawn by the owner.
Run:  python3 tools/bigmap_mainroads.py maps/bigcountry maps/main_roads.json      then cut them in with tools/bigmap_roads.py
A road that would run beside one that is there already joins it instead."""
import json, os, sys, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import bigmap_look as K
H='highway'; D='dirt'
# kind, name, the easy ways it is made of (hub>hub, in order; written backwards is fine)
ROADS=[
 (H,'Valley Road',['town>river west','river west>river south','river south>quarry rim','quarry rim>quarry','quarry>swamp north','swamp north>swamp mid']),
 (H,'Dune Highway',['swamp mid>swamp east','swamp east>dunes west','dunes west>dunes north','dunes north>desert east']),
 (H,'Lakeshore Highway',['swamp mid>creek mouth','creek mouth>beach','beach>hollows mouth']),
 (H,'Creek Highway',['hollows mouth>creek north','creek north>town']),
 (H,'Airstrip Road',['town>strip n','strip n>strip s','strip s>canyon mouth']),
 (H,'Timber Highway',['town>timber south','timber south>timber west']),
 (D,'West Pass Road',['strip n>pass foot w','pass foot w>pass w','pass w>meadow west']),
 (D,'Middle Pass Road',['strip n>pass foot m','pass foot m>pass m','pass m>meadow mid']),
 (D,'East Pass Road',['pass foot m>pass foot e','pass foot e>pass e','pass e>meadow east']),
 (D,'Meadow Road',['granite north>meadow west','meadow west>meadow mid','meadow mid>meadow east']),
 (D,'Granite Road',['timber north>granite lake','granite lake>granite west','granite west>granite north']),
 (D,'Granite Lake Road',['granite lake>granite east','granite east>pass foot w']),
 (D,'Mirror Lake Road',['town>timber east','timber east>timber lake','timber lake>timber north']),
 (D,'Hollows Road',['timber south>hollows north','hollows north>hollows creek','hollows creek>hollows mouth']),
 (D,'South Hollows Road',['hollows mouth>hollows south','hollows south>hollows west']),
 (D,'Gravel Bar Road',['creek north>creek mid','creek mid>creek mouth']),
 (D,'Mesa Road',['pass foot e>mesa','mesa>dry wash']),
 (D,'Desert Road',['pass foot e>desert west','desert west>desert mid','desert mid>mesa']),
 (D,'Canyon Road',['canyon mouth>canyon floor','canyon floor>desert south','desert south>wash','wash>swamp north']),
 (D,'Canyon Cutoff',['canyon mouth>desert south']),
 (D,'Dunes South Road',['dunes west>dunes south'])]
def even(P,s=4.):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; t=np.linspace(0,d[-1],max(2,int(d[-1]/s)+1)); return np.c_[np.interp(t,d,P[:,0]),np.interp(t,d,P[:,1])]
def thin(P,tol):
    keep={0,len(P)-1}; todo=[(0,len(P)-1)]
    while todo:
        a,b=todo.pop()
        if b-a<2: continue
        q=P[a+1:b]; u=P[b]-P[a]; t=np.clip(((q-P[a])@u)/max(u@u,1e-9),0,1)[:,None]; d=np.hypot(*(q-P[a]-t*u).T); i=int(d.argmax())
        if d[i]>tol or (b-a)*4>170: i=i if d[i]>tol else (b-a)//2-1; keep.add(a+1+i); todo+=[(a,a+1+i),(a+1+i,b)]
    return P[sorted(keep)]
def smooth(P,r=3):
    for _ in range(r): P[1:-1]=(P[:-2]+2*P[1:-1]+P[2:])/4
    return P
def unhook(A,B):
    """Two easy ways meet at a place and both run up to it: leave out the little way there and back."""
    best=(3,3); n=min(60,len(A)-2); m=min(60,len(B)-2)
    for a in range(3,n):
        d=np.hypot(*(B[:m]-A[-a]).T); k=np.nonzero(d<27)[0]
        if len(k) and a+k[-1]>sum(best): best=(a,int(k[-1]))
    return np.vstack([A[:-best[0]],B[best[1]:]])
SKIP=('Granite Lake Road 3','Granite Lake Road 4')      # short links across a steep bank; the road joins just as well without
def main(src,out,near=26.):
    m=json.load(open(src+'/map.json')); E={e['link']:np.array(e['pts'],float) for e in m['easy']}; net=np.zeros((0,2)); lines=[]; used=set()
    def way(l):
        if l in E: used.add(l); return E[l]
        a,b=l.split('>'); used.add(b+'>'+a); return E[b+'>'+a][::-1]
    from scipy import ndimage as nd
    HH=K.load(src)[1]; half=(m['cells']-1)*m['step']/2; hgt=lambda P:nd.map_coordinates(HH,[(P[:,1]+half)/m['step'],(P[:,0]+half)/m['step']],order=1,mode='nearest')
    for r,(kind,name,links) in enumerate(ROADS):
        mine=[]; open_end=False      # does the last piece still go on at the end of its easy way?
        for l in links:
            P=smooth(even(way(l)),4); N=len(P); far=np.ones(N,bool); D_=np.full(N,1e9); hit=np.zeros((N,2)); y=hgt(P)
            if len(net):
                ny=hgt(net)
                for i in range(0,N,500):
                    d=np.hypot(P[i:i+500,None,0]-net[None,:,0],P[i:i+500,None,1]-net[None,:,1]); k=d.argmin(1); e=d[np.arange(len(k)),k]; D_[i:i+500]=e; hit[i:i+500]=net[k]; far[i:i+500]=(e>near)|((np.abs(y[i:i+500]-ny[k])>np.maximum(e*.3,2.5))&(e>14))
            far=nd.binary_closing(np.pad(far,8,mode='edge'),iterations=6)[8:-8] if far.any() else far
            i=0
            while i<N:
                if not far[i]: i+=1; continue
                j=i
                while j<N and far[j]: j+=1
                if (j-i)*4>70:
                    Q=P[i:j]; joined=False; long_=14
                    if open_end and i*4<60 and mine: joined=True; Q=P[:j]
                    elif i>0: a=max(i-long_,0); q=a+int(D_[a:i].argmin()); Q=np.vstack([hit[q],P[min(q+3,j-2):j]])
                    if j<N: b=min(j+long_,N); q=j+int(D_[j:b].argmin()); Q=np.vstack([Q[:-1],P[j:max(q-2,j)],hit[q]])
                    if joined: mine[-1]=smooth(even(unhook(mine[-1],Q)),6)
                    else: mine.append(even(Q))
                    open_end=j>=N; net=np.vstack([net,even(Q)])
                elif j>=N: open_end=False
                i=j
            if not far[-1]: open_end=False
        for q,Q in enumerate(mine): lines.append(dict(id='main%02d_%d'%(r,q+1),kind=kind,name=name if q==0 else '%s %d'%(name,q+1),points=[[round(float(x),1),round(float(z),1)] for x,z in thin(Q,2.)]))
    lines=[l for l in lines if l['name'] not in SKIP]
    for l in lines:      # an end that stops just short of another road goes on to it
        for e in (0,-1):
            p=np.array(l['points'][e]); best=(45.,None)
            for o in lines:
                if o is l: continue
                Q=even(np.array(o['points']),2.); d=np.hypot(*(Q-p).T); k=int(d.argmin())
                if d[k]<best[0]: best=(d[k],Q[k])
            if best[1] is not None and best[0]>7:
                new=[round(float(v),1) for v in best[1]]; u=p-np.array(l['points'][1 if e==0 else -2]); w=best[1]-p
                if u@w<-.2*np.hypot(*u)*np.hypot(*w): l['points'][e]=new      # it lies behind us: end there instead
                else: l['points'].insert(0 if e==0 else len(l['points']),new)
    json.dump(dict(format='hollow_ridge_roads',version=1,map=m['id'],lines=lines,crossings=[],places=[dict(type='Town',name='Town',x=m['town'][0],z=m['town'][1])],notes=[]),open(out,'w'),indent=0)
    print(len(lines),'roads',{k:round(sum(np.hypot(*np.diff(np.array(l['points']),axis=0).T).sum() for l in lines if l['kind']==k)/1000,1) for k in(H,D)},'km'); print('Easy ways left for trails:',[l for l in E if l not in used])
main(*sys.argv[1:3])
