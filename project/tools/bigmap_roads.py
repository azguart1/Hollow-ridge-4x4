"""Cuts drawn roads into the big map.
Run:  python3 tools/bigmap_roads.py hollow_ridge_roads.json maps/bigcountry maps/bigcountry_roads
Reads the drawing from Draw_roads.html and the plain map, writes a NEW map folder (the plain map is never changed) and says which parts are too steep.
A line may bring numbers of its own in 'cut' (tools/bigtrails.py digs deeper where a trail is far too steep).
Look at OUT/roads_report.txt and OUT/overview.jpg afterwards. Numbers for each kind of road are in KIND."""
import numpy as np, json, os, sys, zlib, shutil
from scipy import ndimage as nd
from PIL import Image, ImageDraw
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import bigmap_core as C, bigmap_look as K
# width of the bed, steepest it is built (rise over run; the page paints red above this), most it digs or fills, how far it is evened out, slope of the banks (cut, fill), ground: 3 dirt, 8 gravel
KIND={'highway':dict(w=9.,limit=.12,dig=9.,even=40.,cut=1.0,fill=.6,ground=8,bump=.02),'dirt':dict(w=6.,limit=.18,dig=5.,even=24.,cut=1.1,fill=.65,ground=3,bump=.05),'trail':dict(w=4.,limit=.32,dig=2.6,even=14.,cut=1.2,fill=.7,ground=3,bump=.09),'climb':dict(w=6.,limit=.84,dig=1.6,even=10.,cut=1.2,fill=.8,ground=3,bump=.08)}
ORDER=['highway','dirt','trail','climb']; STEP=2.0
def curve(P):
    """The same smooth line as on the page (Catmull-Rom), then a point every STEP metres."""
    P=np.array(P,float); o=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,len(P)-1)]; n=max(1,int(np.ceil(np.hypot(*(c-b))/3))); t=(np.arange(n)/n)[:,None]; o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t**2+(3*b-a-3*c+d)*t**3))
    o=np.vstack(o+[P[-1:]]); s=np.r_[0,np.cumsum(np.hypot(*np.diff(o,axis=0).T))]; n=max(2,int(round(s[-1]/STEP))+1); t=np.linspace(0,s[-1],n); return np.c_[np.interp(t,s,o[:,0]),np.interp(t,s,o[:,1])]
def read(f):
    d=json.load(open(f,encoding='utf-8'))
    if d.get('format')!='hollow_ridge_roads': raise SystemExit('This file is not a road drawing from Draw_roads.html')
    return d
def main(drawing,src,dst):
    if os.path.abspath(src)==os.path.abspath(dst): raise SystemExit('Give a new folder for the result, so the plain map stays as it is')
    d=read(drawing); m,H,W,s=K.load(src); H=H.copy(); s=s.copy(); n=m['cells']; S=m['step']; half=(n-1)*S/2; L=W.repeat(2,0).repeat(2,1); base=H.copy(); rep=[]; done=[]; bed=np.full_like(H,np.nan); at=lambda A,P,o=1:nd.map_coordinates(A,[(P[:,1]+half)/S,(P[:,0]+half)/S],order=o,mode='nearest'); worst=[]; say=lambda t:(rep.append(t),print(t))
    lines=[l for k in ORDER for l in d['lines'] if l['kind']==k and len(l['points'])>1]; cross=d.get('crossings',[]); total={k:0. for k in ORDER}; bridges=[]
    for num,l in enumerate(lines):
        k={**KIND[l['kind']],**l.get('cut',{})}; P=curve(l['points']); N=len(P); ds=np.hypot(*(P[1]-P[0])); total[l['kind']]+=ds*(N-1); g=at(H,P); lv=at(L,P,0); wet=lv>g+.1; y=nd.gaussian_filter1d(g,k['even']/ds/2,mode='nearest'); lo=g-k['dig']; hi=g+k['dig']; pin=np.zeros(N,bool); name=l.get('name') or '%s %d'%(l['kind'],num+1); gap=np.zeros(N,bool)
        # water: a bridge spans it, a ford gets a firm shallow bed
        w,c=nd.label(wet)
        for i in range(1,c+1):
            q=np.where(w==i)[0]; mid=P[(q[0]+q[-1])//2]; long=(q[-1]-q[0]+1)*ds; mark=[a for a in cross if np.hypot(a['x']-mid[0],a['z']-mid[1])<long/2+30]; depth=float((lv-g)[q].max()); kind=mark[0]['kind'] if mark else ('ford' if depth<=.6 else None); a,b=max(q[0]-3,0),min(q[-1]+4,N)
            if kind=='ford' and depth<1.6: top=lv[q].max(); y[a:b]=np.maximum(lv[a:b].max()-.38,0); lo[a:b]=-1e9; hi[a:b]=1e9; pin[a:b]=True; say('  %s: ford at %d, %d'%(name,*mid)+(' (was %.1f m deep, filled up with gravel)'%depth if depth>.5 else ''))
            else:
                gap[a:b]=True; dk=lv[q].max()+1.6; y[a:b]=dk; lo[a:b]=-1e9; hi[a:b]=1e9; pin[a:b]=True; e=int(24/ds); lo[max(a-e,0):a]-=6; hi[max(a-e,0):a]+=6; lo[b:b+e]-=6; hi[b:b+e]+=6
                bridges.append(dict(road=name,kind=l['kind'],a=[round(float(v),1) for v in (P[a][0],dk,P[a][1])],b=[round(float(v),1) for v in (P[b-1][0],dk,P[b-1][1])],wide=k['w'],drawn=bool(mark))); say('  %s: %s at %d, %d, %.0f m long, water %.1f m deep'%(name,'bridge' if mark else 'NEEDS A BRIDGE (none was marked)',*mid,(b-a)*ds,depth))
        old=at(np.nan_to_num(bed,nan=-999.),P,0); j=old>-900; y[j]=old[j]; pin|=j; lim=k['limit']*.97*ds      # meets a road that is there already: same height
        fix=y.copy()
        for _ in range(1500):
            e=np.diff(y); x=np.clip(e,-lim,lim)-e
            if np.abs(x).max()<.004: break
            y[1:]+=x*.5; y[:-1]-=x*.5; y=np.clip(y,lo,hi); y[pin]=fix[pin]
        y=nd.gaussian_filter1d(y,3/ds,mode='nearest'); y[j]=old[j]
        r=int(9/ds)+1; gr=np.array([abs(y[min(i+r//2,N-1)]-y[max(i-r//2,0)])/(max(min(i+r//2,N-1)-max(i-r//2,0),1)*ds) for i in range(N)]); steep=nd.binary_closing(gr>k['limit']*1.03,iterations=3)&~gap; w,c=nd.label(steep)
        for i in range(1,c+1):
            q=np.where(w==i)[0]
            if len(q)*ds>6: worst.append(dict(road=name,kind=l['kind'],start=[round(float(v)) for v in P[q[0]]],end=[round(float(v)) for v in P[q[-1]]],long=round(len(q)*ds),deg=round(float(np.degrees(np.arctan(gr[q].max()))),1),limit=round(float(np.degrees(np.arctan(k['limit']))),1)))
        hw=k['w']/2; reach=hw+44.; box=(max(int((P[:,1].min()-reach+half)/S),0),min(int((P[:,1].max()+reach+half)/S)+2,n),max(int((P[:,0].min()-reach+half)/S),0),min(int((P[:,0].max()+reach+half)/S)+2,n)); size=max(box[1]-box[0],box[3]-box[2]); r0=min(box[0],n-size); c0=min(box[2],n-size); Q=P-np.array([c0*S-half,r0*S-half]); D,T,_=C.near_line(Q.copy(),size,0.,S,reach); sl=(slice(r0,r0+size),slice(c0,c0+size)); a=D<reach; h=H[sl]; dd=D[a]; t=T[a]; v=np.interp(t,np.arange(N),y).astype('f4'); no=np.interp(t,np.arange(N),gap.astype(float))>.5; o=np.maximum(dd-hw,0); soft=np.maximum(o-1.2,0); up=v+np.minimum(soft,6)*k['cut']+np.maximum(soft-6,0)*2.6; dn=v-np.minimum(soft,8)*k['fill']-np.maximum(soft-8,0)*1.8      # high banks get steeper, so they end before the hill does
        ho=h[a]; new=np.clip(ho,dn,up); inbed=o<=0
        xg=(np.nonzero(a)[1]+c0)*S-half; zg=(np.nonzero(a)[0]+r0)*S-half; bump=C.fbm(xg[None].astype('f4'),zg[None].astype('f4'),7,2,600)[0]*k['bump']; new=np.where(inbed,v+bump-(dd/hw)**2*.06,new); keep=no|(np.nan_to_num(bed[sl][a],nan=-999.)>-900); h[a]=np.where(keep,ho,new); touched=np.abs(h[a]-ho)
        b=bed[sl]; bb=b[a]; bb[inbed&~keep]=v[inbed&~keep]; b[a]=bb; q=s[sl]; u=q[a]; edge=np.clip(1-(dd-hw+.6)/1.6,0,1); on=(edge>.5)&~no; u[on,0]=np.where((u[on,0]==8)&(l['kind']!='dirt'),8,k['ground']); u[:,2]=np.maximum(u[:,2],(edge*255*~no).astype('u1')); u[(o<2.6)|((touched>.6)&(o<14)),1]=0; bare=(touched>1.2)&~on&(u[:,0]<2); u[bare,0]=3; q[a]=u
        done.append(dict(name=name,kind=l['kind'],wide=k['w'],pts=[[round(float(x),1),round(float(yy),2),round(float(z),1)] for (x,z),yy in list(zip(P,y))[::3]]+[[round(float(P[-1][0]),1),round(float(y[-1]),2),round(float(P[-1][1]),1)]])); say('%-10s %-26s %5.0f m, climbs %3.0f m, steepest %4.1f degrees'%(l['kind'],name,ds*(N-1),np.clip(np.diff(y),0,None).sum(),np.degrees(np.arctan(gr[~gap].max() if (~gap).any() else 0))))
    say('Roads: '+', '.join('%s %.1f km'%(k,v/1000) for k,v in total.items() if v)+'. Ground moved on %.2f%% of the map, most %.1f m.'%((np.abs(H-base)>.05).mean()*100,np.abs(H-base).max()))
    if worst: say('TOO STEEP, %d parts (draw these again, or make them a hill climb):'%len(worst)); [say('  %s (%s): %d m from (%d, %d) to (%d, %d), %.1f degrees, the most for this kind is %.1f'%(w['road'],w['kind'],w['long'],*w['start'],*w['end'],w['deg'],w['limit'])) for w in worst]
    else: say('No part is too steep.')
    os.makedirs(dst,exist_ok=True); [shutil.copy(src+'/'+f,dst+'/'+f) for f in('water.bin','level.bin','flow.bin')]; m.update(id=os.path.basename(dst.rstrip('/')),name=m['name']+' with roads',roads=done,bridges=bridges,places=d.get('places',[]),notes=d.get('notes',[]),too_steep=worst); K.save(dst,m,H,s); open(dst+'/roads_report.txt','w').write('\n'.join(rep)+'\n')
    pic=K.shaded(H,s[...,0],s[...,1]/255.,L); Image.fromarray(pic).save(dst+'/map.jpg',quality=86); im=K.overview(pic,m,dst+'/overview.jpg'); q=ImageDraw.Draw(im); px=lambda x,z:((x+half)/S,(z+half)/S)
    for l in done: q.line([px(p[0],p[2]) for p in l['pts']],fill={'highway':(243,227,184),'dirt':(215,154,85),'trail':(255,214,120),'climb':(255,122,60)}[l['kind']],width=max(3,int(l['wide']/S)+2),joint='curve')
    for w in worst: a,b=px(*w['start']),px(*w['end']); x,y=(a[0]+b[0])/2,(a[1]+b[1])/2; q.ellipse([x-26,y-26,x+26,y+26],outline=(255,40,30),width=7)
    for p in d.get('places',[]): x,y=px(p['x'],p['z']); q.ellipse([x-10,y-10,x+10,y+10],fill=(255,217,138),outline=(20,16,10),width=3); q.text((x+16,y),p.get('name') or p.get('type',''),font=K.font(30),fill='white',stroke_width=4,stroke_fill=(20,16,10),anchor='lm')
    im.save(dst+'/overview.jpg',quality=88); return H,done,worst,bridges
if __name__=='__main__':
    if len(sys.argv)!=4: raise SystemExit(__doc__)
    main(*sys.argv[1:4])
