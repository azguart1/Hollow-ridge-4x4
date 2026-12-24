"""Finds good places on a big map for what there is to do there: camp, landmarks, supply crates, stops for deliveries and hill spots.
Run:  python3 tools/bigmap_places.py maps/bigcountry_roads
Reads map.json, the ground, the roads, and world.json with the trails when it is there. Writes play.json (camp, landmarks and crates, as in data/world.json),
jobs/places.json and jobs/spots.json (as in data/jobs). It never touches the ground. A place that is still good stays where it was, so run it again after new roads or trails:
only what is in the way moves. Then run the game with -- --bigplay (checks) and -- --bigplay=spots (a truck drives up to every hill spot)."""
import numpy as np, json, os, sys
from scipy import ndimage as nd
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import bigmap_look as K
F=sys.argv[1].rstrip('/'); FRESH='--fresh' in sys.argv; m,H,W,s=K.load(F); H=H.astype('f4'); n=len(H); S=2.0; half=(n-1)*S/2; L=W.repeat(2,0).repeat(2,1); R=np.random.default_rng(11)
def cells(p): return np.clip(np.round((np.asarray(p,float)+half)/S).astype(int),0,n-1)
def at(A,x,z): i,j=cells([z,x]); return A[i,j]
xs=(np.arange(n)*S-half).astype('f4'); GZ,GX=np.gradient(H,S); slope=np.hypot(GX,GZ); wet=L>H-.15
road=np.zeros((n,n),bool)
def draw(pts):
    P=np.array([[p[0],p[2]] for p in pts],float)
    for a,b in zip(P[:-1],P[1:]):
        k=max(2,int(np.hypot(*(b-a)))+1); q=a+(b-a)*np.linspace(0,1,k)[:,None]; road[cells(q[:,1]),cells(q[:,0])]=True
for r in m['roads']: draw(r['pts'])
trail=road.copy(); road[:]=False
extra=json.load(open(F+'/world.json')) if os.path.exists(F+'/world.json') else {}
for t in extra.get('trails',[])+extra.get('paths',[]): draw(t['pts'])
off_trail=nd.distance_transform_edt(~road).astype('f4')*S if road.any() else np.full((n,n),1e4,'f4'); road=trail; off_road=nd.distance_transform_edt(~road).astype('f4')*S; dry=nd.distance_transform_edt(~wet).astype('f4')*S
calm=nd.uniform_filter(slope,5)<.42; lab,_=nd.label((calm&~wet)|(off_road<8)); town=m['places'][0] if m.get('places') else dict(x=m['town'][0],z=m['town'][1]); home=at(lab,town['x'],town['z']); reach=lab==home; print('a truck can get to %.0f%% of the map without a climb'%(reach.mean()*100))
def flat(r):      # how much the ground goes up and down within r metres
    k=int(2*r/S)|1; return nd.maximum_filter(H,k)-nd.minimum_filter(H,k)
flat5=flat(5); flat9=flat(9); high=H-nd.uniform_filter(H,121); edge=np.zeros((n,n),bool); e=int(140/S); edge[e:-e,e:-e]=True
REG=m['regions']; C=np.array([r['at'] for r in REG],float); near=np.empty((n,n),'u1')
for i in range(n): near[i]=np.argmin((xs[:,None]-C[:,0])**2+(xs[i]-C[:,1])**2,axis=1)
old=json.load(open(F+'/play.json')) if os.path.exists(F+'/play.json') and not FRESH else {}
taken=[]      # [x, z, metres to keep away]
def free(x,z,r): return all(np.hypot(x-a,z-b)>max(r,c) for a,b,c in taken)
def choose(ok,score,room,was=None,tries=4000):
    if was is not None and at(ok,*was) and free(*was,room): taken.append((*was,room)); return was
    c=np.argwhere(ok)
    if len(c)==0: return None
    v=score[c[:,0],c[:,1]]+R.uniform(0,.05,len(c))
    for k in np.argsort(-v)[:tries*20:3]:
        x,z=float(xs[c[k][1]]),float(xs[c[k][0]])
        if free(x,z,room): taken.append((x,z,room)); return x,z
    return None
# ---------- camp: level ground beside the road into town, with room for the garage, trailers and parked trucks
yard=nd.maximum_filter(H,(23,23))-nd.minimum_filter(H,(23,23)); x0,z0=town['x'],town['z']; X,Z=np.meshgrid(xs,xs); d=np.hypot(X-x0,Z-z0); ok=(d<420)&(off_road>27)&(off_road<60)&(off_trail>30)&(dry>50)&reach
c=choose(ok,-yard-d*.004,60,tuple(old['camp'][::2]) if old.get('camp') else None); camp=[round(c[0],1),round(float(at(H,*c)),2),round(c[1],1)]; print('camp',camp,'uneven by %.2f m, %.0f m from the road'%(at(yard,*c),at(off_road,*c)))
# ---------- landmarks: name, kind, region, how it should stand, words for where it is, a stop for deliveries, id
MARKS=[("Airstrip Shack","cabin","Home Valley","flat","by the airstrip",1,"stripshack",(400,-120)),("Homestead Wagon","wagon","Home Valley","flat","out in Home Valley",0,"homestead",None),
("Granite Camp","tents","Granite High Country","flat","up in the granite",1,"granitecamp",None),("Mirror Lake Dock","dock","Timber Hills","shore","down at Mirror Lake",1,"mirrordock",(-2080,-330)),("Dome Stones","stones","Granite High Country","flat","up on the granite domes",0,"domestones",None),
("Ridge Relay","mast","North Ridge","high","up on North Ridge",0,"relay",None),("Snowline Cairn","flag","North Ridge","high","near the snow on North Ridge",0,"cairn",None),
("Meadow Camp","tents","High Meadows","flat","over in the High Meadows",1,"meadowcamp",None),("Lost Mail Plane","plane","High Meadows","hidden","at the far end of the High Meadows",0,"mailplane",(1900,-2560)),
("Timber Lookout","tower","Timber Hills","high","up in the Timber Hills",0,"timberlook",None),("Old Pine Mill","mill","Timber Hills","flat","by the old mill in the Timber Hills",1,"pinemill",None),
("Moonshine Cabin","cabin","The Hollows","hidden","deep in the Hollows",0,"moonshine",None),("Hollow Giant","bigtree","The Hollows","flat","in the big woods of the Hollows",0,"giant",None),
("Gravel Bar Camp","tents","Gravel Bar Creek","flat","along Gravel Bar Creek",1,"barcamp",None),("Big Lake Dock","dock","Gravel Bar Creek","shore","down on the Big Lake",1,"lakedock",(-250,2720)),
("Red Dog Mine","mine","Red Rock Canyons","foot","in the Red Rock Canyons",0,"reddog",None),("Canyon Rim","flag","Red Rock Canyons","high","up on the canyon rim",0,"canyonrim",None),
("Mesa Stones","stones","Rattlesnake Mesa","flat","on Rattlesnake Mesa",0,"mesastones",None),("Mesa Tower","tower","Rattlesnake Mesa","high","high on Rattlesnake Mesa",0,"mesatower",None),
("Buried Wagon","wagon","Sand Hills","hidden","somewhere in the Sand Hills",0,"buried",None),("Desert Plane","plane","Sand Hills","flat","out by the Sand Hills",0,"desertplane",None),
("Swamp Cabin","cabin","Blackwater Swamp","flat","in the Blackwater Swamp",0,"swampcabin",None),("Quarry Works","mill","Quarry Bowl","flat","down in the quarry",1,"quarryworks",(640,1010))]
close=nd.distance_transform_edt(~reach)*S<16; prev={l['name']:l for l in old.get('landmarks',[])}; marks=[]; words={}
for name,kind,reg,how,say,stop,id_,aim in MARKS:
    q=[r['name'] for r in REG].index(reg); a=C[q] if aim is None else np.array(aim,float); far=np.hypot(X-a[0],Z-a[1]); base=(close if how=='shore' else reach)&edge&(off_road>26)&(off_trail>16)
    if how!='shore': base&=(near==q)
    if how=='shore':
        lv=at(L,*a); ok=base&(dry>1)&(dry<=5)&(flat5<3.2)&(off_road<420); shore=nd.distance_transform_edt(~((L>H+.45)&(np.abs(L-lv)<.06))).astype('f4')*S; ok&=(shore<20); score=-off_road*.004-shore*.03
    else:
        base&=(dry>14)&(far<(420 if aim else 950)); up={'flat':1.6,'high':2.6,'hidden':1.8,'foot':2.2}[how]; lo,hi={'flat':(30,150),'high':(30,420),'hidden':(140,480),'foot':(30,200)}[how]; big=flat9 if kind in('stones','mill','mine','plane') else flat5
        ok=base&(big<up)&(off_road>lo)&(off_road<hi)
        if not ok.any(): ok=base&(big<up*1.7)&(off_road<hi*1.6); print('  ',name,'has to stand on less even ground')
        score=-big*.25-far*.0006
        if how=='high': score=high*.05+H*.004-big*.1
        if how=='foot': score=(nd.maximum_filter(H,31)-H).clip(0,25)*.06-big*.2
    w=prev.get(name); p=choose(ok,score,150,tuple(w['pos'][::2]) if w else None)
    if p is None: print('NO PLACE for',name); continue
    y=float(at(H,*p)); l=dict(name=name,kind=kind,pos=[round(p[0],1),round(y,2),round(p[1],1)])
    if how=='shore':      # it reaches out over the water, a hand above it
        i,j=cells([p[1],p[0]]); b=(L[i-12:i+13,j-12:j+13]-H[i-12:i+13,j-12:j+13]>.45)&(np.abs(L[i-12:i+13,j-12:j+13]-lv)<.06); g=np.argwhere(b)-12; v=g.mean(0); l['rot']=round(float(np.arctan2(-v[1],-v[0])),3); l['pos'][1]=round(float(lv)+.6,2)
    elif kind=='mine': i,j=cells([p[1],p[0]]); g=nd.uniform_filter(H,9); v=np.array([g[i,min(j+8,n-1)]-g[i,j-8],g[min(i+8,n-1),j]-g[i-8,j]]); l['rot']=round(float(np.arctan2(-v[0],-v[1])),3)
    elif kind in('cabin','mill','tents'):      # its front to the road
        i,j=cells([p[1],p[0]]); g=np.argwhere(road[max(i-120,0):i+121,max(j-120,0):j+121]); g=g-[min(i,120),min(j,120)]; 
        if len(g): v=g[np.argmin((g**2).sum(1))]; l['rot']=round(float(np.arctan2(v[1],v[0])),3)
    marks.append(l); words[name]=dict(id=id_,near=say,stop=bool(stop)); print('  %-20s %-22s at %5d, %5d  uneven %.1f m, road %3.0f m, water %3.0f m'%(name,reg,p[0],p[1],at(flat5,*p),at(off_road,*p),at(dry,*p)))
# ---------- crates: a few in every region, some beside a road and some off in the hills
prevc=old.get('crates',[]); crates=[]; per=[4,4,3,3,4,4,4,3,3,3,3,2]; k=0
for q in range(len(REG)):
    for j in range(per[q]):
        lo,hi=[(12,60),(60,170),(170,420),(30,300)][j]; ok=reach&edge&(near==q)&(np.hypot(X-C[q][0],Z-C[q][1])<1300)&(off_road>lo)&(off_road<hi)&(off_trail>6)&(dry>6)&(flat5<2.4); p=choose(ok,R.random((n,n)).astype('f4'),90,tuple(prevc[k][::2]) if k<len(prevc) else None); k+=1
        if p: crates.append([round(p[0],1),round(float(at(H,*p)),2),round(p[1],1)])
print(len(crates),'crates')
json.dump(dict(about='Made by tools/bigmap_places.py. camp, landmarks and crates are as in data/world.json; the height comes from the ground when the game starts, only a dock keeps its own.',camp=camp,landmarks=marks,crates=crates),open(F+'/play.json','w'),indent=1)
# ---------- stops: beside the road where roads meet. The game looks for the exact spot
POSTS=[("strip","Airstrip Office","the airstrip","by the airstrip",'strip n'),("granitelanding","Granite Landing","","over at Granite Lake",'granite lake'),("passhut","Middle Pass Hut","the pass hut","up on the middle pass",'pass m'),("meadowfarm","High Meadow Farm","","in the High Meadows",'meadow mid'),("westmeadow","West Meadow Barn","","at the west end of the High Meadows",'meadow west'),
("mirroryard","Mirror Lake Yard","","by Mirror Lake",'timber lake'),("timberyard","South Timber Yard","","in the south of the Timber Hills",'timber south'),("hollowstore","Hollow Creek Store","","in the Hollows",'hollows creek'),("beach","Big Lake Beach","the beach","down on the Big Lake",'beach'),("creekfarm","Creek Farm","","along Gravel Bar Creek",'creek mid'),
("swamplanding","Swamp Landing","","in the Blackwater Swamp",'swamp mid'),("quarryoffice","Quarry Office","","by the quarry",'quarry rim'),("canyongate","Canyon Gate","","at the mouth of the canyons",'canyon mouth'),("mesastation","Mesa Station","","on Rattlesnake Mesa",'mesa'),("dunestop","Dune Stop","","by the Sand Hills",'dunes west')]
stood={q['id']:q['at'] for q in json.load(open(F+'/jobs/places.json'))['posts']} if os.path.exists(F+'/jobs/places.json') and not FRESH else {}
posts=[dict(id='camp',name='Camp',say='camp',near='close to camp',at=[camp[0]+30,camp[2]+16])]; ways=nd.label(road|(off_road<5))[0]
for id_,name,say,where,hub in POSTS:
    a=m['hubs'][hub]; d=np.hypot(X-a[0],Z-a[1]); ok=(d<520)&(off_road>9)&(off_road<16)&(off_trail>9)&(dry>12)&(flat9<1.7)&reach; score=-d*.004-flat9*.5; p=choose(ok,score,60,stood.get(id_))
    if p is None: print('NO PLACE for',name); continue
    e=dict(id=id_,name=name,near=where,at=[round(p[0]),round(p[1])]); posts.append(e); print('  %-20s at %5d, %5d'%(name,*p))
    if say: e['say']=say
os.makedirs(F+'/jobs',exist_ok=True); json.dump(dict(about='As data/jobs/places.json, for this map. Made by tools/bigmap_places.py.',landmarks=words,posts=posts),open(F+'/jobs/places.json','w'),indent=1)
# ---------- hill spots: the tops of the hill climbs, and knobs near a road. `foot` is where the drive up starts, for the check
TRIED={'wall':0,'stumphill':0,'owlknob':0,'fiddleknob':0,'foxhump':0,'otterhill':0,'lizardback':0,'spoilheap':0,'heartbreakridge':-112,'bigdune':-20,'easyhill':27,'cowpathface':19,'clearcutface':29,'goathill':35,'mulekick':33,'redramp':43,'widowmaker':34,'avalanchechute':39,'sandladder':26,'skidrow':29,'riverknob':67,'balddome':74,'slabtop':45,'coldstep':34,'larchknoll':20,'redtable':37,'rattlertop':20,'glasshill':47,'dryisland':71}      # from --bigplay=spots: seconds up, minus: only a built truck, 0: no truck made it, so it is left out
were={q['id']:q['at'] for q in json.load(open(F+'/jobs/spots.json'))['spots']} if os.path.exists(F+'/jobs/spots.json') and not FRESH else {}; spots=[]
for c in m['climbs']:
    x,z=c['top']; v=np.array(c['top'])-np.array(c['foot']); v/=np.hypot(*v); best=min(((at(slope,*(np.array(c['top'])+v*k))+k*.004,k) for k in range(0,30,2)))[1]; x,z=np.array(c['top'])+v*best
    spots.append(dict(id=c['name'].lower().replace(' ','').replace('the','',1),name=c['name'],at=[round(float(x)),round(float(z))],stars=1 if c['deg']<24 else 2 if c['deg']<29 else 3 if c['deg']<35 else 4,secs=60+c['deg'],about='%d degrees at the steepest'%c['deg'],foot=c['foot'])); taken.append((x,z,150))
NAMES={'Home Valley':['River Knob'],'Granite High Country':['Bald Dome','Slab Top'],'North Ridge':['Cold Step','Wind Notch'],'High Meadows':['Larch Knoll'],'Timber Hills':['Stump Hill','Owl Knob'],'The Hollows':['Fiddle Knob','Fox Hump'],'Gravel Bar Creek':['Otter Hill'],'Red Rock Canyons':['Red Table','Lizard Back'],'Rattlesnake Mesa':['Rattler Top'],'Sand Hills':['Big Dune','Glass Hill'],'Blackwater Swamp':['Dry Island'],'Quarry Bowl':['Spoil Heap']}
top=H>=nd.maximum_filter(H,45)-.3
for q,r in enumerate(REG):
    for name in NAMES[r['name']]:
        ok=top&reach&edge&(near==q)&(off_road>45)&(off_road<450)&(off_trail>8)&(dry>12)&(flat5<3.4)&(high>2); p=choose(ok,high*.02-off_road*.002,170,were.get(name.lower().replace(' ','')))
        if p is None: print('NO KNOB for',name); continue
        i,j=cells([p[1],p[0]]); g=np.argwhere(road[max(i-180,0):i+181,max(j-180,0):j+181])-[min(i,180),min(j,180)]; v=g[np.argmin((g**2).sum(1))]
        spots.append(dict(id=name.lower().replace(' ',''),name=name,at=[round(p[0]),round(p[1])],stars=2,secs=80,foot=[round(p[0]+float(v[1])*S),round(p[1]+float(v[0])*S)])); print('  %-14s %-22s at %5d, %5d'%(name,r['name'],*p))
for q in spots:
    v=TRIED.get(q['id'],q['secs']); q['secs']=abs(v) or 1; q['skip']=v==0
    if v<0: q['built']=True
spots=[{k:v for k,v in q.items() if k!='skip'} for q in spots if not q['skip']]
json.dump(dict(about='As data/jobs/spots.json, for this map. Made by tools/bigmap_places.py. foot: where the check starts the drive up.',spots=spots),open(F+'/jobs/spots.json','w'),indent=1); print(len(spots),'hill spots')
