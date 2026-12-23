"""교차검증: python run_cv.py <dev|c1|c2> <시드 수> <후보 이름...>  (후보는 variants.json)"""
import sys,json,os,time,numpy as np,itertools
from concurrent.futures import ProcessPoolExecutor
def pin(q): os.sched_setaffinity(0,{q.get()})
def job(a):
    import trainer as rl; name,c,f,s,part=a; from paths import w; o=w('out',f'{part}_{name}_f{f}_s{s}.npz')
    if os.path.exists(o): return
    tr,es,te=rl.split(f,part)
    if c.get('useall'): tr=sorted(tr+es); es=[]
    m=rl.train(tr,np.array(es,int),{k:v for k,v in c.items() if k!='useall'},s); np.savez(o,P=rl.predict(m,rl.X[te]),te=te)
if __name__=='__main__':
    from paths import w,h; os.makedirs(w('out'),exist_ok=True); part=sys.argv[1]; seeds=range(int(sys.argv[2])); V=json.load(open(h('variants.json'))); names=sys.argv[3:]
    t=time.time(); J=[(n,V[n],f,s,part) for n in names for s in seeds for f in range(5)]
    import multiprocessing as mp
    cx=mp.get_context('spawn');q=cx.Queue();[q.put(i) for i in range(4)]
    with ProcessPoolExecutor(4,mp_context=cx,initializer=pin,initargs=(q,)) as ex: list(ex.map(job,J))
    print('sec',time.time()-t); os.system(' '.join([sys.executable,h('score.py'),part,str(len(seeds))]+names))
