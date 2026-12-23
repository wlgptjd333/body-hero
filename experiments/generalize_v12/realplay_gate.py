"""실플레이 기록(realplay/results)을 게임 규칙(live_sim)으로 재생. 단독 실행하면 현재 게임 모델(v1.1)을 평가한다."""
import sys,os,gzip,json,types,numpy as np
from paths import REPO,GAME_MODEL
RP=os.path.join(REPO,'experiments','realplay'); sys.path.insert(0,RP); sys.modules.setdefault('tensorflow',types.ModuleType('tensorflow'))
sys.dont_write_bytecode=True
import lab_common as L,analyze_session as A,live_sim as S,compare_fixes as CF,np_model as npm
def lj(p):
    with gzip.open(p+'.gz','rt') as f: return [json.loads(l) for l in f if l.strip()],0
L.load_jsonl=lj
SESS={'basic17':["20261017_180725_P1","20261017_190303_P1"],'dark17':["20261017_192420_P1"],'narrow17':["20261017_160537_P1"],'narrow18':["20261018_212037_P1"]}
_c={}
def sess(n):
    if n not in _c:
        meta,recs,bad,blocks,cues,ev=A.load_session(os.path.join(L.RESULTS,n)); _c[n]=(recs,blocks,cues,A.onsets(recs,cues),float(meta.get('speed',1)))
    return _c[n]
class M:
    def __init__(s,fn): s.fn=fn
    def predict(s,x,**k): return s.fn(x)
def first(ev,cues,b,cue):
    n=k=0
    for c in cues:
        if c['block']!=b or c['cue']!=cue or c.get('flag') or c.get('auto'): continue
        e=[x for t,x in ev if c['t_cue']<=t<c['t_end'] and x in L.ATTACK]; n+=1; k+=bool(e) and e[0]==cue
    return np.array([k,n])
def evaluate(fn,opts={'punch_confirm':3}):
    out={};fr=np.zeros((2,2),int)
    for g,ns in SESS.items():
        ms=[];idle=np.zeros(2)
        for n in ns:
            recs,blocks,cues,on,sp=sess(n); f,p=S.frames_and_probs(recs,M(fn),4); ev=S.run(f,p,opts=opts); m=CF.per_metrics(ev,blocks,cues,on,sp); ms.append(m)
            fr[0]+=first(ev,cues,'cued','upper_r'); fr[1]+=first(ev,cues,'angle','upper_r')
            for k,v in m.items():
                if k.startswith('idle'): idle+=[v['_fa'],v['_dur']]
        out[g]=CF.pool(ms); out[g]['idle']=(int(idle[0]),round(idle[1])); out[g]['restfa']=sum(m[k]['_rest_fa'] for m in ms for k in('cued','fast','angle') if k in m)
    return out,fr
def show(name,fn):
    o,fr=evaluate(fn); print('##',name,'| first-hit upper_r front %d/%d oblique %d/%d'%(*fr[0],*fr[1]))
    for g,r in o.items():
        q=lambda b,k:r.get(b,{}).get(k,'-')
        print(f"  {g:9s} cued {q('cued','정답(%)')} upper {r['어퍼컷 정답(%)']} wrongfirst {q('cued','다른 공격 먼저(%)')} lat {q('cued','지연(ms)')} jab {q('fast','정답(%)')} obl {q('angle','정답(%)')}/{q('angle','다른 공격 먼저(%)')} restFA {r['restfa']} idleFA {r['idle']}")
if __name__=='__main__':
    m=npm.load(GAME_MODEL); show('v1.1',lambda x:npm.pred(m,x))
