"""Turns drawn side trails into finished trails on the big map: cut into the ground, with rocks, ledges, logs, mud, tire pits and fords, a grade, a name and pay.
Run:  python3 tools/bigtrails.py OUT_FOLDER DRAWING [DRAWING ...] [--fixes FIXES.json]
A DRAWING is hollow_ridge_roads.json from the game, or any text with a trail message in it (HRT1:...:END), or reports.json (see tools/trails_in.py).
OUT_FOLDER becomes a whole map folder: the ground files of the big map plus world.json, side.json, obstacles.json, rocks.bin and mud.bin (maps/README.md). Read OUT_FOLDER/trails_report.txt afterwards.
Then drive them:  gd.sh . 600 --bigtrails=drive --map=OUT_FOLDER --out=DRIVE.txt   and, where a truck needed help:
      python3 tools/bigtrails.py --ease OUT_FOLDER DRIVE.txt FIXES.json      makes those spots kinder. Build again with --fixes FIXES.json
The plain map (maps/bigcountry) is only read. The same drawing gives the same map. A new trail changes nothing on the others, except right where it meets them.
It only builds what was drawn: it adds no trails and moves no lines. What a note says wins. Sizes are the ones of the normal map, in data/side.json."""
import numpy as np, json, os, sys, zlib, re, tempfile
from scipy import ndimage as nd
from scipy.spatial import cKDTree
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import bigmap_core as C, bigmap_look as K, bigmap_roads as RD, bigtrails_plan as PL, trails_in
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); PLAIN=ROOT+'/maps/bigcountry'; MAIN=ROOT+'/maps/bigcountry_roads'
SIDE=json.load(open(ROOT+'/data/side.json')); O=SIDE['obstacles']; PT=SIDE['map']['pits']; GR=SIDE['map']['grade']; MUDS=SIDE['map']['mud']['deep']; TT=json.load(open(ROOT+'/data/obstacle_types.json'))['tires']; MONEY=json.load(open(ROOT+'/data/jobs/money.json')); FULL=.64
S=2.0; NOTE_REACH=25.0; QUIET=40.0; TOO_STEEP=.80; sm=lambda t: np.clip(t,0,1)**2*(3-2*np.clip(t,0,1))
SH=[dict(id=s['id'],verts=np.array(s['verts'],float).reshape(-1,3)/1000) for s in json.load(open(ROOT+'/data/rock_shapes.json'))['shapes']]; ID={s['id']:k for k,s in enumerate(SH)}
LOOKS=[('pine',.4),('pine',.7),('dead',.2),('old',.85),('birch',.05),('dead',.4),('pine',.55),('old',.7)]
# ---------- turning things
def unit(v): v=np.array(v,float); return v/np.linalg.norm(v)
def about(ax,a): ax=unit(ax); M=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+np.sin(a)*M+(1-np.cos(a))*M@M
def lean(n): c=np.cross([0,1,0],n); s=np.linalg.norm(c); return np.eye(3) if s<1e-6 else about(c,np.arctan2(s,n[1]))
def quat(M):
    w=np.sqrt(max(0,1+M[0,0]+M[1,1]+M[2,2]))/2; x=np.sqrt(max(0,1+M[0,0]-M[1,1]-M[2,2]))/2; y=np.sqrt(max(0,1-M[0,0]+M[1,1]-M[2,2]))/2; z=np.sqrt(max(0,1-M[0,0]-M[1,1]+M[2,2]))/2
    return [np.copysign(x,M[2,1]-M[1,2]),np.copysign(y,M[0,2]-M[2,0]),np.copysign(z,M[1,0]-M[0,1]),w]
def cloud(x,z,size,seed): return C.fbm(np.asarray(x,'f4')[None],np.asarray(z,'f4')[None],size,2,seed)[0]
# ---------- the map
class Map:
    def __init__(m,folder):
        m.info,m.H,m.W,m.surf=K.load(folder); m.H=m.H.astype(float); m.surf=m.surf.copy(); m.n=m.info['cells']; m.half=(m.n-1)*S/2; m.wn=m.info['water_cells']
    def h(m,x,z):
        x=np.clip((np.asarray(x,float)+m.half)/S,0,m.n-1.001); z=np.clip((np.asarray(z,float)+m.half)/S,0,m.n-1.001); i=x.astype(int); j=z.astype(int); a=x-i; b=z-j
        return (m.H[j,i]*(1-a)+m.H[j,i+1]*a)*(1-b)+(m.H[j+1,i]*(1-a)+m.H[j+1,i+1]*a)*b
    def cell(m,x,z): return np.clip(np.rint((np.asarray(z,float)+m.half)/S).astype(int),0,m.n-1),np.clip(np.rint((np.asarray(x,float)+m.half)/S).astype(int),0,m.n-1)
    def level(m,x,z): f=lambda v: np.clip(np.rint((np.asarray(v,float)+m.half)/4-.25).astype(int),0,m.wn-1); return m.W[f(z),f(x)]
    def up(m,x,z,r=.8): return unit([m.h(x-r,z)-m.h(x+r,z),2*r,m.h(x,z-r)-m.h(x,z+r)])
def mix(a,b,c): v=(a*374761393+b*668265263+c*974634777)&0x7fffffff; v=((v^(v>>13))*1274126177)&0x7fffffff; return v^(v>>16)
def trees_near(m,P,r):
    """The trees the game will grow within r of the points: the same sum as trees_in in scripts/big_world.gd. [x, z, thickness]"""
    T=5.6; i=np.floor(P/T).astype(np.int64); k=int(np.ceil(r/T))+1; o=np.stack(np.meshgrid(np.arange(-k,k+1),np.arange(-k,k+1)),-1).reshape(-1,2); q=np.unique((i[::2,None]+o[None]).reshape(-1,2),axis=0); i,j=q.T
    v=mix(i,j,5); x=(i+.5+((v&255)/255-.5)*.8)*T; z=(j+.5+(((v>>8)&255)/255-.5)*.8)*T; d=m.surf[m.cell(x,z)][:,1]; ok=(d>=12)&(((v>>16)&255)*.92<=d)&(np.maximum(abs(x),abs(z))<m.half-8); return np.c_[x,z,.24*(.75+((mix(j,i,11)>>8)&255)/255*.75)][ok]
# ---------- one trail
class Trail:
    def __init__(t,l,m):
        t.id=l['id']; t.kind=l['kind']; w=re.search(r'\s*\((easy|medium|difficult|extreme)\)\s*$',l['name'] or ''); t.want=0 if w is None else 1+('easy','medium','difficult','extreme').index(w[1]); t.name=l['name'] if w is None else l['name'][:w.start()]; t.by=l.get('by',''); t.P=RD.curve(l['points']); t.s=np.r_[0,np.cumsum(np.hypot(*np.diff(t.P,axis=0).T))]; t.len=float(t.s[-1]); t.m=m; t.half=RD.KIND[t.kind]['w']/2; t.y=m.h(*t.P.T); t.things=[]; t.say=[]; t.deepford=None; t.mud=[]; t.pits=[]
    def at(t,s): return np.array([np.interp(s,t.s,t.P[:,0]),np.interp(s,t.s,t.P[:,1])])
    def way(t,s): v=t.at(min(s+2.5,t.len))-t.at(max(s-2.5,0)); return v/max(np.linalg.norm(v),1e-6)
    def spot(t,s,u): v=t.way(s); return t.at(s)+np.array([-v[1],v[0]])*u      # u is metres to the right of the middle, seen along the trail
    def bend(t,s): a,b=t.way(s-6),t.way(s+6); return abs(np.arctan2(a[0]*b[1]-a[1]*b[0],a@b))
    def grade(t,s,r=3.0): return float(np.interp(s+r,t.s,t.y)-np.interp(s-r,t.s,t.y))/(2*r)
    def hill(t,s,half): return max(abs(t.grade(s+e)) for e in np.linspace(-half,half,5))
    def steepest(t,run=6): return float(np.abs((t.y[run:]-t.y[:-run])/(t.s[run:]-t.s[:-run])).max()) if len(t.y)>run else 0.
    def nearest(t,x,z): d=np.hypot(t.P[:,0]-x,t.P[:,1]-z); i=int(d.argmin()); return float(d[i]),float(t.s[i])
def region(m,x,z): return min(m.info['regions'],key=lambda r:np.hypot(r['at'][0]-x,r['at'][1]-z))['name']
# ---------- reading what was drawn
def gather(files):
    """Everything as one drawing, checked by tools/trails_in.py. A drawing that holds trails only gets the main roads added, or they would count as taken out."""
    base=json.load(open(MAIN+'/main_roads.json')); ids={l['id'] for l in base['lines']}; tmp=tempfile.mkdtemp(); use=[]
    for k,f in enumerate(files):
        try: d=json.load(open(f,encoding='utf-8'))
        except ValueError: d=None
        if isinstance(d,dict) and d.get('format')=='hollow_ridge_roads' and not any(l.get('id') in ids for l in d['lines']): d['lines']=base['lines']+d['lines']; f='%s/%d_%s'%(tmp,k,os.path.basename(f)); json.dump(d,open(f,'w'))
        use.append(f)
    trails_in.main(MAIN,tmp+'/all.json',*use); return json.load(open(tmp+'/all.json'))
def water(m,t):      # where it goes through water: [from, to, deepest], in points
    lv=m.level(*t.P.T); g=m.h(*t.P.T); w,c=nd.label(lv>g+.1); return [(int(q[0]),int(q[-1]),float((lv-g)[q].max())) for q in (np.where(w==i)[0] for i in range(1,c+1))]
# ---------- what goes where
def room(t,q,half,kind):
    """Can it lie here, as far as the ground of the trail goes? How good the place is (less is better), or None."""
    k=PL.KINDS[kind]
    if q-half<12 or q+half>t.len-12: return None
    g=t.hill(q,half); b=t.bend(q)
    if g>k['steep'] or b>k['bend'] or any(a-3<q+half and c+3>q-half for a,c,_ in t.wet): return None
    return (g*2-float(np.interp(q,t.s,t.damp))*2 if kind in PL.WET else g*1.2)+b*.7
def crossing(t,q,half,G):      # other trails, roads, places, or this trail itself coming back
    for e in np.arange(q-half,q+half+.1,2.0):
        p=t.at(e)
        if G.roads.query(p)[0]<9.5 or any(np.hypot(*(p-o))<18 for o in G.places): return True
        for j in G.lines.query_ball_point(p,7.5+(1.5 if t.half>2 else 0)):
            if G.who[j]!=t.id or abs(G.along[j]-e)>22: return True
    return False
def sized(kind,level):      # half its length, which grows with the grade for some
    if kind=='garden': return [0,5.5,7.5,10,12][level]
    if kind=='mudhole': return [0,7,8,9.5,10.5][level]
    if kind in('tirepit','logtrap','bridge'): return PT['long'][max(level,2)]/2+(6.5 if kind=='tirepit' else 2.5)
    return PL.KINDS[kind]['half']
def plan(t,G,notes):
    """Fills t.things: dict(key, kind, s, half, level, note). First the notes, then the rest. It looks at other trails only to stay off a crossing."""
    q=t.steepest(); steep=next((i for i in (1,2,3,4) if q<=GR[i]*1.085),4); R=PL.rng(t.id,'grade'); rough=t.region in('Granite High Country','Red Rock Canyons','The Hollows','North Ridge','Rattlesnake Mesa'); t.steep=q; ask=0; ban=set(); quiet=[]; todo=[]; got=t.things
    ask=t.want      # the name ends with (easy), (medium), (difficult) or (extreme)
    for n in notes:
        r=n['read']; ask=max(ask,r['grade'])
        if r['quiet']: quiet.append((0,t.len) if r['all'] else (n['s']-QUIET,n['s']+QUIET))
        ban|=set(r['ban']); todo+=[(n,k,many,lv) for k,many,lv in r['things']]
    dice=R.random(2); base=max(steep,ask) if ask else max(steep,min(steep+int(dice[0]<(.55 if rough else .38))+int(dice[1]<.12),3)); t.base=base
    if ask and ask<steep: t.say.append('You asked for %s, but the hill is too steep for that, so it is graded %s.'%(PL.GRADE[ask].lower(),PL.GRADE[steep]))
    full=lambda q,half: any(abs(q-o['s'])<half+o['half']+1.5 for o in got)
    def put(kind,level,n,key,s,span):
        half=sized(kind,level); pit=kind in('tirepit','mudhole','splash','logtrap','bridge')
        for relax in (0,1,2):      # a note wins: if the ground does not suit it, take the best place there is and make it smaller
            best=None
            for e in np.arange(max(s-span,12+half),min(s+span,t.len-12-half)+.1,1.5):
                if full(e,half) or crossing(t,e,half,G): continue
                if relax: g=t.hill(e,half); c=None if pit and g>(.13,.22)[relax-1] or any(a-2<e+half and b+2>e-half for a,b,_ in t.wet) else g*2
                else: c=room(t,e,half,kind)
                if c is not None and (best is None or c+abs(e-s)*.045<best[0]): best=(c+abs(e-s)*.045,float(e))
            if best: got.append(dict(key=key,kind=kind,s=round(best[1],1),half=half,level=level,note=n,slope=t.hill(best[1],half),small=relax>0,off=abs(best[1]-s))); return True
        return False
    for i,(n,kind,many,lv) in enumerate(todo):
        if kind=='ford':
            w=[a for a in t.wet if a[0]-30<n['s']<a[1]+30]
            if w: t.deepford=(w[0],lv or 2)
            elif put('splash',min(lv or base,4),n,'n%x.%d.0'%(PL.seed(n['x'],n['z'],n['text'])%0xffffff,i),n['s'],16.): pass
            else: n['why']='there is no water on the map there, and no flat room for a muddy one'
            continue
        level=max(lv or max(base,2),PL.KINDS[kind]['low']) if lv!=1 or PL.KINDS[kind]['low']>1 else 1; hits=0
        if kind=='mud' and lv==3 and base<3: level=2      # "Deep mud here" does not turn an easy trail into a hard one
        if kind=='garden' and lv==1: kind='pebbles'; level=1
        if n['read']['all']: at=[(a,18.) for a in np.arange(24,t.len-20,46)][:14]
        else: at=[(n['s']+(j-(many-1)/2)*(2*sized(kind,level)+4),16.) for j in range(many)]
        for j,(a,span) in enumerate(at): hits+=put(kind,level,n,'n%x.%d.%d'%(PL.seed(n['x'],n['z'],n['text'])%0xffffff,i,j),a,span)
        if hits<len(at) and not (hits and n['read']['all']): n['why']=('there was only room for %d of %d'%(hits,len(at)) if hits else 'there is no room for it there')+' (too close to an end, a road, a crossing or water, or too steep)'
    t.stars=max([base]+[o['level'] for o in got]+([min(t.deepford[1],3)] if t.deepford else []))
    # the rest of the trail, in stretches. Which kind goes in which stretch comes from the ground there and the trail's own dice, so other trails never change it
    R=PL.rng(t.id,'way'); s=15.0; k=0; used={}; last=[]; auto=[]; mine=list(got)
    for o in mine: used[o['kind']]=used.get(o['kind'],0)+1
    while s<t.len-20:
        every=O['every'][base]; long=every*R.uniform(.8,1.25)+R.uniform(0,8); mid=s+long/2; close=[o['kind'] for o in mine if abs(o['s']-mid)<long]; g=t.ground(mid); fit={}; r,pick,hold=R.random(3)
        for kind,d in PL.KINDS.items():
            if kind in('ford','splash') or kind in ban or kind in last[-2:] or kind in close or d['low']>base or d.get('most',4)<base: continue
            half=sized(kind,base)
            if any(room(t,e,half,kind) is not None for e in np.arange(s+half,max(s+long-half,s+half+.1),3.0)): fit[kind]=float(np.dot(d['fit'],g))*(1.5 if kind in PL.WET and np.interp(mid,t.s,t.damp)>.4 else 1)/(1+1.3*used.get(kind,0))
        if fit and sum(fit.values())>.05:
            names=sorted(fit); w=np.array([fit[a]**1.3 for a in names]); kind=names[min(int(np.searchsorted(np.cumsum(w/w.sum()),pick)),len(names)-1)]; half=sized(kind,base); last.append(kind); used[kind]=used.get(kind,0)+1; best=None
            for e in np.arange(s+half,max(s+long-half,s+half+.1),1.5):
                c=room(t,e,half,kind)
                if c is None or full(e,half) or any(a-half<e<b+half for a,b in quiet) or crossing(t,e,half,G): continue
                c+=abs(e-(s+long*r))*.012
                if best is None or c<best[0]: best=(c,float(e))
            if best and hold>.06: got.append(dict(key='a%d'%k,kind=kind,s=round(best[1],1),half=half,level=base,note=None,slope=t.hill(best[1],half),small=False,off=0))
        s+=long; k+=1
# ---------- shaping the ground for mud and pits
def cells_near(m,P,reach):
    """The map's cells near a line: (row, column), how far, how far along, x, z, and how long the line is."""
    P=np.atleast_2d(P); lo=np.floor((P.min(0)-reach+m.half)/S).astype(int).clip(0,m.n-1); hi=np.ceil((P.max(0)+reach+m.half)/S).astype(int).clip(0,m.n-1); s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; q=np.arange(0,s[-1]+.01,.5); tr=cKDTree(np.c_[np.interp(q,s,P[:,0]),np.interp(q,s,P[:,1])]); jj,ii=np.meshgrid(np.arange(lo[1],hi[1]+1),np.arange(lo[0],hi[0]+1),indexing='ij'); x=ii*S-m.half; z=jj*S-m.half
    d,i=tr.query(np.c_[x.ravel(),z.ravel()],distance_upper_bound=reach); a=d<reach; return (jj.ravel()[a],ii.ravel()[a]),d[a],q[i[a]],x.ravel()[a],z.ravel()[a],q[-1]
def level(m,t,s,L,r,G):
    """Makes the ground flat for a puddle, all around it, because soup stands as high as its lowest edge. False when the hill is too much for that."""
    line=np.array([t.at(q) for q in np.arange(s-L/2,s+L/2+.01,1.0)]); c,d,_,x,z,_=cells_near(m,line,r+5.5); y=float(np.median(m.h(*line.T))); p=np.c_[x,z]; near=d<r+2.9
    if np.abs(m.H[c][near]-y).max()>1.0 or (m.level(x,z)[near]>-900).any() or G.roads.query(p[near])[0].min()<6.5: return False
    j=[i for i,w in enumerate(G.who) if w!=t.id]; other=cKDTree(G.lines.data[j]).query(p)[0] if j else np.full(len(p),99.)
    if other[near].min()<3.5: return False
    w=sm((r+5.5-d)/2.6)*sm((other-3.)/1.5)*sm((G.roads.query(p)[0]-5.5)/1.5); m.H[c]+=(y-m.H[c])*w; return True
def shape(t,o,G):
    """Mud patches, mud holes and pits. The hard ground goes down by as much as there is mud, so the top stays where it was."""
    m=t.m; n=o['level']; R=PL.rng(t.id,o['key'],'dig'); f=G.fix(t,o); s=o['s']; kind=o['kind']; soft=float(np.clip(1.25-o['slope']*2.6,.35,1)); wide=t.half-2; way=t.way(s); mid=t.at(s); line=lambda L: np.array([t.at(q) for q in np.arange(s-L/2,s+L/2+.01,1.0)])
    def ask(k,L,r):      # what kind of mud the game should put here: mud_kinds in maps/README.md
        q=line(L); a=[q[0],q[len(q)//2],q[-1]]; e=lambda p: [round(float(v),1) for v in p]; G.kinds+=[dict(kind=k,at=e(a[i]),to=e(a[i+1]),r=round(r,1)) for i in (0,1)]
    if kind in('mudhole','splash'):
        L=2*o['half']-(7 if kind=='mudhole' else 4); r=(5.0 if kind=='mudhole' else 5.8)+wide; k='muddy_water' if kind=='splash' else 'puddle' if n<4 else 'puddle_thick'; dp=([0,.2,.25,.3,.34] if kind=='splash' else [0,.3,.4,.48,.56])[n]*R.uniform(.92,1.08)*f
        if level(m,t,s,L,r,G):      # these bring their own water
            c,d,q,x,z,ln=cells_near(m,line(L),6.0+wide); G.mud[c]=np.maximum(G.mud[c],dp*sm((3.1+(kind=='splash')*.8+wide-d+cloud(x,z,9,43)*.4)/(1.4-(kind=='splash')*.4))*sm(np.minimum(q,ln-q)/3.0+(.15 if kind=='mudhole' else .5))); o['size']=dict(long=round(L),deep=dp); o['name']=k; ask(k,L,r); t.mud.append([round(s-L/2,1),round(s+L/2,1),round(dp,2)]); return
    if kind=='mud':
        L=R.uniform(10,15.5); dp=MUDS[n]*R.uniform(.8,1.1)*f*soft; dice=R.random()
        if n>=3 and o['slope']<.12 and (o['note'] or dice<.45): dp=[0,0,0,.49,.58][n]*R.uniform(.93,1.07)*f; o['name']='sticky'; ask('sticky',L,5.0+wide)      # never sticky_hard by itself: a stock truck does not get out
        c,d,q,x,z,ln=cells_near(m,line(L),6.0+wide); G.mud[c]=np.maximum(G.mud[c],dp*sm((2.95+wide-d+cloud(x,z,9,41)*.6)/1.5)*sm(np.minimum(q,ln-q)/3.5+.12)); o['size']=dict(long=round(L),deep=dp); t.mud.append([round(s-L/2,1),round(s+L/2,1),round(dp,2)])
    elif kind in('mudhole','splash','tirepit'):
        pit=kind=='tirepit'; L=PT['long'][n] if pit else 2*o['half']-9; drop=(PT['drop'][n] if pit else [0,.22,.36,.5,.62][n]*R.uniform(.9,1.1))*f; ramp=4.4 if pit else 5.; c,d,q,x,z,ln=cells_near(m,np.array([mid+way*e for e in np.arange(-L/2-7,L/2+7.1,1.0)]),6.0+wide); r=np.c_[x,z]-mid; along=r@way; u=np.abs(r@np.array([-way[1],way[0]]))
        tilt=np.clip((t.grade(s,L/2)*along).clip(-.6,.6),-drop*.7,None); G.hole[c]=np.maximum(G.hole[c],(drop+tilt)*sm((along+L/2+ramp)/ramp)*sm((L/2+5.6-along)/5.6)*sm((4.4+wide-u)/2.2)); mud=[0,0,.12,.15,.19][n] if pit else [0,.1,.2,.3,.4][n]*f; G.mud[c]=np.maximum(G.mud[c],mud*sm((3.0+wide-u)/1.2)*sm((L/2+.6-np.abs(along))/1.2)); o['size']=dict(long=round(L),deep=drop+mud); o['pool']=(mid,way,L,PT['water'][n] if pit else [0,.12,.2,.28,.36][n]*(.5+f*.5),pit)
        (t.pits if pit else t.mud).append([kind,round(s,1),L,round(float(drop),3)] if pit else [round(s-L/2,1),round(s+L/2,1),round(float(drop+mud),2)])
    elif kind in('logtrap','bridge'):
        L=PT['long'][n]; dp=PT['deep'][n]*R.uniform(.92,1.)*f; c,d,q,x,z,ln=cells_near(m,line(L),6.0); along=(np.c_[x,z]-mid)@way; G.mud[c]=np.maximum(G.mud[c],dp*sm((2.85+wide-d)/1.5)*sm((L/2-np.abs(along)+.9)/1.5)); o['size']=dict(long=round(L),deep=dp); t.pits.append([kind,round(s,1),L,round(float(dp),3)])
# ---------- putting things down. The same recipes as tools/sideobs.py, for a map of any size
class Build:
    def __init__(b,G,m): b.G=G; b.m=m; b.rocks=[]; b.fixed=[]; b.tires=[]; b.loose=[]; b.stones=[]
    def rock(b,kind,x,z,high,wide,yaw=None,deep=.5,tilt=.12,flat=0.0,long=None):
        """One rock, its top `high` above the ground, `wide` half across, with `deep` of its height in the ground. flat 0 lies along the slope, 1 lies level."""
        R=b.R; k=ID[kind]; V=SH[k]['verts']; H=b.m.h; yaw=R.uniform(0,2*np.pi) if yaw is None else yaw; n=unit(b.m.up(x,z,max(wide,.8))*(1-flat)+np.array([0,1,0])*flat); M=lean(n)@about([0,1,0],yaw)@about([R.uniform(-1,1),0,R.uniform(-1,1.0)],R.uniform(-tilt,tilt) if tilt else 0)
        ext=V.max(0)-V.min(0); sx=wide/(ext[0]/2)*R.uniform(.93,1.07); sz=(long or wide)/(ext[2]/2)*R.uniform(.93,1.07); g=float(H(x,z)); sy=high/(1-deep)/ext[1]; low=V[:,1]<.15*V[:,1].max()
        for _ in range(12):      # its widest part must be in the ground all around, or it would look like it floats
            v=(V*[sx,sy,sz])@M.T; y=g+(high-(v@n).max())/n[1]; p=v+[x,y,z]; r2=np.hypot(v[low][:,0],v[low][:,2]); edge=r2>.75*r2.max(); rim=p[low]; over=(rim[edge][:,1]-H(rim[edge][:,0],rim[edge][:,2])).max() if edge.any() else 0
            if over<.03: break
            sy*=1.12
        y-=max(0,(p[:,1]-H(p[:,0],p[:,2])).min()+.08); b.rocks.append([k]+[round(float(q),3) for q in (x,y,z)]+[round(float(q),4) for q in quat(M)]+[round(float(q),3) for q in (sx,sy,sz)])
    def one(b,*names): return str(b.R.choice(names))
    def wall(b,s,w,tall=1.0,close=1.55):      # a big one beside the trail. It never narrows any trail or road
        t=b.t; R=b.R; wide=R.uniform(.55,1.15); x,z=t.spot(s,w*(close+t.half-2+wide*.92)); kind=b.one('boulder_a','boulder_b','boulder_c','block_a','block_b','shard'); high=wide*R.uniform(.65,1.1)*tall
        if b.G.lines.query((x,z))[0]<wide*.86+1.42 or b.G.roads.query((x,z))[0]<wide+5.5 or b.tt.query((x,z))[0]<wide*.7+.4 or b.m.level(x,z)>b.m.h(x,z)+.4: return
        b.rock(kind,x,z,high,wide,deep=.4,tilt=.2)
    def lay(b,c,yaw,length,radius,sink,up=0.,free=.8,**d):
        """A fixed log with its middle at c, sunk a share of its thickness into the ground. None where the ground is too bumpy for it."""
        H=b.m.h; v=np.array([np.sin(yaw),np.cos(yaw)]); q=np.linspace(-length/2,length/2,25); g=H(c[0]+v[0]*q,c[1]+v[1]*q); m,k=np.polyfit(q,g,1); off=g-(m*q+k); lift=np.quantile(-off,.8)
        if np.ptp(off)>radius*2.2+.25+free: return None
        mid=np.abs(q)<2.6; y=k+radius*(1-2*sink)-max(0,lift-.03); y+=np.clip((k+off[mid]).max()-(y+radius*.35),0,.16)+up; return b.beam(c,y,yaw,length,radius,m,**d)
    def beam(b,c,y,yaw,length,radius,tilt=0.0,**d): v=np.array([np.sin(yaw),np.cos(yaw)]); z=unit([v[0],tilt,v[1]]); x=unit(np.cross([0,1,0],z)); return b.pole((c[0],y,c[1]),np.c_[x,np.cross(z,x),z],length,radius,**d)
    def pole(b,p,M,length,radius,**d):
        e=dict(pos=[round(float(q),3) for q in p],rot=[round(float(q),4) for q in quat(M)],length=round(float(length),2),radius=round(float(radius),3),seed=int(b.R.integers(1,9999)),taper=.95,bend=.02,look=b.one('old','dead','pine'),moss=.3,stubs=0,ends=['cut','cut']); e.update(d); b.fixed.append(e); return e
    def across(b,s): v=b.t.way(s); return np.arctan2(-v[1],v[0])
    def plane(b,s,L): t=b.t; a,c=t.at(s-L/2-2.4),t.at(s+L/2+2.4); return lambda q: float(np.interp(q,[s-L/2-2.4,s+L/2+2.4],[b.m.h(*a),b.m.h(*c)]))
    # ---------- each of these gets the middle s, how big (k, 1 is full size), and its grade n
    def pebbles(b,s,k,n,o): b.garden(s,k,1,o)
    def garden(b,s,k,n,o):
        R=b.R; t=b.t; L=o['half']-.6; lo,hi=O['garden']['low'][n],O['garden']['high'][n]; hard=R.choice([-1,1]); swap=R.uniform(-L/2,L/2) if n>2 else 99; w=t.half-.25
        for q in np.arange(-L,L+.1,.95):
            for u in np.arange(-w,w+.05,.86):
                if R.random()>.74+.05*n: continue
                q2=q+R.uniform(-.35,.35); u2=u+R.uniform(-.3,.3); side=hard*(1 if q2<swap else -1); a=np.clip((u2*side+.35)/1.0,0,1); fade=np.clip((L+.7-abs(q2))/2.4,.4,1); h=(lo*(1-a)+hi*a)*fade*k*R.uniform(.7,1.08)      # one side is always kinder, and on hard trails it changes over halfway
                wide=np.clip(h*R.uniform(1.3,2.2)+.13,.22,.75); x,z=t.spot(s+q2,u2); b.rock(b.one('boulder_a','boulder_b','boulder_c','egg','block_a','slab_a','slab_b','wedge'),x,z,max(h,.04),wide)
        for q in np.arange(-L,L+.1,1.9):
            for w in (-1,1):
                if R.random()<.3+.13*n: b.wall(s+q+R.uniform(-.5,.5),w)
    def boulder(b,s,k,n,o):      # a few round backs that grow out of the ground. Over them with one wheel, or around on the free side
        R=b.R; t=b.t; many=[0,2,2,3,3][n]; side=R.choice([-1,1]); high=[0,.13,.24,.37,.5][n]*k
        for i in range(many):
            q=(i-(many-1)/2)*R.uniform(3.4,4.3); u=side*R.uniform(.55,1.05)*(1 if t.half<2.5 else 1.5); wide=R.uniform(.7,.98); x,z=t.spot(s+q,u); b.rock(b.one('egg','boulder_a','boulder_b','slab_b'),x,z,high*R.uniform(.85,1.08),wide,deep=.55,long=wide*R.uniform(1.0,1.35)); b.wall(s+q+R.uniform(-1,1),side,.9,1.9); side*=-1 if R.random()<.8 else 1
        for _ in range(5): x,z=t.spot(s+R.uniform(-5,5),R.uniform(-1.6,1.6)); w=R.uniform(.16,.3); b.rock('boulder_a',x,z,w*.35,w)
    def ledge(b,s,k,n,o,high=None):
        R=b.R; t=b.t; h=(high or O['ledge'][n])*k; w=t.way(s); yaw=np.arctan2(-w[1],w[0])+np.pi/2; hard=R.choice([-1,1]); m=t.half-.65
        for u in np.linspace(-m,m,3 if t.half<2.5 else 5): e=.72 if u*hard<-.5 else 1.0; x,z=t.spot(s+R.uniform(-.12,.12),u); b.rock(b.one('block_a','slab_a','slab_b'),x,z,h*e*R.uniform(.92,1.03),.72,yaw=yaw+R.uniform(-.09,.09),long=R.uniform(.9,1.2),deep=.42,tilt=.03,flat=.35)
        for v in (-1,1): b.wall(s+R.uniform(-.4,.4),v,1.1,1.75)
        up=1 if t.grade(s)>=0 else -1
        for _ in range(3): x,z=t.spot(s-up*R.uniform(1.3,2.0),R.uniform(-1.4,1.4)); w2=R.uniform(.14,.26); b.rock('boulder_a',x,z,w2*.4,w2)
    def ledges(b,s,k,n,o): [b.ledge(s+q,k,n,o,O['ledge'][n]*e) for q,e in ((-4.6,.6),(0,.8),(4.6,1.0))]
    def gully(b,s,k,n,o):      # a V of sloping rock: a wheel on each side
        R=b.R; t=b.t; h=O['gully'][n]*k
        for q in np.arange(-4,4.1,1.15):
            f=np.clip((4.9-abs(q))/2.2,.35,1)
            for w in (-1,1): x,z=t.spot(s+q+R.uniform(-.25,.25),w*R.uniform(1.15,1.45)); b.rock(b.one('egg','boulder_b','slab_b','wedge'),x,z,h*f*R.uniform(.75,1.05),R.uniform(.55,.78)); b.wall(s+q,w,.9,1.95)
            if R.random()<.5: x,z=t.spot(s+q,R.uniform(-.4,.4)); b.rock('boulder_a',x,z,min(.1,h*.3),R.uniform(.18,.3))
    def squeeze(b,s,k,n,o):      # two boulders with just enough room
        R=b.R; t=b.t; g=O['gap'][n]/2+(1-min(k,1))*.3
        for w in (-1,1):
            wide=R.uniform(.8,1.2); x,z=t.spot(s+R.uniform(-.3,.3),w*(g+wide*1.02)); b.rock(b.one('boulder_a','boulder_b','block_b','shard'),x,z,R.uniform(1.0,1.9),wide,deep=.36,tilt=.12)
            if t.half>2.5: x,z=t.spot(s+R.uniform(-.4,.4),w*(g+wide*2+.75)); b.rock(b.one('boulder_a','boulder_c'),x,z,R.uniform(.8,1.2),.8,deep=.36)      # on a wide hill climb nobody should slip past
            for q in (-2.4,2.3):
                if R.random()<.7: b.wall(s+q,w,.7,1.9)
        for _ in range(4+n): x,z=t.spot(s+R.uniform(-3,3),R.uniform(-1.2,1.2)); w2=R.uniform(.16,.32); b.rock(b.one('boulder_a','egg','slab_a'),x,z,R.uniform(.04,.05+.04*n)*k,w2)
    def jumble(b,s,k,n,o):      # a few big ones right in the way: pick a line
        R=b.R; t=b.t
        for q,u in ((-4.2,.75),(-1.6,-.8),(1.1,.7),(3.8,-.65)):
            u*=R.choice([1,1,1,.4]); wide=R.uniform(.62,.85); x,z=t.spot(s+q,u); b.rock(b.one('egg','boulder_a','boulder_b','slab_b'),x,z,O['garden']['high'][n]*1.12*k*R.uniform(.85,1.05),wide,deep=.45)
        for q in (-4,-1.5,1.5,4):
            for w in (-1,1): b.wall(s+q,w,1.0,1.7)
        for _ in range(12): x,z=t.spot(s+R.uniform(-5.4,5.4),R.uniform(-1.5,1.5)); w2=R.uniform(.18,.34); b.rock(b.one('boulder_a','egg','block_a'),x,z,R.uniform(.05,.12)*k,w2)
    def log(b,s,k,n,o):
        R=b.R; t=b.t; w=t.half*2-4
        for i in range(14):
            L=R.uniform(4.2,6.0)*(1 if i<8 else .8)+w; look,moss=LOOKS[R.integers(0,len(LOOKS))]; yaw=b.across(s)+R.uniform(-.22,.22)+np.pi*R.integers(0,2); c=t.spot(s,R.uniform(-.4,.4)); rad=O['log'][n]*R.uniform(.9,1.05)*k; ends=[b.one('root','broken','cut'),'broken']; p=np.array(c)+np.array([np.sin(yaw),np.cos(yaw)])*np.linspace(-L/2,L/2,12)[:,None]
            if (b.tt.query(p)[0].min()>.8 or i>9) and b.lay(c,yaw,L,rad,.2,look=look,moss=moss,ends=ends,stubs=2,free=0 if i<9 else .8,taper=.84,bend=.05): return
    def logwall(b,s,k,n,o):      # one thick log with smaller ones before and behind as steps. On one side an axe took some off the top: the kinder way over
        R=b.R; t=b.t; r=[0,.11,.16,.23,.30][n]*k; w=t.half*2+.9; side=R.choice([-1,1]); yaw=b.across(s)+R.uniform(-.06,.06); look,moss=LOOKS[R.integers(0,len(LOOKS))]; q=0.; low=r
        b.lay(t.spot(s,0),yaw,w,r,.1,look=look,moss=moss,stubs=2,taper=.96,bend=.0,ends=['root','cut'] if R.random()<.5 else ['cut','cut'],notch=[round(float(v),2) for v in sorted((side*(t.half-1.6),side*(t.half-.25)))]+[.68])
        for f in (.66,.38):      # each one touches the one before
            q+=low+r*f; low=r*f
            for e in (-1,1): b.lay(t.spot(s+e*q*.93,R.uniform(-.12,.12)),yaw+R.uniform(-.03,.03)+np.pi*R.integers(0,2),w-R.uniform(.5,.9),r*f,.12,look=b.one('dead','pine','old',look),moss=moss,stubs=0,taper=.95,bend=.0)
        for e in (-1,1): x,z=t.spot(s+R.uniform(-.2,.2),e*(w/2+.3)); b.rock(b.one('boulder_a','block_a','boulder_c'),x,z,r*2+.14,R.uniform(.45,.65),deep=.35)      # they hold it in place
    def poles(b,s,k,n,o):
        R=b.R; t=b.t
        for q in np.arange(-3,3.1,.68): b.lay(t.spot(s+q,R.uniform(-.15,.15)),b.across(s+q)+R.uniform(-.05,.05),R.uniform(3.2,3.9)+t.half*2-4,R.uniform(.09,.13)*k,.34,look=b.one('pine','dead','birch'),moss=.4,taper=.84)
    def tire(b,kind,x,y,z,M,loose=False): (b.loose if loose else b.tires).append([kind]+[round(float(v),3) for v in (x,y,z)]+[round(float(v),4) for v in quat(M)])
    def frame(b,s,tilt=0.0): R=b.R; w=b.t.way(s); z=np.array([w[0],0,w[1]]); x=np.cross([0,1,0],z); return np.c_[x,[0,1,0],z]@about([0,1,0],R.uniform(-tilt,tilt))@about([0,0,1],R.uniform(-tilt,tilt)*.7)
    def tires_(b,s,k,n,o):      # rows of big tires standing half in the ground
        R=b.R; t=b.t; hi=[0,.22,.34,.5,.64][n]*max(k,.5); kind='tractor' if n<4 else 'loader'; T_=TT[kind]; rows=[0,3,4,5,5][n]
        for r in range(rows):
            q=s+(r-(rows-1)/2)*(1.55+.1*n); off=(r%2)*.42
            for i in range(-3,5):
                u=(i-.5)*(T_['width']+.38)+off-.2
                if abs(u)>t.half-.25: continue
                x,z=t.spot(q+R.uniform(-.12,.12),u); kd='mudder' if R.random()<.25 and n<4 else kind; b.tire(kd,x,float(b.m.h(x,z))+hi*R.uniform(.82,1.08)-TT[kd]['radius'],z,b.frame(q,.12))
        for w in (-1,1): b.wall(s+w*rows*.8,w,.8,2.1)
    def twister(b,s,k,n,o):      # heaps left and right in turn, half a wheelbase apart: one wheel up, one wheel down
        R=b.R; t=b.t; h=[0,.16,.28,.42,.56][n]*max(k,.5)
        for r,q in enumerate(np.arange(-4.4,4.5,1.47)):
            u=(1 if r%2 else -1)*.92; x,z=t.spot(s+q,u); g=float(b.m.h(x,z)); rad=min(h*.62,.3); yaw=b.across(s+q)+R.uniform(-.08,.08)
            for e in (-rad*1.02,rad*1.02): b.beam(t.spot(s+q+e,u),g+h*.42-rad*.1,yaw,1.6,rad,look='old')
            if h>.3: b.beam((x,z),g+h-rad*.8,yaw,1.5,rad*.8,look='dead')
    def logtrap(b,s,k,n,o):      # logs lying across in deep mud: a wheel drops between them and has to climb out again
        R=b.R; t=b.t; L=PT['long'][n]; dp=o['size']['deep']; top=b.plane(s,L); gap=[0,0,1.25,1.42,1.6][n]; m=int(L/gap)+1; w=t.half*2-4
        for r in range(m):
            q=s+(r-(m-1)/2)*gap+R.uniform(-.1,.1); rad=float(np.clip((dp+[0,0,.02,.07,.13][n]*R.uniform(.3,1.4))/2,.12,.36)); y=top(q)-dp+rad+max(0,dp-2*rad)*.6; b.beam(t.spot(q,R.uniform(-.12,.12)),y,b.across(q)+R.uniform(-.13,.13)*(1+.4*n),R.uniform(3.7,4.3)+w,rad,R.uniform(-.03,.03))
        for q in (-L/2-.45,L/2+.45): b.beam(t.spot(s+q,0),top(s+q),b.across(s+q),4.3+w,.15)      # the edge of the pit
    def bridge(b,s,k,n,o):      # two rails of logs over the mud. Stay on them
        R=b.R; t=b.t; L=PT['long'][n]; top=b.plane(s,L); w=t.way(s); yaw=np.arctan2(w[0],w[1]); wide=3 if n<4 else 2; rad=.17; run=L+1.9; tilt=(top(s+run/2)-top(s-run/2))/run
        for side in (-1,1):
            for i in range(wide): c=t.at(s)+np.array([-w[1],w[0]])*(side*.88+(i-(wide-1)/2)*rad*2.02); b.beam(c,top(s)+.13-rad+(i%2)*.015,yaw+np.pi*(i%2),run*R.uniform(.97,1.0),rad*R.uniform(.96,1.03),tilt*(1 if i%2==0 else -1))
        for q in (-L*.27,L*.27): b.beam(t.spot(s+q,0),top(s+q)-.36,b.across(s+q),3.4,.15)      # what they rest on
    def tirepit(b,s,k,n,o):      # a hole boxed in by logs with loose tires thrown in. They roll, tip and get under the belly. The far end is the gentle way out
        R=b.R; t=b.t; H=b.m.h; L=PT['long'][n]; dp=o['size']['deep']; w=t.way(s); yaw=np.arctan2(w[0],w[1]); nrm=np.array([-w[1],w[0]]); c0=t.at(s); bed=min(float(H(*(c0+w*e))) for e in np.arange(-L*.3,L*.31,1.0)); rad=.2; far=2.55+t.half-2
        for side in (-1,1):      # the walls
            for lv in range(int(np.ceil((dp+.1)/(rad*1.75)))+1):
                for half in (-1,1): b.beam(c0+nrm*side*(far+lv*.07)+w*half*(L/4+.9),bed+.08+rad+lv*rad*1.78,yaw+R.uniform(-.015,.015)+np.pi*(lv%2),L/2+1.7,rad*R.uniform(.92,1.05))
        for q,r,down in ((-L/2-4.5,.17,.12),(L/2+5.6,.17,.12),(-L/2-1.0,.16,.12),(-L/2-2.8,.16,.12),(L/2+1.2,.15,.125),(L/2+3.4,.15,.125)): b.beam(c0+w*q,float(H(*(c0+w*q)))-down,yaw+np.pi/2,4.4+t.half*2-4,r)      # the edges, and something to climb on
        done=[]; many=int([0,0,17,24,32][n]*min(k,1))
        for _ in range(4000):
            if len(done)>=many: break
            q=R.uniform(-L/2+.7,L/2-.7); u=R.uniform(-1.6,1.6); kd=str(R.choice(['tractor','mudder','car','loader'],p=[.46,.28,.12,.14] if n>2 else [.38,.42,.2,0])); T_=TT[kd]; lay_=sum(1 for e in done if np.hypot(q-e[0],u-e[1])<(e[2]+T_['radius'])*.8)
            if lay_>2 or abs(u)+T_['radius']>2.2: continue
            stand=R.random()<.2; y=bed+[0,0,.1,.13,.16][n]+lay_*.5+(T_['radius'] if stand else T_['width']/2); M=b.frame(s+q,1.2)@(about([0,0,1],R.uniform(-.2,.2)) if stand else about([0,0,1],np.pi/2+R.uniform(-.15,.15))); x,z=c0+w*q+nrm*u; b.tire(kd,x,y,z,M,True); done.append((q,u,T_['radius']))
    def mud(b,s,k,n,o): pass
    def splash(b,s,k,n,o): pass
    def mudhole(b,s,k,n,o):
        for _ in range(3): b.wall(s+b.R.uniform(-5,5),b.R.choice([-1,1]),.7,2.3)
    def ford(b,s,k,n,o):      # stones in the water, bigger on the harder ones
        R=b.R; t=b.t; a,c=o['half']-1,.03+.055*n
        for q in np.arange(-a,a+.1,1.15):
            for u in np.arange(-1.7,1.8,1.1):
                if R.random()<.55: x,z=t.spot(s+q+R.uniform(-.3,.3),u+R.uniform(-.3,.3)); h=c*R.uniform(.5,1.1)*k; b.rock(b.one('egg','boulder_a','boulder_b'),x,z,h,h*1.6+.16)
    def deck(b,w):
        """A bridge of logs over deep water: decking on cross beams, on legs that stand on the bottom."""
        t=b.t; s0=t.nearest(w['a'][0],w['a'][2])[1]-1.4; s1=t.nearest(w['b'][0],w['b'][2])[1]+1.4; top=w['a'][1]+.02; r=.18; cut=np.linspace(s0,s1,int(np.ceil((s1-s0)/6.5))+1); wide=t.half*2; m=int(wide/(r*2.02))
        for a,c in zip(cut[:-1],cut[1:]):
            A,B=t.at(a),t.at(c); v=(B-A)/np.hypot(*(B-A)); nr=np.array([-v[1],v[0]]); yaw=np.arctan2(v[0],v[1])
            for i in range(m): b.beam((A+B)/2+nr*(i-(m-1)/2)*r*2.02,top-r+(i%2)*.01,yaw+np.pi*(i%2),c-a+.35,r*b.R.uniform(.98,1.02))
            for side in (-1,1): b.beam((A+B)/2+nr*side*(wide/2+.06),top+.13,yaw,c-a+.2,.15,look='old')
        for c in cut[1:-1]:
            b.beam(t.at(c),top-r*2-.17,b.across(c),wide+.7,.18)
            for side in (-1,1): p=t.spot(c,side*(wide/2-.35)); g=float(b.m.h(*p))-.5; h=top-r*2-.3-g; b.pole((p[0],g+h/2,p[1]),np.array([[1.,0,0],[0,0,1.],[0,-1.,0]]),h,.17)
        t.y[(t.s>s0)&(t.s<s1)]=top
    def edges(b):      # stones along the trail, where the hill was cut. Every spot has its own dice
        t=b.t
        for q in np.arange(8,t.len-8,3.0):
            b.R=R=PL.rng(t.id,'edge',int(q)); w=R.choice([-1,1]); go,few,a,c=R.random(4); stony=float(np.dot([.7,.6,1.7,.9,.25,.8,.1,1.5,1.4],t.ground(q)))
            if any(o['kind'] in('tirepit','mudhole','splash','bridge') and abs(q-o['s'])<o['half']+3 for o in t.things) or any(e-3<q<f+3 for e,f,_ in t.wet): continue
            if go<(.16+.05*t.stars)*stony: b.wall(q,w,.7,1.62)
            x,z=t.spot(q+a*3,-w*(t.half+.35+c*2.2))
            if few<.5*stony and b.G.lines.query((x,z))[0]>t.half+.2 and b.G.roads.query((x,z))[0]>6 and b.m.level(x,z)<b.m.h(x,z): b.stones.append([x,float(b.m.h(x,z)),z,.12+a*.3])
    def all(b,t):
        b.t=t; T=trees_near(b.m,t.P,14.); b.tt=cKDTree(T[:,:2] if len(T) else [[1e6,1e6]])
        for o in t.things:
            b.R=PL.rng(t.id,o['key']); ease=1.0 if o['kind'] in PL.WET+('ford',) else float(np.clip(1.12-o['slope']*1.1,.4,1.0))*(.85 if o['small'] else 1); getattr(b,{'tires':'tires_'}.get(o['kind'],o['kind']))(o['s'],ease*b.G.fix(t,o),o['level'],o)      # the steeper it is, the smaller the rocks
        for i,w in enumerate(t.bridges): b.R=PL.rng(t.id,'deck',i); b.deck(w)
        b.edges()
class World:
    def __init__(G,fixes): G.fixes=fixes
    def fix(G,t,o): return float(np.clip(G.fixes.get(t.id,{}).get(o['key'],1.0),.2,1.0))
# ---------- from drawing to map
def cut(d,mine,out,plain):
    """Cuts the lines in with bigmap_roads. Water without a mark gets a ford or a log bridge, and a trail that is far too steep is dug deeper."""
    did={l['id']:[] for l in mine}
    for l in mine:
        t=Trail(l,plain)
        for a,b,deep in water(plain,t):
            p=t.P[(a+b)//2]; long=(b-a+1)*2.0; mark=[c for c in d['crossings'] if np.hypot(c['x']-p[0],c['z']-p[1])<long/2+30]
            if mark and mark[0]['kind']=='ford' and deep>=1.6: did[l['id']].append('The ford at %d, %d is %.1f m deep, too deep to fill up, so it is a log bridge.'%(*p,deep)); mark[0]['kind']='bridge'
            elif not mark and deep>.6: k='ford' if deep<1.5 else 'bridge'; d['crossings'].append(dict(kind=k,x=float(p[0]),z=float(p[1]))); did[l['id']].append('Water %.1f m deep at %d, %d had no mark: %s'%(deep,*p,'gravel was filled in to make a ford.' if k=='ford' else 'it got a log bridge, %d m long.'%long))
    os.makedirs(out,exist_ok=True); f=out+'/.drawing.json'; show=sys.stdout
    for again in (0,1):
        json.dump(d,open(f,'w'))
        try:
            with open(os.devnull,'w') as sys.stdout: RD.main(f,PLAIN,out)
        finally: sys.stdout=show
        m=Map(out); bad=[]
        for l in [] if again else mine:
            q=Trail(l,m).steepest(5)
            if q>TOO_STEEP: bad.append(l); l['cut']=dict(dig=6.0,limit=.62) if l['kind']=='trail' else dict(dig=4.0,limit=.74); l['cut']['even']=22.; did[l['id']].append('Part of it was %d degrees, more than a truck can climb, so it was dug deeper there.'%round(np.degrees(np.arctan(q))))
        if not bad: break
        print('digging deeper on %d trails that are far too steep'%len(bad))
    os.remove(f); return m,did
def build(out,files,fixes):
    if os.path.realpath(out) in (os.path.realpath(PLAIN),os.path.realpath(MAIN)): raise SystemExit('Build into a folder of its own')
    d=gather(files); mine=[l for l in d['lines'] if l['kind'] in('trail','climb')]
    if not mine: raise SystemExit('There are no trails in this drawing')
    plain=Map(PLAIN); T={l['id']:Trail(l,plain) for l in mine}; notes=[]; lost=[]; by={l['id']:l for l in mine}
    for l in mine: l['name']=l['name'].strip()[:40]; l['short']=T[l['id']].len<30
    for n in d['notes']:      # notes go to the nearest trail
        n=dict(text=n.get('text','')[:200],x=float(n['x']),z=float(n['z'])); n['read']=PL.read_note(n['text']); far,s,i=min((*T[i].nearest(n['x'],n['z']),i) for i in T); n.update(far=far,s=s,id=i); (notes if far<=NOTE_REACH else lost).append(n)
        if far<=NOTE_REACH and not by[i]['name']: by[i]['name']=n['read']['name']
    # names: the owner's own, then what the last build into this folder gave, then new ones. A save counts trails by name, so no two are the same
    taken={p['name'].lower() for p in json.load(open(ROOT+'/data/world.json'))['paths']}; had={}; renamed={}
    try: had={p['id']:p['name'] for p in json.load(open(out+'/world.json'))['paths'] if p.get('named')=='tool'}
    except (OSError,ValueError,KeyError): pass
    for l in mine:
        l['auto']=not l['name']; n=l['name']; k=2
        while n and l['name'].lower() in taken: l['name']='%s %d'%(n,k); renamed[l['id']]=n; k+=1
        if n: taken.add(l['name'].lower())
    for l in sorted((l for l in mine if l['auto']),key=lambda l:(l['id'] not in had,PL.seed(l['id'],'turn'))):
        words=[k for n in notes if n['id']==l['id'] for k,_,_ in n['read']['things']]; is_=lambda g: any(k in g for k in words); sort='climb' if l['kind']=='climb' else 'mud' if is_(('mud','mudhole')) else 'wood' if is_(PL.WOOD) else 'rock' if is_(PL.ROCKY) else 'any'
        l['name']=had[l['id']] if had.get(l['id'],'').lower() not in taken|{''} else PL.make_name(l['id'],region(plain,*T[l['id']].at(T[l['id']].len/2)),sort,taken); taken.add(l['name'].lower())
    m,did=cut(d,mine,out,plain); G=World(fixes); G.kinds=[]; G.mud=np.zeros_like(m.H); G.hole=np.zeros_like(m.H); G.places=[np.array([p['x'],p['z']]) for p in d['places']]; G.roads=cKDTree(np.vstack([RD.curve(l['points']) for l in d['lines'] if l['kind'] in('highway','dirt')]+[np.array([[1e6,1e6]])]))
    G.lines=cKDTree(np.vstack([t.P for t in T.values()])); G.who=[t.id for t in T.values() for _ in t.s]; G.along=np.concatenate([t.s for t in T.values()]); T=[Trail(l,m) for l in mine if not l['short']]
    for t in T:
        t.auto=by[t.id]['auto']; t.bridges=[b for b in m.info['bridges'] if b['road']==t.name]; t.damp=nd.gaussian_filter1d(t.y,9,mode='nearest')-t.y; t.wet=[(t.s[a],t.s[b],q) for a,b,q in water(m,t)]; w=np.array([t.way(s) for s in t.s]); kinds=np.stack([plain.surf[plain.cell(*(t.P+np.c_[-w[:,1],w[:,0]]*u).T)][:,0] for u in (-7,0,7)]).clip(0,8); t.share=np.stack([(kinds==k).mean(0) for k in range(9)],1); t.ground=lambda q,t=t: t.share[max(int(q/2)-8,0):int(q/2)+9].mean(0)      # what the ground beside it was before it was cut
        t.region=region(m,*t.at(t.len/2)); plan(t,G,[n for n in notes if n['id']==t.id])
        t.span=[(t.nearest(w['a'][0],w['a'][2])[1],t.nearest(w['b'][0],w['b'][2])[1]) for w in t.bridges]
        for i,(a,b,q) in enumerate(t.wet):
            if q>=.1 and not any(c-6<(a+b)/2<e+6 for c,e in t.span): t.things.append(dict(key='w%d'%i,kind='ford',s=(a+b)/2,half=max((b-a)/2+1,2.),level=t.stars,note=None,slope=0,small=False,off=0,size=dict(long=round(b-a+2),deep=q)))
        t.things.sort(key=lambda o:o['s'])
        for o in t.things: shape(t,o,G)
        if t.deepford and t.deepford[1]>=3:      # "deep water": some gravel out again, but no deeper than a truck without a snorkel can do
            a,b,_=t.deepford[0]; c,far,_,x,z,_=cells_near(m,np.array([t.at(q) for q in np.arange(a+2,max(b-2,a+3)+.1,1.)]),4.0); m.H[c]-=.2*sm((3.6-far)/1.6)*(m.level(x,z)>-900)
            for o in t.things:
                if o['kind']=='ford' and abs(o['s']-(a+b)/2)<1: o['size']['deep']+=.2
    # the top of the mud lies where the ground was; everything rounded the way the game stores it
    G.mud=np.where(G.mud<.02*FULL,0,np.round(np.clip(G.mud/FULL,0,1)*255)/255*FULL); m.H=np.round((m.H-G.hole-G.mud)*64)/64
    for t in T:      # trees may stand close again where the hill was hardly touched
        c,_,_,x,z,_=cells_near(m,t.P,6.6); p=np.c_[x,z]; ok=(G.lines.query(p)[0]>3.75+t.half-2)&(G.roads.query(p)[0]>9.5)&(np.abs(m.H[c]-plain.H[c])<.7)&(G.mud[c]+G.hole[c]<=0)&(m.level(x,z)<-900); c=(c[0][ok],c[1][ok],1); m.surf[c]=np.maximum(m.surf[c],plain.surf[c])
    B=Build(G,m); pools=[]; paths=[]
    for t in T:
        t.y=m.h(*t.P.T); B.all(t)
        for o in t.things:
            if 'pool' in o:      # the water stands level, a bit above the mud
                mid,way,L,up,pit=o['pool']; bed=min(float(m.h(*p)+G.mud[m.cell(*p)]) for p in (mid+way*e for e in np.arange(-L*.3,L*.31,1.0))); pools.append(dict(pos=[round(float(mid[0]),2),round(bed+up,3),round(float(mid[1]),2)],way=[round(float(k),4) for k in way],long=round(L+(4.5 if pit else 6),1),wide=(5.6 if pit else 7.)+t.half*2-4))
        paths.append(dict(name=t.name,stars=int(t.stars),kind='climb' if t.kind=='climb' else 'loop',to=[],steep=round(float(np.degrees(np.arctan(t.steep)))),mud=t.mud,pits=t.pits,pts=[[round(float(a),2),round(float(b),2),round(float(c),2)] for a,b,c in zip(t.P[:,0],t.y,t.P[:,1])],id=t.id,named='tool' if t.auto else 'owner',region=t.region,things=[[o['kind'],round(o['s'],1),o['half'],o['level'],o['key']] for o in t.things]+[['deck',round((a+b)/2,1),round((b-a)/2,1),1,'b%d'%i] for i,(a,b) in enumerate(t.span)]))
    j,i=np.nonzero(G.mud); blocks=sorted({(int(a),int(b)) for e in (0,1) for f in (0,1) for a,b in zip((i-e).clip(0)//8,(j-f).clip(0)//8)})
    K.save(out,m.info,m.H.astype('f4'),m.surf); open(out+'/mud.bin','wb').write(zlib.compress(np.round(G.mud/FULL*255).astype('u1').tobytes(),9)); np.array(B.stones,'<f4').reshape(-1,4).tofile(out+'/rocks.bin')
    dump=lambda f,v: open(out+'/'+f,'w').write(json.dumps(v,separators=(',',':'))); dump('world.json',dict(about='Made by tools/bigtrails.py. Do not edit by hand',paths=paths,pools=pools,mud_full=FULL,mud_blocks=[list(b) for b in blocks],mud_kinds=G.kinds,trails=[],fords=[])); dump('side.json',dict(about='Side trails of this map, for the game. The same numbers as in data/side.json',pay=SIDE['pay'],marks=SIDE['marks'],near=SIDE['near'])); dump('obstacles.json',dict(about='Made by tools/bigtrails.py. Rocks: shape number, place, turn, size.',rocks=B.rocks,fixed=B.fixed,spots=[],places=[],clear=[],gardens=[],tires=B.tires,loose=B.loose))
    text=report(T,plain,m,did,notes,lost,[l for l in mine if l['short']],renamed,G); open(out+'/trails_report.txt','w').write(text); print(text); print('%d trails, %.1f km, %d rocks, %d fixed logs, %d soft and %d loose tires, %d squares of mud -> %s'%(len(T),sum(t.len for t in T)/1000,len(B.rocks),len(B.fixed),len(B.tires),len(B.loose),len(blocks),out))
# ---------- what the owner reads
def tell(o):
    s=PL.KINDS[o['kind']]['say']; z=o.get('size')
    if o.get('name') in('puddle','puddle_thick','muddy_water'): return '%s, %d cm deep'%({'puddle':'thick puddle','puddle_thick':'very thick puddle'}.get(o['name'],'muddy water'),round(z['deep']*100))
    if o['kind']=='mud': return '%s, %d m long and %d cm deep'%('deep sticky mud' if o.get('name')=='sticky' else 'deep mud' if z['deep']>=.38 else 'mud',z['long'],round(z['deep']*100))
    if o['kind']=='ford': return 'water crossing, %d m wide and %d cm deep'%(z['long'],round(z['deep']*100))
    if o['kind'] in('mudhole','splash','tirepit','logtrap'): return s+', %d cm deep'%round(z['deep']*100)
    big={4:'very big ',3:'big '}.get(o['level'],'') if o['kind'] in('garden','ledge','ledges','jumble','gully','log','logwall') and o['slope']<.3 and not o['small'] else ''; return big+s
def report(T,plain,m,did,notes,lost,short,renamed,G):
    out=['YOUR TRAILS ON THE BIG MAP','']; todo=[]; roads=Map(MAIN)
    for t in sorted(T,key=lambda t:t.name.lower()):
        p=PL.pay([[0,y,0] for y in t.y],t.stars,SIDE['pay'],MONEY); g=np.abs(np.diff(t.y))/np.diff(t.s).clip(.1); c=m.cell(*t.P.T); dry=np.ones(len(t.s),bool)
        for a,b in t.span: dry&=(t.s<a-4)|(t.s>b+4)
        now=m.h(*t.P.T)+G.mud[c]+G.hole[c]; moved=np.minimum(np.abs(now-plain.h(*t.P.T)),np.abs(now-roads.h(*t.P.T)))[dry]; up=p['up']>=p['down']; a,b=p['first']; e,f=p['again']; n1,n2=('uphill','downhill') if abs(p['up']-p['down'])>8 else ('the way you drew it','back')
        if n1=='uphill' and not up: a,b,e,f=b,a,f,e
        out+=['%s%s'%(t.name.upper(),'  (you gave no name, this one is a suggestion)' if t.auto else ''),'  %s. %s, %d m, in %s%s.'%(PL.GRADE[t.stars],'Hill climb' if t.kind=='climb' else 'Trail',round(t.len),t.region,', drawn by '+t.by if t.by else ''),'  Climbs %d m, goes down %d m. Steepest %d degrees. %s'%(round(p['up']),round(p['down']),round(np.degrees(np.arctan(t.steep))),'Bring a built truck: lift, tires, lockers and a winch.' if t.stars==4 else 'Better tires and a lift help.' if t.stars==3 else 'A stock truck can do it.'),
          '  Pays $%d %s and $%d %s the first time. After that $%d and $%d. A bit more when it is something new.'%(a,n1,b,n2,e,f),'  On it: '+('; '.join('%s at %d m%s'%(tell(o),round(o['s']),' (your note)' if o['note'] else '') for o in t.things) if t.things else 'nothing, only the hill')+'.']
        out+=['  Log bridge at %d m, %.0f m long.'%(round(a),b-a) for a,b in t.span]; say=t.say+did[t.id]
        if t.id in renamed: say.append('"%s" is taken already, so it is called %s.'%(renamed[t.id],t.name))
        if moved.max()>.8: say.append('The hill was cut or filled by up to %.1f m to make it drivable. Your line was not moved.'%moved.max())
        for o in t.things:
            w=PL.KINDS[o['kind']]['say']
            if o['note'] and o['small']: say.append('The %s from your note is smaller than usual, because the hill is steep there.'%w)
            if o['note'] and o['off']>6 and not o['note']['read']['all']: say.append('The %s from your note sits %d m along from it, where it fits.'%(w,round(o['off'])))
            if G.fix(t,o)<1: say.append('The %s at %d m was made kinder after the test drive.'%(w,round(o['s'])))
        for n in notes:
            if n['id']!=t.id: continue
            if n.get('why'): todo.append('%s: your note "%s" could not all be built: %s.'%(t.name,n['text'],n['why']))
            elif not n['read']['known']: todo.append('%s: I could not tell what to build for your note "%s".'%(t.name,n['text']))
        w,k=nd.label(nd.binary_closing(np.r_[False,False,g>.70,False,False],iterations=2)[2:-2])
        for i in range(1,k+1):
            q=np.where(w==i)[0]; deg=np.degrees(np.arctan(np.median(g[q])))
            if len(q)>2: say.append('Very steep from %d to %d m, about %d degrees.'%(t.s[q[0]],t.s[q[-1]+1],deg))
            if len(q)>4 and deg>41: todo.append('%s: %d degrees for %d m at %d, %d is too steep for every truck without a winch. Draw that part a little to the side, or keep it as a winch spot.'%(t.name,deg,len(q)*2,*t.P[q[len(q)//2]]))
        for a,b,q in t.wet:
            if q>.75 and not any(c-6<(a+b)/2<e+6 for c,e in t.span): todo.append('%s: the water at %d m is %.1f m deep. Mark it as a bridge or a ford.'%(t.name,a,q))
        for a,b in t.span:
            if b-a>45: todo.append('%s: the bridge at %d m is %d m long. That is a lot of water for a trail.'%(t.name,a,b-a))
        out+=['  Changed: '+' '.join(say)] if say else []
        out.append('')
    todo+=['%s is only %d m long. It is cut in, but it is too short to count as a trail.'%(l['name'],Trail(l,m).len) for l in short]+['The note "%s" at %d, %d is %d m from the nearest trail, so nothing was built for it.'%(n['text'],n['x'],n['z'],round(n['far'])) for n in lost]
    return '\n'.join(out+(['PLEASE LOOK AT THESE']+['  '+s for s in todo] if todo else ['Nothing is left open.'])+[''])
# ---------- after the test drive
def ease(out,drive,fixes):
    """Every line HELP <trail id> <metres> ... of the drive makes the thing at that spot a quarter smaller."""
    try: F=json.load(open(fixes))
    except OSError: F={}
    W={p['id']:p for p in json.load(open(out+'/world.json'))['paths']}; done=set()
    for l in open(drive):
        q=re.match(r'HELP (\S+) (-?[\d.]+)',l)
        if not q or q[1] not in W: continue
        s=float(q[2]); near=[o for o in W[q[1]]['things'] if o[0]!='deck' and abs(o[1]-s)<o[2]+7]
        if not near: print('nothing lies there, so it is the hill itself: %s at %d m'%(W[q[1]]['name'],s)); continue
        o=min(near,key=lambda o:abs(o[1]-s)-o[2])
        if (q[1],o[4]) not in done: done.add((q[1],o[4])); F.setdefault(q[1],{}); F[q[1]][o[4]]=round(max(F[q[1]].get(o[4],1.)*.75,.2),3); print('%s: %s at %d m to %d%%'%(W[q[1]]['name'],PL.KINDS[o[0]]['say'],o[1],F[q[1]][o[4]]*100))
    json.dump(F,open(fixes,'w'),indent=0,sort_keys=True); print('%d spots made kinder -> %s'%(len(done),fixes))
if __name__=='__main__':
    a=sys.argv[1:]
    if a[:1]==['--ease'] and len(a)==4: ease(*a[1:]); sys.exit()
    fix={}
    if '--fixes' in a:
        i=a.index('--fixes')
        if os.path.exists(a[i+1]): fix=json.load(open(a[i+1]))
        del a[i:i+2]
    if len(a)<2: raise SystemExit(__doc__)
    build(a[0],a[1:],fix)
