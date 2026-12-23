import sys,json;import play,train as T0,numpy as np
from collections import Counter
tf=play.tf;P=lambda a:np.asarray(a,np.float32).reshape(-1,33,3)
# 1) 예전에 학습한 기준 모델 5개
for s in range(42,47):
    m=tf.keras.models.load_model(f'{play.BH}/experiments/fixed_split/results/model_gap_seq4_seed{s}.keras',compile=False);o,fa=play.trials(m);q=play.summ(o,fa)
    print('예전 기준 시드',s,'비스듬 upR',q['angle_upR'],'upL',q['angle_upL'],'정면',q['cued_first'],'어퍼컷',q['upper_first'],'대기 오발동',q['idle_n'])
# 2) 틀릴 때 무엇이 먼저 나왔나
for c in('base','yaw30'):
    k=Counter()
    for s in range(42,47):
        d=json.load(open(f'{play.R}/out/fixed_{c}_s{s}.play.json'));k.update(str(x['first']) for g in d.values() for x in g['o'] if x['block']=='angle' and x['cue']=='upper_r')
    print(c,'비스듬 upper_r의 첫 판정',dict(k))
# 3) 어퍼컷·펀치 정점의 자세: 실제 비스듬 / 실제 정면 / 정면을 돌려 만든 것 / 학습 데이터의 돌아선 녹화
W,SH=15,11
def peak(cue,block):
    out=[]
    for d in play.data():
        for c in d['cues']:
            if c['block']==block and c['cue']==cue and not c['flag'] and not c['auto']:
                F=P([f[2] for f in d['fr'] if f[1]=='a' and c['t_cue']+.2<=f[0]<min(c['t_cue']+1.6,c['t_end'])])
                if len(F)>8: out.append(F[np.argmin(F[:,W,1])] if cue.startswith('upper') else F[np.argmin(F[:,W,2])])
    return np.array(out)
def desc(F,n): 
    f=lambda v:'%6.2f'%np.median(v)
    print(n.ljust(30),len(F),'어깨깊이차',f(F[:,11,2]-F[:,12,2]),'손목 x(어깨기준)',f(F[:,W,0]-F[:,SH,0]),'손목 높이',f(F[:,SH,1]-F[:,W,1]),'손목 깊이',f(F[:,W,2]-F[:,SH,2]),'엉덩이 폭',f(F[:,23,0]-F[:,24,0]),'엉덩이 깊이차',f(F[:,23,2]-F[:,24,2]))
def rot(F,deg):
    V=np.repeat(F[:,None],4,1).reshape(-1,4,99);r=type('r',(),{'uniform':lambda s,a,b,n:np.full(n,float(deg)),'random':lambda s,n:np.zeros(n)})();return T0.yaw(V,30,r,1.).reshape(-1,4,33,3)[:,0]
for cue in('upper_r','punch_r'):
    print('##',cue);a=peak(cue,'cued');desc(a,'실제 정면');desc(peak(cue,'angle'),'실제 비스듬')
    for g in(25,-25): desc(rot(a,g),f'정면을 {g}도 돌린 것')
    I=[r for r in range(len(T0.meta)) if T0.meta[r]['label']==cue];mid=np.array([np.median(P(T0.fr(r)),0) for r in I]);z=mid[:,11,2]-mid[:,12,2];desc(mid[abs(z)<=1],'학습: 정면');desc(mid[z>1],'학습: 같은 방향으로 돌아섬')
