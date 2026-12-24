"""짧게 뻗는 공격 시험: 플레이 기록의 펀치(또는 어퍼컷)에서 때리는 팔이 움직인 폭만 줄여(예: 0.5배) 게임 규칙으로 재생한다.
함께 재는 것: 가드·스쿼트 지시와 대기 구간에서 공격이 잘못 나간 횟수."""
import sys,numpy as np
import early as E,escore as Z
from early import S,ARM,CF,L
def shrink(n,al,still=False,kind='punch'):
    """지시마다 직전 0.3초의 팔 자세를 기준으로 어깨에서 본 때리는 팔의 움직임을 al배로 줄인 프레임 목록. still이면 골반·다리도 직전 자세로 고정한다(몸을 안 돌리는 펀치)"""
    recs,blocks,cues,on,sp=E.sess(n); fr=Z.frames(n); t=np.array([f[0] for f in fr]); o=list(fr)
    for c in cues:
        if c['cue'][:-2]!=kind or c.get('flag') or c.get('auto'): continue
        pre=[i for i in np.where((t>=c['t_cue']-.3)&(t<c['t_cue']))[0] if fr[i][1]=='a']; now=[i for i in np.where((t>=c['t_cue'])&(t<c['t_end']))[0] if fr[i][1]=='a']
        if not pre or not now: continue
        a=ARM[0 if c['cue'][-1]=='l' else 1]; sh=a[0]; b=np.mean([np.array(fr[i][2]).reshape(33,3) for i in pre],0); lo=b[23:].copy(); b=b[a]-b[sh]
        for i in now:
            d=np.array(fr[i][2],np.float32).reshape(33,3).copy(); d[a]=d[sh]+b+al*(d[a]-d[sh]-b)
            if still: d[23:]=lo
            o[i]=(fr[i][0],'a',d.reshape(99))
    return o
def probs(fn,fr,L_=4):
    I=[];W=[];buf=[]
    for i,f in enumerate(fr):
        if f[1]!='a': buf=[];continue
        buf=(buf+[np.asarray(f[2],np.float32)])[-L_:]
        if len(buf)==L_: I.append(i);W.append(np.stack(buf))
    return dict(zip(I,fn(np.stack(W))))
ALS=dict(punch=((1,0),(.5,0),(1,1),(.7,1),(.5,1),(.35,1)),upper=((1,0),(.85,0),(.7,0),(.6,0),(.85,1),(.7,1)))
def score(fns,als=None,pt=.9,ut=.93,kind='punch'):
    """fns: 회차마다 그 회차를 뺀 모델. 반환 {폭: (펀치 정답, 지시 수, 다른 공격 먼저, 지연 중앙값)}, 가드·스쿼트 지시 중 공격, 대기 중 공격"""
    als=als or ALS[kind]; R={}; g=idle=sq=sn=0; S.PUNCH_T,S.UPPER_T,S.UPPER_CONFIRM=pt,ut,1
    for n,fn in zip(E.ALL,fns):
        recs,blocks,cues,on,sp=E.sess(n)
        for al in als:
            fr=shrink(n,*al,kind); ev=S.run(fr,probs(fn,fr),opts=dict(punch_confirm=1,lag=0)); r=R.setdefault(al,[0,0,0,[]])
            for c in cues:
                if c.get('flag') or c.get('auto') or c['block'] not in('cued','fast','angle'): continue
                e=[(t,x) for t,x in ev if c['t_cue']<=t<c['t_end'] and x in L.ATTACK]
                if c['cue'][:-2]==kind:
                    r[1]+=1; r[0]+=any(x==c['cue'] for _,x in e); r[2]+=bool(e) and e[0][1]!=c['cue']; h=[t for t,x in e if x==c['cue']]
                    if h and on[c['idx']] is not None and n!='20261017_192420_P1': r[3].append((h[0]-on[c['idx']])*1000)
                elif al==(1,0) and c['cue'] in('guard','squat'): g+=len(e); q=c['cue']=='squat'; sn+=q; sq+=q and any(x=='squat' for t,x in ev if c['t_cue']<=t<c['t_end'])
            if al==(1,0): idle+=sum(x in L.ATTACK and any(b['kind']=='idle' and b['t_start']<=t<b['t_end'] for b in blocks) for t,x in ev)
    return {k:(v[0],v[1],v[2],round(np.median(v[3]))) for k,v in R.items()},g,idle,(sq,sn)
def load(ms):
    import pickle; o=[]
    for i in range(5):
        F=[E.fn(pickle.load(open('early/%s_%d_s%s.pkl'%(m.split(':')[0],i,m.split(':')[1]),'rb'))[0]) for m in ms]; o.append(lambda x,F=F:np.mean([f(x) for f in F],0))
    return o
def job(a):
    ms,p,u,kd=a; r,g,i,q=score(load(ms.split('+')),pt=p,ut=u,kind=kd); return f'{ms} p{p} u{u} {kd} 폭별 정답 '+' '.join(f'{k[0]}{"고정" if k[1] else ""}: {v[0]}/{v[1]}({v[2]}, {v[3]}ms)' for k,v in r.items())+f' | 가드·스쿼트 중 공격 {g} 대기 중 공격 {i} 스쿼트 {q[0]}/{q[1]}'
if __name__=='__main__':   # python short.py 이름:시드+이름:시드 ...
    import multiprocessing as mp; from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4,mp_context=mp.get_context('spawn')) as ex:
        for r in ex.map(job,[(m,Z.PT,Z.UT,kd) for m in sys.argv[1:] or ['+'.join(Z.FINAL)] for kd in('punch','upper')]): print(r,flush=True)
