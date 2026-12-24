"""Plays the money game 300 times with the numbers in data/ and says after how many minutes a player can buy what. Run it in the project folder after changing money.json or side.json.
A rough guess of how people play: more places and harder trails as the truck gets better, some objectives, some repairs. 'was' are the numbers from before 0.25, to compare."""
import json,math,random,sys
W=json.load(open('data/world.json')); M=json.load(open('data/jobs/money.json')); S=json.load(open('data/side.json'))['pay']
def ln(p): return sum(math.dist(p[i],p[i-1]) for i in range(1,len(p)))
paths=W['paths'] if isinstance(W['paths'],list) else list(W['paths'].values())
sides=[(p.get('name'),int(p.get('stars',1)),ln(p['pts'])) for p in paths if p.get('stars') and 'pts' in p]
if __name__=='__main__' and len(sys.argv)<2:
    from collections import Counter; print(len(sides),Counter(s[1] for s in sides), {k:round(sum(s[2] for s in sides if s[1]==k)/max(1,sum(1 for s in sides if s[1]==k))) for k in (1,2,3,4)}, len(W['landmarks'])); 
NEW=dict(rate=M['rate'],ff=M['first_finish'],fg=M['first_gold'],sf=S['first'],ft=M['first_of_type'],place=M['place'],crate=M['crate'],start=M['start'])
OLD=dict(rate=[120,135,150,170],ff=[300,600,900,1200],fg=[200,400,600,800],sf=[200,400,600,800],ft=200,place=400,crate=150,start=400)
r50=lambda x:max(50,round(x/50)*50)
UP=[('tires1',500,1),('lift1',700,1),('engine1',600,1),('winch',1200,2),('tires2',1200,2),('armor1',500,2),('lift2',1500,2),('lockers',1600,3),('engine2',1400,3),('snorkel',900,3),('tires3',2600,3),('truck2',5500,3),('lift3',2800,4),('engine3',3000,4),('armor2',1300,4),('lights',350,4),('trailer1',1800,4),('truck3',6500,4),('trailer2',4200,4),('truck4',9000,4),('trailer3',9500,4)]
def run(E,seed,log=False):
    R=random.Random(seed); m=E['start']; t=0; have=0; out=[]; done=set(); spent=0
    trails=[(n,st,M['trail_par'][n]) for n,st in [(x['name'],x['stars']) for x in W['trails']]]
    places=len(W['landmarks']); crates=30; types=6; kind=['','']
    while have<len(UP) and t<3000:
        # how hard a thing this truck can do: 1 stock, 2 with tires and lift, 3 with winch, tires 2, lift 2; 4 with lockers, engine 2, tires 3
        skill=1 if have<3 else 2 if have<7 else 3 if have<11 else 4
        o=[]
        for n,st,par in trails:
            for d,w in ((0,.7),(1,.7 if st>=3 else .5)):
                if st<=skill: o.append((('t',n,d),st,par/60*1.25*w,par/60,(E['ff'][st-1]+E['fg'][st-1]*(R.random()<.5))*w))
        for n,st,l in sides:
            for d,w in ((0,.7),(1,.7 if st>=3 else .5)):
                if st<=skill: v=S['speed'][st-1]; o.append((('s',n,d),st,l/v*1.25/60*w,l/v/60,E['sf'][st-1]*w))
        new=[x for x in o if x[0] not in done]
        if R.random()<.4 or not new:      # an objective
            st=min(skill,R.choice([1,1,2,2,3])); mins=R.uniform(2.5,6); first=E['ft'] if types>0 else 0; types-=1; k='j%d'%R.randint(0,5)
            fresh=1.0 if k in kind else 1.25; pay=r50(mins*E['rate'][st-1]*R.choice([1,1,1.15,1.3])*R.choice([.8,1,1])*fresh+first); drive=mins*1.1+1.5
        else:
            near=R.sample(new,min(5,len(new))); x=max(near,key=lambda y:y[1]+R.random()); st=x[1]; k=x[0][0]; fresh=1.0 if k in kind else 1.25
            pay=r50(x[2]*E['rate'][st-1]*fresh*R.choice([.8,1])+x[4]); done.add(x[0]); drive=x[3]*(1.2+.25*(st-1))+2.0      # a try or two on hard ones
        kind=[kind[1],k]
        t+=drive; m+=pay
        if places and R.random()<.12: places-=1; m+=E['place']
        if crates and R.random()<.18: crates-=1; m+=E['crate']
        m-=min(m,R.choice([0,0,40,80])*st)      # repairs and fuel
        while have<len(UP) and m>=UP[have][1]: m-=UP[have][1]; have+=1; out.append((UP[have-1][0],t))
        t+=.5
    return dict(out),len(done)
def show(E,name):
    rs=[run(E,s) for s in range(300)]; print(name)
    for u,c,_ in UP:
        a=sorted(r[0].get(u,9999) for r in rs); print('  %-9s $%-5d %6.0f min  (%.0f to %.0f)'%(u,c,a[150],a[30],a[270]))
if __name__=='__main__' and len(sys.argv)<2: show(OLD,'was'); show(NEW,'now')
