# netproxy.py LISTEN TARGET LIMIT LOSS DELAYms SECS : drops datagrams bigger than LIMIT, like the tunnel seems to
import os,asyncio,random,sys,collections
L,T,LIM=map(int,sys.argv[1:4]); LOSS=float(sys.argv[4]); DEL=float(sys.argv[5])/1000; SECS=float(sys.argv[6])
random.seed(1); loop=asyncio.new_event_loop(); big=[0,0]; drop=[0,0]; n=[0,0]; by=[0,0]; cl={}; top=[collections.Counter(),collections.Counter()]
lose=[int(os.environ.get('LOSEFIRST','0'))]
def go(w,f,d):
    if w==1 and len(d)>150 and lose[0]>0: lose[0]-=1; n[1]+=1; print('PROXY lost on purpose',len(d),flush=True); return
    n[w]+=1; by[w]+=len(d); big[w]=max(big[w],len(d)); top[w][len(d)]+=1
    if len(d)>LIM: drop[w]+=1; return
    if random.random()<LOSS: return
    loop.call_later(DEL+random.random()*DEL*0.2,f,d)
class Up(asyncio.DatagramProtocol):
    def __init__(s,back): s.back=back
    def datagram_received(s,d,a): go(1,s.back,d)
    def error_received(s,e): pass
class Front(asyncio.DatagramProtocol):
    def connection_made(s,t): s.t=t
    def datagram_received(s,d,a):
        if a not in cl: cl[a]=asyncio.ensure_future(loop.create_datagram_endpoint(lambda: Up(lambda x: s.t.sendto(x,a)),remote_addr=('127.0.0.1',T)))
        async def f():
            tr,_=await cl[a]; go(0,tr.sendto,d)
        asyncio.ensure_future(f())
async def main():
    await loop.create_datagram_endpoint(Front,local_addr=('127.0.0.1',L)); ev=asyncio.Event(); import signal; loop.add_signal_handler(signal.SIGTERM,ev.set)
    try: await asyncio.wait_for(ev.wait(),SECS)
    except asyncio.TimeoutError: pass
    for w in (0,1): print('PROXY',['joiner to host','host to joiner'][w],'datagrams',n[w],'bytes',by[w],'largest',big[w],'over the limit, dropped',drop[w],'biggest sizes',sorted(top[w].items())[-5:],flush=True)
loop.run_until_complete(main())
