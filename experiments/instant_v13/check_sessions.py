"""세션마다 그 세션을 뺀 모델로 실제 Recognizer를 돌려 채점하고 live_sim 결과와 이벤트를 하나씩 비교한다."""
import early as E,escore as Z,numpy as np,pickle,os
from concurrent.futures import ProcessPoolExecutor
def job(i):
    from check_bridge import run_bridge; from export_final import pack
    n=E.ALL[i];f=os.path.abspath(f'early/fold{i}.npz');pack([pickle.load(open('early/%s_%d_s%s.pkl'%(m.split(':')[0],i,m.split(':')[1]),'rb'))[0] for m in Z.FINAL],f)
    ev=run_bridge(Z.frames(n),f); recs,blocks,cues,on,sp=E.sess(n);m=E.CF.per_metrics(ev,blocks,cues,on,sp)
    Z.S.PUNCH_T,Z.S.UPPER_T=Z.PT,Z.UT;Z.S.UPPER_CONFIRM=1; sim=E.S.run(Z.frames(n),Z.ens(Z.FINAL)[n],opts=dict(punch_confirm=1,lag=0))
    return n,m,len(ev),len(sim),sorted({(round(t,3),x) for t,x in ev}^{(round(t,3),x) for t,x in sim})
if __name__=='__main__':
    with ProcessPoolExecutor(4) as ex: R=list(ex.map(job,range(5)))
    for r in R: print(r[0],'bridge events',r[2],'sim',r[3],'different',r[4])
    for r in R: 
        if r[0]!='20261017_192420_P1': Z.line(r[0],Z.summ([(r[0],r[1])]))
    Z.line('REAL Recognizer ALL',Z.summ([(r[0],r[1]) for r in R]))
