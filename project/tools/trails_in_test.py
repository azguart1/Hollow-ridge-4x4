"""Checks that odd reports do not stop tools/trails_in.py. Run:  python3 tools/trails_in_test.py   (from the project folder)"""
import base64, hashlib, json, os, subprocess, sys, tempfile, zlib
def code(o):
    raw=(o if isinstance(o,str) else json.dumps(o)).encode(); return 'HRT1:%d:%s:%s:END'%(len(raw),hashlib.md5(raw).hexdigest()[:8],base64.urlsafe_b64encode(zlib.compress(raw)).decode().rstrip('='))
def msg(who,id_,pts,**k): return code(dict(v=1,map='bigcountry',who=who,by='Ben',lines=[[id_,2,'A trail',who,'Ben',pts]],**k))
good=[0,0,500,500,300,0]; R=[
    ('ben',msg('aaaaaaaaaa','r1',good)),('odd','no trails here'),('odd',code('[1,2]')),('odd',code('{"who":"x","lines":5}')),('odd',code('{"who":"x","lines":[["q",2,"n","x","x",[1'+'0'*400+',0,1,1]]]}')),
    ('odd',code('{"who":"y","lines":[["q2",2,"n","y","y",[1e999,0,-1e999,1]]],"notes":[{"x":NaN,"z":1,"text":"a"},{"x":9e6,"z":1,"text":"far"}]}')),('odd',code('['*50000)),('odd',code('x'*2000001)),('sam',msg('bbbbbbbbbb','r2',good)),('thief',msg('aaaaaaaaaa','r3',good))]
bad=0
def ok(n,g):
    global bad; bad+=not g; print('CHECK',"ok  " if g else 'FAIL',n)
with tempfile.TemporaryDirectory() as d:
    f,o=os.path.join(d,'r.json'),os.path.join(d,'o.json'); json.dump([dict(number=i,title='t',author=dict(login=a),body=b) for i,(a,b) in enumerate(R)],open(f,'w'))
    p=subprocess.run([sys.executable,'-I','tools/trails_in.py','maps/bigcountry_roads',o,f],capture_output=True,text=True); ok('it gets to the end',p.returncode==0); print(p.stdout,p.stderr[-600:])
    if p.returncode==0:
        s=open(o).read(); j=json.loads(s); ids=[l['id'] for l in j['lines']]; ok('good trails are in','r2' in ids and ('r1' in ids or 'r3' in ids)); ok('nothing that is not a number','NaN' not in s and 'Infinity' not in s); ok('marks stay on the map',all(abs(n['x'])<=3072 for n in j['notes'])); ok('says when somebody uses the number of another','LOOK: report 9 by thief' in p.stdout)
print('%d bad'%bad); sys.exit(bad>0)
