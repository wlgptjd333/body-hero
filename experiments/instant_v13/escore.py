"""LOSO 예측을 게임 규칙으로 재생해 채점."""
import sys,pickle,json,numpy as np,itertools,glob
import early as E
from early import S,CF,L,sess
def frames(n): return [(r['t'],r['k'],r.get('d')) for r in sess(n)[0] if r['k'] in 'ac']
_f={}
def one(n,p,th,pc,uc,lag):
    if n not in _f: _f[n]=frames(n)
    S.PUNCH_T,S.UPPER_T,S.UPPER_CONFIRM=th,th,uc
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
if __name__=='__main__':
    for name in sys.argv[1:]:
        P=load(name)
        for pc,th in((1,.8),(1,.9),(1,.97),(2,.6),(2,.8),(2,.9),(3,.8)):
            line(f'{name} c{pc} th{th} sync',summ([(n,one(n,P[n],th,pc,pc if pc<3 else 2,0)) for n in E.ALL]))
