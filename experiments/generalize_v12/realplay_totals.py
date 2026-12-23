"""실플레이 5회차 합계: v1.1과 l8f6 시드 0~3, 펀치 확정 3/2프레임."""
import realplay_gate as real,np_model as npm,numpy as np,json
from realplay_gate import *
from paths import w,h,GAME_MODEL
def tot(fn,opts):
    T={k:np.zeros(2,int) for k in('front_first','front_hit','upper_hit','obl_first','obl_hit','jab')};lat=[];idle=rest=0
    for ns in SESS.values():
        for n in ns:
            recs,blocks,cues,on,sp=sess(n);f,p=S.frames_and_probs(recs,M(fn),4);ev=S.run(f,p,opts=opts);m=CF.per_metrics(ev,blocks,cues,on,sp)
            T['upper_hit']+=m['_upper']
            for b,k in(('cued','front'),('angle','obl')):
                if b in m: T[k+'_hit']+=[m[b]['_hit'],m[b]['_n']];T[k+'_first']+=[m[b]['_n']-m[b]['_wrong'],m[b]['_n']];rest+=m[b]['_rest_fa']
            if 'fast' in m: T['jab']+=[m['fast']['_hit'],m['fast']['_n']];rest+=m['fast']['_rest_fa']
            if n!='20261017_192420_P1' and 'cued' in m: lat+=m['cued']['_lat_on']
            idle+=sum(v['_fa'] for k,v in m.items() if k.startswith('idle'))
    return {**{k:f'{v[0]}/{v[1]}' for k,v in T.items()},'idleFA':int(idle),'restFA':int(rest),'lat_ms':round(float(np.median(lat)))}
if __name__=='__main__':
    m=npm.load(GAME_MODEL);R={}
    for pc in(3,2):
        R[f'v1.1 pc{pc}']=tot(lambda x:npm.pred(m,x),{'punch_confirm':pc})
        for s in range(4):
            q=dict(np.load(w('full',f'l8f6_s{s}.npz')));R[f'new s{s} pc{pc}']=tot(lambda x:npm.pred(q,x),{'punch_confirm':pc})
    for k,v in R.items(): print(k,v)
    json.dump(R,open(h('realplay_totals.json'),'w'),indent=1)
