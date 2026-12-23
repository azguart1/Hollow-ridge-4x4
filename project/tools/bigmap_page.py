"""Packs the road drawing page into one file that works without internet: python3 tools/bigmap_page.py maps/bigcountry OUT/Draw_roads.html"""
import sys, os, io, json, base64, numpy as np
from PIL import Image
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import bigmap_look as K
folder,out=sys.argv[1],sys.argv[2]; m,H,W,s=K.load(folder); n=m['water_cells']; h=H.reshape(n,2,n,2).mean((1,3)); L=W; low=H.reshape(n,2,n,2).mean((1,3)); deep=np.where(L>low,L-low,0).clip(0,12.7)
SC=40; v=np.round(h*SC).clip(0,65535).astype('u2'); im=np.dstack([v>>8,v&255,np.round(deep*20)]).astype('u1'); b=io.BytesIO(); Image.fromarray(im).save(b,'PNG',optimize=True); u=lambda t,d:'data:%s;base64,'%t+base64.b64encode(d).decode()
meta={k:m[k] for k in('id','name','cells','step','regions','lakes','fords','climbs','town','airstrip','easy')}; meta['hscale']=SC; meta['climbs']=[{k:c[k] for k in('name','deg','foot','top')} for c in m['climbs']]
t=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'bigmap_page.html'),encoding='utf-8').read().replace('/*META*/',json.dumps(meta,separators=(',',':')).replace('<','\\u003c')).replace('/*MAP*/',u('image/jpeg',open(folder+'/map.jpg','rb').read())).replace('/*HEIGHT*/',u('image/png',b.getvalue()))
os.makedirs(os.path.dirname(os.path.abspath(out)),exist_ok=True); open(out,'w',encoding='utf-8').write(t); print(out,'%.1f MB'%(len(t)/1e6))
