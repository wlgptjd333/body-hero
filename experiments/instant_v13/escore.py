"""LOSO 예측을 게임 규칙으로 재생해 채점."""
import os,sys,pickle,json,numpy as np,itertools,glob
import early as E
from early import S,CF,L,sess
def frames(n): return [(r['t'],r['k'],r.get('d')) for r in sess(n)[0] if r['k'] in 'ac']
_f={}
def one(n,p,th,pc,uc,lag,ut=None):
    if n not in _f: _f[n]=frames(n)
    S.PUNCH_T,S.UPPER_T,S.UPPER_CONFIRM=th,ut or th,uc
    recs,blocks,cues,on,sp=sess(n); return CF.per_metrics(S.run(_f[n],p,opts=dict(punch_confirm=pc,lag=lag)),blocks,cues,on,sp)
def summ(ms):  # ms: list of (session, metrics)
    h=np.zeros(3,int);lat=[];jab=[];idle=rest=0
    for n,m in ms:
        for b in('cued','fast','angle'):
            if b in m:
                h+=[m[b]['_hit'],m[b]['_n'],m[b]['_wrong']];rest+=m[b]['_rest_fa']
                if n!='20261017_192420_P1': (jab if b=='fast' else lat).extend(m[b]['_lat_on'])
        idle+=sum(v['_fa'] for k,v in m.items() if k.startswith('idle'))
    a=np.array(lat+jab);return dict(hit=100*h[0]/h[1],wf=h[2],idle=idle,rest=rest,med=np.median(a),p90=np.percentile(a,90),jab=np.median(jab),le100=100*np.mean(a<=105))
def line(t,r): print(f"{t:34s} hit {r['hit']:.1f}% wrongfirst {r['wf']:3d} idleFA {r['idle']:3d} restFA {r['rest']:3d} | med {r['med']:.0f} p90 {r['p90']:.0f} jab {r['jab']:.0f} ms, <=100ms {r['le100']:.0f}%",flush=True)
def load(name,s=0): return {n:pickle.load(open(f'early/{name}_{i}_s{s}.pkl','rb'))[1] for i,n in enumerate(E.ALL)}
PTS=[tuple(map(float,x.split('/'))) for x in os.environ.get('PTS','.85/.93,.88/.93,.93/.93').split(',')]   # 펀치/어퍼컷 확신도 기준
FINAL=('ug2:0','uf2:0','agw:0','afw:0'); PT,UT=.88,.93   # 게임에 넣은 묶음과 기준값 (펀치, 어퍼컷)
def ens(ms):
    """'이름:시드' 목록의 확률 평균"""
    Ps=[load(m.split(':')[0],int(m.split(':')[1])) for m in ms]
    return {n:{i:np.mean([P[n][i] for P in Ps],0) for i in Ps[0][n] if all(i in P[n] for P in Ps)} for n in E.ALL}
def job(a):
    ms,pt,ut=a; P=ens(ms); return [(n,one(n,P[n],pt,1,1,0,ut)) for n in E.ALL]
if __name__=='__main__':   # python escore.py [이름:시드+이름:시드 ...]
    from concurrent.futures import ProcessPoolExecutor
    A=[x.split('+') for x in sys.argv[1:]] or [['flat2_4:0'],list(FINAL)]
    J=[(a,p,u) for a in A for p,u in PTS]
    with ProcessPoolExecutor(4) as ex:
        for j,m in zip(J,ex.map(job,J)): line('+'.join(j[0])+f' p{j[1]} u{j[2]}',summ(m))
