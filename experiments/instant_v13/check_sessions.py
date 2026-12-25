"""회차마다 그 회차를 뺀 모델로 실제 Recognizer(webcam_bridge.py)를 돌려 채점한다. 민감도 세 단계와 주먹 세기.
  python check_sessions.py [safe normal fast]
"""
import early as E,escore as Z,numpy as np,pickle,os,sys,multiprocessing as mp
from concurrent.futures import ProcessPoolExecutor
def job(a):
    i,s=a; import check_bridge as C; from export_final import pack
    n=E.ALL[i];f=os.path.abspath(f'early/fold{i}_{s}.npz');pack([pickle.load(open('early/%s_%d_s%s.pkl'%(m.split(':')[0],i,m.split(':')[1]),'rb'))[0] for m in Z.FINAL],f)
    pw=[];ev=C.run_bridge(Z.frames(n),f,s,pw);os.remove(f);recs,blocks,cues,on,sp=E.sess(n)
    return n,s,E.CF.per_metrics(ev,blocks,cues,on,sp),pw
if __name__=='__main__':
    L=sys.argv[1:] or ['safe','normal','fast']
    with ProcessPoolExecutor(4,mp_context=mp.get_context("spawn")) as ex: R=list(ex.map(job,[(i,s) for s in L for i in range(5)]))
    for s in L: Z.line('%-7s'%s,Z.summ([(r[0],r[2]) for r in R if r[1]==s]))
    P=[x for r in R if r[1]=='normal' for x in r[3]]
    for k in ('punch','upper'):
        v=np.array([(a,b) for n,a,b in P if n.startswith(k)])
        if len(v): print(k,len(v),'세기 10/25/50/75/90%%:',np.round(np.percentile(v[:,1],[10,25,50,75,90]),2),'약 %.0f%% 강 %.0f%%'%(100*(v[:,1]<.72).mean(),100*(v[:,1]>=1.3).mean()),'내보낼 때와 닿을 때 단계가 다름 %.0f%%'%(100*(np.digitize(v[:,0],[.72,1.3])!=np.digitize(v[:,1],[.72,1.3])).mean()))
