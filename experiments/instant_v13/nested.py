"""기준값을 시험 세션을 보지 않고 나머지 4개 세션으로 고른 결과. 정답 99% 이상·대기 오발동 0을 먼저 보고, 그중 빠르고 덜 틀리는 것을 고른다."""
import escore as Z,early as E
from concurrent.futures import ProcessPoolExecutor
G=[(p,u) for p in(.8,.85,.9,.93,.95) for u in(.9,.93,.95,.97)]
def sc(ms): r=Z.summ(ms); return (r['hit']<99 or r['idle']>0, r['med']+2*r['wf'])
if __name__=='__main__':
    for ms in (['flat2_4:0'],list(Z.FINAL)):
        with ProcessPoolExecutor(4) as ex: M=dict(zip(G,map(dict,ex.map(Z.job,[(ms,*g) for g in G]))))
        out=[];pk=[]
        for n in E.ALL:
            g=min(G,key=lambda g:sc([(k,M[g][k]) for k in E.ALL if k!=n])); pk.append(g);out.append((n,M[g][n]))
        print(pk);Z.line('nested '+'+'.join(ms),Z.summ(out))
