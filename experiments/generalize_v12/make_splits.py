"""확인용 분할 c1(묶음 무작위 재배정), c2(연속 촬영 구간). 결과를 보기 전에 고정했다."""
import json,numpy as np
from paths import CV_SPLIT,h
S=json.load(open(CV_SPLIT));G=S['groups'];L=S['group_label'];C=sorted(set(L))
def inner(folds):
    out={}
    for f in range(5):
        rest=[g for j in range(5) if j!=f for g in folds[j]]; es=[]
        for c in C:
            gs=[g for g in rest if L[g]==c]; tot=sum(len(G[g]) for g in gs)
            if len(gs)>1: es.append(min(gs,key=lambda g:(abs(len(G[g])-.2*tot),g)))
        out[str(f)]=dict(early_stop_groups=sorted(es),train_groups=sorted(set(rest)-set(es)))
    return out
r=np.random.default_rng(2026); F=[[] for _ in range(5)]
for c in C:
    ld=[0]*5
    for g in r.permutation([g for g in range(len(G)) if L[g]==c]): j=int(np.argmin(ld));F[j].append(int(g));ld[j]+=len(G[g])
json.dump(dict(groups=G,group_label=L,folds=F,inner=inner(F)),open(h('split_c1.json'),'w'))
cuts=[0,18,32,49,59,70]; F2=[list(range(a,b)) for a,b in zip(cuts,cuts[1:])]
json.dump(dict(groups=G,group_label=L,folds=F2,inner=inner(F2)),open(h('split_c2.json'),'w'))
for n,F_ in(('c1',F),('c2',F2)): print(n,[(sum(len(G[g]) for g in f),[sum(len(G[g]) for g in f if L[g]==c) for c in C]) for f in F_],C)
