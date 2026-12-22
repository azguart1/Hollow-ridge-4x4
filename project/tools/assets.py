"""Makes the ground textures and all the sounds from scratch."""
import numpy as np, wave
from PIL import Image
from scipy import ndimage as nd
R=np.random.default_rng(5); n=512
def tn(sig,seed): 
    v=nd.gaussian_filter(np.random.default_rng(seed).standard_normal((n,n)),sig,mode='wrap'); return (v-v.mean())/v.std()
def save(name,base,layers):
    o=np.ones((n,n,3))*np.array(base,float)
    for a,c in layers: o+=a[...,None]*np.array(c,float)
    Image.fromarray(o.clip(0,255).astype('u1')).save(f'tex/{name}.png')
save('grass',(74,82,44),[(tn((3,.7),1),(12,13,7)),(tn(1,2),(10,12,6)),(tn(14,3),(9,7,2))])
save('dirt',(132,104,72),[(tn(1,4),(12,10,8)),(tn(5,5),(12,10,7)),(tn(24,6),(8,6,4)),(np.clip(tn(2.2,7)-1.5,0,2),(30,28,24))])
a=np.abs(tn(9,8)); save('rock',(98,92,84),[(tn(1,9),(9,9,9)),(tn((2,12),10),(13,12,11)),(np.clip(.16-a,0,.16)*6,(-48,-46,-42)),(tn(30,11),(8,7,6))])
save('snow',(228,234,241),[(tn(2,12),(4,4,3)),(tn(18,13),(7,6,4))])
save('mud',(74,56,40),[(tn(2,14),(8,7,5)),(tn(9,15),(12,9,7))])
sr=22050
def wav(name,x,g=.8):
    if name in ('engine','gravel','wind','water','crash','winch','rain','squelch','thud','knock','creak','scrape'): return      # these are made by tools/sound now
    x=np.asarray(x,float); x=x/np.abs(x).max()*g; w=wave.open(f'sfx/{name}.wav','wb'); w.setnchannels(1);w.setsampwidth(2);w.setframerate(sr); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def band(L,lo,hi,seed):
    f=np.fft.rfft(np.random.default_rng(seed).standard_normal(L)); q=np.fft.rfftfreq(L,1/sr); f[(q<lo)|(q>hi)]=0; return np.fft.irfft(f,L)/1
# V8 loop at 1500 rpm: 100 firings a second, uneven bank rumble; exactly 1 second so it loops cleanly
t=np.arange(sr)/sr; x=0
for k,a in [(12.5,.25),(25,.35),(50,.8),(75,.35),(100,1),(150,.4),(200,.6),(250,.25),(300,.35),(400,.22),(500,.14),(700,.08)]: x=x+a*np.sin(2*np.pi*k*t+k*1.7)
x=np.tanh(x*.9)+band(sr,80,2400,1)*1.2*(.5+.5*np.sin(2*np.pi*100*t))/np.std(band(sr,80,2400,1))*.07; wav('engine',x,.75)
x=band(sr*2,150,3500,2); x*=1+.6*np.clip(band(sr*2,4,30,3)/np.std(band(sr*2,4,30,3)),-1,2); wav('gravel',x,.6)
x=band(sr*6,60,700,4)*(1+.5*np.sin(2*np.pi*np.arange(sr*6)/(sr*6)*2)); wav('wind',x,.5)
x=band(sr*2,300,5000,6); wav('water',x,.5)
e=np.exp(-np.arange(int(sr*.6))/sr*9); L=len(e); x=band(L,60,1800,7)*e*3/np.std(band(L,60,1800,7))+np.sin(2*np.pi*70*np.arange(L)/sr)*e*2; wav('crash',x)
tt=np.arange(int(sr*.7))/sr; wav('chime',sum(np.sin(2*np.pi*f*tt)*np.exp(-tt*5)*(tt>d) for f,d in((880,0),(1174.7,.09),(1760,.18))),.5)
tt=np.arange(int(sr*1.6))/sr; wav('fanfare',sum(np.sin(2*np.pi*f*tt)*np.exp(-np.clip(tt-d,0,9)*3)*(tt>=d) for f,d in((523,0),(659,.15),(784,.3),(1046,.45))),.5)
x=np.sign(np.sin(2*np.pi*90*t))*.3+np.sin(2*np.pi*180*t)+np.sin(2*np.pi*540*t)*.3; wav('winch',x,.35)
tt=np.arange(int(sr*.06))/sr; wav('click',np.sin(2*np.pi*1200*tt)*np.exp(-tt*70),.35)
# a friendly two note radio call with a breath of static, and a camera shutter
tt=np.arange(int(sr*.62))/sr; L=len(tt); hiss=band(L,900,4200,11)/np.std(band(L,900,4200,11)); wav('radio',sum(np.sin(2*np.pi*f*tt+.25*np.sin(2*np.pi*f*2*tt))*np.clip((tt-a)*90,0,1)*np.clip((b-tt)*60,0,1) for f,a,b in((784,.07,.19),(1046.5,.21,.38)))+hiss*.09*np.clip(tt*40,0,1)*np.clip((.6-tt)*6,0,1),.32)
tt=np.arange(int(sr*.22))/sr; L=len(tt); n=band(L,700,7000,12)/np.std(band(L,700,7000,12)); wav('shutter',n*(np.exp(-tt*130)+(tt>.085)*np.exp(-np.clip(tt-.085,0,1)*95)*.8),.4)
x=band(sr*3,900,7000,9)+band(sr*3,120,600,10)*.5; p=np.zeros(sr*3); q=np.random.default_rng(11); tk=np.exp(-np.arange(400)/60)*np.sin(np.arange(400)*.9)
for i in q.integers(0,sr*3-400,500): p[i:i+400]+=tk*q.uniform(.2,1)
wav('rain',x/x.std()*.25+p*.35,.5)
# sucking mud: slow wet pops, each one a low note that slides up
x=band(sr*2,60,420,12); x=x/x.std()*.25*(1+.6*np.sin(2*np.pi*3*np.arange(sr*2)/sr)); q=np.random.default_rng(13)
for i in q.integers(0,sr*2-3000,34):
    L=int(q.integers(700,2900)); tt=np.arange(L)/sr; f=q.uniform(90,240); x[i:i+L]+=np.sin(2*np.pi*(f*tt+f*q.uniform(1,5)*tt**2))*np.sin(np.pi*np.arange(L)/L)**.7*q.uniform(.3,1.1)
e=np.minimum(1,np.minimum(np.arange(sr*2),np.arange(sr*2)[::-1])/600); wav('squelch',x*e,.6)
