"""Pictures and sounds for rocks and logs, made from scratch. Run from the project folder: python3 tools/obstacle_assets.py"""
import numpy as np, wave
from PIL import Image
from scipy import ndimage as nd
n=512
def tn(sig,seed): v=nd.gaussian_filter(np.random.default_rng(seed).standard_normal((n,n)),sig,mode='wrap'); return (v-v.mean())/v.std()
def save(name,o): Image.fromarray(np.clip(o,0,255).astype('u1')).save(f'tex/{name}.png')
def col(base,layers):
    o=np.ones((n,n,3))*np.array(base,float)
    for a,c in layers: o+=a[...,None]*np.array(c,float)
    return o
# stone: grain, soft patches, dark cracks and pale lichen spots
cr=np.abs(tn(13,1)+.35*tn(4,2)); cr2=np.abs(tn(26,3)+.2*tn(3,4)); li=np.clip(tn(5,5)+.6*tn(1.5,6)-1.9,0,1)
save('stone',col((112,107,99),[(tn(.8,7),(9,9,9)),(tn(3,8),(10,9,8)),(tn(22,9),(12,10,7)),(np.clip(.10-cr,0,.10)*10,(-46,-45,-42)),(np.clip(.07-cr2,0,.07)*14,(-38,-37,-35)),(li,(38,40,26))]))
# bark: long plates with deep dark cracks. The picture's up is along the log
plate=np.abs(tn((26,5),11)+.45*tn((9,2.5),12)); ridge=np.clip(plate*1.1,0,1.4)
save('bark',col((52,40,30),[(ridge,(48,39,31)),(tn((5,1),13),(8,7,6)),(tn(1,14),(6,5,5)),(tn(30,15),(6,5,3))]))
dash=np.clip(tn((1.6,9),16)-1.5,0,1.2); knot=np.clip(tn((5,11),17)-2.1,0,1)
save('birch',col((186,181,170),[(tn((2,14),18),(9,9,9)),(tn(1,19),(5,5,5)),(tn(24,20),(10,9,6)),(dash,(-120,-118,-112)),(knot,(-170,-168,-160))]))
# cut wood: rings around the middle, with a few drying cracks
y,x=np.mgrid[0:n,0:n]/n-.5; r=np.hypot(x,y)*2+.02*tn(30,21); a=np.arctan2(y,x)
ring=.5+.5*np.sin(r*r*60+r*70); crack=sum(np.clip(1-np.abs(np.angle(np.exp(1j*(a-b))))*r*70,0,1)*(r<l) for b,l in((.4,.9),(1.9,.5),(3.3,.75),(-1.2,.6)))
save('wood',col((176,140,94),[(ring,(-34,-34,-28)),(tn(1,22),(5,5,4)),(tn(12,23),(8,7,5)),(np.clip(crack,0,1),(-90,-78,-56)),(np.clip(r-.9,0,.1)*10,(-70,-62,-48))]))
sr=22050
def wav(name,x,g=.8):
    x=np.asarray(x,float); x=x/np.abs(x).max()*g; w=wave.open(f'sfx/{name}.wav','wb'); w.setnchannels(1);w.setsampwidth(2);w.setframerate(sr); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def band(L,lo,hi,seed): f=np.fft.rfft(np.random.default_rng(seed).standard_normal(L)); q=np.fft.rfftfreq(L,1/sr); f[(q<lo)|(q>hi)]=0; v=np.fft.irfft(f,L); return v/v.std()
t=np.arange(int(sr*.35))/sr; L=len(t)      # tire dropping off an edge
wav('thud',np.sin(2*np.pi*(58-40*t)*t)*np.exp(-t*16)*2.2+band(L,60,500,31)*np.exp(-t*26)*.6+band(L,800,2500,32)*np.exp(-t*80)*.15,.8)
t=np.arange(int(sr*.4))/sr; L=len(t)      # hollow knock of a log
wav('knock',sum(np.sin(2*np.pi*f*t)*np.exp(-t*d)*g for f,d,g in((118,17,1.2),(196,24,.8),(331,34,.5),(540,50,.25)))+band(L,100,1500,33)*np.exp(-t*60)*.35,.8)
L=sr*2; g=1+.8*np.clip(band(L,6,45,35),-1,2)      # steel dragged over stone, loops
f=np.arange(L)/sr; wav('scrape',(band(L,500,4200,34)*.7+band(L,90,420,36)*.8+sum(np.sin(2*np.pi*k*f) for k in(730,1165,1890))*.16)*g,.6)
L=int(sr*1.1); t=np.arange(L)/sr; x=np.zeros(L); r=np.random.default_rng(37); p=.03      # wood giving way under a load: a run of tiny cracks
while p<.95:
    i=int(p*sr); m=min(L-i,1500); u=np.arange(m)/sr; k=r.uniform(180,420); x[i:i+m]+=np.sin(2*np.pi*k*u)*np.exp(-u*r.uniform(70,130))*r.uniform(.3,1)*np.sin(np.pi*p); p+=r.uniform(.012,.05)*(1.4-p)
wav('creak',x+band(L,150,900,38)*.04*np.sin(np.pi*t/1.1),.6)
