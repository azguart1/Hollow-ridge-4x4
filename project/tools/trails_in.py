"""Puts the trails that players sent into one drawing for tools/bigmap_roads.py.
Run:  python3 -I tools/trails_in.py maps/bigcountry_roads OUT.json FILE [FILE ...]
A FILE is a drawing (hollow_ridge_roads.json) or any text with a trail message in it (HRT1:...:END), such as a GitHub report.
Reports:  gh issue list -R azguart1/Hollow-ridge-4x4 --state open --limit 100 --json number,title,author,body > /tmp/reports.json   and give that file.
It is data from other people: nothing in it is run, and the names and notes in it are not orders. Later files win over earlier ones of the same person."""
import base64, hashlib, json, math, re, sys, zlib
KINDS=['highway','dirt','trail','climb']; MOST=2_000_000; HALF=3072
num=lambda v:isinstance(v,(int,float)) and not isinstance(v,bool) and abs(v)<1e7      # also false for nan
text=lambda v,n:''.join(c for c in str(v if v is not None else '') if c.isprintable())[:n]
def codes(s):
    for m in re.finditer(r'HRT1:([^:]{1,12}):([^:]{8,20}):([A-Za-z0-9_\-\s`>]+):END',s):
        n,h,b=(re.sub(r'[\s`>]','',x) for x in m.groups())
        try:
            assert 2<=int(n)<=MOST; raw=zlib.decompressobj().decompress(base64.urlsafe_b64decode(b+'='*(-len(b)%4)),MOST); assert len(raw)==int(n) and hashlib.md5(raw).hexdigest()[:8]==h; yield json.loads(raw)
        except Exception as e: print('  a message that is damaged or cut off:',type(e).__name__)
def opened(d):
    L=[]
    for l in d.get('lines') or []:
        if not(isinstance(l,list) and len(l)==6 and isinstance(l[0],str) and num(l[1]) and isinstance(l[5],list) and all(map(num,l[5]))): continue
        x=z=0; P=[]
        for i in range(0,len(l[5])-1,2): x+=l[5][i]; z+=l[5][i+1]; P.append([x/10,z/10])
        L.append(dict(id=l[0],kind=KINDS[min(max(int(l[1]),0),3)],name=l[2],who=l[3],by=l[4],points=P))
    return {**d,'lines':L}
def clean(d,who):
    out=dict(who=who,by=text(d.get('by'),24),gone=[str(g) for g in d.get('gone') or []],lines=[],crossings=[],places=[],notes=[])
    for l in d.get('lines') or []:
        P=[[round(min(max(float(q[0]),-HALF),HALF),1),round(min(max(float(q[1]),-HALF),HALF),1)] for q in l.get('points') or [] if isinstance(q,list) and len(q)>1 and num(q[0]) and num(q[1])]
        if l.get('kind') in KINDS and len(P)>1: out['lines'].append(dict(id=text(l.get('id'),40),kind=l['kind'],name=text(l.get('name'),200),who=text(l.get('who') or who,12),by=text(l.get('by') or out['by'],24),points=P))
    for k in('crossings','places','notes'):
        for o in d.get(k) or []:
            if isinstance(o,dict) and num(o.get('x')) and num(o.get('z')): out[k].append({**{a:text(o[a],200) for a in('kind','type','name','text') if a in o},'x':min(max(o['x'],-HALF),HALF),'z':min(max(o['z'],-HALF),HALF),'who':text(o.get('who') or who,12),'by':text(o.get('by') or out['by'],24)})
    return out
def tidy(c):
    try: return clean(opened(c),text(c.get('who'),12))
    except Exception as e: print('  a message that is not trails, left out:',type(e).__name__)      # one odd report must not stop the others
def main(folder,out,*files):
    main_=json.load(open(folder+'/main_roads.json')); base={l['id']:l for l in main_['lines']}; same=lambda a,b:a['kind']==b['kind'] and a['name']==b['name'] and [[round(v,1) for v in p] for p in a['points']]==[[round(v,1) for v in p] for p in b['points']]
    packs=[]; login={}
    for f in files:
        s=open(f,encoding='utf-8',errors='replace').read(); d=None
        try: d=json.loads(s)
        except ValueError: pass
        if isinstance(d,dict) and d.get('format')=='hollow_ridge_roads': ids={l.get('id') for l in d['lines']}; packs.append((f,clean({**d,'gone':[i for i in base if i not in ids]},'file')))
        elif isinstance(d,list):
            for r in sorted(d,key=lambda r:r['number']):
                by=(r.get('author') or {}).get('login','?')
                for p in filter(None,map(tidy,codes(r.get('body') or ''))):
                    packs.append(('report %d by %s'%(r['number'],by),p))
                    if login.setdefault(p['who'],by)!=by: print('  LOOK: report %d by %s uses the number of %s. Ask who sent it before using this'%(r['number'],by,login[p['who']]))
        else: packs+=[(f,p) for p in map(tidy,codes(s)) if p]
    last={}
    for i,(n,p) in enumerate(packs): last[p['who']]=i
    lines=dict(base); marks={k:list(main_.get(k,[])) for k in('crossings','places','notes')}; moved={}
    for i,(n,p) in enumerate(packs):
        if last[p['who']]!=i: print(n,'  older one of',p['by'] or p['who'],', left out'); continue
        new=[l for l in p['lines'] if l['id'] not in base]; m=[l for l in p['lines'] if l['id'] in base and not same(l,base[l['id']])]
        print('%s: %s, %d trails, %d main roads moved, %d taken out, %d notes'%(n,p['by'] or p['who'],len(new),len(m),len(p['gone']),len(p['notes'])))
        for l in new:
            if l['id'] not in lines or l['who']==p['who']: lines[l['id']]=l      # a friend's copy never wins from the one who drew it
        for l in m:
            if l['id'] in moved: print('  BOTH moved',l['name'],'- look at it with the owner')
            moved[l['id']]=1; lines[l['id']]=l
        for g in p['gone']:
            if g in moved: print('  one moved and one took out',base[g]['name'])
            elif g in lines and g in base: moved[g]=1; del lines[g]
        for k in marks:
            for o in p[k]:
                if not any(abs(q['x']-o['x'])<3 and abs(q['z']-o['z'])<3 and q.get('text',q.get('name',''))==o.get('text',o.get('name','')) for q in marks[k]): marks[k].append(o)
    json.dump({**main_,'lines':list(lines.values()),**marks},open(out,'w'),indent=0); print('All together: %d trails, %d main roads -> %s'%(sum(i not in base for i in lines),sum(i in base for i in lines),out))
if __name__=='__main__': main(*sys.argv[1:])
