"""전체 녹화로 학습하고 실플레이 기록에서 평가: python train_final.py <시드 수> <후보 이름...>"""
import sys,json,os,numpy as np
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp
def pin(q): os.sched_setaffinity(0,{q.get()})
def job(a):
    import trainer as rl,np_model as npm,realplay_gate as real,io,contextlib; from paths import w; name,c,s=a; o=w('full',f'{name}_s{s}.npz'); os.makedirs(w('full'),exist_ok=True)
    c={k:v for k,v in c.items() if k!='useall'}
    if not os.path.exists(o):
        p,st,cc=rl.train(np.arange(1105),np.array([],int),c,s); k=np.array(p['k'])
        k.reshape(3,33,3,64)[:,:,2]*=cc['zw']   # fold z weight into kernel -> raw 99-d input unchanged
        np.savez(o,k=k,**{q:np.asarray(p[q]) for q in('b','ga','be','W','B')},mu=np.asarray(st[0]),va=np.asarray(st[1]))
    m=dict(np.load(o)); f=io.StringIO()
    with contextlib.redirect_stdout(f): real.show(f'{name} s{s}',lambda x:npm.pred(m,x))
    return f.getvalue()
if __name__=='__main__':
    from paths import h; V=json.load(open(h('variants.json')));n=int(sys.argv[1]);cx=mp.get_context('spawn');q=cx.Queue();[q.put(i) for i in range(4)]
    with ProcessPoolExecutor(4,mp_context=cx,initializer=pin,initargs=(q,)) as ex:
        for r in ex.map(job,[(v,V[v],s) for v in sys.argv[2:] for s in range(n)]): print(r,end='',flush=True)
