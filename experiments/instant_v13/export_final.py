"""전체 자료로 학습해 tools/pose_classifier_instant.npz를 만든다. python export_final.py [변형:시드 ...]"""
import os,sys,json,numpy as np
H=os.path.dirname(os.path.abspath(__file__))
def pack(ms,path):
    """[early.train 결과] → numpy 추론용 파일. z 비중과 BN을 배열에 합친다: h=relu(x@K+b)*g+o"""
    o=dict(seq_len=np.int32(ms[0][2]['L']),n_models=np.int32(len(ms)))
    for i,(p,st,c) in enumerate(ms):
        k=np.array(p['k']).reshape(3,33,3,64);k[:,:,2]*=c['zw'];g=p['ga']/np.sqrt(st[1]+1e-3)
        w=dict(K=k.reshape(297,64),b=p['b'],g=g,o=p['be']-st[0]*g,**{q:p[q] for q in('W1','b1','Wx','Wh','bh','W','B') if q in p})
        o.update({f'{i}/{q}':np.asarray(v,np.float32) for q,v in w.items()})
    np.savez(path,**o)
def job(a):
    import early as E; n,s=a.split(':'); return E.train(E.ALL,json.load(open(os.path.join(H,'ev.json')))[n],int(s))
if __name__=='__main__':
    import multiprocessing as mp; from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4,mp_context=mp.get_context('spawn')) as ex: pack(list(ex.map(job,sys.argv[1:])),os.path.join(H,'..','..','tools','pose_classifier_instant.npz'))
