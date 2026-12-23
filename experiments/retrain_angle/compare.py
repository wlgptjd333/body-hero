# 학습된 모델 비교: 교차검증(전체/몸 돌린 녹화) + 플레이 기록 재생(비스듬히/정면/오발동)
import sys,json,glob,os,numpy as np
from collections import defaultdict
from common import META,OUT,poses
O=OUT+'/';meta=json.load(open(META,encoding='utf8'))['recordings']
X=poses();T=np.array([np.median(X[m['start_index']:m['start_index']+60,11*3+2]-X[m['start_index']:m['start_index']+60,12*3+2]) for m in meta])
lab=np.array([m['label'] for m in meta]);ATT=np.isin(lab,['punch_l','punch_r','upper_l','upper_r'])
CN=['base','clean','yaw15','yaw30','both'];KO=dict(base='기준',clean='정리',yaw15='회전15',yaw30='회전30',both='정리+회전30')
res=[json.load(open(f)) for f in glob.glob(O+'*.json') if not f.endswith('.play.json')]
print('## 교차검증 (시드별 5겹 평균)')
tab={}
for c in CN:
    by=defaultdict(dict)
    for d in res:
        if d['name'].startswith('cv_') and d['cond']==c: by[d['name'].split('_s')[-1]][d['name'].split('_f')[1][0]]=d
    full={s:v for s,v in by.items() if len(v)==5}
    if not full: continue
    m=[np.mean([d['acc'] for d in v.values()])*100 for s,v in sorted(full.items())];tab[c]=m
    def sub(mask): return np.mean([np.mean([a for d in v.values() for r,a in d['rec_acc'].items() if mask[int(r)]]) for v in full.values()])*100
    cm=sum(np.array(d['cm']) for v in full.values() for d in v.values());rec=np.diag(cm)/cm.sum(1)*100
    print(KO[c],'시드',len(full),'평균 %.2f'%np.mean(m),np.round(m,2),'| 몸 돌린 공격 %.1f (n=%d) 정면 공격 %.1f 대기 %.1f'%(sub(ATT&(abs(T)>1)),(ATT&(abs(T)>1)).sum(),sub(ATT&(abs(T)<=1)),sub(lab=='none')),'| 재현율',np.round(rec,1))
for c in tab:
    if c!='base':
        k=min(len(tab[c]),len(tab['base']));d=np.array(tab[c][:k])-np.array(tab['base'][:k]);print(' ',KO[c],'- 기준 = %+.2f'%d.mean(),d.round(2))
print('## 고정 분할')
for c in CN:
    v=sorted((d['seed'],d['acc']*100) for d in res if d['name'].startswith('fixed_') and d['cond']==c)
    if v: print(KO[c],'%.2f'%np.mean([a for _,a in v]),[round(a,2) for _,a in v])
if len(sys.argv)>1:
    import play
    tf=play.tf;tf.config.threading.set_intra_op_parallelism_threads(1)
    for d in sorted(res,key=lambda d:d['name']):
        p=O+d['name']+'.play.json'
        if d['name'].startswith('fixed_') and not os.path.exists(p):
            m=tf.keras.models.load_model(O+d['name']+'.keras',compile=False);r={}
            for g in('10/17','10/18'):
                o,fa=play.trials(m,3,[x for x in play.data() if play.GRP[x['s']]==g]);r[g]=dict(o=o,fa=fa)
            json.dump(r,open(p,'w'))
    print('## 플레이 기록 (첫 판정이 맞은 비율 %, 시드 평균)')
    for g in('10/17','10/18','전체'):
        print('-',g)
        for c in CN:
            S=[]
            for d in res:
                p=O+d['name']+'.play.json'
                if d['cond']==c and os.path.exists(p):
                    q=json.load(open(p));gs=('10/17','10/18') if g=='전체' else (g,)
                    o=[x for k in gs for x in q[k]['o']];fa={k2:sum(q[k]['fa'][k2] for k in gs) for k2 in('rest','rest_s','idle','idle_s')};S.append(play.summ(o,fa))
            if not S: continue
            f=lambda k:'%.0f(%s/%d)'%(100*np.mean([s[k][0]/s[k][1] for s in S]),'%.1f'%np.mean([s[k][0] for s in S]),S[0][k][1])
            print(KO[c].ljust(8),'시드',len(S),'비스듬 upR',f('angle_upR'),[s['angle_upR'][0] for s in S],'upL',f('angle_upL'),'펀치',f('angle_punch'),'| 정면',f('cued_first'),'어퍼컷',f('upper_first'),'잽',f('fast'),'| 지연 %.0f'%np.mean([s['lat'] for s in S]),'쉬는구간/분 %.2f 대기/분 %.2f'%(np.mean([s['rest_pm'] for s in S]),np.mean([s['idle_pm'] for s in S])),[s['idle_n'] for s in S])
