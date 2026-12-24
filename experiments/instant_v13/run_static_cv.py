"""정지 자세 녹화 묶음 5겹 교차검증(C1·C2). 작업 폴더에서: python run_static_cv.py 1 flat2_4 gru4 gap4"""
import os,sys
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','generalize_v12'))
import json,pickle,numpy as np
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp
from run_loso import pin
PARTS=os.environ.get('PARTS','c1,c2').split(',')
def job(a):
    import early as E,trainer as T; name,c,part,f,s=a; o=f'ecv/{part}_{name}_f{f}_s{s}.npy'
    if os.path.exists(o): return
    tr,es,te=T.split(f,part); m=E.train(E.ALL,c,s,tr+es); L=m[2]['L']; X=T.X[te]
    pickle.dump(m,open(o[:-3]+'pkl','wb')); np.save(o,E.fn(m)(np.stack([X[:,t:t+L] for t in range(61-L)],1).reshape(-1,L,99)).reshape(len(te),61-L,7))
if __name__=='__main__':
    import trainer as T
    os.makedirs('ecv',exist_ok=True);V=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ev.json')));ns=int(sys.argv[1]);cx=mp.get_context('spawn');q=cx.Queue();[q.put(i) for i in range(4)]
    J=[(v,V[v],p,f,s) for v in sys.argv[2:] for p in PARTS for s in range(ns) for f in range(5)]
    with ProcessPoolExecutor(4,mp_context=cx,initializer=pin,initargs=(q,)) as ex: list(ex.map(job,J))
    for v in sys.argv[2:]:
        for p in PARTS:
            a=[];e=[]
            for f in range(5):
                y=T.Y[T.split(f,p)[2]][:,None];P=[np.load(f'ecv/{p}_{v}_f{f}_s{s}.npy') for s in range(ns)]; a.append(np.mean([(q.argmax(-1)==y).mean() for q in P]));e.append((np.mean(P,0).argmax(-1)==y).mean())
            print(v,p,'acc %.2f ens %.2f'%(np.mean(a)*100,np.mean(e)*100),np.round(np.array(a)*100,1),flush=True)
