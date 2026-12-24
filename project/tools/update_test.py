"""A pretend GitHub for testing the updater. Usage: python3 update_test.py PORT, then run the game with
-- --update=good --update-test=http://127.0.0.1:PORT/good   (or bad, same, down, stall, wrong)"""
import sys,time,json,io,zipfile,hashlib
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
P=int(sys.argv[1]); b=io.BytesIO()
with zipfile.ZipFile(b,'w',zipfile.ZIP_DEFLATED) as z: z.writestr('HollowRidge4x4.exe','MZ new game'+'x'*200000)
Z=b.getvalue(); b=io.BytesIO()
with zipfile.ZipFile(b,'w') as z: z.writestr('HollowRidge4x4.exe','this is no program'+'x'*200000)
W=b.getvalue()
class H(BaseHTTPRequestHandler):
    def do_GET(s):
        k=s.path.strip('/')
        if k=='zip': out=Z
        elif k=='wrongzip': out=W
        elif k=='stallzip': s.send_response(200); s.send_header('Content-Length',str(len(Z))); s.end_headers(); s.wfile.write(Z[:100]); s.wfile.flush(); time.sleep(60); return
        elif k in('good','bad','same','stall','wrong'):
            d=hashlib.sha256(W if k=='wrong' else Z if k!='bad' else b'something else').hexdigest()
            out=json.dumps(dict(tag_name='v99.1' if k!='same' else 'v0.1',assets=[dict(name='HollowRidge4x4.zip',size=len(W if k=='wrong' else Z),digest='sha256:'+d,browser_download_url=f'http://127.0.0.1:{P}/{k if k in("stall","wrong") else ""}zip')])).encode()
        else: s.send_error(500); return
        s.send_response(200); s.send_header('Content-Length',str(len(out))); s.end_headers(); s.wfile.write(out)
    def log_message(s,*a): pass
ThreadingHTTPServer(('127.0.0.1',P),H).serve_forever()
