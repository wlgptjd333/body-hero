"""처음 보는 녹화로 만든 두 시험을 게임 규칙으로 재생.
jump: 쉬는 자세에서 공격 자세로 한 프레임에 바뀜(정지 사진과 같은 조건, 합성 없음). reach: 6프레임에 걸쳐 뻗음(합성)."""
import sys,numpy as np
from early import S,ARM,T
def clips(te,seed=0):
    rng=np.random.default_rng(seed); no=[i for i in te if T.Y[i]==0]; o=[]
    for r in te:
        k=T.Y[r]
        if not 2<=k<=5: continue
        q=T.X[no[rng.integers(len(no))]]; A=T.X[r]; a=ARM[k%2]; s=A.copy(); s[:,a]=A[:,a[:1]]+q[:,a]-q[:,a[:1]]
        u=np.clip((np.arange(6)+1)/6,0,1); p=(u**3*(10-15*u+6*u*u))[:,None,None]
        o.append((k,'jump',np.concatenate([q[:12],A[:14]]),12)); o.append((k,'reach',np.concatenate([s[:12],s[12:18]*(1-p)+A[12:18]*p,A[18:28]]).astype(np.float32),12))
    return o
def score(fns,part,pt=.93,ut=.93,pc=1,lag=0):
    """fns: 겹마다 예측 함수. 반환 {(시험, 펀치/어퍼): [정답%, 틀린 공격 먼저%, 지연 프레임 중앙값]}"""
    S.PUNCH_T,S.UPPER_T,S.UPPER_CONFIRM=pt,ut,min(pc,2); R={}
    for f,fn in enumerate(fns):
        cl=clips(T.split(f,part)[2]); L=4; W=[np.stack([c[2][i:len(c[2])-L+1+i] for i in range(L)],1).reshape(-1,L,99) for c in cl]; P=np.split(fn(np.concatenate(W)),np.cumsum([len(w) for w in W])[:-1])
        for c,p in zip(cl,P):
            ev=[(t,x) for t,x in S.run([(i/30,'a',v.reshape(99)) for i,v in enumerate(c[2])],{i+L-1:q for i,q in enumerate(p)},opts=dict(punch_confirm=pc,lag=lag)) if t>=c[3]/30-1e-6 and x in S.PUNCH_LABELS]
            R.setdefault((c[1],'punch' if c[0]<4 else 'upper'),[]).append((bool(ev) and ev[0][1]==S.C[c[0]],bool(ev) and ev[0][1]!=S.C[c[0]],ev[0][0]*30-c[3] if ev and ev[0][1]==S.C[c[0]] else np.nan))
    return {k:(round(100*np.mean([a[0] for a in v]),1),round(100*np.mean([a[1] for a in v]),1),float(np.nanmedian([a[2] for a in v]))) for k,v in R.items()}
def load(ms,part):
    import pickle,early as E; o=[]
    for f in range(5):
        F=[E.fn(pickle.load(open('ecv/%s_%s_f%d_s%s.pkl'%(part,m.split(':')[0],f,m.split(':')[1]),'rb'))) for m in ms]; o.append(lambda x,F=F:np.mean([g(x) for g in F],0))
    return o
if __name__=='__main__':   # python jump.py c1 c2
    for part in sys.argv[1:]:
        for ms,p,u in((['flat2_4:0'],.93,.93),(['ug2:0','ug2:1','uf2:0','uf2:1'],.90,.93),(['ug2:0','uf2:0','ag:0','af:0'],.88,.93)):
            print('+'.join(ms),part,' '.join('%s/%s 정답 %.1f%% 틀린 공격 먼저 %.1f%%'%(*k,*v[:2]) for k,v in sorted(score(load(ms,part),part,p,u).items())),flush=True)
