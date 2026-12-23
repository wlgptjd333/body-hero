"""한 세션을 빼고 학습(LOSO). 작업 폴더에서: python run_loso.py <시드 수> <변형...>"""
import sys,os,json,pickle,time
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp
def pin(q): os.sched_setaffinity(0,{q.get()})
def job(a):
    import early as E; name,c,i,s=a; o=f'early/{name}_{i}_s{s}.pkl'
    if os.path.exists(o): return
    te=E.ALL[i]; m=E.train([n for n in E.ALL if n!=te],c,s); pickle.dump((m,E.probs(m,te)),open(o,'wb'))
if __name__=='__main__':
    os.makedirs('early',exist_ok=True);V=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ev.json')));ns=int(sys.argv[1]);cx=mp.get_context('spawn');q=cx.Queue();[q.put(i) for i in range(4)];t=time.time()
    with ProcessPoolExecutor(4,mp_context=cx,initializer=pin,initargs=(q,)) as ex: list(ex.map(job,[(v,V[v],i,s) for v in sys.argv[2:] for s in range(ns) for i in range(5)]))
    print('sec',time.time()-t)
