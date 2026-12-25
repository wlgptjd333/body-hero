"""판정 규칙 비교용: 모델 확률을 한 번만 계산해 두고, 게임의 진짜 ActionDecider를 돌려 모든 시험을 한꺼번에 채점한다.
  python dsim.py cache 이름 변형:시드+변형:시드 ...     확률을 dsim/<이름>.pkl에 저장
  python dsim.py score 이름 [펀치/어퍼 기준 ...]        현재 tools/action_decider.py로 채점
"""
import os,sys,pickle,numpy as np
import multiprocessing as mp
from concurrent.futures import ProcessPoolExecutor
REPO=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'); sys.path.insert(0,os.path.join(REPO,'tools'))
VAR=[('punch',1,0),('punch',.5,1),('punch',.35,1),('upper',.85,0),('upper',.7,0),('upper',.85,1),('upper',.7,1)]
PARTS=('c1','c2','dev')
def _loso(a):
    ms,i=a; import early as E,short as H,escore as Z
    n=E.ALL[i]; F=[E.fn(pickle.load(open('early/%s_%d_s%s.pkl'%(m.split(':')[0],i,m.split(':')[1]),'rb'))[0]) for m in ms]; fn=lambda x:np.mean([f(x) for f in F],0); o=[]
    recs,blocks,cues,on,sp=E.sess(n)
    for kd,al,st in VAR:
        fr=Z.frames(n) if al==1 else H.shrink(n,al,bool(st),kd); P=H.probs(fn,fr)
        o.append(((kd,al,st),[(t,None if k!='a' else np.asarray(d,np.float32).reshape(99),P.get(j)) for j,(t,k,d) in enumerate(fr)]))
    return n,[dict(c) for c in cues],[dict(b) for b in blocks],dict(on),o
def _static(a):
    ms,part,f=a; import early as E,jump as J; from early import T
    if not all(os.path.exists(f"ecv/{part}_{m.split(':')[0]}_f{f}_s{m.split(':')[1]}.pkl") for m in ms): return None
    F=[E.fn(pickle.load(open('ecv/%s_%s_f%d_s%s.pkl'%(part,m.split(':')[0],f,m.split(':')[1]),'rb'))) for m in ms]; te=T.split(f,part)[2]
    cl=[(int(k),kind,x,at) for k,kind,x,at in J.clips(te)]+[(int(T.Y[r]),'still',T.X[r],0) for r in te]
    W=[np.stack([c[2][i:len(c[2])-3+i] for i in range(4)],1).reshape(-1,4,99) for c in cl]; P=np.mean([f(np.concatenate(W)) for f in F],0); P=np.split(P,np.cumsum([len(w) for w in W])[:-1])
    return part,[(k,kind,at,np.asarray(x,np.float32).reshape(len(x),99),p) for (k,kind,x,at),p in zip(cl,P)]
def cache(name,ms):
    os.makedirs('dsim',exist_ok=True)
    with ProcessPoolExecutor(4,mp_context=mp.get_context('spawn')) as ex:
        a=ex.map(_loso,[(ms,i) for i in range(5)]); b=ex.map(_static,[(ms,p,f) for p in PARTS for f in range(5)]); pickle.dump((list(a),[x for x in b if x]),open(f'dsim/{name}.pkl','wb'))
def run(dec,frames):
    """frames: [(t, 99개|None, 확률|None)] → [(t, 공격/스쿼트)]. Recognizer.step과 같은 순서로 돌린다."""
    from arm_motion import ArmMotion
    out=[]; arms=ArmMotion()
    for t,x,p in frames:
        if x is None: arms.clear(); dec.lost()
        else: arms.update(x.tolist() if hasattr(x,'tolist') else x,t)
        a=dec.step(p if x is not None else None,arms,t)
        if a: out.append((t,a))
    return out
AT=('punch_l','punch_r','upper_l','upper_r')
def evaluate(D,make):
    """make(): 새 판정기. 한 줄로 볼 수치 딕셔너리"""
    R=dict(hit=0,n=0,wrong=0,rest=0,idle=0,sq=0,sqn=0); lat=[]; tot={}
    for n,cues,blocks,on,vs in D[0]:
        for (kd,al,st),fr in vs:
            ev=run(make(),fr); full=al==1
            v=tot.setdefault(('p' if kd=='punch' else 'u')+f'{int(al*100)}'+('고' if st else ''),[0,0,0]); used=set()
            for c in cues:
                if c.get('flag') or c.get('auto') or c['block'] not in('cued','fast','angle'): continue
                e=[(t,x) for t,x in ev if c['t_cue']<=t<c['t_end']]; q=[y for y in e if y[1] in AT]
                if c['cue'] in AT:
                    ok=any(x==c['cue'] for _,x in q); wr=bool(q) and q[0][1]!=c['cue']
                    if c['cue'].startswith(kd): v[0]+=ok; v[1]+=1; v[2]+=wr
                    if full:
                        R['hit']+=ok; R['n']+=1; R['wrong']+=wr; h=[t for t,x in q if x==c['cue']]
                        if h and on.get(c['idx']) is not None and '192420' not in n: lat.append((h[0]-on[c['idx']])*1000)
                elif full:
                    R['rest']+=len(q)
                    if c['cue']=='squat': R['sqn']+=1; R['sq']+=any(x=='squat' for _,x in e)
            if full: R['idle']+=sum(x in AT and any(b['kind']=='idle' and b['t_start']<=t<b['t_end'] for b in blocks) for t,x in ev)
    R.update(med=np.median(lat),p90=np.percentile(lat,90)); S={}
    for part,cl in D[1]:
        for k,kind,at,x,p in cl:
            ev=[(t,a) for t,a in run(make(),[(i/30,x[i],p[i-3] if i>=3 else None) for i in range(len(x))]) if a in AT and t>=at/30-1e-6]
            if 2<=k<=5: q=S.setdefault((part,kind+('P' if k<4 else 'U')),[0,0,0]); q[0]+=bool(ev) and ev[0][1]==('punch_l','punch_r','upper_l','upper_r')[k-2]; q[2]+=bool(ev) and ev[0][1]!=('punch_l','punch_r','upper_l','upper_r')[k-2]
            else: q=S.setdefault((part,'false'),[0,0,0]); q[0]+=bool(ev)
            q[1]+=1
    return R,tot,S
def show(tag,r):
    R,V,S=r; print(f"{tag}\n   플레이 정답 {R['hit']}/{R['n']} 틀림먼저 {R['wrong']} 가드·스쿼트중 {R['rest']} 대기 {R['idle']} 스쿼트 {R['sq']}/{R['sqn']} 지연 {R['med']:.0f}/{R['p90']:.0f} | "+' '.join(f'{k}:{v[0]}({v[2]})' for k,v in V.items()))
    for p in dict.fromkeys(k[0] for k in S): print('   ',p,' '.join(f'{k[1]} {100*v[0]/v[1]:.1f}'+(f'({100*v[2]/v[1]:.1f})' if k[1][:5] in('jumpP','jumpU','reach') else '') for k,v in S.items() if k[0]==p))
    sys.stdout.flush()
def _score(a):
    import action_decider as A
    p,u=a; return f'펀치 {p} 어퍼 {u}',evaluate(D,lambda:A.ActionDecider(A.Sensitivity(p,u)))
if __name__=='__main__':
    if sys.argv[1]=='cache': cache(sys.argv[2],sys.argv[3].split('+'))
    else:
        import action_decider as A
        D=pickle.load(open(f'dsim/{sys.argv[2]}.pkl','rb'))
        V=[tuple(map(float,x.split('/'))) for x in sys.argv[3:]] or [(s.punch,s.upper) for s in A.SENSITIVITIES.values()]
        with mp.get_context('fork').Pool(4) as ex:
            for t,r in ex.imap(_score,V): show(t,r)
