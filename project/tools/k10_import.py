"""Turns the Dirt Town K10 (k10.mesh, DIGM v4) into trucks/k10/k10.glb for Hollow Ridge.
Usage: python3 tools/k10_import.py <path to k10.mesh>"""
import struct,sys,json,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
b=open(sys.argv[1],'rb').read(); m,v,nn,ns,nv,ni=struct.unpack_from('<4s5I',b); assert m==b'DIGM' and v==4
o=24; names=[b[o+64*k:o+64*k+32].split(b'\0')[0].decode() for k in range(nn)]; o+=64*nn
subs=[struct.unpack_from('<5I',b,o+20*k) for k in range(ns)]; o+=20*ns
V=np.frombuffer(b,np.dtype([('p','<f4',3),('n','<f4',3),('c','u1',4)]),nv,o); o+=28*nv; I=np.frombuffer(b,'<u4',ni,o)
def material(c):
    r,g,bl=map(int,c[:3])
    if (r,g,bl) in((199,13,23),(219,23,31),(168,10,18)): return 'paint'
    if (r,g,bl)==(20,28,43): return 'glass'
    if (r,g,bl) in((237,242,247),(255,255,255)): return 'lamp'
    if (r,g,bl) in((107,5,5),(140,0,5),(204,8,8)): return 'tail'
    if (r,g,bl)==(255,148,20): return 'amber'
    if (r,g,bl)==(11,11,13): return 'rubber'
    if (r,g,bl) in((199,201,209),(178,181,189)): return 'chrome'
    if (r,g,bl)==(219,222,227): return 'polish'
    if (r,g,bl)==(140,143,148): return 'steel'
    return 'dark'
T={}                                   # part -> material -> list of triangles (3 verts: pos, normal)
for nd,mt,st,ct,vs in subs:
    q=V[I[st:st+ct]+vs].reshape(-1,3); P=q['p'].astype(float)*[-1,1,-1]; Nn=q['n'].astype(float)*[-1,1,-1]     # left/up/forward -> right/up/back
    mats=np.array([material(c) for c in q['c'][:,0]]); part=names[nd]
    lab=np.array([part]*len(P),dtype=object)
    if part=='body':
        cen=P.mean(1); 
        bar=(cen[:,1]>1.885)&(cen[:,2]>.26)&(cen[:,2]<.5)&~np.isin(mats,['polish','chrome','paint','amber']); bar|=(P[:,:,1].min(1)>1.9)&(cen[:,2]>.2)&(cen[:,2]<.6); lab[bar]='lightbar'
        # bumpers: connected pieces of chrome that reach across the nose or the tail
        ch=np.where(np.isin(mats,['chrome','dark','steel']))[0]
        if len(ch)==0: ch=np.arange(1)
        key=np.round(P[ch].reshape(-1,3),3); _,inv=np.unique(key,axis=0,return_inverse=True); inv=inv.reshape(-1,3)
        g=coo_matrix((np.ones(len(inv)*2),(np.r_[inv[:,0],inv[:,1]],np.r_[inv[:,1],inv[:,2]])),shape=(inv.max()+1,)*2); _,cc=connected_components(g,False); cc=cc[inv[:,0]]
        for k in np.unique(cc):
            w=ch[cc==k]; q2=P[w].reshape(-1,3); lo,hi=q2.min(0),q2.max(0)
            if hi[1]<1.02 and ((hi[0]-lo[0]>1.6 and hi[2]<-2.0) or (hi[0]-lo[0]>.35 and lo[2]>2.3 and mats[w[0]]=='chrome')): lab[w]='bumper_f' if hi[2]<0 else 'bumper_r'; print('bumper',mats[w[0]],lo.round(2),hi.round(2),len(w))
    for l in np.unique(lab):
        for mm in np.unique(mats[lab==l]):
            s=(lab==l)&(mats==mm); T.setdefault(l,{}).setdefault(mm,[]).append((P[s],Nn[s]))
bin_=bytearray(); views=[];acc=[];meshes=[];nodes=[];mn=[]
def add(a,target,typ,comp):
    while len(bin_)%4: bin_.append(0)
    views.append(dict(buffer=0,byteOffset=len(bin_),byteLength=a.nbytes,target=target)); bin_.extend(a.tobytes())
    d=dict(bufferView=len(views)-1,componentType=comp,count=len(a),type=typ)
    if typ=='VEC3' and target==34962: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
    acc.append(d); return len(acc)-1
for part in sorted(T):
    prims=[]
    for mm in sorted(T[part]):
        P=np.concatenate([x[0] for x in T[part][mm]]); Nn=np.concatenate([x[1] for x in T[part][mm]])
        gn=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); L=np.linalg.norm(gn,axis=1); ok=L>1e-10; P,Nn,gn=P[ok],Nn[ok],gn[ok]
        flip=(gn*Nn.mean(1)).sum(1)<0
        P[flip]=P[flip][:,::-1]; Nn[flip]=Nn[flip][:,::-1]
        A=np.c_[P.reshape(-1,3),Nn.reshape(-1,3)].astype('<f4'); u,inv=np.unique(A.round(4),axis=0,return_inverse=True)
        n=u[:,3:]/np.maximum(np.linalg.norm(u[:,3:],axis=1,keepdims=True),1e-6)
        if mm not in mn: mn.append(mm)
        prims.append(dict(attributes=dict(POSITION=add(u[:,:3].copy().astype('<f4'),34962,'VEC3',5126),NORMAL=add(n.astype('<f4'),34962,'VEC3',5126)),indices=add(inv.reshape(-1).astype('<u4'),34963,'SCALAR',5125),material=mn.index(mm)))
        print(part,mm,'tris',len(P),'flipped',int(flip.sum()),'verts',len(u))
    meshes.append(dict(name=part,primitives=prims)); nodes.append(dict(name=part,mesh=len(meshes)-1))
while len(bin_)%4: bin_.append(0)
J=json.dumps(dict(asset=dict(version='2.0',generator='k10_import'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name=x) for x in mn],accessors=acc,bufferViews=views,buffers=[dict(byteLength=len(bin_))])).encode()
J+=b' '*(-len(J)%4); open('trucks/k10/k10.glb','wb').write(struct.pack('<4sII',b'glTF',2,28+len(J)+len(bin_))+struct.pack('<I4s',len(J),b'JSON')+J+struct.pack('<I4s',len(bin_),b'BIN\0')+bin_); print('glb MB',(28+len(J)+len(bin_))/1e6)
