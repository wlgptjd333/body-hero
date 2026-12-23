# 플레이 기록 6회차를 게임 규칙(펀치 확정 3)으로 재생. 저장소의 평가 코드를 그대로 불러 쓴다.
import os,sys,json
os.environ["TF_CPP_MIN_LOG_LEVEL"]="3"; os.environ["CUDA_VISIBLE_DEVICES"]="-1"; os.environ["TF_ENABLE_ONEDNN_OPTS"]="0"
from common import BH,R
sys.path.insert(0,BH+'/experiments/realplay')
import numpy as np, lab_common as L, analyze_session as A, live_sim as S, tensorflow as tf
tf.get_logger().setLevel('ERROR')
def _load(p):
    import gzip
    with (gzip.open(p+'.gz','rt',encoding='utf-8') if not os.path.exists(p) else open(p,encoding='utf-8')) as f: return [json.loads(x) for x in f if x.strip()],0
L.load_jsonl=_load   # 저장소의 기록은 gz로 압축돼 있다
SESS=sorted(x for x in os.listdir(BH+'/experiments/realplay/results') if x.startswith('2026'))
GRP={'20261017_160537_P1':'10/17','20261017_180725_P1':'10/17','20261017_190303_P1':'10/17','20261017_192420_P1':'10/17','20261018_211704_P1':'10/18','20261018_212037_P1':'10/18'}
_d=None
def data():
    global _d
    if _d is None:
        _d=[]
        for s in SESS:
            meta,recs,bad,blocks,cues,events=A.load_session(BH+'/experiments/realplay/results/'+s)
            fr=[];idx=[];w=[];buf=[]
            for r in recs:
                if r['k']=='c': fr.append((r['t'],'c',None)); buf=[]
                elif r['k']=='a':
                    fr.append((r['t'],'a',r['d'])); buf.append(r['d']); buf=buf[-4:]
                    if len(buf)==4: idx.append(len(fr)-1); w.append(list(buf))
            _d.append(dict(s=s,meta=meta,blocks=blocks,cues=cues,events=events,on=A.onsets(recs,cues),sp=float(meta.get('speed',1)),fr=fr,idx=idx,w=np.asarray(w,np.float32)))
    return _d
ATT=L.ATTACK
def trials(model,confirm=3,D=None):
    """시행별 결과 목록과 쉬는 구간·대기 오발동 수"""
    out=[];fa=dict(rest=0,rest_s=0.,idle=0,idle_s=0.)
    for d in (D or data()):
        P=model.predict(d['w'],batch_size=8192,verbose=0) if hasattr(model,'predict') else model(d['w'])
        ev=S.run(d['fr'],dict(zip(d['idx'],P)),{'punch_confirm':confirm})
        for c in d['cues']:
            k=L.BLOCKS.get(c['block'],{}).get('kind')
            if k!='cue' or c['flag'] or c['auto']: continue
            t1=min(c['t_cue']+L.BLOCKS[c['block']]['window']/d['sp'],c['t_end'])
            e=[(t,x) for t,x in ev if c['t_cue']<=t<t1 and (x in ATT or x in('guard','squat'))]
            at=[(t,x) for t,x in e if x in ATT]
            hit=any(x==c['cue'] for _,x in e); first=e[0][1] if e else None
            hits=[t for t,x in e if x==c['cue']]; on=d['on'].get(c['idx'])
            wrong=bool(at) and at[0][1]!=c['cue'] and (c['cue'] in ATT or True)
            out.append(dict(s=d['s'],block=c['block'],cue=c['cue'],idx=c['idx'],hit=hit,first=first,first_ok=first==c['cue'],wrong=wrong,
                            lat=(hits[0]-on)*1000*d['sp'] if hits and on is not None and hits[0]>=on else None))
            r=[x for t,x in ev if t1<=t<c['t_end'] and x in ATT]; fa['rest']+=len(r); fa['rest_s']+=max(0,c['t_end']-t1)*d['sp']
        for b in d['blocks']:
            if b['kind']=='idle':
                fa['idle']+=sum(1 for t,x in ev if b['t_start']<=t<b['t_end'] and (x in ATT)); fa['idle_s']+=(b['t_end']-b['t_start'])*d['sp']
    return out,fa
def summ(o,fa):
    p=lambda q:(sum(x['first_ok'] for x in q),len(q))
    up=lambda q:[x for x in q if x['cue'].startswith('upper')]
    ang=[x for x in o if x['block']=='angle']; cued=[x for x in o if x['block']=='cued']
    l=[x['lat'] for x in o if x['lat'] is not None]
    return dict(cued_first=p(cued),cued_hit=(sum(x['hit'] for x in cued),len(cued)),upper_first=p(up(cued)),fast=p([x for x in o if x['block']=='fast']),
        angle_all=p(ang),angle_upR=p([x for x in ang if x['cue']=='upper_r']),angle_upL=p([x for x in ang if x['cue']=='upper_l']),
        angle_punch=p([x for x in ang if x['cue'].startswith('punch')]),lat=round(float(np.median(l))) if l else None,
        rest_pm=round(fa['rest']/max(1e-6,fa['rest_s'])*60,2),idle_pm=round(fa['idle']/max(1e-6,fa['idle_s'])*60,2),idle_n=fa['idle'])
if __name__=='__main__':
    m=tf.keras.models.load_model(BH+'/tools/pose_classifier_seq_len4.keras',compile=False)
    for g in('10/17','10/18'): print('v1.1',g,summ(*trials(m,3,[d for d in data() if GRP[d['s']]==g])))
