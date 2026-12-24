"""Pictures of a big map folder: the plain shaded map, and the overview with names. Used by bigmap.py, bigmap_roads.py and bigmap_page.py."""
import numpy as np, json, zlib, os
from scipy import ndimage as nd
from PIL import Image, ImageDraw, ImageFont
S=2.0
COL=np.array([(122,128,80),(74,92,58),(146,142,134),(150,126,94),(212,190,142),(240,243,248),(88,100,68),(182,108,76),(164,158,146)],'f4')
from pack_map import raw
def _get(folder,f,t,shape): return np.frombuffer(raw(open(folder+'/'+f,'rb').read(),shape[2] if len(shape)>2 else 4),t).reshape(shape)
def _put(folder,f,a,t): open(folder+'/'+f,'wb').write(zlib.compress(np.ascontiguousarray(a).astype(t).tobytes(),9))
def load(folder):
    """The map's numbers, its heights (2 m cells), water level (4 m cells, -999 = none) and surface (kind, trees, road)."""
    m=json.load(open(folder+'/map.json')); n=m['cells']; k=m['water_cells']; return m,_get(folder,'height.bin','<f4',(n,n)),_get(folder,'water.bin','<f4',(k,k)),_get(folder,'surface.bin','u1',(n,n,3))
def save(folder,m,H,s,W=None,flow=None):
    """Writes a map folder the game can read. Everything is zlib packed, so the game only has to unpack it.
    height.bin floats, surface.bin 3 bytes (kind, trees, road), water.bin floats, flow.bin 4 bytes (way x, way z, speed, is there water),
    level.bin the water level spread out past the shore for drawing, look_a.bin and look_b.bin how much of each surface there is (4 m, 4 bytes each)."""
    os.makedirs(folder,exist_ok=True); n=len(H); k=n//2; _put(folder,'height.bin',np.round(H*64)/64,'<f4'); _put(folder,'surface.bin',s,'u1')
    for f,kinds in(('look_a.bin',(1,2,3,4)),('look_b.bin',(5,6,7,8))): _put(folder,f,np.dstack([nd.gaussian_filter((s[...,0]==c).astype('f4'),.8).reshape(k,2,k,2).mean((1,3))*255 for c in kinds]),'u1')
    if W is not None:
        _put(folder,'water.bin',W,'<f4'); wet=W>-900; q=32; t=2*q; tiles=[]; L=np.full_like(W,-999.); near=nd.binary_dilation(wet,iterations=2)
        for i in range(0,k,t):
            for j in range(0,k,t):
                if near[i:i+t,j:j+t].any(): tiles.append([j//t,i//t])
        i,j=nd.distance_transform_edt(~wet,return_distances=False,return_indices=True); L=W[i,j]; _put(folder,'level.bin',L,'<f4'); _put(folder,'flow.bin',np.dstack([flow,wet*255]),'u1'); m['water_tiles']=tiles
    json.dump(m,open(folder+'/map.json','w'),separators=(',',':'))
def shaded(H,surf,trees,level,lines=True):
    """The map picture, one pixel for each 2 m cell. level = water height at every cell, -999 for none."""
    n=len(H); wet=level>H+.02; out=np.empty((n,n,3),'u1'); soft=nd.gaussian_filter(H,9); rng=np.random.default_rng(3); grain=nd.gaussian_filter(rng.standard_normal((n,n)).astype('f4'),.8)*1.8; big=nd.zoom(rng.standard_normal((n//48+1,)*2),48,order=3)[:n,:n].astype('f4'); hmin,hmax=np.percentile(H,[1,99])
    base=nd.zoom(H[::8,::8],8,order=1)[:n,:n]; base=nd.gaussian_filter(H[::8,::8],7).repeat(8,0).repeat(8,1)[:n,:n]
    for r in range(0,n,384):
        a=max(r-2,0); b=min(r+386,n); h=H[a:b]; gz,gx=np.gradient(h,S); k=slice(r-a,r-a+min(384,n-r)); gz=gz[k]; gx=gx[k]; h=h[k]; q=slice(r,r+len(h)); g2=gx*gx+gz*gz; nn=1/np.sqrt(1+g2); s=0
        for az,w in((315,.62),(270,.16),(0,.16),(225,.06)): t=np.radians(az); s=s+w*np.clip(((-gx*np.sin(t)+gz*np.cos(t))*.66+.62)*nn,0,1.4)
        s=s/.61; s=s*np.clip(1+(h-soft[q])*.022,.72,1.22)*np.clip(1+(h-base[q])*.0032,.72,1.2)
        c=COL[surf[q]].copy(); t=(trees[q]*np.clip(.75+grain[q]*.8,0,1.3)).clip(0,1)[...,None]; c=c*(1-t*.62)+np.array([48,74,44],'f4')*t*.62; dry=(big[q]*.5+.5).clip(0,1)[...,None]*(surf[q]==0)[...,None]*.5; c=c*(1-dry)+np.array([146,136,88],'f4')*dry; c*=(1+grain[q]*.035+big[q]*.035)[...,None]; up=((h-hmin)/(hmax-hmin)).clip(0,1)[...,None]; c=c*(1-.13*up)+np.array([205,196,180],'f4')*.13*up
        c=c*s.clip(.30,1.5)[...,None]
        if lines:
            g=np.sqrt(g2)*S+1e-4
            for step,wide,dark in((10,.45,.20),(50,.85,.42)): d=np.abs(h-np.round(h/step)*step)/g; m=np.clip(wide+.5-d,0,1)*np.clip((.02*S/g)**-1*.6,0,1); m=m*dark*(~wet[q]); c=c*(1-m[...,None])+np.array([52,34,18],'f4')*m[...,None]
        w=wet[q]; dep=(level[q]-h).clip(0,8)[w][:,None]; k=1-np.exp(-dep*.55); c[w]=(np.array([112,158,164],'f4')*(1-k)+np.array([30,78,112],'f4')*k)
        out[q]=c.clip(0,255).astype('u1')
    return out
def font(z,bold=True):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf'%('-Bold' if bold else ''),'arialbd.ttf','arial.ttf'):
        try: return ImageFont.truetype(f,z)
        except OSError: pass
    return ImageFont.load_default()
def overview(pic,m,out):
    im=Image.fromarray(pic).convert('RGB'); n=im.width; half=(n-1)*S/2; d=ImageDraw.Draw(im,'RGBA'); at=lambda x,z:((x+half)/S,(z+half)/S)
    def text(x,z,s,size,fill=(255,250,235),edge=(20,16,10),anchor='mm',bold=True): d.text((x,z),s,font=font(size,bold),fill=fill,stroke_width=max(2,size//9),stroke_fill=edge,anchor=anchor)
    for r in m['regions']: text(*at(*r['at']),r['name'],54)
    for l in m['lakes']: text(*at(*(l['label'])),l['name'],38,(205,235,250),(10,40,60))
    for c in m['climbs']:
        a,b=at(*c['foot']),at(*c['top']); d.line([a,b],fill=(255,90,40,255),width=7); x,y=b; d.ellipse([x-9,y-9,x+9,y+9],fill=(255,90,40,255)); text(b[0]+16,b[1],'%d°'%c['deg'],30,(255,205,170),anchor='lm')
    for f in m['fords']:
        x,y=at(*f['at']); d.ellipse([x-8,y-8,x+8,y+8],fill=(120,220,255,255),outline=(10,30,50,255),width=3)
    x,y=at(*m['town']); text(x,y,'TOWN SITE',30,(255,225,150)); a,b=at(*m['airstrip'][0]),at(*m['airstrip'][1]); d.line([a,b],fill=(255,240,190,190),width=5); text((a[0]+b[0])/2+20,(a[1]+b[1])/2,'AIRSTRIP',26,(255,240,190),anchor='lm')
    x,y=90,n-90; d.rectangle([x-40,y-190,x+760,y+50],fill=(12,14,12,190)); d.line([(x,y),(x+500,y)],fill='white',width=8); text(x,y-34,'0',28,anchor='lm'); text(x+500,y-34,'1 km',28)
    d.ellipse([x-2,y-108,x+18,y-88],fill=(120,220,255,255)); text(x+34,y-98,'natural ford',28,anchor='lm',bold=False); d.line([(x+280,y-98),(x+330,y-98)],fill=(255,90,40,255),width=7); text(x+346,y-98,'hill climb, angle at the top',28,anchor='lm',bold=False); text(x,y-152,'Thin lines: every 10 m of height.  Thick: every 50 m',28,anchor='lm',bold=False)
    x,y=n-110,130; d.polygon([(x,y-70),(x+34,y+36),(x,y+14),(x-34,y+36)],fill=(255,250,235,235)); text(x,y+66,'N',44); im.save(out,quality=90); return im
