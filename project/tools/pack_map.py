"""Packs a big map folder smaller, without losing anything. Run:  python3 tools/pack_map.py maps/bigcountry_roads
Every .bin is one square picture of bytes (heights are 4 bytes each). A lossless WebP guesses each one from its neighbours, so ground packs to less than half of zlib.
The names stay the same: the game and tools/bigmap_look.py look at the first four bytes to see which kind a file is. Takes about ten minutes. Never run it on maps/bigcountry.
The normal map:  python3 tools/pack_map.py data      (only data/height.bin, after the other tools have run)"""
import sys,io,json,zlib,hashlib
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
def raw(b,bands=0):
    """The plain bytes of a map file, whichever way it was packed."""
    if b[:4]!=b'RIFF': return zlib.decompress(b)
    i=Image.open(io.BytesIO(b)); return i.convert('RGBA' if bands==4 else 'RGB' if bands==3 else i.mode).tobytes()
def heights(f,n=1024):
    """data/height.bin of the normal map as numbers, packed or plain."""
    import numpy as np
    b=open(f,'rb').read(); return np.frombuffer(b if len(b)==n*n*4 else raw(b,4),'<f4').reshape(n,n)
def pack(r,s,c):
    o=io.BytesIO(); Image.frombytes('RGBA' if c==4 else 'RGB',(s,s),r).save(o,'WEBP',lossless=True,quality=100,method=6,exact=True); b=o.getvalue(); assert hashlib.sha256(raw(b,c)).digest()==hashlib.sha256(r).digest(); return b
if __name__=='__main__':
    folder=sys.argv[1].rstrip('/')
    if folder=='data': r=heights('data/height.bin').tobytes(); b=pack(r,1024,4); open('data/height.bin','wb').write(b); sys.exit('%d -> %d, same bytes inside'%(len(r),len(b)))
    if folder.endswith('/bigcountry'): sys.exit('That folder must stay as it is')
    m=json.load(open(folder+'/map.json')); n=m['cells']; k=m['water_cells']; was=now=0
    for f,s,c in [('height.bin',n,4),('surface.bin',n,3),('look_a.bin',k,4),('look_b.bin',k,4),('flow.bin',k,4),('level.bin',k,4),('water.bin',k,4)]:
        old=open(folder+'/'+f,'rb').read(); r=raw(old,c); assert len(r)==s*s*c; b=pack(r,s,c)
        if len(b)<len(old): open(folder+'/'+f,'wb').write(b)
        was+=len(old); now+=min(len(b),len(old)); print('%-12s %9d -> %9d  same bytes inside: %s'%(f,len(old),min(len(b),len(old)),hashlib.sha256(r).hexdigest()[:16]),flush=True)
    print('together %d -> %d'%(was,now))
