"""세션마다 그 세션을 뺀 모델로 실제 main()을 돌려 채점하고 live_sim 결과와 이벤트를 하나씩 비교한다."""
import early as E,escore as Z,numpy as np,pickle,os
from concurrent.futures import ProcessPoolExecutor
def exp(m,path):
    p,st,cc=m;k=np.array(p['k']).reshape(3,33,3,64);k[:,:,2]*=cc['zw'];g=p['ga']/np.sqrt(st[1]+1e-3)
    o=dict(K=k.reshape(297,64),b=p['b'],g=g,o=p['be']-st[0]*g,W1=p['W1'],b1=p['b1'],W=p['W'],B=p['B']);np.savez(path,seq_len=np.int32(4),**{a:np.float32(v) for a,v in o.items()})
def job(i):
    from check_bridge import run_bridge
    n=E.ALL[i];f=os.path.abspath(f'early/fold{i}.npz');exp(pickle.load(open(f'early/flat2_4_{i}_s0.pkl','rb'))[0],f)
    ev=run_bridge(Z.frames(n),f); recs,blocks,cues,on,sp=E.sess(n);m=E.CF.per_metrics(ev,blocks,cues,on,sp)
    Z.S.PUNCH_T=Z.S.UPPER_T=.93;Z.S.UPPER_CONFIRM=1; sim=E.S.run(Z.frames(n),Z.load('flat2_4',0)[n],opts=dict(punch_confirm=1,lag=0))
    return n,m,len(ev),len(sim),sum(a[1]==b[1] and abs(a[0]-b[0])<1e-3 for a,b in zip(ev,sim))
if __name__=='__main__':
    with ProcessPoolExecutor(4) as ex: R=list(ex.map(job,range(5)))
    for r in R: print(r[0],'bridge events',r[2],'sim',r[3],'same',r[4])
    for r in R: 
        if r[0]!='20261017_192420_P1': Z.line(r[0],Z.summ([(r[0],r[1])]))
    Z.line('REAL main() ALL',Z.summ([(r[0],r[1]) for r in R]))
