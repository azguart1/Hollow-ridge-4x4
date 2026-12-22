"""Turns the Dirt Town Jeeps (xj.mesh, yj.mesh, DIGM v4) into trucks/xj/xj.glb and trucks/yj/yj.glb for Hollow Ridge.
Usage: python3 tools/jeep_import.py xj <path to xj.mesh>      (same with yj). Add --list to only list the colours.
The mesh is built piece after piece, so a part is a range of triangles. PARTS holds those ranges.
Every triangle is in the file twice, once per side: the second half is the back sides, in the same order."""
import struct,sys,json,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
PARTS=dict(   # first triangle, last triangle + 1, part. Anything not listed is 'body'
    xj=dict(count=39552,ranges=[(23348,23720,'bumper_f'),(23720,24564,'winch'),(24564,24620,'hook'),(24620,26148,'bumper_f'),(26148,37148,'bumper_r'),(37148,38408,'lightbar'),(38520,39024,'sliders'),(39048,39552,'sliders')]),
    yj=dict(count=41495,ranges=[(19399,19903,'sliders'),(20587,21091,'sliders'),(26303,28135,'bumper_f'),(28135,28887,'winch'),(28887,28967,'hook'),(28967,39287,'bumper_r'),(39287,40435,'lightbar'),(40435,41495,'bumper_r')]))
COLORS={
    'paint':[(199,13,23),(219,23,31),(168,10,18)],
    'seam':[(76,5,9),(64,0,13)],                                             # panel gaps and the sides of the grille slots: paint in shadow
    'red':[(204,26,20),(217,26,26),(115,26,20)],                             # coils, shocks, winch lever: red whatever the paint is
    'glass':[(20,28,43),(56,71,94),(33,43,64)],                              # the last two are painted-on reflections, ours are real
    'chrome':[(199,201,209),(178,181,189),(230,232,237),(92,107,128),(107,120,140)],   # bezels, bolts, mirror glass
    'polish':[(219,222,227),(158,161,166),(187,190,196)],                    # wheels, spare wheel, diamond plate
    'steel':[(140,143,148),(82,82,87),(115,115,120),(89,84,79)],             # bolts, links, winch rope, brakes
    'lamp':[(237,242,247),(255,255,255),(250,250,255),(214,219,230),(168,178,191),(204,214,230),(235,235,230),(217,217,209)],
    'lens':[(158,163,173),(178,184,196),(189,194,204),(76,82,89),(102,110,122)],       # ribs in the headlamp glass
    'tail':[(107,5,5),(204,8,8),(241,21,21)],
    'amber':[(255,148,20),(191,102,13),(255,178,36),(255,178,56),(255,184,76)],
    'rubber':[(11,11,13),(23,23,26)],
    'fabric':[(33,33,36)],'stitch':[(51,51,54),(18,18,19)],                  # YJ soft top, its seams and zips
    'coat':[(28,28,31),(31,31,33),(23,23,24)],                               # black powder coat, cladding, flares
    'iron':[(41,41,43),(56,56,59)],                                          # seats, axles, driveline
    'dark':[(13,13,14),(18,18,20),(3,3,3),(3,3,4),(51,51,56)]}
MAT={c:m for m,cs in COLORS.items() for c in cs}
who=sys.argv[1]; cfg=PARTS[who]
b=open(sys.argv[2],'rb').read(); m,v,nn,ns,nv,ni=struct.unpack_from('<4s5I',b); assert m==b'DIGM' and v==4
o=24; names=[b[o+64*k:o+64*k+32].split(b'\0')[0].decode() for k in range(nn)]; o+=64*nn
subs=[struct.unpack_from('<5I',b,o+20*k) for k in range(ns)]; o+=20*ns
V=np.frombuffer(b,np.dtype([('p','<f4',3),('n','<f4',3),('c','u1',4)]),nv,o); o+=28*nv; I=np.frombuffer(b,'<u4',ni,o)
def one_sided(P):
    """Which front triangles belong to closed solids: nobody can see the inside of those, so their back sides can go."""
    _,inv=np.unique(np.round(P.reshape(-1,3),4),axis=0,return_inverse=True); inv=inv.reshape(-1,3)
    g=coo_matrix((np.ones(len(inv)*2),(np.r_[inv[:,0],inv[:,1]],np.r_[inv[:,1],inv[:,2]])),shape=(inv.max()+1,)*2); _,cc=connected_components(g,False); cc=cc[inv[:,0]]
    e=np.concatenate([inv[:,[0,1]],inv[:,[1,2]],inv[:,[2,0]]]); ec=np.r_[cc,cc,cc]; N=inv.max()+1
    key=e[:,0]*N+e[:,1]; back=e[:,1]*N+e[:,0]; u,cnt=np.unique(key,return_counts=True); once=cnt[np.searchsorted(u,key)]==1
    pos=np.minimum(np.searchsorted(u,back),len(u)-1); paired=(u[pos]==back)&once
    bad=np.zeros(cc.max()+1,bool); bad[ec[~paired]]=True
    c0=np.zeros((cc.max()+1,3)); np.add.at(c0,cc,P.mean(1)); c0/=np.bincount(cc)[:,None]; Q=P-c0[cc][:,None]
    vol=np.bincount(cc,(Q[:,0]*np.cross(Q[:,1],Q[:,2])).sum(1)/6); bad|=vol<=0
    return ~bad[cc]
T={}; seen={}                          # part -> material -> list of triangles (3 verts: pos, normal)
for nd,mt,st,ct,vs in subs:
    q=V[I[st:st+ct]+vs].reshape(-1,3); P=q['p'].astype(float)*[-1,1,-1]; N=q['n'].astype(float)*[-1,1,-1]     # left/up/forward -> right/up/back
    C=[tuple(map(int,c[:3])) for c in q['c'][:,0]]; h=len(P)//2
    for c in C: seen[(names[nd],c)]=seen.get((names[nd],c),0)+1
    if '--list' in sys.argv: continue
    assert np.allclose(np.sort(P[:h],1),np.sort(P[h:],1)) and C[:h]==C[h:], 'back sides are not in the second half'
    mats=np.array([MAT[c] for c in C[:h]],dtype=object); lab=np.array([names[nd]]*h,dtype=object)
    if names[nd]=='body' and mt==10:
        assert h==cfg['count'],'the mesh has changed: find the part ranges again'
        for a,z,part in cfg['ranges']: lab[a:z]=part
        mats[np.isin(lab,['bumper_f','bumper_r','hook'])&(mats=='paint')]='red'        # shackles and hook
    solid=one_sided(P[:h]); print(names[nd],'front triangles',h,'of which in closed solids',int(solid.sum()))
    keep=np.r_[np.ones(h,bool),~solid]; P,N,mats,lab=P[keep],N[keep],np.r_[mats,mats][keep],np.r_[lab,lab][keep]
    for l in np.unique(lab.astype(str)):
        for mm in np.unique(mats[lab==l].astype(str)):
            s=(lab==l)&(mats==mm); T.setdefault(l,{}).setdefault(mm,[]).append((P[s],N[s]))
if who=='xj' and T:                    # the mod's shell has open slots beside and above the back window: a painted panel just behind the glass closes them
    a,b_,c,d=np.array([[-.85,1.25,1.957],[.85,1.25,1.957],[.765,1.695,1.825],[-.765,1.695,1.825]]); P=np.array([[a,b_,c],[a,c,d]]); n=np.cross(b_-a,c-a); T['body']['paint'].append((P,np.broadcast_to(n/np.linalg.norm(n),P.shape).copy()))
for (p,c),k in sorted(seen.items(),key=lambda x:(x[0][0],-x[1])):
    if p in('body','wheel_fl','axle_f') and '--list' in sys.argv: print(p,c,k,MAT.get(c,'?'))
if '--list' in sys.argv: sys.exit()
bin_=bytearray(); views=[];acc=[];meshes=[];nodes=[];mn=[]
def add(a,target,typ,comp):
    while len(bin_)%4: bin_.append(0)
    views.append(dict(buffer=0,byteOffset=len(bin_),byteLength=a.nbytes,target=target)); bin_.extend(a.tobytes())
    d=dict(bufferView=len(views)-1,componentType=comp,count=len(a),type=typ)
    if typ=='VEC3' and target==34962: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
    acc.append(d); return len(acc)-1
for part in sorted(T):
    prims=[]; tris=0
    for mm in sorted(T[part]):
        P=np.concatenate([x[0] for x in T[part][mm]]); N=np.concatenate([x[1] for x in T[part][mm]])
        gn=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); ok=np.linalg.norm(gn,axis=1)>1e-10; P,N,gn=P[ok],N[ok],gn[ok]
        flip=(gn*N.mean(1)).sum(1)<0; P[flip]=P[flip][:,::-1]; N[flip]=N[flip][:,::-1]
        A=np.c_[P.reshape(-1,3),N.reshape(-1,3)].astype('<f4'); u,inv=np.unique(A.round(4),axis=0,return_inverse=True)
        n=u[:,3:]/np.maximum(np.linalg.norm(u[:,3:],axis=1,keepdims=True),1e-6); tris+=len(P)
        if mm not in mn: mn.append(mm)
        prims.append(dict(attributes=dict(POSITION=add(u[:,:3].copy().astype('<f4'),34962,'VEC3',5126),NORMAL=add(n.astype('<f4'),34962,'VEC3',5126)),indices=add(inv.reshape(-1).astype('<u4'),34963,'SCALAR',5125),material=mn.index(mm)))
    Q=np.concatenate([x[0].reshape(-1,3) for l in T[part].values() for x in l]); print(part,'tris',tris,'from',Q.min(0).round(3),'to',Q.max(0).round(3),' '.join(sorted(T[part])))
    meshes.append(dict(name=part,primitives=prims)); nodes.append(dict(name=part,mesh=len(meshes)-1))
while len(bin_)%4: bin_.append(0)
J=json.dumps(dict(asset=dict(version='2.0',generator='jeep_import'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name=x) for x in mn],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(bin_))])).encode()
J+=b' '*(-len(J)%4); out='trucks/%s/%s.glb'%(who,who); open(out,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(J)+len(bin_))+struct.pack('<I4s',len(J),b'JSON')+J+struct.pack('<I4s',len(bin_),b'BIN\0')+bin_); print(out,'MB',(28+len(J)+len(bin_))/1e6)
