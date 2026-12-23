"""겹 평균 정확도, 시드 편차, 대기 녹화 오발동, 공격 놓침, 묶음 단위 부트스트랩 차이(첫 후보 기준)."""
import sys,numpy as np,json
from paths import w,CV_SPLIT
D=np.load(w('X.npz'));Y=D['y']; S=json.load(open(CV_SPLIT)); G=S['groups']
C=['none','guard','pL','pR','uL','uR','squat']
THR=[.95,.95,.88,.88,.90,.90,.95];CONF=[2,2,3,3,2,2,3]
def sim(P):
    act=None;ema=None;cand=None;cnt=0;ev=[]
    for p in P:
        ema=p if ema is None else .7*p+.3*ema; c=int(p.argmax())
        if act is not None and not(ema[act]>=.6 and not(c!=act and p[c]>=THR[c] and p[c]>ema[act]+.05)): act=None
        if act is None:
            if p[c]>=THR[c]:
                cnt=cnt+1 if cand==c else 1;cand=c
                if cnt>=CONF[c]: act=c;ev.append(c)
            else: cand=None;cnt=0
    return ev
def score(part,name,ns):
    A=[];F=[];cm=np.zeros((7,7));ro=np.zeros((ns,1105));fa=miss=0
    for s in range(ns):
        a=[]
        for f in range(5):
            d=np.load(w('out',f'{part}_{name}_f{f}_s{s}.npz'));P,te=d['P'],d['te'];q=P.argmax(-1);y=Y[te]
            ok=q==y[:,None];a.append(ok.mean());ro[s,te]=ok.mean(1);np.add.at(cm,(np.repeat(y,q.shape[1]),q.ravel()),1)
            for r,yy in zip(P,y):
                if yy==0: fa+=sum(2<=c<=5 for c in sim(r))
                elif 2<=yy<=5: miss+=yy not in sim(r)
        A.append(a)
    A=np.array(A)*100;pr=cm.diagonal()/np.maximum(cm.sum(0),1);rc=cm.diagonal()/cm.sum(1)
    return dict(acc=A.mean(),ssd=A.mean(1).std(ddof=1) if ns>1 else 0,folds=A.mean(0),f1=(2*pr*rc/(pr+rc)).mean()*100,rc=rc*100,fa=fa/ns,miss=miss/ns,ro=ro.mean(0))
def boot(a,b,n=4000):
    r=np.random.default_rng(0);g=np.array([[(b-a)[i].sum(),len(i)] for i in map(np.array,G)]);k=r.integers(0,len(g),(n,len(g)));d=g[k].sum(1);d=d[:,0]/d[:,1]*100
    return np.percentile(d,[2.5,97.5]),(d>0).mean()
if __name__=='__main__':
    part,ns=sys.argv[1],int(sys.argv[2]);ref=None
    for n in sys.argv[3:]:
        r=score(part,n,ns); ref=r if ref is None else ref; ci,pp=boot(ref['ro'],r['ro'])
        print(f"{n:14s} acc {r['acc']:.2f} (seed sd {r['ssd']:.2f}) F1 {r['f1']:.2f} folds {np.round(r['folds'],1)} rec {np.round(r['rc'],0)} FA {r['fa']:.0f}/189 miss {r['miss']:.0f}/648 d {(r['ro']-ref['ro']).mean()*100:+.2f} CI[{ci[0]:+.2f},{ci[1]:+.2f}] P>0 {pp:.2f}",flush=True)
