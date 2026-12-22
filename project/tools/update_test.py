"""A pretend GitHub for testing the updater. Usage: python3 update_test.py PORT, then run the game with
-- --update=good --update-test=http://127.0.0.1:PORT/good   (or bad, same, down)"""
import sys,json,io,zipfile,hashlib
from http.server import BaseHTTPRequestHandler,HTTPServer
P=int(sys.argv[1]); b=io.BytesIO()
with zipfile.ZipFile(b,'w',zipfile.ZIP_DEFLATED) as z: z.writestr('HollowRidge4x4.exe','new game'+'x'*200000)
Z=b.getvalue()
class H(BaseHTTPRequestHandler):
    def do_GET(s):
        k=s.path.strip('/')
        if k=='zip': out=Z
        elif k in('good','bad','same'):
            d=hashlib.sha256(Z if k!='bad' else b'something else').hexdigest()
            out=json.dumps(dict(tag_name='v99.1' if k!='same' else 'v0.1',assets=[dict(name='HollowRidge4x4.zip',size=len(Z),digest='sha256:'+d,browser_download_url=f'http://127.0.0.1:{P}/zip')])).encode()
        else: s.send_error(500); return
        s.send_response(200); s.send_header('Content-Length',str(len(out))); s.end_headers(); s.wfile.write(out)
    def log_message(s,*a): pass
HTTPServer(('127.0.0.1',P),H).serve_forever()
