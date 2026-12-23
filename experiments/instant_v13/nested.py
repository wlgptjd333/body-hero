"""확정 프레임·임계값을 시험 세션을 보지 않고 나머지 4개 세션으로 고른 결과."""
import escore as Z,early as E,numpy as np
G=[(pc,th) for pc in(1,2) for th in(.8,.85,.9,.93,.95,.97)]
def sc(ms): r=Z.summ(ms); return (r['hit']<99 or r['idle']>0, r['med']+2*r['wf'])
for s in range(3):
    P=Z.load('flat2_4',s); M={g:{n:Z.one(n,P[n],g[1],g[0],g[0],0) for n in E.ALL} for g in G}; out=[];pk=[]
    for n in E.ALL:
        g=min(G,key=lambda g:sc([(k,M[g][k]) for k in E.ALL if k!=n])); pk.append(g);out.append((n,M[g][n]))
    print(pk);Z.line(f'nested s{s}',Z.summ(out))
